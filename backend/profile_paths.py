"""Read-only resolver for active EdgeDeck Studio profile directories.

Importing this module never writes to disk so offline tests and workers remain
isolated and backward-compatible when profiles.json is absent.
"""

from __future__ import annotations

import json
import os
from pathlib import Path
import re

SAFE_PROFILE_ID_RE = re.compile(r"^[a-z0-9][a-z0-9_-]{0,63}$")


def valid_profile_id(value: str) -> bool:
    return isinstance(value, str) and SAFE_PROFILE_ID_RE.fullmatch(value) is not None


def studio_root_dir(root_override: str | Path | None = None) -> Path:
    if root_override:
        return Path(root_override).expanduser()
    override = os.environ.get("EDGE_STUDIO_CONFIG", "").strip()
    if override:
        return Path(override).expanduser()
    xdg = os.environ.get("XDG_CONFIG_HOME", "").strip()
    base = Path(xdg).expanduser() if xdg else (Path.home() / ".config")
    return base / "edge-deck-studio"


def legacy_accounts_dir(override: str | Path | None = None) -> Path:
    if override:
        return Path(override).expanduser()
    xdg = os.environ.get("XDG_CONFIG_HOME", "").strip()
    base = Path(xdg).expanduser() if xdg else (Path.home() / ".config")
    return base / "edge-deck"


def active_profile_dir(root_override: str | Path | None = None) -> Path | None:
    env_dir = os.environ.get("EDGE_PROFILE_DIR", "").strip()
    if env_dir:
        candidate = Path(env_dir).expanduser()
        if candidate.is_dir():
            return candidate

    root = studio_root_dir(root_override)
    index_path = root / "profiles.json"
    if not index_path.is_file():
        return None
    try:
        data = json.loads(index_path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    if not isinstance(data, dict):
        return None
    active_id = data.get("activeProfileId", "")
    if not valid_profile_id(active_id):
        return None
    candidate = root / "profiles" / active_id
    if not candidate.is_dir():
        return None
    return candidate


def studio_config_dir(root_override: str | Path | None = None) -> Path:
    pdir = active_profile_dir(root_override)
    return pdir if pdir is not None else studio_root_dir(root_override)


def accounts_config_dir(
    root_override: str | Path | None = None,
    legacy_override: str | Path | None = None,
) -> Path:
    pdir = active_profile_dir(root_override)
    if pdir is not None:
        return pdir / "accounts"
    return legacy_accounts_dir(legacy_override)
