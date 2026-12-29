#!/usr/bin/env python3
"""Read-only ReplayGain tag reader & EBU R128 (LUFS) loudness analyzer with SQLite cache.

Never writes to user audio files. Uses ffprobe (ReplayGain/R128 tags) and ffmpeg (ebur128)
when available, caching results in the EdgeDeck music index SQLite database.
"""
from __future__ import annotations

import json
import os
import re
import sqlite3
import subprocess
from pathlib import Path

_RE_GAIN_DB = re.compile(r"([+-]?\d+(?:\.\d+)?)")
_RE_EBUR128_I = re.compile(r"I:\s*([+-]?\d+(?:\.\d+)?)\s*LUFS")
_RE_EBUR128_PEAK = re.compile(r"Peak:\s*([+-]?\d+(?:\.\d+)?)\s*dBFS")


def ensure_loudness_table(conn: sqlite3.Connection) -> None:
    conn.execute(
        """
        CREATE TABLE IF NOT EXISTS track_loudness (
            path TEXT PRIMARY KEY,
            mtime_ns INTEGER NOT NULL DEFAULT 0,
            size INTEGER NOT NULL DEFAULT 0,
            rg_track_gain REAL,
            rg_track_peak REAL,
            rg_album_gain REAL,
            rg_album_peak REAL,
            lufs_integrated REAL,
            lufs_true_peak REAL
        )
        """
    )


def parse_gain_db(raw) -> float | None:
    if raw is None:
        return None
    m = _RE_GAIN_DB.search(str(raw).strip())
    if not m:
        return None
    try:
        val = float(m.group(1))
    except ValueError:
        return None
    if val < -40.0 or val > 40.0:
        return None
    return round(val, 2)


def parse_r128_q78_db(raw) -> float | None:
    """Parse Opus R128_TRACK_GAIN / R128_ALBUM_GAIN (Q7.8 fixed-point integer, dB = val / 256.0)."""
    if raw is None:
        return None
    try:
        q = int(str(raw).strip())
    except ValueError:
        return None
    db = q / 256.0
    if db < -40.0 or db > 40.0:
        return None
    return round(db, 2)


def parse_peak_linear(raw) -> float | None:
    if raw is None:
        return None
    try:
        val = float(str(raw).strip())
    except ValueError:
        return None
    if val <= 0.0 or val > 4.0:
        return None
    return round(val, 4)


def extract_replaygain_from_tags(tags: dict) -> dict:
    """Extract ReplayGain / R128 metadata from an ffprobe tags dictionary (case-insensitive)."""
    if not isinstance(tags, dict):
        return {
            "rgTrackGain": None,
            "rgTrackPeak": None,
            "rgAlbumGain": None,
            "rgAlbumPeak": None,
        }
    lower = {str(k).strip().lower(): v for k, v in tags.items()}
    t_gain = parse_gain_db(lower.get("replaygain_track_gain"))
    a_gain = parse_gain_db(lower.get("replaygain_album_gain"))
    if t_gain is None and "r128_track_gain" in lower:
        # Opus R128 reference is -23 LUFS; shift +5 dB to align with ReplayGain (-18 LUFS)
        r128_t = parse_r128_q78_db(lower.get("r128_track_gain"))
        if r128_t is not None:
            t_gain = round(r128_t + 5.0, 2)
    if a_gain is None and "r128_album_gain" in lower:
        r128_a = parse_r128_q78_db(lower.get("r128_album_gain"))
        if r128_a is not None:
            a_gain = round(r128_a + 5.0, 2)
    return {
        "rgTrackGain": t_gain,
        "rgTrackPeak": parse_peak_linear(lower.get("replaygain_track_peak")),
        "rgAlbumGain": a_gain,
        "rgAlbumPeak": parse_peak_linear(lower.get("replaygain_album_peak")),
    }


def parse_ebur128_summary(stderr_text: str) -> tuple[float | None, float | None]:
    """Extract Integrated loudness (LUFS) and True Peak (dBFS) from ffmpeg ebur128 stderr."""
    if not stderr_text:
        return None, None
    # Search from the Summary section if present
    summary_idx = stderr_text.rfind("Summary:")
    chunk = stderr_text[summary_idx:] if summary_idx >= 0 else stderr_text[-1200:]
    lufs = None
    peak = None
    m_i = _RE_EBUR128_I.search(chunk)
    if m_i:
        try:
            val = float(m_i.group(1))
            if -70.0 <= val <= 5.0:
                lufs = round(val, 2)
        except ValueError:
            pass
    m_p = _RE_EBUR128_PEAK.search(chunk)
    if m_p:
        try:
            val = float(m_p.group(1))
            if -70.0 <= val <= 12.0:
                peak = round(val, 2)
        except ValueError:
            pass
    return lufs, peak


def _probe_tags_ffprobe(audio_path: str, timeout_sec: float = 4.0) -> dict:
    try:
        proc = subprocess.run(
            [
                "ffprobe",
                "-v", "error",
                "-show_entries", "format_tags:stream_tags",
                "-of", "json",
                audio_path,
            ],
            capture_output=True,
            text=True,
            timeout=timeout_sec,
            check=False,
        )
        if proc.returncode != 0 or not proc.stdout.strip():
            return {}
        data = json.loads(proc.stdout)
        merged = {}
        fmt_tags = (data.get("format") or {}).get("tags") or {}
        if isinstance(fmt_tags, dict):
            merged.update(fmt_tags)
        for st in data.get("streams") or []:
            st_tags = (st or {}).get("tags") or {}
            if isinstance(st_tags, dict):
                for k, v in st_tags.items():
                    merged.setdefault(k, v)
        return merged
    except (OSError, subprocess.SubprocessError, json.JSONDecodeError):
        return {}


def _measure_ebur128_ffmpeg(audio_path: str, timeout_sec: float = 20.0) -> tuple[float | None, float | None]:
    try:
        proc = subprocess.run(
            [
                "ffmpeg",
                "-nostats",
                "-hide_banner",
                "-i", audio_path,
                "-vn",
                "-filter_complex", "ebur128=peak=true",
                "-f", "null",
                "-",
            ],
            capture_output=True,
            text=True,
            timeout=timeout_sec,
            check=False,
        )
        return parse_ebur128_summary(proc.stderr or "")
    except (OSError, subprocess.SubprocessError):
        return None, None


def analyze_track_loudness(
    audio_path: str,
    db_path: Path | str | None = None,
    measure_if_missing: bool = True,
) -> dict:
    """Return ReplayGain tags and/or EBU R128 loudness for a track, cached in SQLite."""
    p = Path(str(audio_path or "")).expanduser()
    if not str(audio_path or "").strip() or not p.is_file():
        return {"ok": False, "error": "file_not_found", "path": str(audio_path or "")}
    resolved = str(p.resolve())
    try:
        st = p.stat()
        mtime_ns = int(st.st_mtime_ns)
        size = int(st.st_size)
    except OSError:
        return {"ok": False, "error": "stat_failed", "path": resolved}

    conn = None
    try:
        if db_path is not None:
            conn = sqlite3.connect(str(db_path), timeout=5.0)
            conn.row_factory = sqlite3.Row
            ensure_loudness_table(conn)
            row = conn.execute(
                "SELECT * FROM track_loudness WHERE path = ?",
                (resolved,),
            ).fetchone()
            if row is not None and int(row["mtime_ns"]) == mtime_ns and int(row["size"]) == size:
                return {
                    "ok": True,
                    "cached": True,
                    "path": resolved,
                    "rgTrackGain": row["rg_track_gain"],
                    "rgTrackPeak": row["rg_track_peak"],
                    "rgAlbumGain": row["rg_album_gain"],
                    "rgAlbumPeak": row["rg_album_peak"],
                    "lufsIntegrated": row["lufs_integrated"],
                    "lufsTruePeak": row["lufs_true_peak"],
                }

        tags = _probe_tags_ffprobe(resolved)
        rg = extract_replaygain_from_tags(tags)
        lufs = None
        true_peak = None
        has_rg = (rg["rgTrackGain"] is not None) or (rg["rgAlbumGain"] is not None)
        if measure_if_missing and not has_rg:
            lufs, true_peak = _measure_ebur128_ffmpeg(resolved)

        if conn is not None:
            conn.execute(
                """
                INSERT OR REPLACE INTO track_loudness (
                    path, mtime_ns, size,
                    rg_track_gain, rg_track_peak, rg_album_gain, rg_album_peak,
                    lufs_integrated, lufs_true_peak
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    resolved, mtime_ns, size,
                    rg["rgTrackGain"], rg["rgTrackPeak"], rg["rgAlbumGain"], rg["rgAlbumPeak"],
                    lufs, true_peak,
                ),
            )
            conn.commit()

        return {
            "ok": True,
            "cached": False,
            "path": resolved,
            "rgTrackGain": rg["rgTrackGain"],
            "rgTrackPeak": rg["rgTrackPeak"],
            "rgAlbumGain": rg["rgAlbumGain"],
            "rgAlbumPeak": rg["rgAlbumPeak"],
            "lufsIntegrated": lufs,
            "lufsTruePeak": true_peak,
        }
    finally:
        if conn is not None:
            try:
                conn.close()
            except Exception:
                pass
