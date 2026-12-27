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
import stat
import sys
import tempfile
import unicodedata

from profile_paths import (
    SAFE_PROFILE_ID_RE,
    legacy_accounts_dir,
    studio_root_dir,
    valid_profile_id,
)
import profile_transfer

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
OUTPUT_NAME_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$")
DEFAULT_COLS = 64
DEFAULT_ROWS = 18
MIN_GRID = 12
MAX_GRID = 96


def _clamp_grid(raw, default: int) -> int:
    try:
        val = int(raw)
    except (TypeError, ValueError):
        return default
    return max(MIN_GRID, min(MAX_GRID, val))


def _valid_output_name(raw: str) -> bool:
    return isinstance(raw, str) and bool(OUTPUT_NAME_RE.fullmatch(raw.strip()))


def _normalize_display_decks(raw, valid_ids: set[str]) -> dict:
    if not isinstance(raw, dict):
        return {}
    out = {}
    for key, entry in raw.items():
        if not isinstance(key, str):
            continue
        name = key.strip()
        if not _valid_output_name(name) or not isinstance(entry, dict):
            continue
        pid = str(entry.get("profileId") or "").strip()
        if pid not in valid_ids:
            pid = ""
        enabled = bool(entry.get("enabled", False))
        out[name] = {"enabled": enabled, "profileId": pid}
    return out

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


def _ensure_profile_skeleton(pdir: Path, pid: str, name: str, description: str = "") -> None:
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
        decks = _normalize_display_decks(existing.get("displayDecks"), set(ordered))
        changed = (
            (active != existing.get("activeProfileId"))
            or (ordered != existing.get("profiles"))
            or (decks != (existing.get("displayDecks") if isinstance(existing.get("displayDecks"), dict) else {}))
        )
        normalized = {
            "schemaVersion": 1,
            "activeProfileId": active,
            "migratedFromLegacy": bool(existing.get("migratedFromLegacy", False)),
            "profiles": ordered,
            "displayDecks": decks,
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
        "Profil migré depuis la configuration existante." if had_legacy else "",
    )
    index = {
        "schemaVersion": 1,
        "activeProfileId": pid,
        "migratedFromLegacy": had_legacy,
        "profiles": [pid],
        "displayDecks": {},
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

    return {
        "id": pid,
        "name": _clean_name(meta.get("name") or pid, pid),
        "description": _clean_desc(meta.get("description") or ""),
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
        "activeProfileDir": active_entry["dir"],
        "activeDashboardPath": active_entry["dashboardPath"],
        "activeAccountsDir": active_entry["accountsDir"],
        "displayDecks": _normalize_display_decks(index.get("displayDecks"), set(index["profiles"])),
        "profiles": summaries,
    }


def action_switch(profile_id: str, studio_root: Path, legacy_acct: Path) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    if not valid_profile_id(profile_id) or profile_id not in index["profiles"]:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "switch", "message": f"Profil introuvable : {profile_id}"})
        return state
    index["activeProfileId"] = profile_id
    _write_index(studio_root, index)
    state = build_state(studio_root, legacy_acct, index)
    state.update({
        "ok": True,
        "action": "switch",
        "profileId": profile_id,
        "message": f"Profil actif : « {state['activeProfileName']} »",
    })
    return state


def action_create(name: str, description: str, switch_now: bool, studio_root: Path, legacy_acct: Path) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    if len(index["profiles"]) >= MAX_PROFILES:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "create", "message": f"Limite atteinte ({MAX_PROFILES} profils maximum)."})
        return state
    clean = _clean_name(name, "")
    if not clean:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "create", "message": "Le nom du profil ne peut pas être vide."})
        return state

    profiles_dir = studio_root / "profiles"
    pid = _unique_profile_id(profiles_dir, clean, set(index["profiles"]))
    _ensure_profile_skeleton(profiles_dir / pid, pid, clean, description)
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
        "message": f"Profil « {clean} » créé.",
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
        state.update({"ok": False, "action": "clone", "message": f"Limite atteinte ({MAX_PROFILES} profils maximum)."})
        return state
    if not valid_profile_id(source_id) or source_id not in index["profiles"]:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "clone", "message": f"Profil source introuvable : {source_id}"})
        return state

    profiles_dir = studio_root / "profiles"
    src_dir = profiles_dir / source_id
    src_summary = _summarize_profile(src_dir, source_id, index["activeProfileId"])
    clean = _clean_name(name, f"{src_summary['name']} (copie)")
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
        for fname in OPTIONAL_STUDIO_FILES:
            _copy_file_atomic(src_dir / fname, dest_dir / fname)
    if include_twitch:
        _copy_twitch_files(src_dir / "accounts", dest_acct)
    if include_obs:
        _copy_obs_file(src_dir / "accounts", dest_acct)
    if include_playlists:
        _copy_playlists_dir(src_dir / "playlists", dest_dir / "playlists")

    _ensure_profile_skeleton(dest_dir, pid, clean, description)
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
        "message": f"Profil « {clean} » cloné depuis « {src_summary['name']} ».",
    })
    return state


def action_rename(profile_id: str, name: str, description: str | None, studio_root: Path, legacy_acct: Path) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    if not valid_profile_id(profile_id) or profile_id not in index["profiles"]:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "rename", "message": f"Profil introuvable : {profile_id}"})
        return state
    clean = _clean_name(name, "")
    if not clean:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "rename", "message": "Le nom du profil ne peut pas être vide."})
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
        "message": f"Profil renommé en « {clean} ».",
    })
    return state


def action_delete(profile_id: str, studio_root: Path, legacy_acct: Path) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    if not valid_profile_id(profile_id) or profile_id not in index["profiles"]:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "delete", "message": f"Profil introuvable : {profile_id}"})
        return state
    if len(index["profiles"]) <= 1:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "delete", "message": "Impossible de supprimer le dernier profil."})
        return state

    profiles_dir = studio_root / "profiles"
    target = profiles_dir / profile_id
    if not _is_within(target, profiles_dir):
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "delete", "message": "Chemin de profil invalide."})
        return state

    summary = _summarize_profile(target, profile_id, index["activeProfileId"])
    was_active = (index["activeProfileId"] == profile_id)
    index["profiles"] = [p for p in index["profiles"] if p != profile_id]
    if was_active:
        index["activeProfileId"] = index["profiles"][0]
    decks = _normalize_display_decks(index.get("displayDecks"), set(index["profiles"]))
    for out_name, entry in list(decks.items()):
        if not entry.get("profileId"):
            entry["enabled"] = False
    index["displayDecks"] = decks
    _write_index(studio_root, index)

    if target.exists():
        shutil.rmtree(target)

    state = build_state(studio_root, legacy_acct, index)
    state.update({
        "ok": True,
        "action": "delete",
        "deletedId": profile_id,
        "switched": was_active,
        "message": f"Profil « {summary['name']} » supprimé.",
    })
    return state


def action_inspect(profile_id: str, studio_root: Path, legacy_acct: Path) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    if not valid_profile_id(profile_id) or profile_id not in index["profiles"]:
        return {"ok": False, "action": "inspect", "profileId": profile_id, "message": f"Profil introuvable : {profile_id}"}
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
        state.update({"ok": False, "action": "transfer", "message": f"Profil source introuvable : {source_id}"})
        return state
    if not valid_profile_id(target_id) or target_id not in index["profiles"]:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "transfer", "message": f"Profil destination introuvable : {target_id}"})
        return state
    if source_id == target_id:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "transfer", "message": "Le profil source et le profil destination doivent être différents."})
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
    profile_id: str,
    display_label: str,
    cols: int,
    rows: int,
    studio_root: Path,
    legacy_acct: Path,
) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    out_name = str(output or "").strip()
    if not _valid_output_name(out_name):
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "set-display-deck", "message": f"Nom de sortie invalide : {output}"})
        return state

    profiles_dir = studio_root / "profiles"
    valid_ids = set(index["profiles"])
    decks = _normalize_display_decks(index.get("displayDecks"), valid_ids)
    existing = decks.get(out_name, {"enabled": False, "profileId": ""})
    target_pid = str(profile_id or "").strip()
    if target_pid not in valid_ids:
        target_pid = existing.get("profileId", "")
        if target_pid not in valid_ids:
            target_pid = ""

    created_profile = False
    grid_cols = _clamp_grid(cols, DEFAULT_COLS)
    grid_rows = _clamp_grid(rows, DEFAULT_ROWS)

    if enabled and not target_pid:
        if len(index["profiles"]) < MAX_PROFILES:
            label = _clean_name(display_label or f"Écran {out_name}", f"Écran {out_name}")
            new_pid = _unique_profile_id(profiles_dir, label, valid_ids)
            pdir = profiles_dir / new_pid
            _ensure_profile_skeleton(
                pdir,
                new_pid,
                label,
                f"Profil Deck dédié à l’affichage {out_name}.",
            )
            dash = dict(DEFAULT_DASHBOARD)
            if grid_cols != DEFAULT_COLS or grid_rows != DEFAULT_ROWS:
                dash["canvasCols"] = grid_cols
                dash["canvasRows"] = grid_rows
            _write_json_atomic(pdir / "dashboard.json", dash)
            index["profiles"].append(new_pid)
            valid_ids.add(new_pid)
            target_pid = new_pid
            created_profile = True
        else:
            target_pid = index["activeProfileId"]

    decks[out_name] = {"enabled": bool(enabled), "profileId": target_pid}
    index["displayDecks"] = decks
    _write_index(studio_root, index)

    state = build_state(studio_root, legacy_acct, index)
    if enabled:
        msg = (
            f"Mode Deck activé sur {out_name} (profil dédié créé, grille {grid_cols}×{grid_rows})."
            if created_profile
            else f"Mode Deck activé sur {out_name}."
        )
    else:
        msg = f"Mode Deck désactivé sur {out_name}."
    state.update({
        "ok": True,
        "action": "set-display-deck",
        "output": out_name,
        "enabled": bool(enabled),
        "profileId": target_pid,
        "createdProfile": created_profile,
        "message": msg,
    })
    return state


def action_set_display_profile(output: str, profile_id: str, studio_root: Path, legacy_acct: Path) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    out_name = str(output or "").strip()
    pid = str(profile_id or "").strip()
    if not _valid_output_name(out_name):
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "set-display-profile", "message": f"Nom de sortie invalide : {output}"})
        return state
    if not valid_profile_id(pid) or pid not in index["profiles"]:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "set-display-profile", "message": f"Profil introuvable : {profile_id}"})
        return state

    decks = _normalize_display_decks(index.get("displayDecks"), set(index["profiles"]))
    existing = decks.get(out_name, {"enabled": False, "profileId": ""})
    decks[out_name] = {"enabled": bool(existing.get("enabled", False)), "profileId": pid}
    index["displayDecks"] = decks
    _write_index(studio_root, index)

    state = build_state(studio_root, legacy_acct, index)
    state.update({
        "ok": True,
        "action": "set-display-profile",
        "output": out_name,
        "profileId": pid,
        "message": f"Profil associé à {out_name} mis à jour.",
    })
    return state


def action_set_profile_grid(profile_id: str, cols: int, rows: int, studio_root: Path, legacy_acct: Path) -> dict:
    index, _ = ensure_initialized(studio_root, legacy_acct)
    pid = str(profile_id or "").strip()
    if not valid_profile_id(pid) or pid not in index["profiles"]:
        state = build_state(studio_root, legacy_acct, index)
        state.update({"ok": False, "action": "set-profile-grid", "message": f"Profil introuvable : {profile_id}"})
        return state

    grid_cols = _clamp_grid(cols, DEFAULT_COLS)
    grid_rows = _clamp_grid(rows, DEFAULT_ROWS)
    dash_path = studio_root / "profiles" / pid / "dashboard.json"
    dash = dict(DEFAULT_DASHBOARD)
    if dash_path.is_file():
        try:
            loaded = json.loads(dash_path.read_text(encoding="utf-8"))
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

    _write_json_atomic(dash_path, dash)
    state = build_state(studio_root, legacy_acct, index)
    state.update({
        "ok": True,
        "action": "set-profile-grid",
        "profileId": pid,
        "canvasCols": grid_cols,
        "canvasRows": grid_rows,
        "affectedActive": pid == index["activeProfileId"],
        "layoutChanged": True,
        "message": f"Grille du profil ajustée à {grid_cols} × {grid_rows}.",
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
    p_dd.add_argument("--profile", default="")
    p_dd.add_argument("--label", default="")
    p_dd.add_argument("--cols", type=int, default=DEFAULT_COLS)
    p_dd.add_argument("--rows", type=int, default=DEFAULT_ROWS)

    p_dp = sub.add_parser("set-display-profile")
    p_dp.add_argument("--output", required=True)
    p_dp.add_argument("--profile", required=True)

    p_pg = sub.add_parser("set-profile-grid")
    p_pg.add_argument("--id", required=True)
    p_pg.add_argument("--cols", type=int, required=True)
    p_pg.add_argument("--rows", type=int, required=True)

    args = parser.parse_args(argv)
    root = studio_root_dir(args.root or None)
    legacy = legacy_accounts_dir(args.legacy_accounts_dir or None)

    if args.command in ("init", "list"):
        index, migrated = ensure_initialized(root, legacy)
        result = build_state(root, legacy, index, migrated=migrated)
        result["action"] = args.command
        if migrated:
            result["message"] = "Configuration existante migrée dans le profil « Principal » (fichiers d’origine conservés)."
    elif args.command == "switch":
        result = action_switch(args.id, root, legacy)
    elif args.command == "create":
        result = action_create(args.name, args.description, args.switch_now, root, legacy)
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
            result = {"ok": False, "action": "transfer", "message": "Paramètres de transfert JSON invalides."}
        else:
            result = action_transfer(spec_obj, root, legacy)
    elif args.command == "set-display-deck":
        result = action_set_display_deck(
            args.output,
            _bool_arg(args.enabled),
            args.profile,
            args.label,
            args.cols,
            args.rows,
            root,
            legacy,
        )
    elif args.command == "set-display-profile":
        result = action_set_display_profile(args.output, args.profile, root, legacy)
    elif args.command == "set-profile-grid":
        result = action_set_profile_grid(args.id, args.cols, args.rows, root, legacy)
    else:
        result = {"ok": False, "message": "Commande inconnue"}

    sys.stdout.write(json.dumps(result, ensure_ascii=False) + "\n")
    sys.stdout.flush()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
