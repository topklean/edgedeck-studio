"""Discover internal EdgeDeck contributions without loading QML or user data."""
import argparse
import json
import os
from pathlib import Path
import re
import sys
from collections import defaultdict

ROOT = Path(__file__).resolve().parents[1]
API = 1
TABS = {"pages", "global", "drawer", "accounts"}
SERVICES = {"metrics", "stream", "chat", "audio", "audioRouting", "media",
            "twitchAccount", "twitchFavorites", "obs", "music", "camera"}
NATIVE_ACTIONS = {
    "none", "obs_scene", "obs_source_toggle", "obs_filter_toggle", "obs_macro",
    "audio_mute", "music_play_pause", "music_next", "music_prev",
    "deck_page", "deck_prev_page", "deck_next_page", "deck_overview", "deck_studio",
    "sd_page", "sd_prev_page", "sd_next_page",
}
ACTION_TARGETS = {"streamdeck", "deck"}
PARAM_TYPES = {"string", "int", "bool", "select", "color"}
PARAM_SOURCES = {
    "obs_scenes", "obs_sources", "obs_filters", "obs_macros",
    "obs_inputs", "obs_collections", "obs_profiles",
    "audio_nodes", "deck_pages", "sd_pages",
    "camera_devices", "camera_presets",
}
SERVICE_COMMANDS = {
    "obs.switch_scene", "obs.show_source", "obs.hide_source",
    "obs.enable_filter", "obs.disable_filter", "obs.reconnect",
    "obs.toggle_stream", "obs.toggle_record", "obs.toggle_record_pause",
    "obs.toggle_replay_buffer", "obs.save_replay_buffer", "obs.toggle_virtualcam",
    "obs.toggle_studio_mode", "obs.trigger_transition", "obs.set_preview_scene",
    "obs.set_scene_collection", "obs.set_profile", "obs.toggle_input_mute",
    "obs.set_input_volume", "obs.media_action", "obs.save_screenshot",
    "obs.create_record_chapter",
    "camera.toggle_tracking", "camera.toggle_privacy", "camera.toggle_gestures",
    "camera.cycle_tracking_speed", "camera.cycle_framing",
    "camera.recall_preset", "camera.save_preset", "camera.ptz_step",
    "camera.set_mode", "camera.release_preview",
}
ID = re.compile(r"[a-z][a-z0-9_-]{0,63}")
ACTION_ID = re.compile(r"[a-z][a-z0-9_-]{0,31}\.[a-z][a-z0-9_-]{0,31}")


class Invalid(ValueError):
    """Only controlled diagnostics may leave the validator."""


def native_kinds():
    # LayoutCatalog.js uses one literal per row, with quoted or bare keys.
    lines = (ROOT / "core/LayoutCatalog.js").read_text(encoding="utf-8").splitlines()
    if not lines or lines[0].strip() != "var catalog = [":
        raise Invalid("catalog-format")
    kinds = set()
    for line in lines[1:]:
        if line.strip() == "];" and kinds:
            return kinds
        match = re.match(r"""\s*\{(?:"kind"|kind):['"]([a-z0-9_]+)['"],""", line)
        if not match or line.count("{") != 1 or match[1] in kinds:
            raise Invalid("catalog-row")
        kinds.add(match[1])
    raise Invalid("catalog-end")


def unique_keys(pairs):
    result = dict(pairs)
    if len(result) != len(pairs):
        raise Invalid("duplicate-key")
    return result


def fields(obj, required, optional=()):
    if not isinstance(obj, dict) or not required <= obj.keys() or obj.keys() - required - set(optional):
        raise Invalid("fields")


def identifier(value):
    if not isinstance(value, str) or not ID.fullmatch(value):
        raise Invalid("id")
    return value


def label(value):
    if not isinstance(value, str) or not value.strip() or not value.isprintable():
        raise Invalid("label")


def file_in(folder, name, ext="qml"):
    if not isinstance(name, str) or not re.fullmatch(r"(?:[A-Za-z0-9_-]+/)*[A-Za-z0-9_-]+\." + ext, name):
        raise Invalid("path")
    path = folder
    for part in name.split("/"):
        path = path / part
        if path.is_symlink():
            raise Invalid("symlink")
    if not path.is_file():
        raise Invalid("missing-view")


def icon_file(folder, name):
    if not isinstance(name, str) or not re.fullmatch(r"(?:[A-Za-z0-9_-]+/)*[A-Za-z0-9_-]+\.(?:svg|png)", name):
        raise Invalid("icon-path")
    base = ROOT if name.startswith("studio/icons/") else folder
    path = base
    for part in name.split("/"):
        path = path / part
        if path.is_symlink():
            raise Invalid("symlink")
    if not path.is_file():
        raise Invalid("missing-icon")


def action_contribution(folder, plugin_id, item):
    fields(item, {"id", "name", "category"},
           {"description", "icon", "targets", "handler", "params", "settingsView", "serviceCommand"})
    if not isinstance(item["id"], str) or not ACTION_ID.fullmatch(item["id"]):
        raise Invalid("action-id")
    if not item["id"].startswith(plugin_id + "."):
        raise Invalid("action-prefix")
    label(item["name"])
    label(item["category"])
    if "description" in item:
        label(item["description"])
    if "icon" in item:
        icon_file(folder, item["icon"])
    targets = item.setdefault("targets", ["streamdeck"])
    if not isinstance(targets, list) or not targets or any(not isinstance(t, str) or t not in ACTION_TARGETS for t in targets):
        raise Invalid("action-targets")
    if len(set(targets)) != len(targets):
        raise Invalid("duplicate-targets")
    if "handler" in item:
        file_in(folder, item["handler"], ext="py")
    if "settingsView" in item:
        file_in(folder, item["settingsView"], ext="qml")
    if "serviceCommand" in item:
        if not isinstance(item["serviceCommand"], str) or item["serviceCommand"] not in SERVICE_COMMANDS:
            raise Invalid("service-command")
    if "handler" not in item and "serviceCommand" not in item:
        raise Invalid("action-executor")
    params = item.setdefault("params", [])
    if not isinstance(params, list):
        raise Invalid("action-params")
    seen_keys = set()
    for p in params:
        fields(p, {"key", "type", "label"},
               {"required", "default", "min", "max", "options", "placeholder", "source"})
        if not isinstance(p["key"], str) or not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]{0,47}", p["key"]):
            raise Invalid("param-key")
        if p["key"] in seen_keys:
            raise Invalid("duplicate-param")
        seen_keys.add(p["key"])
        if not isinstance(p["type"], str) or p["type"] not in PARAM_TYPES:
            raise Invalid("param-type")
        label(p["label"])
        if "required" in p and type(p["required"]) is not bool:
            raise Invalid("param-required")
        if "source" in p and (not isinstance(p["source"], str) or p["source"] not in PARAM_SOURCES):
            raise Invalid("param-source")
        if "options" in p and (not isinstance(p["options"], list) or any(not isinstance(o, str) or not o.strip() for o in p["options"])):
            raise Invalid("param-options")
        if "placeholder" in p and not isinstance(p["placeholder"], str):
            raise Invalid("param-placeholder")


def contribution(folder, item, widget):
    if widget:
        fields(item, {"kind", "name", "category", "view", "w", "h", "mw", "mh"},
               {"settings", "preview", "single"})
        identifier(item["kind"])
        label(item["name"])
        label(item["category"])
        if type(item.get("single", False)) is not bool:
            raise Invalid("single")
        for axis, limit in (("w", 64), ("h", 18)):
            size, minimum = item[axis], item["m" + axis]
            if type(size) is not int or type(minimum) is not int or not 1 <= minimum <= size <= limit:
                raise Invalid("dimensions")
    else:
        fields(item, {"id", "title", "view", "order"})
        identifier(item["id"])
        label(item["title"])
        if type(item["order"]) is not int or not 0 <= item["order"] <= 2147483647:
            raise Invalid("order")
    for key in ("view", "preview", "settings"):
        if key in item:
            file_in(folder, item[key])


def manifest(folder):
    identifier(folder.name)
    path = folder / "plugin.json"
    if folder.is_symlink() or path.is_symlink():
        raise Invalid("symlink")
    if not path.is_file():
        raise Invalid("missing-manifest")
    data = json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique_keys)
    fields(data, {"id", "name", "version", "apiVersion"},
           {"dependencies", "services", "widgets", "studioTabs", "actions"})
    if identifier(data["id"]) != folder.name:
        raise Invalid("folder-id")
    label(data["name"])
    if type(data["apiVersion"]) is not int or data["apiVersion"] != API:
        raise Invalid("apiVersion")
    if not isinstance(data["version"], str) or not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", data["version"]):
        raise Invalid("version")
    for key in ("dependencies", "services", "widgets", "studioTabs", "actions"):
        if not isinstance(data.setdefault(key, []), list):
            raise Invalid(key)
    for dep in data["dependencies"]:
        identifier(dep)
    if any(not isinstance(s, str) or s not in SERVICES for s in data["services"]):
        raise Invalid("service")
    for key in ("dependencies", "services"):
        if len(set(data[key])) != len(data[key]):
            raise Invalid("duplicate-" + key)
        data[key].sort()
    if not data["widgets"] and not data["studioTabs"] and not data["actions"]:
        raise Invalid("empty")
    for widget in data["widgets"]:
        contribution(folder, widget, True)
    for tab in data["studioTabs"]:
        contribution(folder, tab, False)
    seen_actions = set()
    for act in data["actions"]:
        action_contribution(folder, data["id"], act)
        if act["id"] in seen_actions:
            raise Invalid("duplicate-action")
        seen_actions.add(act["id"])
    data["widgets"].sort(key=lambda w: w["kind"])
    data["studioTabs"].sort(key=lambda t: (t["order"], t["id"]))
    data["actions"].sort(key=lambda a: a["id"])
    return data


def user_plugins_dir():
    override = os.environ.get("EDGE_USER_PLUGINS_DIR", "").strip()
    if override:
        return Path(override).expanduser()
    xdg = os.environ.get("XDG_DATA_HOME", "").strip()
    base = Path(xdg).expanduser() if xdg else (Path.home() / ".local" / "share")
    return base / "edge-deck-studio" / "plugins"


def discover(root, extra_roots=None):
    """Return accepted plugins in dependency order and stable per-folder errors."""
    kinds = native_kinds()
    if root.is_symlink() or (root.exists() and not root.is_dir()):
        raise Invalid("plugins-root")
    candidates, errors = {}, {}
    owners = defaultdict(list)

    def _scan_root(scan_dir, is_user):
        if scan_dir.is_symlink() or not scan_dir.is_dir():
            return
        for folder in sorted(scan_dir.iterdir()):
            if not folder.is_symlink() and not folder.is_dir():
                continue
            key_name = folder.name
            if is_user and (key_name in candidates or key_name in errors):
                errors.setdefault("user:" + key_name, "collision-plugin:" + key_name)
                continue
            try:
                data = manifest(folder)
            except Invalid as exc:
                errors[("user:" + key_name) if is_user else key_name] = str(exc)
                continue
            except (ValueError, RecursionError, OSError):
                errors[("user:" + key_name) if is_user else key_name] = "unreadable-manifest-or-file"
                continue
            if is_user:
                data["source"] = "user"
                data["rootPath"] = str(folder.resolve())
            candidates[key_name] = data
            for widget in data["widgets"]:
                owners["kind", widget["kind"]].append(key_name)
            for tab in data["studioTabs"]:
                owners["tab", tab["id"]].append(key_name)
            for act in data["actions"]:
                owners["action", act["id"]].append(key_name)

    _scan_root(root, False)
    if extra_roots:
        for extra in extra_roots:
            if extra is not None:
                _scan_root(Path(extra), True)

    for (space, key), names in sorted(owners.items()):
        reserved = kinds if space == "kind" else (TABS if space == "tab" else NATIVE_ACTIONS)
        if len(names) > 1 or key in reserved:
            for name in names:
                errors.setdefault(name, "collision-" + space + ":" + key)

    pending = {key: value for key, value in candidates.items() if key not in errors}
    accepted = []
    while pending:
        before = len(pending)
        for name, plugin in list(pending.items()):
            deps = plugin["dependencies"]
            missing = next((d for d in deps if d not in candidates or d in errors), None)
            if missing:
                errors[name] = "dependency:" + missing
            elif any(d in pending for d in deps):
                continue
            else:
                accepted.append(plugin)
            del pending[name]
        if len(pending) == before:
            errors.update(dict.fromkeys(pending, "cycle-or-dependent"))
            break
    return {"apiVersion": API, "plugins": accepted, "errors": dict(sorted(errors.items()))}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Discover EdgeDeck plugins passively (M01/M07).")
    parser.add_argument("--include-user", action="store_true", help="Also scan ~/.local/share/edge-deck-studio/plugins")
    cli_args = parser.parse_args()
    include_user = cli_args.include_user or os.environ.get("EDGE_USER_PLUGINS") == "1"
    extra = [user_plugins_dir()] if include_user else None
    try:
        registry = discover(ROOT / "plugins", extra_roots=extra)
    except (OSError, Invalid, UnicodeError) as exc:
        print(str(exc) if isinstance(exc, Invalid) else "registry-read-error", file=sys.stderr)
        sys.exit(2)
    print(json.dumps(registry, sort_keys=True, indent=2))
    sys.exit(int(bool(registry["errors"])))
