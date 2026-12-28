#!/usr/bin/env python3
"""Manage installable, previewable and locally imported page icon themes for EdgeDeck Studio.

All commands emit a single JSON object on stdout for deterministic QML Process parsing.
"""

from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
import zipfile

try:
    from i18n import tr
except ImportError:
    from backend.i18n import tr

APP_DIR_NAME = "edgedeck-studio"
CATALOG_PATH = Path(__file__).resolve().parent / "icon_theme_catalog.json"
REPO_ROOT = Path(__file__).resolve().parent.parent
MAX_SVG_BYTES = 512 * 1024
MAX_IMPORT_ICONS = 128
ALLOWED_HOSTS = {"openclipart.org", "www.openclipart.org"}
SAFE_ID_RE = re.compile(r"^[a-z0-9][a-z0-9_-]{0,63}$")
USER_AGENT = "EdgeDeckStudio/1.0 (+https://github.com/topklean/edgedeck-studio)"


def default_data_dir() -> Path:
    override = os.environ.get("EDGEDECK_ICON_THEMES_DIR", "").strip()
    if override:
        return Path(override).expanduser()
    xdg = os.environ.get("XDG_DATA_HOME", "").strip()
    base = Path(xdg).expanduser() if xdg else (Path.home() / ".local" / "share")
    return base / APP_DIR_NAME / "icon-themes"


def default_cache_dir() -> Path:
    override = os.environ.get("EDGEDECK_ICON_PREVIEWS_DIR", "").strip()
    if override:
        return Path(override).expanduser()
    xdg = os.environ.get("XDG_CACHE_HOME", "").strip()
    base = Path(xdg).expanduser() if xdg else (Path.home() / ".cache")
    return base / APP_DIR_NAME / "icon-theme-previews"


def sanitize_key(raw: str) -> str:
    text = re.sub(r"[^a-z0-9_-]+", "-", str(raw or "").strip().lower())
    text = re.sub(r"-{2,}", "-", text).strip("-_")
    if not text:
        return ""
    if not text[0].isalnum():
        text = "i-" + text
    text = text[:64]
    return text if SAFE_ID_RE.match(text) else ""


def validate_svg_bytes(data: bytes) -> tuple[bool, str]:
    if not data or len(data) < 24:
        return False, tr("backend.iconThemes.svgEmptyOrShort", "Fichier SVG vide ou trop court")
    if len(data) > MAX_SVG_BYTES:
        return False, tr("backend.iconThemes.svgTooLarge", f"SVG trop volumineux (> {MAX_SVG_BYTES // 1024} Ko)", maxKb=MAX_SVG_BYTES // 1024)
    try:
        text = data.decode("utf-8")
    except UnicodeDecodeError:
        text = data.decode("utf-8", errors="replace")
    lower = text.lower()
    if "<!entity" in lower:
        return False, tr("backend.iconThemes.svgEntityRefused", "Déclaration XML ENTITY refusée")
    # Reject DOCTYPE with internal subset ([...]) which could declare entities; standard W3C SVG DOCTYPE without subset is safe.
    if re.search(r"<!doctype[^>]*\[", lower):
        return False, tr("backend.iconThemes.svgDoctypeSubsetRefused", "DOCTYPE avec sous-ensemble interne refusé")
    if "<script" in lower or "<foreignobject" in lower or "javascript:" in lower or "data:text/html" in lower:
        return False, tr("backend.iconThemes.svgActiveContent", "Contenu actif interdit dans le SVG")
    try:
        root = ET.fromstring(data)
    except ET.ParseError:
        return False, tr("backend.iconThemes.svgInvalidXml", "XML SVG invalide")
    root_tag = root.tag.split("}")[-1].lower()
    if root_tag != "svg":
        return False, tr("backend.iconThemes.svgNotSvgRoot", "Balise racine non SVG")
    for elem in root.iter():
        elem_ns = elem.tag.split("}")[0][1:] if "}" in elem.tag else ""
        tag = elem.tag.split("}")[-1].lower()
        if tag in ("script", "foreignobject"):
            return False, tr("backend.iconThemes.svgForbiddenElement", f"Élément interdit <{tag}>", tag=tag)
        is_svg_elem = (not elem_ns) or ("w3.org/2000/svg" in elem_ns)
        for attr_name, attr_val in elem.attrib.items():
            has_ns = "}" in attr_name
            clean_attr = attr_name.split("}")[-1].lower()
            val_low = str(attr_val or "").strip().lower()
            if is_svg_elem and not has_ns and re.match(r"^on[a-z]+$", clean_attr):
                return False, tr("backend.iconThemes.svgForbiddenEventAttr", f"Attribut événementiel interdit ({clean_attr})", attr=clean_attr)
            if "javascript:" in val_low or "data:text/html" in val_low:
                return False, tr("backend.iconThemes.svgForbiddenUri", f"URI interdite dans {clean_attr}", attr=clean_attr)
    return True, ""


def write_bytes_atomic(dest: Path, data: bytes) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=".tmp-", dir=str(dest.parent))
    try:
        with os.fdopen(fd, "wb") as handle:
            handle.write(data)
            handle.flush()
            os.fsync(handle.fileno())
        os.replace(tmp_name, dest)
    except Exception:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise


def load_catalog() -> dict:
    with CATALOG_PATH.open("r", encoding="utf-8") as handle:
        return json.load(handle)


def validate_remote_url(url: str) -> bool:
    parsed = urllib.parse.urlparse(str(url or "").strip())
    if parsed.scheme != "https":
        return False
    host = (parsed.hostname or "").lower()
    return host in ALLOWED_HOSTS


def fetch_svg_url(url: str, timeout: float = 12.0) -> tuple[bytes | None, str]:
    if not validate_remote_url(url):
        return None, tr("backend.iconThemes.remoteUrlDisallowed", "URL distante non autorisée")
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            if getattr(resp, "status", 200) != 200:
                return None, f"HTTP {resp.status}"
            data = resp.read(MAX_SVG_BYTES + 1)
    except (urllib.error.URLError, TimeoutError, OSError) as exc:
        return None, str(exc)
    ok, reason = validate_svg_bytes(data)
    if not ok:
        return None, reason
    return data, ""


def is_within_dir(target: Path, base: Path) -> bool:
    try:
        target.resolve().relative_to(base.resolve())
        return True
    except ValueError:
        return False


def _taxonomy_map(catalog: dict) -> dict[str, dict]:
    return {item["key"]: item for item in catalog.get("icons", [])}


def _file_valid_svg(path: Path) -> bool:
    if not path.is_file():
        return False
    try:
        return path.stat().st_size >= 24
    except OSError:
        return False


def _read_local_manifest(theme_dir: Path) -> dict | None:
    manifest_path = theme_dir / "manifest.json"
    if not manifest_path.is_file():
        return None
    try:
        data = json.loads(manifest_path.read_text(encoding="utf-8"))
        if isinstance(data, dict) and SAFE_ID_RE.match(str(data.get("id", ""))):
            return data
    except (OSError, json.JSONDecodeError):
        return None
    return None


def build_state(data_dir: Path, cache_dir: Path, catalog: dict | None = None) -> dict:
    catalog = catalog or load_catalog()
    taxonomy_list = catalog.get("icons", [])
    taxonomy_by_key = _taxonomy_map(catalog)
    categories = list(catalog.get("categories", []))
    catalog_ids = set()
    themes_out = []

    for entry in catalog.get("themes", []):
        tid = entry["id"]
        catalog_ids.add(tid)
        is_builtin = bool(entry.get("builtin", False))
        monochrome = bool(entry.get("monochrome", False))
        theme_install_dir = data_dir / tid
        theme_cache_dir = cache_dir / tid
        local_manifest = _read_local_manifest(theme_install_dir) if not is_builtin else None
        raw_icons = entry.get("icons", {})

        icons_out = []
        installed_count = 0
        preview_count = 0
        for tax in taxonomy_list:
            key = tax["key"]
            spec = raw_icons.get(key)
            if not spec:
                continue
            resolved_path = ""
            preview_path = ""
            remote_url = spec.get("url", "")
            detail_url = spec.get("detailUrl", "")

            if is_builtin:
                candidate = (REPO_ROOT / spec.get("localPath", "")).resolve()
                if _file_valid_svg(candidate):
                    resolved_path = str(candidate)
                    preview_path = str(candidate)
                    installed_count += 1
                    preview_count += 1
            else:
                inst_file = theme_install_dir / "icons" / f"{key}.svg"
                cache_file = theme_cache_dir / f"{key}.svg"
                if _file_valid_svg(inst_file):
                    resolved_path = str(inst_file.resolve())
                    preview_path = resolved_path
                    installed_count += 1
                    preview_count += 1
                elif _file_valid_svg(cache_file):
                    preview_path = str(cache_file.resolve())
                    preview_count += 1

            icons_out.append({
                "key": key,
                "label": tax["label"],
                "category": tax["category"],
                "keywords": tax.get("keywords", []),
                "path": resolved_path,
                "previewPath": preview_path,
                "url": remote_url,
                "detailUrl": detail_url,
                "available": bool(resolved_path),
            })

        total = len(icons_out)
        installed = is_builtin or (local_manifest is not None and installed_count > 0)
        preview_cached = installed or (preview_count > 0 and preview_count >= total)

        themes_out.append({
            "id": tid,
            "name": entry.get("name", tid),
            "description": entry.get("description", ""),
            "author": entry.get("author", ""),
            "license": entry.get("license", ""),
            "sourceName": entry.get("sourceName", ""),
            "sourceUrl": entry.get("sourceUrl", ""),
            "version": entry.get("version", "1.0"),
            "builtin": is_builtin,
            "localImport": False,
            "monochrome": monochrome,
            "installed": installed,
            "previewCached": preview_cached,
            "iconCount": total,
            "installedCount": installed_count,
            "previewCount": preview_count,
            "icons": icons_out,
        })

    # Discover locally imported themes not in the curated catalog.
    has_custom_category = False
    if data_dir.is_dir():
        for child in sorted(data_dir.iterdir(), key=lambda p: p.name.lower()):
            if not child.is_dir() or child.name in catalog_ids:
                continue
            manifest = _read_local_manifest(child)
            if not manifest:
                continue
            tid = manifest["id"]
            if tid in catalog_ids:
                continue
            icons_dir = child / "icons"
            if not icons_dir.is_dir():
                continue
            manifest_icons = manifest.get("icons", {})
            keys_seen = []
            for tax in taxonomy_list:
                if (icons_dir / f"{tax['key']}.svg").is_file():
                    keys_seen.append(tax["key"])
            for svg_file in sorted(icons_dir.glob("*.svg"), key=lambda p: p.stem.lower()):
                k = sanitize_key(svg_file.stem)
                if k and k not in keys_seen:
                    keys_seen.append(k)

            icons_out = []
            for key in keys_seen:
                svg_file = icons_dir / f"{key}.svg"
                if not _file_valid_svg(svg_file):
                    continue
                tax = taxonomy_by_key.get(key)
                meta = manifest_icons.get(key, {}) if isinstance(manifest_icons, dict) else {}
                cat = tax["category"] if tax else str(meta.get("category") or "custom")
                if cat == "custom":
                    has_custom_category = True
                label = tax["label"] if tax else str(meta.get("label") or key.replace("-", " ").replace("_", " ").title())
                kw = tax.get("keywords", []) if tax else [key, label.lower()]
                full = str(svg_file.resolve())
                icons_out.append({
                    "key": key,
                    "label": label,
                    "category": cat,
                    "keywords": kw,
                    "path": full,
                    "previewPath": full,
                    "url": "",
                    "detailUrl": "",
                    "available": True,
                })
            if not icons_out:
                continue
            themes_out.append({
                "id": tid,
                "name": str(manifest.get("name") or tid),
                "description": str(manifest.get("description") or tr("backend.iconThemes.localImportedDesc", "Thème d’icônes importé localement.")),
                "author": str(manifest.get("author") or tr("backend.iconThemes.localImportLabel", "Import local")),
                "license": str(manifest.get("license") or tr("backend.iconThemes.localLicense", "Locale")),
                "sourceName": str(manifest.get("sourceName") or tr("backend.iconThemes.localImportLabel", "Import local")),
                "sourceUrl": str(manifest.get("sourceUrl") or ""),
                "version": str(manifest.get("version") or "1.0"),
                "builtin": False,
                "localImport": True,
                "monochrome": bool(manifest.get("monochrome", False)),
                "installed": True,
                "previewCached": True,
                "iconCount": len(icons_out),
                "installedCount": len(icons_out),
                "previewCount": len(icons_out),
                "icons": icons_out,
            })

    if has_custom_category and not any(c["id"] == "custom" for c in categories):
        categories.append({"id": "custom", "label": tr("backend.iconThemes.customCategory", "Personnalisées")})

    return {
        "ok": True,
        "dataDir": str(data_dir),
        "cacheDir": str(cache_dir),
        "categories": categories,
        "taxonomy": taxonomy_list,
        "themes": themes_out,
    }


def _find_catalog_theme(catalog: dict, theme_id: str) -> dict | None:
    for entry in catalog.get("themes", []):
        if entry.get("id") == theme_id:
            return entry
    return None


def _download_theme_svgs(theme_entry: dict, target_dir: Path, reuse_dir: Path | None = None, force: bool = False) -> tuple[int, list[str]]:
    target_dir.mkdir(parents=True, exist_ok=True)
    icons = theme_entry.get("icons", {})
    jobs = []
    downloaded = 0
    failed = []

    for key, spec in icons.items():
        if not SAFE_ID_RE.match(key):
            continue
        dest = target_dir / f"{key}.svg"
        if not force and _file_valid_svg(dest):
            downloaded += 1
            continue
        if not force and reuse_dir is not None:
            cached = reuse_dir / f"{key}.svg"
            if _file_valid_svg(cached):
                raw = cached.read_bytes()
                valid, _ = validate_svg_bytes(raw)
                if valid:
                    write_bytes_atomic(dest, raw)
                    downloaded += 1
                    continue
        url = spec.get("url", "")
        if url:
            jobs.append((key, url, dest))

    def worker(job: tuple[str, str, Path]) -> tuple[str, bool, str]:
        key, url, dest = job
        data, err = fetch_svg_url(url)
        if data is None:
            return key, False, err
        write_bytes_atomic(dest, data)
        return key, True, ""

    if jobs:
        with ThreadPoolExecutor(max_workers=6) as pool:
            for key, ok, err in pool.map(worker, jobs):
                if ok:
                    downloaded += 1
                else:
                    failed.append(f"{key}: {err}")

    return downloaded, failed


def action_preview(theme_id: str, data_dir: Path, cache_dir: Path, force: bool = False) -> dict:
    catalog = load_catalog()
    entry = _find_catalog_theme(catalog, theme_id)
    if entry is None:
        state = build_state(data_dir, cache_dir, catalog)
        state.update({"ok": False, "action": "preview", "themeId": theme_id, "message": tr("backend.iconThemes.unknownTheme", f"Thème inconnu : {theme_id}", id=theme_id)})
        return state
    if entry.get("builtin"):
        state = build_state(data_dir, cache_dir, catalog)
        state.update({"ok": True, "action": "preview", "themeId": theme_id, "message": tr("backend.iconThemes.builtinReady", "Thème intégré déjà prêt.")})
        return state

    inst_icons = data_dir / theme_id / "icons"
    cache_theme_dir = cache_dir / theme_id
    downloaded, failed = _download_theme_svgs(entry, cache_theme_dir, reuse_dir=inst_icons, force=force)
    state = build_state(data_dir, cache_dir, catalog)
    ok = downloaded > 0
    total = len(entry.get("icons", {}))
    msg = (
        tr("backend.iconThemes.previewReady", f"Aperçu prêt ({downloaded}/{total} icônes).", downloaded=downloaded, total=total)
        if not failed
        else tr("backend.iconThemes.previewPartial", f"Aperçu partiel ({downloaded}/{total} icônes, {len(failed)} échec(s)).", downloaded=downloaded, total=total, failed=len(failed))
    )
    if not ok:
        msg = tr("backend.iconThemes.previewFailed", "Impossible de télécharger l’aperçu (vérifie la connexion à openclipart.org).")
    state.update({
        "ok": ok,
        "action": "preview",
        "themeId": theme_id,
        "downloaded": downloaded,
        "failed": failed,
        "message": msg,
    })
    return state


def action_install(theme_id: str, data_dir: Path, cache_dir: Path, force: bool = False) -> dict:
    catalog = load_catalog()
    entry = _find_catalog_theme(catalog, theme_id)
    if entry is None:
        state = build_state(data_dir, cache_dir, catalog)
        state.update({"ok": False, "action": "install", "themeId": theme_id, "message": tr("backend.iconThemes.unknownTheme", f"Thème inconnu : {theme_id}", id=theme_id)})
        return state
    if entry.get("builtin"):
        state = build_state(data_dir, cache_dir, catalog)
        state.update({"ok": True, "action": "install", "themeId": theme_id, "message": tr("backend.iconThemes.builtinAlwaysInstalled", "Le thème intégré est toujours installé.")})
        return state

    theme_dir = data_dir / theme_id
    icons_dir = theme_dir / "icons"
    cache_theme_dir = cache_dir / theme_id
    downloaded, failed = _download_theme_svgs(entry, icons_dir, reuse_dir=cache_theme_dir, force=force)
    if downloaded == 0:
        state = build_state(data_dir, cache_dir, catalog)
        state.update({
            "ok": False,
            "action": "install",
            "themeId": theme_id,
            "downloaded": 0,
            "failed": failed,
            "message": tr("backend.iconThemes.installFailed", "Téléchargement impossible : aucune icône SVG valide récupérée."),
        })
        return state

    manifest = {
        "schemaVersion": 1,
        "id": entry["id"],
        "name": entry.get("name", entry["id"]),
        "description": entry.get("description", ""),
        "author": entry.get("author", ""),
        "license": entry.get("license", ""),
        "sourceName": entry.get("sourceName", ""),
        "sourceUrl": entry.get("sourceUrl", ""),
        "version": entry.get("version", "1.0"),
        "monochrome": bool(entry.get("monochrome", False)),
        "localImport": False,
    }
    write_bytes_atomic(theme_dir / "manifest.json", (json.dumps(manifest, indent=2, ensure_ascii=False) + "\n").encode("utf-8"))

    state = build_state(data_dir, cache_dir, catalog)
    total = len(entry.get("icons", {}))
    msg = (
        tr("backend.iconThemes.installed", f"Thème « {manifest['name']} » installé ({downloaded}/{total} icônes).", name=manifest["name"], downloaded=downloaded, total=total)
        if not failed
        else tr("backend.iconThemes.installedPartial", f"Thème « {manifest['name']} » installé ({downloaded}/{total} icônes, {len(failed)} échec(s)).", name=manifest["name"], downloaded=downloaded, total=total, failed=len(failed))
    )
    state.update({
        "ok": True,
        "action": "install",
        "themeId": theme_id,
        "downloaded": downloaded,
        "failed": failed,
        "message": msg,
    })
    return state


def action_uninstall(theme_id: str, data_dir: Path, cache_dir: Path) -> dict:
    catalog = load_catalog()
    if not SAFE_ID_RE.match(theme_id) or theme_id == "builtin":
        state = build_state(data_dir, cache_dir, catalog)
        state.update({"ok": False, "action": "uninstall", "themeId": theme_id, "message": tr("backend.iconThemes.cannotUninstall", "Ce thème ne peut pas être désinstallé.")})
        return state

    theme_dir = data_dir / theme_id
    if theme_dir.exists() and is_within_dir(theme_dir, data_dir):
        shutil.rmtree(theme_dir)
        msg = tr("backend.iconThemes.uninstalled", f"Thème « {theme_id} » désinstallé.", id=theme_id)
        ok = True
    else:
        msg = tr("backend.iconThemes.notInstalledLocally", "Thème non installé localement.")
        ok = False

    state = build_state(data_dir, cache_dir, catalog)
    state.update({"ok": ok, "action": "uninstall", "themeId": theme_id, "message": msg})
    return state


def _unique_local_id(data_dir: Path, base_name: str, catalog_ids: set[str]) -> str:
    slug = sanitize_key(base_name) or "pack"
    if not slug.startswith("local-"):
        slug = ("local-" + slug)[:64]
    candidate = slug
    suffix = 2
    while candidate in catalog_ids or (data_dir / candidate).exists():
        tail = f"-{suffix}"
        candidate = slug[: 64 - len(tail)] + tail
        suffix += 1
    return candidate


def action_import(source_str: str, data_dir: Path, cache_dir: Path, name: str = "", monochrome: bool = False) -> dict:
    catalog = load_catalog()
    catalog_ids = {t["id"] for t in catalog.get("themes", [])}
    src = Path(source_str).expanduser()
    if not src.exists():
        state = build_state(data_dir, cache_dir, catalog)
        state.update({"ok": False, "action": "import", "message": tr("backend.iconThemes.sourceNotFound", "Source introuvable.")})
        return state

    svgs: dict[str, bytes] = {}
    source_manifest: dict = {}
    rejected: list[str] = []

    if src.is_dir():
        manifest_file = src / "manifest.json"
        if manifest_file.is_file():
            try:
                loaded = json.loads(manifest_file.read_text(encoding="utf-8"))
                if isinstance(loaded, dict):
                    source_manifest = loaded
            except (OSError, json.JSONDecodeError):
                pass
        svg_root = (src / "icons") if (src / "icons").is_dir() else src
        for item in sorted(svg_root.rglob("*.svg"), key=lambda p: p.name.lower()):
            if item.is_symlink() or not item.is_file():
                continue
            if not is_within_dir(item, src):
                continue
            key = sanitize_key(item.stem)
            if not key or key in svgs:
                continue
            raw = item.read_bytes()
            valid, reason = validate_svg_bytes(raw)
            if valid:
                svgs[key] = raw
                if len(svgs) >= MAX_IMPORT_ICONS:
                    break
            else:
                rejected.append(f"{item.name}: {reason}")
    elif src.is_file() and src.suffix.lower() == ".zip":
        try:
            with zipfile.ZipFile(src, "r") as zf:
                for info in sorted(zf.infolist(), key=lambda i: i.filename.lower()):
                    if info.is_dir():
                        continue
                    rel = Path(info.filename)
                    if rel.is_absolute() or ".." in rel.parts:
                        continue
                    if rel.name.lower() == "manifest.json" and not source_manifest and info.file_size <= 128 * 1024:
                        try:
                            loaded = json.loads(zf.read(info).decode("utf-8"))
                            if isinstance(loaded, dict):
                                source_manifest = loaded
                        except (UnicodeDecodeError, json.JSONDecodeError):
                            pass
                        continue
                    if rel.suffix.lower() != ".svg":
                        continue
                    if info.file_size > MAX_SVG_BYTES:
                        rejected.append(f"{rel.name}: {tr('backend.iconThemes.tooLargeShort', 'trop volumineux')}")
                        continue
                    key = sanitize_key(rel.stem)
                    if not key or key in svgs:
                        continue
                    raw = zf.read(info)
                    valid, reason = validate_svg_bytes(raw)
                    if valid:
                        svgs[key] = raw
                        if len(svgs) >= MAX_IMPORT_ICONS:
                            break
                    else:
                        rejected.append(f"{rel.name}: {reason}")
        except zipfile.BadZipFile:
            state = build_state(data_dir, cache_dir, catalog)
            state.update({"ok": False, "action": "import", "message": tr("backend.iconThemes.invalidZip", "Archive ZIP invalide.")})
            return state
    else:
        state = build_state(data_dir, cache_dir, catalog)
        state.update({"ok": False, "action": "import", "message": tr("backend.iconThemes.chooseSvgDirOrZip", "Choisis un dossier de SVG ou une archive .zip.")})
        return state

    if not svgs:
        state = build_state(data_dir, cache_dir, catalog)
        state.update({
            "ok": False,
            "action": "import",
            "rejected": rejected,
            "message": tr("backend.iconThemes.noValidSvgFound", "Aucune icône SVG valide trouvée dans la source."),
        })
        return state

    display_name = (name or str(source_manifest.get("name") or src.stem)).strip()[:64] or tr("backend.iconThemes.localPackDefault", "Pack local")
    theme_id = _unique_local_id(data_dir, display_name, catalog_ids)
    theme_dir = data_dir / theme_id
    icons_dir = theme_dir / "icons"
    icons_dir.mkdir(parents=True, exist_ok=True)
    for key, raw in svgs.items():
        write_bytes_atomic(icons_dir / f"{key}.svg", raw)

    effective_mono = bool(source_manifest.get("monochrome", monochrome)) if "monochrome" in source_manifest else bool(monochrome)
    manifest = {
        "schemaVersion": 1,
        "id": theme_id,
        "name": display_name,
        "description": str(source_manifest.get("description") or tr("backend.iconThemes.importedFromDesc", f"Thème importé depuis {src.name} ({len(svgs)} icônes SVG).", source=src.name, count=len(svgs))),
        "author": str(source_manifest.get("author") or tr("backend.iconThemes.localImportLabel", "Import local")),
        "license": str(source_manifest.get("license") or tr("backend.iconThemes.localLicense", "Locale")),
        "sourceName": src.name,
        "sourceUrl": "",
        "version": str(source_manifest.get("version") or "1.0"),
        "monochrome": effective_mono,
        "localImport": True,
    }
    write_bytes_atomic(theme_dir / "manifest.json", (json.dumps(manifest, indent=2, ensure_ascii=False) + "\n").encode("utf-8"))

    state = build_state(data_dir, cache_dir, catalog)
    state.update({
        "ok": True,
        "action": "import",
        "themeId": theme_id,
        "importedCount": len(svgs),
        "rejected": rejected,
        "message": tr("backend.iconThemes.imported", f"Thème « {display_name} » importé ({len(svgs)} icônes SVG).", name=display_name, count=len(svgs)),
    })
    return state


def action_pick_source(mode: str) -> dict:
    start_dir = str(Path.home())
    zenity = shutil.which("zenity")
    kdialog = shutil.which("kdialog")
    cmd: list[str] = []

    if mode == "dir":
        dir_title = tr("backend.iconThemes.pickDirTitle", "Choisir un dossier d’icônes SVG")
        if zenity:
            cmd = [zenity, "--file-selection", "--directory", f"--title={dir_title}", f"--filename={start_dir}/"]
        elif kdialog:
            cmd = [kdialog, "--getexistingdirectory", start_dir, "--title", dir_title]
    else:
        zip_title = tr("backend.iconThemes.pickZipTitle", "Choisir une archive ZIP d’icônes SVG")
        zip_filter = tr("backend.iconThemes.zipFilter", "Archives ZIP")
        if zenity:
            cmd = [zenity, "--file-selection", f"--title={zip_title}", f"--filename={start_dir}/", f"--file-filter={zip_filter} | *.zip"]
        elif kdialog:
            cmd = [kdialog, "--getopenfilename", start_dir, f"*.zip|{zip_filter}", "--title", zip_title]

    if not cmd:
        return {"ok": False, "cancelled": False, "path": "", "message": tr("backend.iconThemes.noPicker", "Aucun sélecteur de fichiers natif (zenity/kdialog) disponible.")}

    try:
        proc = subprocess.run(cmd, capture_output=True, text=True, timeout=180)
    except (OSError, subprocess.TimeoutExpired) as exc:
        return {"ok": False, "cancelled": False, "path": "", "message": str(exc)}

    picked = (proc.stdout or "").strip()
    if proc.returncode != 0 or not picked:
        return {"ok": False, "cancelled": True, "path": "", "message": ""}
    return {"ok": True, "cancelled": False, "path": picked, "message": ""}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="EdgeDeck Studio page icon theme manager")
    parser.add_argument("--data-dir", default="", help="Override installed themes directory")
    parser.add_argument("--cache-dir", default="", help="Override preview cache directory")
    sub = parser.add_subparsers(dest="command", required=True)

    sub.add_parser("list")

    p_prev = sub.add_parser("preview")
    p_prev.add_argument("--theme", required=True)
    p_prev.add_argument("--force", action="store_true")

    p_inst = sub.add_parser("install")
    p_inst.add_argument("--theme", required=True)
    p_inst.add_argument("--force", action="store_true")

    p_un = sub.add_parser("uninstall")
    p_un.add_argument("--theme", required=True)

    p_imp = sub.add_parser("import")
    p_imp.add_argument("--source", required=True)
    p_imp.add_argument("--name", default="")
    p_imp.add_argument("--monochrome", action="store_true")

    p_pick = sub.add_parser("pick-source")
    p_pick.add_argument("--mode", choices=("dir", "zip"), default="dir")

    args = parser.parse_args(argv)
    data_dir = Path(args.data_dir).expanduser() if args.data_dir else default_data_dir()
    cache_dir = Path(args.cache_dir).expanduser() if args.cache_dir else default_cache_dir()

    if args.command == "list":
        result = build_state(data_dir, cache_dir)
    elif args.command == "preview":
        result = action_preview(args.theme, data_dir, cache_dir, force=args.force)
    elif args.command == "install":
        result = action_install(args.theme, data_dir, cache_dir, force=args.force)
    elif args.command == "uninstall":
        result = action_uninstall(args.theme, data_dir, cache_dir)
    elif args.command == "import":
        result = action_import(args.source, data_dir, cache_dir, name=args.name, monochrome=args.monochrome)
    elif args.command == "pick-source":
        result = action_pick_source(args.mode)
    else:
        result = {"ok": False, "message": tr("backend.profiles.unknownCommand", "Commande inconnue")}

    sys.stdout.write(json.dumps(result, ensure_ascii=False) + "\n")
    sys.stdout.flush()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
