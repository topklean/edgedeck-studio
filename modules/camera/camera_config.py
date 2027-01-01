#!/usr/bin/env python3
"""Per-profile camera configuration store (profiles/<id>/cameras.json).

Atomic read/write via backend/profile_paths.py. 100% stdlib Python.
"""
from __future__ import annotations

import json
import os
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from backend.backend_protocol import emit
from backend.profile_paths import active_profile_dir

SCHEMA_VERSION = 1
DEFAULT_AUTO_RELEASE_SEC = 60
MIN_AUTO_RELEASE_SEC = 10
MAX_AUTO_RELEASE_SEC = 600
DEFAULT_PTZ_TAP_STEP_PCT = 0.75
DEFAULT_PTZ_HOLD_STEP_PCT = 0.50
MAX_PRESETS = 24


def _clamp_float(val, lo: float, hi: float, default: float) -> float:
    try:
        n = float(val)
    except (TypeError, ValueError):
        return default
    if n != n:  # NaN
        return default
    return round(max(lo, min(hi, n)), 2)


def config_path() -> Path:
    return active_profile_dir() / "cameras.json"


def _clamp_int(val, lo: int, hi: int, default: int) -> int:
    try:
        n = int(round(float(val)))
    except (TypeError, ValueError):
        return default
    return max(lo, min(hi, n))


def sanitize_preset(raw: dict, idx: int = 0) -> dict | None:
    if not isinstance(raw, dict):
        return None
    pid = str(raw.get("id") or f"preset_{idx + 1}").strip()[:48]
    if not pid:
        pid = f"preset_{idx + 1}"
    name = str(raw.get("name") or f"Preset {idx + 1}").strip()[:48] or f"Preset {idx + 1}"
    pan = _clamp_int(raw.get("pan"), -648000, 648000, 0)
    tilt = _clamp_int(raw.get("tilt"), -648000, 648000, 0)
    zoom = _clamp_int(raw.get("zoom"), 0, 1000, 100)
    tracking = bool(raw.get("tracking", False))
    mode = str(raw.get("mode") or "normal").strip().lower()
    if mode not in ("normal", "deskview", "whiteboard", "overhead"):
        mode = "normal"
    return {
        "id": pid,
        "name": name,
        "pan": pan,
        "tilt": tilt,
        "zoom": zoom,
        "tracking": tracking,
        "mode": mode,
    }


def sanitize_camera_entry(cam_id: str, raw: dict) -> dict:
    data = raw if isinstance(raw, dict) else {}
    clean_id = str(cam_id or data.get("id") or "").strip()[:96]
    label = str(data.get("label") or "").strip()[:64]
    model = str(data.get("model") or "insta360_generic").strip()[:32]
    obs_source = str(data.get("obsSource") or "").strip()[:128]
    auto_release = _clamp_int(
        data.get("autoReleaseSec"),
        MIN_AUTO_RELEASE_SEC,
        MAX_AUTO_RELEASE_SEC,
        DEFAULT_AUTO_RELEASE_SEC,
    )
    ptz_tap_pct = _clamp_float(data.get("ptzTapStepPct"), 0.25, 5.0, DEFAULT_PTZ_TAP_STEP_PCT)
    ptz_hold_pct = _clamp_float(data.get("ptzHoldStepPct"), 0.25, 3.0, DEFAULT_PTZ_HOLD_STEP_PCT)
    raw_presets = data.get("presets")
    presets = []
    seen_ids = set()
    if isinstance(raw_presets, list):
        for i, item in enumerate(raw_presets[:MAX_PRESETS]):
            p = sanitize_preset(item, i)
            if p and p["id"] not in seen_ids:
                seen_ids.add(p["id"])
                presets.append(p)
    return {
        "id": clean_id,
        "label": label,
        "model": model,
        "enabled": bool(data.get("enabled", True)),
        "obsSource": obs_source,
        "autoReleaseSec": auto_release,
        "ptzTapStepPct": ptz_tap_pct,
        "ptzHoldStepPct": ptz_hold_pct,
        "presets": presets,
    }


def default_config() -> dict:
    return {"version": SCHEMA_VERSION, "cameras": {}}


def sanitize_config(raw: dict | None) -> dict:
    if not isinstance(raw, dict):
        return default_config()
    cameras = {}
    raw_cams = raw.get("cameras")
    if isinstance(raw_cams, dict):
        for cid, entry in raw_cams.items():
            clean_id = str(cid or "").strip()[:96]
            if not clean_id:
                continue
            cameras[clean_id] = sanitize_camera_entry(clean_id, entry)
    return {"version": SCHEMA_VERSION, "cameras": cameras}


def load_config(path: Path | None = None) -> dict:
    target = path or config_path()
    try:
        raw = json.loads(target.read_text(encoding="utf-8"))
        return sanitize_config(raw)
    except FileNotFoundError:
        return default_config()
    except (OSError, json.JSONDecodeError):
        return default_config()


def save_config(cfg: dict, path: Path | None = None) -> dict:
    target = path or config_path()
    clean = sanitize_config(cfg)
    target.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=".cameras-", suffix=".tmp", dir=str(target.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(clean, fh, ensure_ascii=False, indent=2)
            fh.write("\n")
            fh.flush()
            os.fsync(fh.fileno())
        os.replace(tmp_name, target)
    except Exception:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise
    return clean


def main(argv: list[str] | None = None) -> int:
    args = list(sys.argv[1:] if argv is None else argv)
    cmd = args[0] if args else "load"
    if cmd == "load":
        cfg = load_config()
        emit({"type": "camera_config", "ok": True, "config": cfg})
        return 0
    if cmd == "save":
        raw_line = sys.stdin.readline()
        if not raw_line:
            emit({"type": "camera_config", "ok": False, "error": "empty_payload"})
            return 1
        try:
            payload = json.loads(raw_line)
        except json.JSONDecodeError as exc:
            emit({"type": "camera_config", "ok": False, "error": f"invalid_json: {exc}"})
            return 1
        cfg = save_config(payload if isinstance(payload, dict) else {})
        emit({"type": "camera_config", "ok": True, "config": cfg})
        return 0
    emit({"type": "camera_config", "ok": False, "error": f"unknown_command: {cmd}"})
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
