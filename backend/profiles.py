#!/usr/bin/env python3
"""Configuration profile manager with non-destructive legacy migration for EdgeDeck Studio.

Each profile lives under <studio_root>/profiles/<id>/ and contains:
- profile.json        (non-secret metadata)
- dashboard.json      (schema-1 layout, globalSettings, pages, widgets)
- studio.ini          (Studio UI preferences)
- playlists/          (managed .m3u8 playlists + playlist-orders.json)
- accounts/           (chmod 700 private Twitch accounts, favorites, OBS config in chmod 600)

Never emits OAuth tokens, client secrets, or OBS passwords to stdout.
"""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import re
import shutil
import sys
import tempfile
import unicodedata

from profile_paths import (
    legacy_accounts_dir,
    studio_root_dir,
    valid_profile_id,
)
import profile_transfer

try:
    from i18n import tr
except ImportError:
    from backend.i18n import tr

PRIVATE_ACCOUNT_FILES = (
    "twitch-accounts.json",
    "twitch.json",
    "chat-token.json",
    "obs.json",
    "music-enrich-secrets.json",
)
OPTIONAL_STUDIO_FILES = (
    "studio.ini",
    "image-picker.json",
    "export-picker.json",
)
MAX_PROFILES = 32
MAX_NAME_LEN = 64
MAX_DESC_LEN = 200
MAX_AVATAR_BYTES = 10 * 1024 * 1024
VALID_AVATAR_EXTS = (".png", ".jpg", ".jpeg", ".webp")
VALID_PROFILE_ICONS = frozenset({
    "apps", "audio", "chat", "clock", "cpu", "dashboard", "folder", "gaming",
    "headphones", "home", "lights", "mic", "monitoring", "music", "network",
    "obs", "settings", "shortcuts", "star", "storage", "stream", "video",
    "web", "work",
})
OUTPUT_NAME_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$")
DEFAULT_COLS = 64
DEFAULT_ROWS = 18
MIN_GRID = 9
MAX_GRID = 256
DISPLAY_ZOOM_MIN = 75
DISPLAY_ZOOM_MAX = 200
DISPLAY_ZOOM_STEP = 5
DISPLAY_ZOOM_STEPS = (75, 100, 125, 150, 175, 200)
DEFAULT_EDGE_ZOOM = 100
DEFAULT_NON_EDGE_ZOOM = 150


def _clamp_display_zoom(raw, default: int) -> int:
    try:
        val = float(raw)
    except (TypeError, ValueError):
        return default
    snapped = int(round(val / DISPLAY_ZOOM_STEP) * DISPLAY_ZOOM_STEP)
    return max(DISPLAY_ZOOM_MIN, min(DISPLAY_ZOOM_MAX, snapped))


def _clamp_grid(raw, default: int) -> int:
    try:
        val = int(raw)
    except (TypeError, ValueError):
        return default
    return max(MIN_GRID, min(MAX_GRID, val))


def _valid_output_name(raw: str) -> bool:
    return isinstance(raw, str) and bool(OUTPUT_NAME_RE.fullmatch(raw.strip()))


def _display_layout_path(pdir: Path, output: str, primary: bool) -> Path:
    if primary:
        return pdir / "dashboard.json"
    return pdir / "displays" / f"{output}.json"


def _empty_display_dashboard(cols: int, rows: int) -> dict:
    grid_cols = _clamp_grid(cols, DEFAULT_COLS)
    grid_rows = _clamp_grid(rows, DEFAULT_ROWS)
    doc = {
        "schemaVersion": 1,
        "themeIndex": 0,
        "globalSettings": {},
        "currentPage": "",
        "pages": [],
        "widgets": [],
    }
    if grid_cols != DEFAULT_COLS or grid_rows != DEFAULT_ROWS:
        doc["canvasCols"] = grid_cols
        doc["canvasRows"] = grid_rows
    return doc


MAX_DISPLAY_LABEL = 48


def _clean_display_label(raw: object) -> str:
    if not isinstance(raw, str):
        return ""
    cleaned = " ".join(raw.replace("\r", " ").replace("\n", " ").split()).strip()
    return cleaned[:MAX_DISPLAY_LABEL].strip()


def _display_entry_dict(
    enabled: bool,
    primary: bool,
    fullscreen: bool,
    zoom_percent: int,
    cols: int,
    rows: int,
    label: str = "",
) -> dict:
    entry = {
        "enabled": bool(enabled),
        "primary": bool(primary),
        "fullscreen": bool(fullscreen),
        "zoomPercent": int(zoom_percent),
        "canvasCols": int(cols),
        "canvasRows": int(rows),
    }
    clean_lbl = _clean_display_label(label)
    if clean_lbl:
        entry["label"] = clean_lbl
    return entry


def _read_profile_displays(pdir: Path) -> dict:
    path = pdir / "displays.json"
    if not path.is_file():
        return {}
    try:
        raw = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}
    entries = raw.get("displays") if isinstance(raw, dict) else None
    if not isinstance(entries, dict):
        return {}
    out = {}
    for key, val in entries.items():
        if not isinstance(key, str):
            continue
        name = key.strip()
        if not _valid_output_name(name) or not isinstance(val, dict):
            continue
        primary = bool(val.get("primary", False))
        raw_fs = val.get("fullscreen")
        def_zoom = DEFAULT_EDGE_ZOOM if primary else DEFAULT_NON_EDGE_ZOOM
        out[name] = _display_entry_dict(
            enabled=bool(val.get("enabled", False)),
            primary=primary,
            fullscreen=bool(raw_fs) if isinstance(raw_fs, bool) else primary,
            zoom_percent=_clamp_display_zoom(val.get("zoomPercent"), def_zoom),
            cols=_clamp_grid(val.get("canvasCols"), DEFAULT_COLS),
            rows=_clamp_grid(val.get("canvasRows"), DEFAULT_ROWS),
            label=_clean_display_label(val.get("label")),
        )
    return out


def _write_profile_displays(pdir: Path, displays: dict) -> None:
    _write_json_atomic(pdir / "displays.json", {"schemaVersion": 1, "displays": displays})


def _summarize_profile_displays(pdir: Path) -> dict:
    raw = _read_profile_displays(pdir)
    out = {}
    for name, entry in raw.items():
        primary = bool(entry.get("primary", False))
        layout_path = _display_layout_path(pdir, name, primary)
        cols = _clamp_grid(entry.get("canvasCols"), DEFAULT_COLS)
        rows = _clamp_grid(entry.get("canvasRows"), DEFAULT_ROWS)
        page_count = 0
        widget_count = 0
        if layout_path.is_file():
            try:
                dash = json.loads(layout_path.read_text(encoding="utf-8"))
                if isinstance(dash, dict):
                    if isinstance(dash.get("pages"), list):
                        page_count = len(dash["pages"])
                    if isinstance(dash.get("widgets"), list):
                        widget_count = len(dash["widgets"])
                    if isinstance(dash.get("canvasCols"), int):
                        cols = _clamp_grid(dash["canvasCols"], cols)
                    if isinstance(dash.get("canvasRows"), int):
                        rows = _clamp_grid(dash["canvasRows"], rows)
            except (OSError, ValueError):
                pass
        out[name] = {
            "enabled": bool(entry.get("enabled", False)),
            "primary": primary,
            "fullscreen": bool(entry["fullscreen"]) if isinstance(entry.get("fullscreen"), bool) else primary,
            "zoomPercent": _clamp_display_zoom(entry.get("zoomPercent"), DEFAULT_EDGE_ZOOM if primary else DEFAULT_NON_EDGE_ZOOM),
            "label": _clean_display_label(entry.get("label")),
            "dashboardPath": str(layout_path.resolve()),
            "hasFile": layout_path.is_file(),
            "canvasCols": cols,
            "canvasRows": rows,
            "pageCount": page_count,
            "widgetCount": widget_count,
        }
    return out


def _copy_displays_dir(src_dir: Path, dest_dir: Path) -> int:
    copied = 0
    if (src_dir / "displays.json").is_file():
        if _copy_file_atomic(src_dir / "displays.json", dest_dir / "displays.json"):
            copied += 1
    src_sub = src_dir / "displays"
    if src_sub.is_dir():
        dest_sub = dest_dir / "displays"
        dest_sub.mkdir(parents=True, exist_ok=True)
        for item in sorted(src_sub.iterdir(), key=lambda p: p.name.lower()):
            if item.is_symlink() or not item.is_file() or item.suffix.lower() != ".json":
                continue
            if _valid_output_name(item.stem):
                if _copy_file_atomic(item, dest_sub / item.name):
                    copied += 1
    return copied

DEFAULT_DASHBOARD = {
    "schemaVersion": 1,
    "themeIndex": 0,
    "globalSettings": {},
    "currentPage": "page-1",
    "pages": [{"pid": "page-1", "name": "Page 1", "icon": ""}],
    "widgets": [],
}


def _now_iso() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def _clean_name(raw: str, fallback: str = "Profil") -> str:
    text = re.sub(r"\s+", " ", str(raw or "")).strip()[:MAX_NAME_LEN]
    return text or fallback


def _clean_desc(raw: str) -> str:
    return re.sub(r"\s+", " ", str(raw or "")).strip()[:MAX_DESC_LEN]


def _clean_icon(raw) -> str:
    key = str(raw or "").strip().lower()
    return key if key in VALID_PROFILE_ICONS else ""


def _clear_profile_avatars(pdir: Path) -> None:
    if not pdir.is_dir():
        return
    for ext in VALID_AVATAR_EXTS:
        cand = pdir / f"avatar{ext}"
        if cand.is_file() and not cand.is_symlink() and _is_within(cand, pdir):
            try:
                cand.unlink()
            except OSError:
                pass


def _find_profile_avatar(pdir: Path, meta: dict) -> tuple[str, Path | None]:
    recorded = str(meta.get("avatar") or "").strip()
    if recorded and "/" not in recorded and "\\" not in recorded:
        cand = pdir / recorded
        if cand.suffix.lower() in VALID_AVATAR_EXTS and cand.is_file() and not cand.is_symlink() and _is_within(cand, pdir):
            return recorded, cand.resolve()
    for ext in VALID_AVATAR_EXTS:
        cand = pdir / f"avatar{ext}"
        if cand.is_file() and not cand.is_symlink() and _is_within(cand, pdir):
            return cand.name, cand.resolve()
    return "", None


def _install_profile_avatar(pdir: Path, src_raw: str) -> tuple[str | None, str]:
    raw = str(src_raw or "").strip()
    if raw.startswith("file://"):
        raw = raw[7:]
    if not raw or not raw.startswith("/"):
        return None, tr("backend.profiles.invalidAvatarPath", "Chemin d’image invalide.")
    src = Path(raw)
    if src.is_symlink() or not src.is_file():
        return None, tr("backend.profiles.avatarNotFound", "Fichier image introuvable.")
    ext = src.suffix.lower()
    if ext not in VALID_AVATAR_EXTS:
        return None, tr("backend.profiles.invalidAvatarFormat", "Format d’image non supporté (JPG, PNG ou WebP requis).")
    try:
        size = src.stat().st_size
    except OSError:
        return None, tr("backend.profiles.avatarReadError", "Impossible de lire le fichier image.")
    if size <= 0 or size > MAX_AVATAR_BYTES:
        return None, tr("backend.profiles.avatarTooLarge", "Image trop volumineuse (10 Mo maximum).")
    try:
        data = src.read_bytes()
    except OSError:
        return None, tr("backend.profiles.avatarReadError", "Impossible de lire le fichier image.")
    _clear_profile_avatars(pdir)
    dest_name = f"avatar{ext}"
    _write_bytes_atomic(pdir / dest_name, data)
    return dest_name, ""


def _copy_profile_avatar(src_dir: Path, dest_dir: Path, src_meta: dict) -> str:
    fname, resolved = _find_profile_avatar(src_dir, src_meta)
    if fname and resolved and _copy_file_atomic(resolved, dest_dir / fname):
        return fname
    return ""


def _slugify(name: str) -> str:
    norm = unicodedata.normalize("NFD", str(name or ""))
    ascii_only = norm.encode("ascii", "ignore").decode("ascii").lower()
    slug = re.sub(r"[^a-z0-9_-]+", "-", ascii_only)
    slug = re.sub(r"-{2,}", "-", slug).strip("-_")
    if not slug or not slug[0].isalnum():
        slug = "profil"
    return slug[:48]


def _unique_profile_id(profiles_dir: Path, name: str, existing_ids: set[str]) -> str:
    base = _slugify(name)
    candidate = base
    n = 2
    while candidate in existing_ids or (profiles_dir / candidate).exists():
        tail = f"-{n}"
        candidate = base[: 64 - len(tail)] + tail
        n += 1
    return candidate


def _is_within(target: Path, base: Path) -> bool:
    try:
        target.resolve().relative_to(base.resolve())
        return True
    except ValueError:
        return False


def _write_bytes_atomic(dest: Path, data: bytes, mode: int | None = None) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(prefix=".tmp-", dir=str(dest.parent))
    try:
        if mode is not None:
            os.fchmod(fd, mode)
        with os.fdopen(fd, "wb") as handle:
            handle.write(data)
            handle.flush()
            os.fsync(handle.fileno())
        os.replace(tmp, dest)
        if mode is not None:
            try:
                os.chmod(dest, mode)
            except OSError:
                pass
    except Exception:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


def _write_json_atomic(dest: Path, obj: dict, mode: int | None = None) -> None:
    payload = (json.dumps(obj, indent=2, ensure_ascii=False) + "\n").encode("utf-8")
    _write_bytes_atomic(dest, payload, mode=mode)


def _copy_file_atomic(src: Path, dest: Path, mode: int | None = None) -> bool:
    if not src.is_file() or src.is_symlink():
        return False
    raw = src.read_bytes()
    _write_bytes_atomic(dest, raw, mode=mode)
    return True


def _copy_playlists_dir(src_playlists: Path, dest_playlists: Path) -> int:
    copied = 0
    if src_playlists.is_dir():
        dest_playlists.mkdir(parents=True, exist_ok=True)
        for item in sorted(src_playlists.iterdir(), key=lambda p: p.name.lower()):
            if item.is_symlink() or not item.is_file():
                continue
            if item.suffix.lower() in (".m3u", ".m3u8", ".pls", ".xspf") or item.name in ("playlist-orders.json", ".playlist-orders.json"):
                _copy_file_atomic(item, dest_playlists / item.name)
                copied += 1
    for music_json in ("playlist-orders.json", "music-library.json", "music-state.json", "music-history.json", "music-enrich.json"):
        src_file = src_playlists.parent / music_json
        if src_file.is_file() and not src_file.is_symlink():
            _copy_file_atomic(src_file, dest_playlists.parent / music_json)
            copied += 1
    return copied


def _copy_twitch_files(src_accounts: Path, dest_accounts: Path) -> int:
    if not src_accounts.is_dir():
        return 0
    dest_accounts.mkdir(mode=0o700, parents=True, exist_ok=True)
    try:
        os.chmod(dest_accounts, 0o700)
    except OSError:
        pass
    copied = 0
    for fname in ("twitch-accounts.json", "twitch.json", "chat-token.json"):
        if _copy_file_atomic(src_accounts / fname, dest_accounts / fname, mode=0o600):
            copied += 1
    for fav in sorted(src_accounts.glob("favorites*.json"), key=lambda p: p.name):
        if fav.is_file() and not fav.is_symlink():
            _copy_file_atomic(fav, dest_accounts / fav.name, mode=0o600)
            copied += 1
    return copied


def _copy_obs_file(src_accounts: Path, dest_accounts: Path) -> bool:
    if not src_accounts.is_dir():
        return False
    dest_accounts.mkdir(mode=0o700, parents=True, exist_ok=True)
    try:
        os.chmod(dest_accounts, 0o700)
    except OSError:
        pass
    return _copy_file_atomic(src_accounts / "obs.json", dest_accounts / "obs.json", mode=0o600)


def _has_legacy_data(studio_root: Path, legacy_acct: Path) -> bool:
    for fname in ("dashboard.json", "studio.ini"):
        if (studio_root / fname).is_file():
            return True
    if (studio_root / "playlists").is_dir() and any((studio_root / "playlists").iterdir()):
        return True
    if legacy_acct.is_dir():
        for fname in PRIVATE_ACCOUNT_FILES:
            if (legacy_acct / fname).is_file():
                return True
        if any(legacy_acct.glob("favorites*.json")):
            return True
    return False


def _ensure_profile_skeleton(
    pdir: Path,
    pid: str,
    name: str,
    description: str = "",
    icon: str = "",
    avatar: str = "",
) -> None:
    pdir.mkdir(parents=True, exist_ok=True)
    acct = pdir / "accounts"
    acct.mkdir(mode=0o700, parents=True, exist_ok=True)
    try:
        os.chmod(acct, 0o700)
    except OSError:
        pass
    if not (pdir / "dashboard.json").is_file():
        _write_json_atomic(pdir / "dashboard.json", DEFAULT_DASHBOARD)
    meta_path = pdir / "profile.json"
    if not meta_path.is_file():
        now = _now_iso()
        _write_json_atomic(
            meta_path,
            {
                "schemaVersion": 1,
                "id": pid,
                "name": _clean_name(name, "Principal"),
                "description": _clean_desc(description),
                "icon": _clean_icon(icon),
                "avatar": str(avatar or "").strip(),
                "createdAt": now,
                "updatedAt": now,
            },
        )


def _read_index(studio_root: Path) -> dict | None:
    index_path = studio_root / "profiles.json"
    if not index_path.is_file():
        return None
    try:
        data = json.loads(index_path.read_text(encoding="utf-8"))
        if isinstance(data, dict) and isinstance(data.get("profiles"), list):
            return data
    except (OSError, ValueError):
        pass
    return None


def _write_index(studio_root: Path, index: dict) -> None:
    _write_json_atomic(studio_root / "profiles.json", index)


def ensure_initialized(studio_root: Path, legacy_acct: Path) -> tuple[dict, bool]:
    """Ensure profiles.json exists; non-destructively migrate legacy config into 'principal' on first run."""
    profiles_dir = studio_root / "profiles"
    existing = _read_index(studio_root)

    if existing is not None:
        ordered = []
        seen = set()
        for pid in existing.get("profiles", []):
            if valid_profile_id(pid) and pid not in seen and (profiles_dir / pid).is_dir():
                ordered.append(pid)
                seen.add(pid)
        # Discover any valid profile folders present on disk but missing from order.
        if profiles_dir.is_dir():
            for child in sorted(profiles_dir.iterdir(), key=lambda p: p.name):
                if child.is_dir() and valid_profile_id(child.name) and child.name not in seen and (child / "profile.json").is_file():
                    ordered.append(child.name)
                    seen.add(child.name)
        if not ordered:
            pid = "principal"
            _ensure_profile_skeleton(profiles_dir / pid, pid, "Principal")
            ordered = [pid]
        active = existing.get("activeProfileId", "")
        if active not in ordered:
            active = ordered[0]
        changed = (
            (active != existing.get("activeProfileId"))
            or (ordered != existing.get("profiles"))
            or ("displayDecks" in existing)
        )
        normalized = {
            "schemaVersion": 1,
            "activeProfileId": active,
            "migratedFromLegacy": bool(existing.get("migratedFromLegacy", False)),
            "profiles": ordered,
        }
        if changed:
            _write_index(studio_root, normalized)
        return normalized, False

    # First run with profiles: non-destructive copy of legacy configuration into 'principal'.
    had_legacy = _has_legacy_data(studio_root, legacy_acct)
    pid = "principal"
    pdir = profiles_dir / pid
    pdir.mkdir(parents=True, exist_ok=True)
    acct_dir = pdir / "accounts"
    acct_dir.mkdir(mode=0o700, parents=True, exist_ok=True)
    try:
        os.chmod(acct_dir, 0o700)
    except OSError:
        pass

    if (studio_root / "dashboard.json").is_file():
        _copy_file_atomic(studio_root / "dashboard.json", pdir / "dashboard.json")
    for fname in OPTIONAL_STUDIO_FILES:
        _copy_file_atomic(studio_root / fname, pdir / fname)
    _copy_playlists_dir(studio_root / "playlists", pdir / "playlists")
    _copy_twitch_files(legacy_acct, acct_dir)
    _copy_obs_file(legacy_acct, acct_dir)

    _ensure_profile_skeleton(
        pdir,
        pid,
        "Principal",
        tr("backend.profiles.migratedDesc", "Profil migré depuis la configuration existante.") if had_legacy else "",
    )
    index = {
        "schemaVersion": 1,
        "activeProfileId": pid,
        "migratedFromLegacy": had_legacy,
        "profiles": [pid],
    }
    _write_index(studio_root, index)
    return index, had_legacy


def _summarize_profile(pdir: Path, pid: str, active_id: str) -> dict:
    meta = {}
    meta_path = pdir / "profile.json"
    if meta_path.is_file():
        try:
            loaded = json.loads(meta_path.read_text(encoding="utf-8"))
            if isinstance(loaded, dict):
                meta = loaded
        except (OSError, ValueError):
            pass

    page_count = 0
    widget_count = 0
    canvas_cols = DEFAULT_COLS
    canvas_rows = DEFAULT_ROWS
    dash_path = pdir / "dashboard.json"
    if dash_path.is_file():
        try:
            dash = json.loads(dash_path.read_text(encoding="utf-8"))
            if isinstance(dash, dict):
                if isinstance(dash.get("pages"), list):
                    page_count = len(dash["pages"])
                if isinstance(dash.get("widgets"), list):
                    widget_count = len(dash["widgets"])
                if isinstance(dash.get("canvasCols"), int):
                    canvas_cols = _clamp_grid(dash["canvasCols"], DEFAULT_COLS)
                if isinstance(dash.get("canvasRows"), int):
                    canvas_rows = _clamp_grid(dash["canvasRows"], DEFAULT_ROWS)
        except (OSError, ValueError):
            pass

    acct_dir = pdir / "accounts"
    twitch_logins: list[str] = []
    ta_path = acct_dir / "twitch-accounts.json"
    if ta_path.is_file():
        try:
            ta = json.loads(ta_path.read_text(encoding="utf-8"))
            if isinstance(ta, dict) and isinstance(ta.get("accounts"), dict):
                order = ta.get("order") if isinstance(ta.get("order"), list) else list(ta["accounts"].keys())
                for uid in order:
                    entry = ta["accounts"].get(uid)
                    if isinstance(entry, dict):
                        login = str(entry.get("login") or uid)
                        if login:
                            twitch_logins.append(login)
        except (OSError, ValueError):
            pass
    elif (acct_dir / "chat-token.json").is_file():
        twitch_logins.append("Twitch")

    youtube_channels: list[str] = []
    yt_path = acct_dir / "youtube-accounts.json"
    if yt_path.is_file():
        try:
            yt = json.loads(yt_path.read_text(encoding="utf-8"))
            if isinstance(yt, dict) and isinstance(yt.get("accounts"), dict):
                order = yt.get("order") if isinstance(yt.get("order"), list) else list(yt["accounts"].keys())
                for cid in order:
                    entry = yt["accounts"].get(cid)
                    if isinstance(entry, dict):
                        label = str(entry.get("handle") or entry.get("title") or cid)
                        if label:
                            youtube_channels.append(label)
        except (OSError, ValueError):
            pass

    obs_configured = False
    obs_endpoint = ""
    obs_path = acct_dir / "obs.json"
    if obs_path.is_file():
        try:
            obs = json.loads(obs_path.read_text(encoding="utf-8"))
            if isinstance(obs, dict) and obs.get("host"):
                obs_configured = True
                obs_endpoint = f"{obs.get('host', '127.0.0.1')}:{obs.get('port', 4455)}"
        except (OSError, ValueError):
            pass

    playlist_count = 0
    pl_dir = pdir / "playlists"
    if pl_dir.is_dir():
        playlist_count = sum(1 for p in pl_dir.iterdir() if p.is_file() and p.suffix.lower() in (".m3u", ".m3u8", ".pls", ".xspf"))

    avatar_name, avatar_resolved = _find_profile_avatar(pdir, meta)
    avatar_version = ""
    if avatar_resolved is not None:
        try:
            avatar_version = str(avatar_resolved.stat().st_mtime_ns)
        except OSError:
            avatar_version = str(meta.get("updatedAt") or "")

    return {
        "id": pid,
        "name": _clean_name(meta.get("name") or pid, pid),
        "description": _clean_desc(meta.get("description") or ""),
        "icon": _clean_icon(meta.get("icon") or ""),
        "avatar": avatar_name,
        "avatarPath": str(avatar_resolved) if avatar_resolved is not None else "",
        "avatarVersion": avatar_version,
        "dir": str(pdir.resolve()),
        "dashboardPath": str(dash_path.resolve()),
        "accountsDir": str(acct_dir.resolve()),
        "active": pid == active_id,
        "pageCount": page_count,
        "widgetCount": widget_count,
        "canvasCols": canvas_cols,
        "canvasRows": canvas_rows,
        "twitchAccountCount": len(twitch_logins),
        "twitchLogins": twitch_logins,
        "youtubeAccountCount": len(youtube_channels),
        "youtubeChannels": youtube_channels,
        "obsConfigured": obs_configured,
        "obsEndpoint": obs_endpoint,
        "playlistCount": playlist_count,
        "createdAt": str(meta.get("createdAt") or ""),
        "updatedAt": str(meta.get("updatedAt") or ""),
    }


def build_state(studio_root: Path, legacy_acct: Path, index: dict | None = None, migrated: bool = False) -> dict:
    if index is None:
        index, migrated = ensure_initialized(studio_root, legacy_acct)
    profiles_dir = studio_root / "profiles"
    active_id = index["activeProfileId"]
    summaries = [_summarize_profile(profiles_dir / pid, pid, active_id) for pid in index["profiles"]]
    active_entry = next((p for p in summaries if p["id"] == active_id), summaries[0])
    return {
        "ok": True,
        "migrated": bool(migrated),
        "migratedFromLegacy": bool(index.get("migratedFromLegacy", False)),
        "rootDir": str(studio_root.resolve()),
        "activeProfileId": active_entry["id"],
        "activeProfileName": active_entry["name"],
        "activeProfileIcon": active_entry["icon"],
        "activeProfileAvatarPath": active_entry["avatarPath"],
        "activeProfileAvatarVersion": active_entry["avatarVersion"],
        "activeProfileDir": active_entry["dir"],
        "activeDashboardPath": active_entry["dashboardPath"],
        "activeAccountsDir": active_entry["accountsDir"],
        "activeDisplays": _summarize_profile_displays(profiles_dir / active_entry["id"]),
        "profiles": summaries,
    }


def action_switch(profile_id: str, studio_root: Path, legacy_acct: Path) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    if not valid_profile_id(profile_id) or profile_id not in index["profiles"]:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "switch", "message": tr("backend.profiles.notFound", f"Profil introuvable : {profile_id}", id=profile_id)})
        return state
    index["activeProfileId"] = profile_id
    _write_index(studio_root, index)
    state = build_state(studio_root, legacy_acct, index)
    state.update({
        "ok": True,
        "action": "switch",
        "profileId": profile_id,
        "message": tr("backend.profiles.switched", f"Profil actif : « {state['activeProfileName']} »", name=state["activeProfileName"]),
    })
    return state


def action_create(
    name: str,
    description: str,
    switch_now: bool,
    studio_root: Path,
    legacy_acct: Path,
    icon: str = "",
    avatar_source: str = "",
) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    if len(index["profiles"]) >= MAX_PROFILES:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "create", "message": tr("backend.profiles.limitReached", f"Limite atteinte ({MAX_PROFILES} profils maximum).", max=MAX_PROFILES)})
        return state
    clean = _clean_name(name, "")
    if not clean:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "create", "message": tr("backend.profiles.emptyName", "Le nom du profil ne peut pas être vide.")})
        return state

    profiles_dir = studio_root / "profiles"
    pid = _unique_profile_id(profiles_dir, clean, set(index["profiles"]))
    pdir = profiles_dir / pid
    pdir.mkdir(parents=True, exist_ok=True)
    avatar_name = ""
    if str(avatar_source or "").strip():
        installed, err = _install_profile_avatar(pdir, avatar_source)
        if installed is None:
            shutil.rmtree(pdir, ignore_errors=True)
            state = build_state(studio_root, legacy_acct, index)
            state.update({"ok": False, "action": "create", "message": err})
            return state
        avatar_name = installed
    _ensure_profile_skeleton(pdir, pid, clean, description, icon=_clean_icon(icon), avatar=avatar_name)
    index["profiles"].append(pid)
    if switch_now:
        index["activeProfileId"] = pid
    _write_index(studio_root, index)

    state = build_state(studio_root, legacy_acct, index)
    state.update({
        "ok": True,
        "action": "create",
        "profileId": pid,
        "switched": bool(switch_now),
        "message": tr("backend.profiles.created", f"Profil « {clean} » créé.", name=clean),
    })
    return state


def action_clone(
    source_id: str,
    name: str,
    description: str,
    include_layout: bool,
    include_twitch: bool,
    include_obs: bool,
    include_playlists: bool,
    switch_now: bool,
    studio_root: Path,
    legacy_acct: Path,
) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    if len(index["profiles"]) >= MAX_PROFILES:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "clone", "message": tr("backend.profiles.limitReached", f"Limite atteinte ({MAX_PROFILES} profils maximum).", max=MAX_PROFILES)})
        return state
    if not valid_profile_id(source_id) or source_id not in index["profiles"]:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "clone", "message": tr("backend.profiles.sourceNotFound", f"Profil source introuvable : {source_id}", id=source_id)})
        return state

    profiles_dir = studio_root / "profiles"
    src_dir = profiles_dir / source_id
    src_summary = _summarize_profile(src_dir, source_id, index["activeProfileId"])
    clean = _clean_name(name, tr("backend.profiles.copySuffix", f"{src_summary['name']} (copie)", name=src_summary["name"]))
    pid = _unique_profile_id(profiles_dir, clean, set(index["profiles"]))
    dest_dir = profiles_dir / pid
    dest_dir.mkdir(parents=True, exist_ok=True)
    dest_acct = dest_dir / "accounts"
    dest_acct.mkdir(mode=0o700, parents=True, exist_ok=True)
    try:
        os.chmod(dest_acct, 0o700)
    except OSError:
        pass

    if include_layout:
        if (src_dir / "dashboard.json").is_file():
            _copy_file_atomic(src_dir / "dashboard.json", dest_dir / "dashboard.json")
        _copy_displays_dir(src_dir, dest_dir)
        if (src_dir / "streamdecks.json").is_file():
            _copy_file_atomic(src_dir / "streamdecks.json", dest_dir / "streamdecks.json")
        if (src_dir / "cameras.json").is_file():
            _copy_file_atomic(src_dir / "cameras.json", dest_dir / "cameras.json")
        for fname in OPTIONAL_STUDIO_FILES:
            _copy_file_atomic(src_dir / fname, dest_dir / fname)
    if include_twitch:
        _copy_twitch_files(src_dir / "accounts", dest_acct)
    if include_obs:
        _copy_obs_file(src_dir / "accounts", dest_acct)
    if include_playlists:
        _copy_playlists_dir(src_dir / "playlists", dest_dir / "playlists")

    copied_avatar = _copy_profile_avatar(src_dir, dest_dir, {"avatar": src_summary.get("avatar", "")})
    _ensure_profile_skeleton(dest_dir, pid, clean, description, icon=src_summary.get("icon", ""), avatar=copied_avatar)
    index["profiles"].append(pid)
    if switch_now:
        index["activeProfileId"] = pid
    _write_index(studio_root, index)

    state = build_state(studio_root, legacy_acct, index)
    state.update({
        "ok": True,
        "action": "clone",
        "sourceId": source_id,
        "profileId": pid,
        "switched": bool(switch_now),
        "message": tr("backend.profiles.cloned", f"Profil « {clean} » cloné depuis « {src_summary['name']} ».", name=clean, source=src_summary["name"]),
    })
    return state


def action_rename(profile_id: str, name: str, description: str | None, studio_root: Path, legacy_acct: Path) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    if not valid_profile_id(profile_id) or profile_id not in index["profiles"]:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "rename", "message": tr("backend.profiles.notFound", f"Profil introuvable : {profile_id}", id=profile_id)})
        return state
    clean = _clean_name(name, "")
    if not clean:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "rename", "message": tr("backend.profiles.emptyName", "Le nom du profil ne peut pas être vide.")})
        return state

    meta_path = studio_root / "profiles" / profile_id / "profile.json"
    meta = {}
    if meta_path.is_file():
        try:
            loaded = json.loads(meta_path.read_text(encoding="utf-8"))
            if isinstance(loaded, dict):
                meta = loaded
        except (OSError, ValueError):
            pass
    meta.update({
        "schemaVersion": 1,
        "id": profile_id,
        "name": clean,
        "description": _clean_desc(description) if description is not None else _clean_desc(meta.get("description", "")),
        "createdAt": str(meta.get("createdAt") or _now_iso()),
        "updatedAt": _now_iso(),
    })
    _write_json_atomic(meta_path, meta)

    state = build_state(studio_root, legacy_acct, index)
    state.update({
        "ok": True,
        "action": "rename",
        "profileId": profile_id,
        "message": tr("backend.profiles.renamed", f"Profil renommé en « {clean} ».", name=clean),
    })
    return state


def action_set_avatar(
    profile_id: str,
    icon: str | None,
    avatar_source: str | None,
    clear_avatar: bool,
    studio_root: Path,
    legacy_acct: Path,
) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    if not valid_profile_id(profile_id) or profile_id not in index["profiles"]:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "set-avatar", "message": tr("backend.profiles.notFound", f"Profil introuvable : {profile_id}", id=profile_id)})
        return state

    pdir = studio_root / "profiles" / profile_id
    meta_path = pdir / "profile.json"
    meta = {}
    if meta_path.is_file():
        try:
            loaded = json.loads(meta_path.read_text(encoding="utf-8"))
            if isinstance(loaded, dict):
                meta = loaded
        except (OSError, ValueError):
            pass

    next_icon = _clean_icon(meta.get("icon", ""))
    if icon is not None:
        next_icon = _clean_icon(icon)

    next_avatar, _ = _find_profile_avatar(pdir, meta)
    if avatar_source is not None and str(avatar_source).strip():
        installed, err = _install_profile_avatar(pdir, str(avatar_source))
        if installed is None:
            state = build_state(studio_root, legacy_acct, index)
            state.update({"ok": False, "action": "set-avatar", "message": err})
            return state
        next_avatar = installed
    elif clear_avatar:
        _clear_profile_avatars(pdir)
        next_avatar = ""

    meta.update({
        "schemaVersion": 1,
        "id": profile_id,
        "name": _clean_name(meta.get("name") or profile_id, profile_id),
        "description": _clean_desc(meta.get("description") or ""),
        "icon": next_icon,
        "avatar": next_avatar,
        "createdAt": str(meta.get("createdAt") or _now_iso()),
        "updatedAt": _now_iso(),
    })
    _write_json_atomic(meta_path, meta)

    state = build_state(studio_root, legacy_acct, index)
    state.update({
        "ok": True,
        "action": "set-avatar",
        "profileId": profile_id,
        "message": tr("backend.profiles.avatarUpdated", "Apparence du profil mise à jour."),
    })
    return state


def action_delete(profile_id: str, studio_root: Path, legacy_acct: Path) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    if not valid_profile_id(profile_id) or profile_id not in index["profiles"]:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "delete", "message": tr("backend.profiles.notFound", f"Profil introuvable : {profile_id}", id=profile_id)})
        return state
    if len(index["profiles"]) <= 1:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "delete", "message": tr("backend.profiles.cannotDeleteLast", "Impossible de supprimer le dernier profil.")})
        return state

    profiles_dir = studio_root / "profiles"
    target = profiles_dir / profile_id
    if not _is_within(target, profiles_dir):
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "delete", "message": tr("backend.profiles.invalidPath", "Chemin de profil invalide.")})
        return state

    summary = _summarize_profile(target, profile_id, index["activeProfileId"])
    was_active = (index["activeProfileId"] == profile_id)
    index["profiles"] = [p for p in index["profiles"] if p != profile_id]
    if was_active:
        index["activeProfileId"] = index["profiles"][0]
    _write_index(studio_root, index)

    if target.exists():
        shutil.rmtree(target)

    state = build_state(studio_root, legacy_acct, index)
    state.update({
        "ok": True,
        "action": "delete",
        "deletedId": profile_id,
        "switched": was_active,
        "message": tr("backend.profiles.deleted", f"Profil « {summary['name']} » supprimé.", name=summary["name"]),
    })
    return state


def action_inspect(profile_id: str, studio_root: Path, legacy_acct: Path) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    if not valid_profile_id(profile_id) or profile_id not in index["profiles"]:
        return {"ok": False, "action": "inspect", "profileId": profile_id, "message": tr("backend.profiles.notFound", f"Profil introuvable : {profile_id}", id=profile_id)}
    pdir = studio_root / "profiles" / profile_id
    summary = _summarize_profile(pdir, profile_id, index["activeProfileId"])
    inventory = profile_transfer.inspect_profile(pdir, profile_id, summary["name"])
    return {"ok": True, "action": "inspect", "profileId": profile_id, "inventory": inventory}


def action_transfer(spec: dict, studio_root: Path, legacy_acct: Path) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    source_id = str(spec.get("sourceId") or "")
    target_id = str(spec.get("targetId") or "")
    if not valid_profile_id(source_id) or source_id not in index["profiles"]:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "transfer", "message": tr("backend.profiles.sourceNotFound", f"Profil source introuvable : {source_id}", id=source_id)})
        return state
    if not valid_profile_id(target_id) or target_id not in index["profiles"]:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "transfer", "message": tr("backend.profiles.targetNotFound", f"Profil destination introuvable : {target_id}", id=target_id)})
        return state
    if source_id == target_id:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "transfer", "message": tr("backend.profiles.sameSourceTarget", "Le profil source et le profil destination doivent être différents.")})
        return state

    profiles_dir = studio_root / "profiles"
    res = profile_transfer.transfer_elements(
        profiles_dir / source_id,
        profiles_dir / target_id,
        spec,
        _write_json_atomic,
        _copy_file_atomic,
    )
    state = build_state(studio_root, legacy_acct, index)
    active_id = index["activeProfileId"]
    state.update({
        "ok": bool(res.get("ok")),
        "action": "transfer",
        "mode": res.get("mode", "copy"),
        "sourceId": source_id,
        "targetId": target_id,
        "counts": res.get("counts", {}),
        "warnings": res.get("warnings", []),
        "affectedActive": active_id in (source_id, target_id),
        "layoutChanged": bool(res.get("layoutChanged")),
        "accountsChanged": bool(res.get("accountsChanged")),
        "playlistsChanged": bool(res.get("playlistsChanged")),
        "message": res.get("message", ""),
    })
    return state


def action_set_display_deck(
    output: str,
    enabled: bool,
    primary: bool,
    cols: int,
    rows: int,
    studio_root: Path,
    legacy_acct: Path,
) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    out_name = str(output or "").strip()
    if not _valid_output_name(out_name):
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "set-display-deck", "message": tr("backend.profiles.invalidOutput", f"Nom de sortie invalide : {output}", output=output)})
        return state

    active_id = index["activeProfileId"]
    pdir = studio_root / "profiles" / active_id
    displays = _read_profile_displays(pdir)
    existing = displays.get(out_name, {})
    is_primary = bool(primary or existing.get("primary", False))
    grid_cols = _clamp_grid(cols, existing.get("canvasCols", DEFAULT_COLS))
    grid_rows = _clamp_grid(rows, existing.get("canvasRows", DEFAULT_ROWS))

    layout_path = _display_layout_path(pdir, out_name, is_primary)
    if enabled and not is_primary and not layout_path.is_file():
        # New detected displays start completely empty (0 pages, 0 widgets) by default.
        _write_json_atomic(layout_path, _empty_display_dashboard(grid_cols, grid_rows))

    displays[out_name] = _display_entry_dict(
        enabled=bool(enabled),
        primary=is_primary,
        fullscreen=bool(existing["fullscreen"]) if isinstance(existing.get("fullscreen"), bool) else is_primary,
        zoom_percent=_clamp_display_zoom(existing.get("zoomPercent"), DEFAULT_EDGE_ZOOM if is_primary else DEFAULT_NON_EDGE_ZOOM),
        cols=grid_cols,
        rows=grid_rows,
        label=existing.get("label", ""),
    )
    _write_profile_displays(pdir, displays)

    state = build_state(studio_root, legacy_acct, index)
    msg = (
        tr("backend.profiles.deckEnabled", f"Mode Deck activé sur {out_name} dans le profil « {state['activeProfileName']} ».", output=out_name, profile=state["activeProfileName"])
        if enabled
        else tr("backend.profiles.deckDisabled", f"Mode Deck désactivé sur {out_name} dans le profil « {state['activeProfileName']} ».", output=out_name, profile=state["activeProfileName"])
    )
    state.update({
        "ok": True,
        "action": "set-display-deck",
        "output": out_name,
        "enabled": bool(enabled),
        "primary": is_primary,
        "dashboardPath": str(layout_path.resolve()),
        "message": msg,
    })
    return state


def action_ensure_display_layout(
    output: str,
    primary: bool,
    cols: int,
    rows: int,
    studio_root: Path,
    legacy_acct: Path,
) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    out_name = str(output or "").strip()
    if not _valid_output_name(out_name):
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "ensure-display-layout", "message": tr("backend.profiles.invalidOutput", f"Nom de sortie invalide : {output}", output=output)})
        return state

    active_id = index["activeProfileId"]
    pdir = studio_root / "profiles" / active_id
    displays = _read_profile_displays(pdir)
    existing = displays.get(out_name, {})
    is_primary = bool(primary or existing.get("primary", False))
    grid_cols = _clamp_grid(cols, existing.get("canvasCols", DEFAULT_COLS))
    grid_rows = _clamp_grid(rows, existing.get("canvasRows", DEFAULT_ROWS))
    layout_path = _display_layout_path(pdir, out_name, is_primary)

    if not is_primary and not layout_path.is_file():
        _write_json_atomic(layout_path, _empty_display_dashboard(grid_cols, grid_rows))

    if out_name not in displays:
        displays[out_name] = {
            "enabled": bool(is_primary),
            "primary": is_primary,
            "fullscreen": bool(is_primary),
            "zoomPercent": DEFAULT_EDGE_ZOOM if is_primary else DEFAULT_NON_EDGE_ZOOM,
            "canvasCols": grid_cols,
            "canvasRows": grid_rows,
        }
        _write_profile_displays(pdir, displays)

    state = build_state(studio_root, legacy_acct, index)
    state.update({
        "ok": True,
        "action": "ensure-display-layout",
        "output": out_name,
        "primary": is_primary,
        "dashboardPath": str(layout_path.resolve()),
        "message": tr("backend.profiles.displayReady", f"Édition de l’affichage {out_name} prête.", output=out_name),
    })
    return state


def action_set_display_grid(
    output: str,
    primary: bool,
    cols: int,
    rows: int,
    studio_root: Path,
    legacy_acct: Path,
) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    out_name = str(output or "").strip()
    if not _valid_output_name(out_name):
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "set-display-grid", "message": tr("backend.profiles.invalidOutput", f"Nom de sortie invalide : {output}", output=output)})
        return state

    active_id = index["activeProfileId"]
    pdir = studio_root / "profiles" / active_id
    displays = _read_profile_displays(pdir)
    existing = displays.get(out_name, {})
    is_primary = bool(primary or existing.get("primary", False))
    grid_cols = _clamp_grid(cols, DEFAULT_COLS)
    grid_rows = _clamp_grid(rows, DEFAULT_ROWS)
    layout_path = _display_layout_path(pdir, out_name, is_primary)

    dash = dict(DEFAULT_DASHBOARD) if is_primary else _empty_display_dashboard(grid_cols, grid_rows)
    if layout_path.is_file():
        try:
            loaded = json.loads(layout_path.read_text(encoding="utf-8"))
            if isinstance(loaded, dict):
                dash = loaded
        except (OSError, ValueError):
            pass

    if grid_cols == DEFAULT_COLS and grid_rows == DEFAULT_ROWS:
        dash.pop("canvasCols", None)
        dash.pop("canvasRows", None)
    else:
        dash["canvasCols"] = grid_cols
        dash["canvasRows"] = grid_rows

    if isinstance(dash.get("widgets"), list):
        for w in dash["widgets"]:
            if not isinstance(w, dict):
                continue
            gw = max(1, min(grid_cols, w.get("gw", 1)))
            gh = max(1, min(grid_rows, w.get("gh", 1)))
            gx = max(0, min(grid_cols - gw, w.get("gx", 0)))
            gy = max(0, min(grid_rows - gh, w.get("gy", 0)))
            w["gx"], w["gy"], w["gw"], w["gh"] = gx, gy, gw, gh

    _write_json_atomic(layout_path, dash)
    displays[out_name] = _display_entry_dict(
        enabled=bool(existing.get("enabled", is_primary)),
        primary=is_primary,
        fullscreen=bool(existing["fullscreen"]) if isinstance(existing.get("fullscreen"), bool) else is_primary,
        zoom_percent=_clamp_display_zoom(existing.get("zoomPercent"), DEFAULT_EDGE_ZOOM if is_primary else DEFAULT_NON_EDGE_ZOOM),
        cols=grid_cols,
        rows=grid_rows,
        label=existing.get("label", ""),
    )
    _write_profile_displays(pdir, displays)

    state = build_state(studio_root, legacy_acct, index)
    state.update({
        "ok": True,
        "action": "set-display-grid",
        "output": out_name,
        "primary": is_primary,
        "dashboardPath": str(layout_path.resolve()),
        "canvasCols": grid_cols,
        "canvasRows": grid_rows,
        "layoutChanged": True,
        "message": tr("backend.profiles.gridUpdated", f"Grille de {out_name} ajustée à {grid_cols} × {grid_rows}.", output=out_name, cols=grid_cols, rows=grid_rows),
    })
    return state


def action_set_display_fullscreen(
    output: str,
    fullscreen: bool,
    primary: bool,
    cols: int,
    rows: int,
    studio_root: Path,
    legacy_acct: Path,
) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    out_name = str(output or "").strip()
    if not _valid_output_name(out_name):
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "set-display-fullscreen", "message": tr("backend.profiles.invalidOutput", f"Nom de sortie invalide : {output}", output=output)})
        return state

    active_id = index["activeProfileId"]
    pdir = studio_root / "profiles" / active_id
    displays = _read_profile_displays(pdir)
    existing = displays.get(out_name, {})
    is_primary = bool(primary or existing.get("primary", False))
    grid_cols = _clamp_grid(cols, existing.get("canvasCols", DEFAULT_COLS))
    grid_rows = _clamp_grid(rows, existing.get("canvasRows", DEFAULT_ROWS))
    displays[out_name] = _display_entry_dict(
        enabled=bool(existing.get("enabled", is_primary)),
        primary=is_primary,
        fullscreen=bool(fullscreen),
        zoom_percent=_clamp_display_zoom(existing.get("zoomPercent"), DEFAULT_EDGE_ZOOM if is_primary else DEFAULT_NON_EDGE_ZOOM),
        cols=grid_cols,
        rows=grid_rows,
        label=existing.get("label", ""),
    )
    _write_profile_displays(pdir, displays)

    state = build_state(studio_root, legacy_acct, index)
    state.update({
        "ok": True,
        "action": "set-display-fullscreen",
        "output": out_name,
        "fullscreen": bool(fullscreen),
        "message": (
            tr("backend.profiles.fullscreenMode", f"{out_name} réglé en mode plein écran.", output=out_name)
            if fullscreen
            else tr("backend.profiles.windowedMode", f"{out_name} réglé en mode fenêtre.", output=out_name)
        ),
    })
    return state


def action_set_display_zoom(
    output: str,
    zoom_percent: int,
    primary: bool,
    cols: int,
    rows: int,
    studio_root: Path,
    legacy_acct: Path,
) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    out_name = str(output or "").strip()
    if not _valid_output_name(out_name):
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "set-display-zoom", "message": tr("backend.profiles.invalidOutput", f"Nom de sortie invalide : {output}", output=output)})
        return state

    active_id = index["activeProfileId"]
    pdir = studio_root / "profiles" / active_id
    displays = _read_profile_displays(pdir)
    existing = displays.get(out_name, {})
    is_primary = bool(primary or existing.get("primary", False))
    zoom = _clamp_display_zoom(zoom_percent, DEFAULT_EDGE_ZOOM if is_primary else DEFAULT_NON_EDGE_ZOOM)
    grid_cols = _clamp_grid(cols, existing.get("canvasCols", DEFAULT_COLS))
    grid_rows = _clamp_grid(rows, existing.get("canvasRows", DEFAULT_ROWS))
    layout_path = _display_layout_path(pdir, out_name, is_primary)

    dash = dict(DEFAULT_DASHBOARD) if is_primary else _empty_display_dashboard(grid_cols, grid_rows)
    if layout_path.is_file():
        try:
            loaded = json.loads(layout_path.read_text(encoding="utf-8"))
            if isinstance(loaded, dict):
                dash = loaded
        except (OSError, ValueError):
            pass

    if grid_cols == DEFAULT_COLS and grid_rows == DEFAULT_ROWS:
        dash.pop("canvasCols", None)
        dash.pop("canvasRows", None)
    else:
        dash["canvasCols"] = grid_cols
        dash["canvasRows"] = grid_rows

    if isinstance(dash.get("widgets"), list):
        for w in dash["widgets"]:
            if not isinstance(w, dict):
                continue
            gw = max(1, min(grid_cols, w.get("gw", 1)))
            gh = max(1, min(grid_rows, w.get("gh", 1)))
            gx = max(0, min(grid_cols - gw, w.get("gx", 0)))
            gy = max(0, min(grid_rows - gh, w.get("gy", 0)))
            w["gx"], w["gy"], w["gw"], w["gh"] = gx, gy, gw, gh

    _write_json_atomic(layout_path, dash)
    displays[out_name] = _display_entry_dict(
        enabled=bool(existing.get("enabled", is_primary)),
        primary=is_primary,
        fullscreen=bool(existing["fullscreen"]) if isinstance(existing.get("fullscreen"), bool) else is_primary,
        zoom_percent=zoom,
        cols=grid_cols,
        rows=grid_rows,
        label=existing.get("label", ""),
    )
    _write_profile_displays(pdir, displays)

    state = build_state(studio_root, legacy_acct, index)
    state.update({
        "ok": True,
        "action": "set-display-zoom",
        "output": out_name,
        "primary": is_primary,
        "dashboardPath": str(layout_path.resolve()),
        "zoomPercent": zoom,
        "canvasCols": grid_cols,
        "canvasRows": grid_rows,
        "layoutChanged": True,
        "message": tr("backend.profiles.zoomUpdated", f"Zoom de {out_name} réglé à {zoom} % (grille {grid_cols} × {grid_rows}).", output=out_name, zoom=zoom, cols=grid_cols, rows=grid_rows),
    })
    return state


def action_set_display_label(
    output: str,
    label: str,
    primary: bool,
    cols: int,
    rows: int,
    studio_root: Path,
    legacy_acct: Path,
) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    out_name = str(output or "").strip()
    if not _valid_output_name(out_name):
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "set-display-label", "message": tr("backend.profiles.invalidOutput", f"Nom de sortie invalide : {output}", output=output)})
        return state

    active_id = index["activeProfileId"]
    pdir = studio_root / "profiles" / active_id
    displays = _read_profile_displays(pdir)
    existing = displays.get(out_name, {})
    is_primary = bool(primary or existing.get("primary", False))
    grid_cols = _clamp_grid(cols, existing.get("canvasCols", DEFAULT_COLS))
    grid_rows = _clamp_grid(rows, existing.get("canvasRows", DEFAULT_ROWS))
    clean_lbl = _clean_display_label(label)
    if clean_lbl == out_name:
        clean_lbl = ""

    displays[out_name] = _display_entry_dict(
        enabled=bool(existing.get("enabled", is_primary)),
        primary=is_primary,
        fullscreen=bool(existing["fullscreen"]) if isinstance(existing.get("fullscreen"), bool) else is_primary,
        zoom_percent=_clamp_display_zoom(existing.get("zoomPercent"), DEFAULT_EDGE_ZOOM if is_primary else DEFAULT_NON_EDGE_ZOOM),
        cols=grid_cols,
        rows=grid_rows,
        label=clean_lbl,
    )
    _write_profile_displays(pdir, displays)

    state = build_state(studio_root, legacy_acct, index)
    msg = (
        tr("backend.profiles.labelUpdated", f"{out_name} renommé en « {clean_lbl} ».", output=out_name, label=clean_lbl)
        if clean_lbl
        else tr("backend.profiles.labelCleared", f"Nom par défaut rétabli pour {out_name}.", output=out_name)
    )
    state.update({
        "ok": True,
        "action": "set-display-label",
        "output": out_name,
        "label": clean_lbl,
        "message": msg,
    })
    return state


def _bool_arg(raw: str) -> bool:
    return str(raw).strip().lower() not in ("0", "false", "no", "off")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="EdgeDeck Studio configuration profile manager")
    parser.add_argument("--root", default="", help="Override studio config root directory")
    parser.add_argument("--legacy-accounts-dir", default="", help="Override legacy accounts directory")
    sub = parser.add_subparsers(dest="command", required=True)

    sub.add_parser("init")
    sub.add_parser("list")

    p_sw = sub.add_parser("switch")
    p_sw.add_argument("--id", required=True)

    p_cr = sub.add_parser("create")
    p_cr.add_argument("--name", required=True)
    p_cr.add_argument("--description", default="")
    p_cr.add_argument("--icon", default="")
    p_cr.add_argument("--avatar", default="")
    p_cr.add_argument("--switch", action="store_true", dest="switch_now")

    p_cl = sub.add_parser("clone")
    p_cl.add_argument("--source", required=True)
    p_cl.add_argument("--name", default="")
    p_cl.add_argument("--description", default="")
    p_cl.add_argument("--include-layout", default="1")
    p_cl.add_argument("--include-twitch", default="1")
    p_cl.add_argument("--include-obs", default="1")
    p_cl.add_argument("--include-playlists", default="1")
    p_cl.add_argument("--switch", action="store_true", dest="switch_now")

    p_rn = sub.add_parser("rename")
    p_rn.add_argument("--id", required=True)
    p_rn.add_argument("--name", required=True)
    p_rn.add_argument("--description", default=None)

    p_av = sub.add_parser("set-avatar")
    p_av.add_argument("--id", required=True)
    p_av.add_argument("--icon", default=None)
    p_av.add_argument("--avatar", default=None)
    p_av.add_argument("--clear-avatar", action="store_true", dest="clear_avatar")

    p_del = sub.add_parser("delete")
    p_del.add_argument("--id", required=True)

    p_ins = sub.add_parser("inspect")
    p_ins.add_argument("--id", required=True)

    p_tr = sub.add_parser("transfer")
    p_tr.add_argument("--stdin", action="store_true", dest="from_stdin")
    p_tr.add_argument("--spec", default="")

    p_dd = sub.add_parser("set-display-deck")
    p_dd.add_argument("--output", required=True)
    p_dd.add_argument("--enabled", required=True)
    p_dd.add_argument("--primary", default="0")
    p_dd.add_argument("--cols", type=int, default=DEFAULT_COLS)
    p_dd.add_argument("--rows", type=int, default=DEFAULT_ROWS)

    p_ed = sub.add_parser("ensure-display-layout")
    p_ed.add_argument("--output", required=True)
    p_ed.add_argument("--primary", default="0")
    p_ed.add_argument("--cols", type=int, default=DEFAULT_COLS)
    p_ed.add_argument("--rows", type=int, default=DEFAULT_ROWS)

    p_dg = sub.add_parser("set-display-grid")
    p_dg.add_argument("--output", required=True)
    p_dg.add_argument("--primary", default="0")
    p_dg.add_argument("--cols", type=int, required=True)
    p_dg.add_argument("--rows", type=int, required=True)

    p_df = sub.add_parser("set-display-fullscreen")
    p_df.add_argument("--output", required=True)
    p_df.add_argument("--fullscreen", required=True)
    p_df.add_argument("--primary", default="0")
    p_df.add_argument("--cols", type=int, default=DEFAULT_COLS)
    p_df.add_argument("--rows", type=int, default=DEFAULT_ROWS)

    p_dz = sub.add_parser("set-display-zoom")
    p_dz.add_argument("--output", required=True)
    p_dz.add_argument("--zoom", type=int, required=True)
    p_dz.add_argument("--primary", default="0")
    p_dz.add_argument("--cols", type=int, required=True)
    p_dz.add_argument("--rows", type=int, required=True)

    p_dl = sub.add_parser("set-display-label")
    p_dl.add_argument("--output", required=True)
    p_dl.add_argument("--label", default="")
    p_dl.add_argument("--primary", default="0")
    p_dl.add_argument("--cols", type=int, default=DEFAULT_COLS)
    p_dl.add_argument("--rows", type=int, default=DEFAULT_ROWS)

    args = parser.parse_args(argv)
    root = studio_root_dir(args.root or None)
    legacy = legacy_accounts_dir(args.legacy_accounts_dir or None)

    if args.command in ("init", "list"):
        index, migrated = ensure_initialized(root, legacy)
        result = build_state(root, legacy, index, migrated=migrated)
        result["action"] = args.command
        if migrated:
            result["message"] = tr("backend.profiles.migratedLegacy", "Configuration existante migrée dans le profil « Principal » (fichiers d’origine conservés).")
    elif args.command == "switch":
        result = action_switch(args.id, root, legacy)
    elif args.command == "create":
        result = action_create(
            args.name,
            args.description,
            args.switch_now,
            root,
            legacy,
            icon=args.icon,
            avatar_source=args.avatar,
        )
    elif args.command == "clone":
        result = action_clone(
            args.source,
            args.name,
            args.description,
            _bool_arg(args.include_layout),
            _bool_arg(args.include_twitch),
            _bool_arg(args.include_obs),
            _bool_arg(args.include_playlists),
            args.switch_now,
            root,
            legacy,
        )
    elif args.command == "rename":
        result = action_rename(args.id, args.name, args.description, root, legacy)
    elif args.command == "set-avatar":
        result = action_set_avatar(
            args.id,
            args.icon,
            args.avatar,
            args.clear_avatar,
            root,
            legacy,
        )
    elif args.command == "delete":
        result = action_delete(args.id, root, legacy)
    elif args.command == "inspect":
        result = action_inspect(args.id, root, legacy)
    elif args.command == "transfer":
        raw_spec = sys.stdin.readline() if args.from_stdin else args.spec
        try:
            spec_obj = json.loads(raw_spec or "{}")
            if not isinstance(spec_obj, dict):
                raise ValueError("Spec invalide")
        except ValueError:
            result = {"ok": False, "action": "transfer", "message": tr("backend.profiles.invalidTransferJson", "Paramètres de transfert JSON invalides.")}
        else:
            result = action_transfer(spec_obj, root, legacy)
    elif args.command == "set-display-deck":
        result = action_set_display_deck(
            args.output,
            _bool_arg(args.enabled),
            _bool_arg(args.primary),
            args.cols,
            args.rows,
            root,
            legacy,
        )
    elif args.command == "ensure-display-layout":
        result = action_ensure_display_layout(
            args.output,
            _bool_arg(args.primary),
            args.cols,
            args.rows,
            root,
            legacy,
        )
    elif args.command == "set-display-grid":
        result = action_set_display_grid(
            args.output,
            _bool_arg(args.primary),
            args.cols,
            args.rows,
            root,
            legacy,
        )
    elif args.command == "set-display-fullscreen":
        result = action_set_display_fullscreen(
            args.output,
            _bool_arg(args.fullscreen),
            _bool_arg(args.primary),
            args.cols,
            args.rows,
            root,
            legacy,
        )
    elif args.command == "set-display-zoom":
        result = action_set_display_zoom(
            args.output,
            args.zoom,
            _bool_arg(args.primary),
            args.cols,
            args.rows,
            root,
            legacy,
        )
    elif args.command == "set-display-label":
        result = action_set_display_label(
            args.output,
            args.label,
            _bool_arg(args.primary),
            args.cols,
            args.rows,
            root,
            legacy,
        )
    else:
        result = {"ok": False, "message": tr("backend.profiles.unknownCommand", "Commande inconnue")}

    sys.stdout.write(json.dumps(result, ensure_ascii=False) + "\n")
    sys.stdout.flush()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
