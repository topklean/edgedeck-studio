"""Transactional copy/move engine for transferring elements between EdgeDeck Studio profiles.

Supports:
- Complete pages (with widgets, M04 pluginSettings and page icon)
- Individual widgets (placed on a target page, keeping position if free or auto-placing)
- Twitch accounts (with affiliated favorites-<uid>.json, preserving chmod 600)
- OBS WebSocket config (obs.json, preserving chmod 600)
- Managed music playlists (.m3u8/.m3u/.pls/.xspf + playlist-orders.json)
- Global appearance & settings (copy only: themeIndex + globalSettings)

Never emits OAuth tokens, client secrets or OBS passwords.
"""

from __future__ import annotations

import copy
import json
import os
from pathlib import Path
import time

try:
    from i18n import tr
except ImportError:
    from backend.i18n import tr

SINGLE_KINDS = {"favorites", "twitch"}
BACKDROP_KINDS = {"group_frame"}
PLAYLIST_EXTS = {".m3u", ".m3u8", ".pls", ".xspf"}
COLS = 64
ROWS = 18
MAX_PAGES = 32
MAX_WIDGETS = 128


def _read_json(path: Path, default):
    if not path.is_file():
        return copy.deepcopy(default)
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        return data
    except (OSError, ValueError):
        return copy.deepcopy(default)


def _count_playlist_tracks(path: Path) -> int:
    try:
        lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    except OSError:
        return 0
    ext = path.suffix.lower()
    if ext in (".m3u", ".m3u8"):
        return sum(1 for ln in lines if ln.strip() and not ln.strip().startswith("#"))
    if ext == ".pls":
        return sum(1 for ln in lines if ln.strip().lower().startswith("file"))
    if ext == ".xspf":
        return sum(1 for ln in lines if "<location>" in ln.lower())
    return 0


def _overlaps(a: dict, b: dict) -> bool:
    return (
        a["gx"] < b["gx"] + b["gw"]
        and b["gx"] < a["gx"] + a["gw"]
        and a["gy"] < b["gy"] + b["gh"]
        and b["gy"] < a["gy"] + a["gh"]
    )


def _fits(rect: dict, page_widgets: list[dict], kind: str, cols: int = COLS, rows: int = ROWS) -> bool:
    gx, gy, gw, gh = rect["gx"], rect["gy"], rect["gw"], rect["gh"]
    if gx < 0 or gy < 0 or gw <= 0 or gh <= 0 or gx + gw > cols or gy + gh > rows:
        return False
    is_bg = kind in BACKDROP_KINDS
    for other in page_widgets:
        if (other.get("kind") in BACKDROP_KINDS) != is_bg:
            continue
        if _overlaps(rect, other):
            return False
    return True


def _find_free(gw: float, gh: float, page_widgets: list[dict], kind: str, cols: int = COLS, rows: int = ROWS) -> dict | None:
    w = max(1, min(cols, int(round(gw))))
    h = max(1, min(rows, int(round(gh))))
    for y in range(0, rows - h + 1):
        for x in range(0, cols - w + 1):
            rect = {"gx": x, "gy": y, "gw": w, "gh": h}
            if _fits(rect, page_widgets, kind, cols, rows):
                return rect
    return None


def _fresh_id(prefix: str, existing: set[str], counter: list[int]) -> str:
    stamp = int(time.time() * 1000)
    while True:
        counter[0] += 1
        cand = f"{prefix}-{stamp}-{counter[0]}"
        if cand not in existing:
            existing.add(cand)
            return cand


def inspect_profile(pdir: Path, pid: str, name: str) -> dict:
    """Return non-secret transferable inventory of a profile."""
    dash = _read_json(pdir / "dashboard.json", {"schemaVersion": 1, "themeIndex": 0, "globalSettings": {}, "pages": [], "widgets": []})
    raw_pages = dash.get("pages") if isinstance(dash.get("pages"), list) else []
    raw_widgets = dash.get("widgets") if isinstance(dash.get("widgets"), list) else []

    page_name_by_id = {}
    widget_counts: dict[str, int] = {}
    for w in raw_widgets:
        if isinstance(w, dict) and isinstance(w.get("pid"), str):
            widget_counts[w["pid"]] = widget_counts.get(w["pid"], 0) + 1

    pages_out = []
    for p in raw_pages:
        if not isinstance(p, dict) or not isinstance(p.get("pid"), str):
            continue
        ppid = p["pid"]
        pname = str(p.get("name") or "Page")
        page_name_by_id[ppid] = pname
        pages_out.append({
            "pid": ppid,
            "name": pname,
            "icon": str(p.get("icon") or ""),
            "widgetCount": widget_counts.get(ppid, 0),
        })

    widgets_out = []
    for w in raw_widgets:
        if not isinstance(w, dict) or not isinstance(w.get("wid"), str):
            continue
        wpid = str(w.get("pid") or "")
        widgets_out.append({
            "wid": w["wid"],
            "pid": wpid,
            "pageName": page_name_by_id.get(wpid, wpid),
            "kind": str(w.get("kind") or ""),
            "label": str(w.get("label") or ""),
            "gx": w.get("gx", 0),
            "gy": w.get("gy", 0),
            "gw": w.get("gw", 1),
            "gh": w.get("gh", 1),
            "single": str(w.get("kind") or "") in SINGLE_KINDS,
        })

    acct_dir = pdir / "accounts"
    twitch_accounts = []
    ta = _read_json(acct_dir / "twitch-accounts.json", {})
    if isinstance(ta, dict) and isinstance(ta.get("accounts"), dict):
        order = ta.get("order") if isinstance(ta.get("order"), list) else list(ta["accounts"].keys())
        for uid in order:
            entry = ta["accounts"].get(uid)
            if not isinstance(entry, dict):
                continue
            fav_file = acct_dir / f"favorites-{uid}.json"
            fav_count = 0
            if fav_file.is_file():
                fav_data = _read_json(fav_file, {})
                if isinstance(fav_data, dict) and isinstance(fav_data.get("channels"), list):
                    fav_count = len(fav_data["channels"])
                elif isinstance(fav_data, list):
                    fav_count = len(fav_data)
            twitch_accounts.append({
                "user_id": str(uid),
                "login": str(entry.get("login") or uid),
                "hasFavorites": fav_file.is_file(),
                "favoriteCount": fav_count,
            })

    obs_raw = _read_json(acct_dir / "obs.json", {})
    obs_info = {
        "configured": isinstance(obs_raw, dict) and bool(obs_raw.get("host")),
        "host": str(obs_raw.get("host") or "") if isinstance(obs_raw, dict) else "",
        "port": int(obs_raw.get("port") or 4455) if isinstance(obs_raw, dict) and str(obs_raw.get("port", "")).isdigit() else 4455,
    }

    playlists_out = []
    pl_dir = pdir / "playlists"
    if pl_dir.is_dir():
        for item in sorted(pl_dir.iterdir(), key=lambda p: p.name.lower()):
            if item.is_symlink() or not item.is_file() or item.suffix.lower() not in PLAYLIST_EXTS:
                continue
            playlists_out.append({
                "filename": item.name,
                "name": item.stem,
                "trackCount": _count_playlist_tracks(item),
            })

    gs = dash.get("globalSettings") if isinstance(dash.get("globalSettings"), dict) else {}
    settings_info = {
        "themeIndex": int(dash.get("themeIndex", 0)) if isinstance(dash.get("themeIndex"), int) else 0,
        "pageIconTheme": str(gs.get("pageIconTheme") or "builtin"),
        "buttonShape": str(gs.get("buttonShape") or "original"),
        "widgetShape": str(gs.get("widgetShape") or "original"),
    }

    return {
        "id": pid,
        "name": name,
        "pages": pages_out,
        "widgets": widgets_out,
        "twitchAccounts": twitch_accounts,
        "obs": obs_info,
        "playlists": playlists_out,
        "settings": settings_info,
    }


def _unique_playlist_filename(dest_dir: Path, filename: str) -> str:
    safe_name = Path(filename).name
    if not (dest_dir / safe_name).exists():
        return safe_name
    stem = Path(safe_name).stem
    ext = Path(safe_name).suffix
    n = 2
    while (dest_dir / f"{stem}-{n}{ext}").exists():
        n += 1
    return f"{stem}-{n}{ext}"


def transfer_elements(
    src_dir: Path,
    dst_dir: Path,
    spec: dict,
    write_json_atomic,
    copy_file_atomic,
) -> dict:
    """Execute copy/move of selected elements from src_dir to dst_dir atomically."""
    mode = "move" if str(spec.get("mode", "copy")).strip().lower() == "move" else "copy"
    req_pages = [str(x) for x in (spec.get("pages") or []) if isinstance(x, str) and x]
    req_widgets = [str(x) for x in (spec.get("widgets") or []) if isinstance(x, str) and x]
    target_page_id = str(spec.get("targetPageId") or "")
    req_twitch = [str(x) for x in (spec.get("twitchAccounts") or []) if isinstance(x, str) and x]
    include_obs = bool(spec.get("includeObs", False))
    req_playlists = [Path(str(x)).name for x in (spec.get("playlists") or []) if isinstance(x, str) and x]
    copy_settings = bool(spec.get("copySettings", False))

    warnings: list[str] = []
    counts = {"pages": 0, "widgets": 0, "twitchAccounts": 0, "obs": 0, "playlists": 0, "settings": 0}
    layout_changed_src = False
    layout_changed_dst = False
    accounts_changed = False
    playlists_changed = False

    # 1. Dashboard transfers (pages, widgets, global settings)
    need_dash = bool(req_pages or req_widgets or copy_settings)
    if need_dash:
        src_dash = _read_json(src_dir / "dashboard.json", None)
        dst_dash = _read_json(dst_dir / "dashboard.json", None)
        if not isinstance(src_dash, dict) or not isinstance(dst_dash, dict):
            return {"ok": False, "message": tr("backend.transfer.dashboardReadFailed", "Impossible de lire dashboard.json sur le profil source ou destination.")}

        src_pages = list(src_dash.get("pages") or [])
        src_widgets = list(src_dash.get("widgets") or [])
        dst_pages = list(dst_dash.get("pages") or [])
        dst_widgets = list(dst_dash.get("widgets") or [])

        dst_page_ids = {p.get("pid") for p in dst_pages if isinstance(p, dict) and p.get("pid")}
        dst_widget_ids = {w.get("wid") for w in dst_widgets if isinstance(w, dict) and w.get("wid")}
        dst_single_kinds = {w.get("kind") for w in dst_widgets if isinstance(w, dict) and w.get("kind") in SINGLE_KINDS}
        id_counter = [0]

        transferred_page_pids: set[str] = set()
        transferred_widget_wids: set[str] = set()
        page_by_pid = {p.get("pid"): p for p in src_pages if isinstance(p, dict) and p.get("pid")}

        # 1a. Complete pages
        if req_pages:
            valid_req_pages = [pid for pid in req_pages if pid in page_by_pid]
            if mode == "move" and len(valid_req_pages) >= len(src_pages):
                warnings.append(tr("backend.transfer.cannotMoveLastPage", "La dernière page du profil source ne peut pas être déplacée (au moins 1 page requise)."))
                valid_req_pages = valid_req_pages[: max(0, len(src_pages) - 1)]

            for spid in valid_req_pages:
                if len(dst_pages) >= MAX_PAGES:
                    warnings.append(tr("backend.transfer.maxPagesReached", f"Limite de {MAX_PAGES} pages atteinte dans le profil destination.", max=MAX_PAGES))
                    break
                spage = page_by_pid[spid]
                page_widgets = [w for w in src_widgets if isinstance(w, dict) and w.get("pid") == spid]

                eligible_widgets = []
                skipped_single = 0
                for w in page_widgets:
                    kind = w.get("kind")
                    if kind in SINGLE_KINDS and kind in dst_single_kinds:
                        skipped_single += 1
                        continue
                    eligible_widgets.append(w)

                if len(dst_widgets) + len(eligible_widgets) > MAX_WIDGETS:
                    warnings.append(tr("backend.transfer.pageSkippedMaxWidgets", f"Page « {spage.get('name', spid)} » ignorée : limite de {MAX_WIDGETS} widgets dépassée.", name=spage.get("name", spid), max=MAX_WIDGETS))
                    continue

                new_pid = _fresh_id("page", dst_page_ids, id_counter)
                new_page = copy.deepcopy(spage)
                new_page["pid"] = new_pid
                dst_pages.append(new_page)

                for w in eligible_widgets:
                    new_w = copy.deepcopy(w)
                    new_w["wid"] = _fresh_id("widget", dst_widget_ids, id_counter)
                    new_w["pid"] = new_pid
                    dst_widgets.append(new_w)
                    if new_w.get("kind") in SINGLE_KINDS:
                        dst_single_kinds.add(new_w.get("kind"))

                if skipped_single > 0:
                    warnings.append(tr("backend.transfer.pageSkippedSingles", f"Page « {spage.get('name', spid)} » : {skipped_single} module(s) unique(s) déjà présent(s) ignoré(s).", name=spage.get("name", spid), count=skipped_single))

                transferred_page_pids.add(spid)
                counts["pages"] += 1
                layout_changed_dst = True

            if mode == "move" and transferred_page_pids:
                src_pages = [p for p in src_pages if p.get("pid") not in transferred_page_pids]
                src_widgets = [w for w in src_widgets if w.get("pid") not in transferred_page_pids]
                if src_dash.get("currentPage") in transferred_page_pids and src_pages:
                    src_dash["currentPage"] = src_pages[0]["pid"]
                layout_changed_src = True

        # 1b. Individual widgets (skip those already transferred via their parent page)
        if req_widgets:
            if not dst_pages:
                warnings.append(tr("backend.transfer.noTargetPage", "Aucune page disponible dans le profil destination pour recevoir les widgets."))
            else:
                dest_pid = target_page_id if target_page_id in dst_page_ids else dst_pages[0]["pid"]
                dest_page_widgets = [w for w in dst_widgets if isinstance(w, dict) and w.get("pid") == dest_pid]
                src_widget_map = {w.get("wid"): w for w in src_widgets if isinstance(w, dict) and w.get("wid")}

                for swid in req_widgets:
                    sw = src_widget_map.get(swid)
                    if not sw or sw.get("pid") in transferred_page_pids:
                        continue
                    kind = str(sw.get("kind") or "")
                    if len(dst_widgets) >= MAX_WIDGETS:
                        warnings.append(tr("backend.transfer.maxWidgetsReached", f"Limite de {MAX_WIDGETS} widgets atteinte dans le profil destination.", max=MAX_WIDGETS))
                        break
                    if kind in SINGLE_KINDS and kind in dst_single_kinds:
                        wname = sw.get("label") or kind
                        warnings.append(tr("backend.transfer.singleWidgetExists", f"Widget unique « {wname} » déjà présent dans le profil destination.", name=wname))
                        continue

                    dst_cols = dst_dash.get("canvasCols") if isinstance(dst_dash.get("canvasCols"), int) and 12 <= dst_dash.get("canvasCols") <= 256 else COLS
                    dst_rows = dst_dash.get("canvasRows") if isinstance(dst_dash.get("canvasRows"), int) and 12 <= dst_dash.get("canvasRows") <= 256 else ROWS
                    desired = {"gx": sw.get("gx", 0), "gy": sw.get("gy", 0), "gw": sw.get("gw", 1), "gh": sw.get("gh", 1)}
                    slot = desired if _fits(desired, dest_page_widgets, kind, dst_cols, dst_rows) else _find_free(desired["gw"], desired["gh"], dest_page_widgets, kind, dst_cols, dst_rows)
                    if slot is None:
                        wname = sw.get("label") or kind
                        warnings.append(tr("backend.transfer.noSpaceOnPage", f"Pas assez de place sur la page cible pour « {wname} ».", name=wname))
                        continue

                    new_w = copy.deepcopy(sw)
                    new_w["wid"] = _fresh_id("widget", dst_widget_ids, id_counter)
                    new_w["pid"] = dest_pid
                    new_w["gx"] = slot["gx"]
                    new_w["gy"] = slot["gy"]
                    new_w["gw"] = slot["gw"]
                    new_w["gh"] = slot["gh"]
                    dst_widgets.append(new_w)
                    dest_page_widgets.append(new_w)
                    if kind in SINGLE_KINDS:
                        dst_single_kinds.add(kind)
                    transferred_widget_wids.add(swid)
                    counts["widgets"] += 1
                    layout_changed_dst = True

                if mode == "move" and transferred_widget_wids:
                    src_widgets = [w for w in src_widgets if w.get("wid") not in transferred_widget_wids]
                    layout_changed_src = True

        # 1c. Global settings & appearance (always copy only)
        if copy_settings:
            dst_dash["themeIndex"] = src_dash.get("themeIndex", 0)
            if isinstance(src_dash.get("globalSettings"), dict):
                dst_dash["globalSettings"] = copy.deepcopy(src_dash["globalSettings"])
            counts["settings"] = 1
            layout_changed_dst = True

        if layout_changed_dst:
            dst_dash["pages"] = dst_pages
            dst_dash["widgets"] = dst_widgets
            write_json_atomic(dst_dir / "dashboard.json", dst_dash)
        if layout_changed_src:
            src_dash["pages"] = src_pages
            src_dash["widgets"] = src_widgets
            write_json_atomic(src_dir / "dashboard.json", src_dash)

    # 2. Twitch accounts + affiliated favorites (chmod 700 / 600)
    if req_twitch:
        src_acct = src_dir / "accounts"
        dst_acct = dst_dir / "accounts"
        dst_acct.mkdir(mode=0o700, parents=True, exist_ok=True)
        try:
            os.chmod(dst_acct, 0o700)
        except OSError:
            pass

        src_ta = _read_json(src_acct / "twitch-accounts.json", {})
        dst_ta = _read_json(dst_acct / "twitch-accounts.json", {"order": [], "accounts": {}})
        if not isinstance(dst_ta, dict):
            dst_ta = {"order": [], "accounts": {}}
        if not isinstance(dst_ta.get("accounts"), dict):
            dst_ta["accounts"] = {}
        if not isinstance(dst_ta.get("order"), list):
            dst_ta["order"] = list(dst_ta["accounts"].keys())

        src_accounts_map = src_ta.get("accounts") if isinstance(src_ta, dict) and isinstance(src_ta.get("accounts"), dict) else {}
        moved_uids = []
        for uid in req_twitch:
            if uid not in src_accounts_map:
                continue
            dst_ta["accounts"][uid] = copy.deepcopy(src_accounts_map[uid])
            if uid not in dst_ta["order"]:
                dst_ta["order"].append(uid)
            fav_name = f"favorites-{uid}.json"
            if (src_acct / fav_name).is_file():
                copy_file_atomic(src_acct / fav_name, dst_acct / fav_name, mode=0o600)
            counts["twitchAccounts"] += 1
            moved_uids.append(uid)

        if counts["twitchAccounts"] > 0:
            write_json_atomic(dst_acct / "twitch-accounts.json", dst_ta, mode=0o600)
            if (src_acct / "twitch.json").is_file() and not (dst_acct / "twitch.json").is_file():
                copy_file_atomic(src_acct / "twitch.json", dst_acct / "twitch.json", mode=0o600)
            accounts_changed = True

            if mode == "move" and moved_uids:
                for uid in moved_uids:
                    src_accounts_map.pop(uid, None)
                    fav_path = src_acct / f"favorites-{uid}.json"
                    if fav_path.is_file():
                        try:
                            fav_path.unlink()
                        except OSError:
                            pass
                if isinstance(src_ta.get("order"), list):
                    src_ta["order"] = [u for u in src_ta["order"] if u not in moved_uids]
                write_json_atomic(src_acct / "twitch-accounts.json", src_ta, mode=0o600)

    # 3. OBS config (chmod 600)
    if include_obs:
        src_obs = src_dir / "accounts" / "obs.json"
        if src_obs.is_file():
            dst_acct = dst_dir / "accounts"
            dst_acct.mkdir(mode=0o700, parents=True, exist_ok=True)
            try:
                os.chmod(dst_acct, 0o700)
            except OSError:
                pass
            copy_file_atomic(src_obs, dst_acct / "obs.json", mode=0o600)
            counts["obs"] = 1
            accounts_changed = True
            if mode == "move":
                try:
                    src_obs.unlink()
                except OSError:
                    pass
        else:
            warnings.append(tr("backend.transfer.noObsInSource", "Aucune configuration OBS trouvée dans le profil source."))

    # 4. Managed music playlists + track orders
    if req_playlists:
        src_pl_dir = src_dir / "playlists"
        dst_pl_dir = dst_dir / "playlists"
        src_orders = _read_json(src_dir / "playlist-orders.json", {})
        dst_orders = _read_json(dst_dir / "playlist-orders.json", {})
        if not isinstance(src_orders, dict):
            src_orders = {}
        if not isinstance(dst_orders, dict):
            dst_orders = {}
        orders_src_dirty = False
        orders_dst_dirty = False

        for fname in req_playlists:
            src_file = src_pl_dir / fname
            if not src_file.is_file() or src_file.is_symlink() or src_file.suffix.lower() not in PLAYLIST_EXTS:
                continue
            dst_pl_dir.mkdir(parents=True, exist_ok=True)
            dst_name = _unique_playlist_filename(dst_pl_dir, fname)
            copy_file_atomic(src_file, dst_pl_dir / dst_name)
            counts["playlists"] += 1
            playlists_changed = True

            # Preserve track order entry if present under managed key
            old_key = f"managed:{fname}"
            new_key = f"managed:{dst_name}"
            for candidate_key in (old_key, fname, src_file.stem):
                if candidate_key in src_orders:
                    target_key = new_key if candidate_key == old_key else (dst_name if candidate_key == fname else Path(dst_name).stem)
                    dst_orders[target_key] = copy.deepcopy(src_orders[candidate_key])
                    orders_dst_dirty = True
                    if mode == "move":
                        src_orders.pop(candidate_key, None)
                        orders_src_dirty = True

            if mode == "move":
                try:
                    src_file.unlink()
                except OSError:
                    pass

        if orders_dst_dirty:
            write_json_atomic(dst_dir / "playlist-orders.json", dst_orders)
        if orders_src_dirty:
            write_json_atomic(src_dir / "playlist-orders.json", src_orders)

    total = sum(counts.values())
    verb = tr("backend.transfer.verbMoved", "déplacé(s)") if mode == "move" else tr("backend.transfer.verbCopied", "copié(s)")
    parts = []
    if counts["pages"]:
        parts.append(tr("backend.transfer.partPages", f"{counts['pages']} page(s)", count=counts["pages"]))
    if counts["widgets"]:
        parts.append(tr("backend.transfer.partWidgets", f"{counts['widgets']} widget(s)", count=counts["widgets"]))
    if counts["twitchAccounts"]:
        parts.append(tr("backend.transfer.partTwitch", f"{counts['twitchAccounts']} compte(s) Twitch", count=counts["twitchAccounts"]))
    if counts["obs"]:
        parts.append(tr("backend.transfer.partObs", "OBS"))
    if counts["playlists"]:
        parts.append(tr("backend.transfer.partPlaylists", f"{counts['playlists']} playlist(s)", count=counts["playlists"]))
    if counts["settings"]:
        parts.append(tr("backend.transfer.partSettings", "réglages globaux"))

    if total > 0:
        msg = tr("backend.transfer.summary", f"{', '.join(parts)} {verb}.", items=", ".join(parts), verb=verb)
        if warnings:
            msg += tr("backend.transfer.warningsSuffix", f" ({len(warnings)} avertissement(s))", count=len(warnings))
    else:
        msg = warnings[0] if warnings else tr("backend.transfer.nothingSelected", "Aucun élément sélectionné à transférer.")

    return {
        "ok": total > 0,
        "mode": mode,
        "counts": counts,
        "warnings": warnings,
        "layoutChanged": layout_changed_src or layout_changed_dst,
        "accountsChanged": accounts_changed,
        "playlistsChanged": playlists_changed,
        "message": msg,
    }
