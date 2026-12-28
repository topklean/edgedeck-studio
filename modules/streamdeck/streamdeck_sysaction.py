#!/usr/bin/env python3
"""M06 isolated system-action runner for Stream Deck standard OS actions.

Reads one JSON object on stdin:
  { "kind": "hotkey"|"text"|"open"|"url"|"command", "params": { ... } }
Emits one JSON line on stdout via backend_protocol.emit.
Zero blocking UI calls; detached launches use start_new_session=True.
"""

from __future__ import annotations

import json
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import sys

ROOT_DIR = Path(__file__).resolve().parents[2]
if str(ROOT_DIR) not in sys.path:
    sys.path.insert(0, str(ROOT_DIR))

from backend.backend_protocol import emit  # noqa: E402

_MOD_MAP_WTYPE = {
    "ctrl": "ctrl",
    "control": "ctrl",
    "shift": "shift",
    "alt": "alt",
    "super": "logo",
    "meta": "logo",
    "win": "logo",
    "logo": "logo",
}

_MOD_MAP_XDO = {
    "ctrl": "ctrl",
    "control": "ctrl",
    "shift": "shift",
    "alt": "alt",
    "super": "super",
    "meta": "super",
    "win": "super",
    "logo": "super",
}


def _parse_hotkey(spec: str) -> tuple[list[str], str]:
    tokens = [t.strip() for t in str(spec or "").split("+") if t.strip()]
    if not tokens:
        return [], ""
    mods = []
    key = ""
    for i, tok in enumerate(tokens):
        low = tok.lower()
        if i < len(tokens) - 1 and low in _MOD_MAP_WTYPE:
            mods.append(low)
        else:
            key = tok
    return mods, key


def build_hotkey_cmd(spec: str, which=shutil.which) -> list[str] | None:
    mods, key = _parse_hotkey(spec)
    if not key:
        return None
    if which("wtype"):
        cmd = ["wtype"]
        for m in mods:
            cmd.extend(["-M", _MOD_MAP_WTYPE[m]])
        cmd.extend(["-k", key])
        for m in reversed(mods):
            cmd.extend(["-m", _MOD_MAP_WTYPE[m]])
        return cmd
    if which("xdotool"):
        combo = "+".join([_MOD_MAP_XDO[m] for m in mods] + [key])
        return ["xdotool", "key", "--clearmodifiers", combo]
    return None


def build_text_cmd(text: str, press_enter: bool = False, which=shutil.which) -> list[str] | None:
    val = str(text or "")
    if not val:
        return None
    if which("wtype"):
        cmd = ["wtype", "--", val]
        if press_enter:
            cmd.extend(["-k", "Return"])
        return cmd
    if which("xdotool"):
        cmd = ["xdotool", "type", "--clearmodifiers", "--", val]
        return cmd
    return None


def run_sys_action(payload: dict, which=shutil.which, popen=subprocess.Popen) -> dict:
    kind = str(payload.get("kind") or "").strip().lower()
    params = payload.get("params") if isinstance(payload.get("params"), dict) else {}

    if kind == "hotkey":
        cmd = build_hotkey_cmd(str(params.get("keys") or ""), which=which)
        if not cmd:
            return {"ok": False, "error": "hotkey_unavailable"}
        popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        return {"ok": True, "kind": kind, "cmd": cmd[0]}

    if kind == "text":
        text = str(params.get("text") or "")
        press_enter = bool(params.get("pressEnter", False))
        cmd = build_text_cmd(text, press_enter=press_enter, which=which)
        if not cmd:
            return {"ok": False, "error": "text_unavailable"}
        popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        if press_enter and cmd[0] == "xdotool":
            popen(["xdotool", "key", "Return"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        return {"ok": True, "kind": kind, "cmd": cmd[0]}

    if kind == "url":
        url = str(params.get("url") or "").strip()
        if not (url.startswith("http://") or url.startswith("https://")):
            return {"ok": False, "error": "invalid_url"}
        opener = which("xdg-open") or which("gio")
        if not opener:
            return {"ok": False, "error": "opener_unavailable"}
        cmd = [opener, "open", url] if Path(opener).name == "gio" else [opener, url]
        popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        return {"ok": True, "kind": kind}

    if kind == "open":
        target = str(params.get("target") or "").strip()
        if not target:
            return {"ok": False, "error": "empty_target"}
        expanded = os.path.expanduser(target)
        if os.path.exists(expanded):
            if os.access(expanded, os.X_OK) and os.path.isfile(expanded):
                popen([expanded], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
                return {"ok": True, "kind": kind}
            opener = which("xdg-open") or which("gio")
            if not opener:
                return {"ok": False, "error": "opener_unavailable"}
            cmd = [opener, "open", expanded] if Path(opener).name == "gio" else [opener, expanded]
            popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
            return {"ok": True, "kind": kind}
        try:
            parts = shlex.split(target)
        except ValueError:
            return {"ok": False, "error": "invalid_target"}
        if not parts or not which(parts[0]):
            return {"ok": False, "error": "target_not_found"}
        popen(parts, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        return {"ok": True, "kind": kind}

    if kind == "command":
        command = str(params.get("command") or "").strip()
        if not command:
            return {"ok": False, "error": "empty_command"}
        shell = which("bash") or which("sh") or "/bin/sh"
        popen([shell, "-c", command], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        return {"ok": True, "kind": kind}

    return {"ok": False, "error": "unknown_kind"}


def main() -> int:
    raw = sys.stdin.readline()
    try:
        payload = json.loads(raw) if raw.strip() else {}
    except ValueError:
        emit({"ok": False, "error": "invalid_json"})
        return 1
    if not isinstance(payload, dict):
        emit({"ok": False, "error": "invalid_payload"})
        return 1
    res = run_sys_action(payload)
    emit(res)
    return 0 if res.get("ok") else 1


if __name__ == "__main__":
    raise SystemExit(main())
