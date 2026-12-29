#!/usr/bin/env python3
"""Profile-scoped persistence for Elgato Stream Deck configuration (streamdecks.json).

Conforms to EdgeDeck backend-protocol (M06): JSON-lines output via backend_protocol.emit,
atomic writes, profile resolution via backend/profile_paths.py, zero secret storage.
"""

from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import sys
import tempfile

ROOT_DIR = Path(__file__).resolve().parents[2]
if str(ROOT_DIR) not in sys.path:
    sys.path.insert(0, str(ROOT_DIR))

from backend.backend_protocol import emit  # noqa: E402
from backend.profile_paths import studio_config_dir  # noqa: E402

SCHEMA_VERSION = 1
VALID_MODELS = frozenset({"mini", "mk2", "xl", "neo", "plus"})
VALID_DIAL_ACTIONS = frozenset({
    "none",
    "audio_volume",
    "obs_input_volume",
    "sd_brightness",
    "sd_page_step",
    "deck_page_step",
    "music_volume_track",
})
VALID_ACTIONS = frozenset({
    "none",
    "obs_scene",
    "obs_source_toggle",
    "obs_filter_toggle",
    "obs_macro",
    "audio_mute",
    "music_play_pause",
    "music_next",
    "music_prev",
    "deck_page",
    "deck_prev_page",
    "deck_next_page",
    "deck_overview",
    "deck_studio",
    "sd_page",
    "sd_prev_page",
    "sd_next_page",
    "sd_home",
    "sd_back",
    "sd_folder",
    "sd_page_indicator",
    "sd_profile",
    "sd_brightness_up",
    "sd_brightness_down",
    "sd_brightness_set",
    "sd_sleep",
    "sd_multi_action",
    "sd_multi_switch",
    "sd_timer",
    "sd_clock",
    "sd_separator",
    "sys_hotkey",
    "sys_hotkey_switch",
    "sys_text",
    "sys_open",
    "sys_url",
    "sys_command",
})
COLOR_RE = re.compile(r"^#[0-9a-fA-F]{6}$")
PAGE_ID_RE = re.compile(r"^[a-zA-Z0-9_-]{1,48}$")
PLUGIN_ACTION_RE = re.compile(r"^[a-z][a-z0-9_-]{0,31}\.[a-z][a-z0-9_-]{0,31}$")


def config_path(root_override: str | Path | None = None) -> Path:
    return studio_config_dir(root_override) / "streamdecks.json"


def _normalize_key(raw: object) -> dict:
    if not isinstance(raw, dict):
        return {
            "actionType": "none",
            "label": "",
            "hideLabel": False,
            "iconPath": "",
            "activeIconPath": "",
            "bgColor": "",
            "activeColor": "",
            "bgImagePath": "",
            "activeBgImagePath": "",
            "params": {},
        }
    action = str(raw.get("actionType") or "none").strip()
    if action not in VALID_ACTIONS and not PLUGIN_ACTION_RE.fullmatch(action):
        action = "none"
    params = {}
    raw_params = raw.get("params")
    if isinstance(raw_params, dict):
        for k, v in raw_params.items():
            if isinstance(k, str) and len(k) <= 48 and isinstance(v, (str, int, float, bool)):
                if isinstance(v, str):
                    limit = 4096 if (k.endswith("Json") or k in ("text", "command")) else 256
                    params[k] = v[:limit]
                else:
                    params[k] = v
    bg = str(raw.get("bgColor") or "")
    ac = str(raw.get("activeColor") or "")
    return {
        "actionType": action,
        "label": str(raw.get("label") or "")[:32],
        "hideLabel": bool(raw.get("hideLabel", False)),
        "iconPath": str(raw.get("iconPath") or "")[:512],
        "activeIconPath": str(raw.get("activeIconPath") or "")[:512],
        "bgColor": bg if COLOR_RE.fullmatch(bg) else "",
        "activeColor": ac if COLOR_RE.fullmatch(ac) else "",
        "bgImagePath": str(raw.get("bgImagePath") or "")[:512],
        "activeBgImagePath": str(raw.get("activeBgImagePath") or "")[:512],
        "params": params,
    }


def _normalize_dial(raw: object) -> dict:
    if not isinstance(raw, dict):
        return {"actionType": "none", "label": "", "accentColor": "", "params": {}}
    action = str(raw.get("actionType") or "none").strip()
    if action not in VALID_DIAL_ACTIONS:
        action = "none"
    params = {}
    raw_params = raw.get("params")
    if isinstance(raw_params, dict):
        for k, v in raw_params.items():
            if isinstance(k, str) and len(k) <= 48 and isinstance(v, (str, int, float, bool)):
                params[k] = v[:256] if isinstance(v, str) else v
    ac = str(raw.get("accentColor") or "")
    return {
        "actionType": action,
        "label": str(raw.get("label") or "")[:32],
        "accentColor": ac if COLOR_RE.fullmatch(ac) else "",
        "params": params,
    }


def _normalize_page(raw: object, idx: int) -> dict:
    if not isinstance(raw, dict):
        return {"id": f"page-{idx + 1}", "name": f"Page {idx + 1}", "keys": {}, "dials": {}}
    pid = str(raw.get("id") or "").strip()
    if not PAGE_ID_RE.fullmatch(pid):
        pid = f"page-{idx + 1}"
    name = str(raw.get("name") or "").strip()[:48] or f"Page {idx + 1}"
    keys = {}
    raw_keys = raw.get("keys")
    if isinstance(raw_keys, dict):
        for slot, val in raw_keys.items():
            s = str(slot).strip()
            if not s.isdigit() or int(s) < 0 or int(s) > 63:
                continue
            nk = _normalize_key(val)
            if (
                nk["actionType"] != "none"
                or nk["label"]
                or nk["hideLabel"]
                or nk["iconPath"]
                or nk["activeIconPath"]
                or nk["bgColor"]
                or nk["activeColor"]
                or nk["bgImagePath"]
                or nk["activeBgImagePath"]
            ):
                keys[s] = nk
    dials = {}
    raw_dials = raw.get("dials")
    if isinstance(raw_dials, dict):
        for slot, val in raw_dials.items():
            s = str(slot).strip()
            if s not in ("0", "1", "2", "3"):
                continue
            nd = _normalize_dial(val)
            if nd["actionType"] != "none" or nd["label"] or nd["accentColor"]:
                dials[s] = nd
    out = {"id": pid, "name": name, "keys": keys}
    if dials:
        out["dials"] = dials
    return out


def normalize_config(raw: object) -> dict:
    out = {"schemaVersion": SCHEMA_VERSION, "devices": {}}
    if not isinstance(raw, dict):
        return out
    raw_devices = raw.get("devices")
    if not isinstance(raw_devices, dict):
        return out
    for serial, dev in raw_devices.items():
        s = str(serial or "").strip()
        if not s or len(s) > 64 or not isinstance(dev, dict):
            continue
        model = str(dev.get("model") or "mk2").strip().lower()
        if model not in VALID_MODELS:
            model = "mk2"
        try:
            brightness = max(0, min(100, int(round(float(dev.get("brightness", 75))))))
        except (TypeError, ValueError):
            brightness = 75
        raw_pages = dev.get("pages") if isinstance(dev.get("pages"), list) else []
        pages = []
        seen = set()
        for idx, p in enumerate(raw_pages):
            np = _normalize_page(p, idx)
            if np["id"] in seen:
                continue
            seen.add(np["id"])
            pages.append(np)
        if not pages:
            pages.append({"id": "page-1", "name": "Page 1", "keys": {}})
        active_pid = str(dev.get("activePageId") or pages[0]["id"])
        if active_pid not in {p["id"] for p in pages}:
            active_pid = pages[0]["id"]
        out["devices"][s] = {
            "serial": s,
            "model": model,
            "label": str(dev.get("label") or "").strip()[:48],
            "virtual": bool(dev.get("virtual", False)),
            "enabled": bool(dev.get("enabled", True)) if isinstance(dev.get("enabled"), bool) else True,
            "brightness": brightness,
            "activePageId": active_pid,
            "pages": pages,
        }
    return out


def _write_json_atomic(dest: Path, obj: dict) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    payload = (json.dumps(obj, indent=2, ensure_ascii=False) + "\n").encode("utf-8")
    fd, tmp = tempfile.mkstemp(prefix=".tmp-sd-", dir=str(dest.parent))
    try:
        with os.fdopen(fd, "wb") as handle:
            handle.write(payload)
            handle.flush()
            os.fsync(handle.fileno())
        os.replace(tmp, dest)
    except Exception:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


def load_config(root_override: str | Path | None = None) -> tuple[Path, dict]:
    path = config_path(root_override)
    if not path.is_file():
        return path, normalize_config({})
    try:
        raw = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        raw = {}
    return path, normalize_config(raw)


def save_config(data: object, root_override: str | Path | None = None) -> tuple[Path, dict]:
    path = config_path(root_override)
    norm = normalize_config(data)
    _write_json_atomic(path, norm)
    return path, norm


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="EdgeDeck Stream Deck config store")
    sub = parser.add_subparsers(dest="cmd", required=True)
    p_load = sub.add_parser("load")
    p_load.add_argument("--root", default="")
    p_save = sub.add_parser("save")
    p_save.add_argument("--root", default="")
    p_save.add_argument("--stdin", action="store_true")
    args = parser.parse_args(argv)
    root = args.root or None

    if args.cmd == "load":
        path, cfg = load_config(root)
        emit({"ok": True, "path": str(path), "config": cfg})
        return 0

    if args.cmd == "save":
        raw_line = sys.stdin.readline() if args.stdin else sys.stdin.read()
        try:
            payload = json.loads(raw_line) if raw_line.strip() else {}
        except ValueError as exc:
            emit({"ok": False, "error": f"invalid_json: {exc}"})
            return 1
        try:
            path, cfg = save_config(payload, root)
        except OSError as exc:
            emit({"ok": False, "error": str(exc)})
            return 1
        emit({"ok": True, "path": str(path), "config": cfg})
        return 0

    return 1


if __name__ == "__main__":
    raise SystemExit(main())
