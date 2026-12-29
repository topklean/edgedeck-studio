#!/usr/bin/env python3
"""Opt-in user device artwork manager (search, download, local file, cache).

Strictly manual: never performs network requests unless explicitly invoked with
`search` or `download`. Stores resized PNGs under the EdgeDeck config directory
(`device-artworks/`) and keeps an atomic `artworks.json` index.
"""

from __future__ import annotations

from collections import deque
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import re
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request

USER_AGENT = "EdgeDeckStudio/0.8 (Linux; +https://github.com/topklean/edgedeck-studio)"
MAX_DOWNLOAD_BYTES = 8 * 1024 * 1024
MAX_ARTWORK_DIM = (480, 320)
REQUEST_TIMEOUT = 7


def config_root(root_override: str | Path | None = None) -> Path:
    if root_override:
        return Path(root_override).expanduser()
    env_cfg = os.environ.get("EDGE_STUDIO_CONFIG", "").strip()
    if env_cfg:
        return Path(env_cfg).expanduser()
    xdg = os.environ.get("XDG_CONFIG_HOME", "").strip()
    base = Path(xdg).expanduser() if xdg else (Path.home() / ".config")
    return base / "edge-deck-studio"


def artworks_dir(root_override: str | Path | None = None) -> Path:
    return config_root(root_override) / "device-artworks"


def index_path(root_override: str | Path | None = None) -> Path:
    return artworks_dir(root_override) / "artworks.json"


def _write_json_atomic(dest: Path, obj: dict) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    payload = (json.dumps(obj, indent=2, ensure_ascii=False) + "\n").encode("utf-8")
    fd, tmp = tempfile.mkstemp(prefix=".tmp-art-", dir=str(dest.parent))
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


def load_index(root_override: str | Path | None = None) -> dict[str, str]:
    path = index_path(root_override)
    if not path.is_file():
        return {}
    try:
        raw = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}
    if not isinstance(raw, dict):
        return {}
    out: dict[str, str] = {}
    for k, v in raw.items():
        if isinstance(k, str) and k.strip() and isinstance(v, str) and Path(v).is_file():
            out[k.strip()] = v
    return out


def _safe_filename(device_key: str) -> str:
    slug = re.sub(r"[^A-Za-z0-9_.-]+", "_", device_key.strip())[:32].strip("_") or "device"
    digest = hashlib.sha1(device_key.encode("utf-8")).hexdigest()[:10]
    stamp = int(time.time() * 1000)
    return f"{slug}-{digest}-{stamp}.png"


def _detect_image_ext(raw_bytes: bytes) -> str:
    if raw_bytes.startswith(b"\x89PNG\r\n\x1a\n"):
        return ".png"
    if raw_bytes.startswith(b"\xff\xd8\xff"):
        return ".jpg"
    if len(raw_bytes) >= 12 and raw_bytes[:4] == b"RIFF" and raw_bytes[8:12] == b"WEBP":
        return ".webp"
    if raw_bytes.lstrip()[:5] in (b"<svg ", b"<svg>", b"<?xml"):
        return ".svg"
    return ""


def _remove_uniform_background(img):
    """Remove a uniform studio background via border flood-fill + soft edge feathering.

    Only removes pixels connected to the outer border whose color stays close to the
    sampled corner color, so interior light/dark details of the device are preserved.
    """
    rgba = img.convert("RGBA")
    w, h = rgba.size
    if w < 8 or h < 8:
        return rgba
    px = rgba.load()

    # If the image already has transparent border pixels, keep existing cutout intact
    border_total = 2 * (w + h) - 4
    transparent_border = 0
    for x in range(w):
        if px[x, 0][3] < 200:
            transparent_border += 1
        if px[x, h - 1][3] < 200:
            transparent_border += 1
    for y in range(1, h - 1):
        if px[0, y][3] < 200:
            transparent_border += 1
        if px[w - 1, y][3] < 200:
            transparent_border += 1
    if border_total > 0 and (transparent_border / border_total) > 0.15:
        bbox = rgba.getbbox()
        return rgba.crop(bbox) if bbox else rgba

    # Sample the 4 corners (3x3 patches) and verify background uniformity
    corners = []
    for cx, cy in ((0, 0), (w - 3, 0), (0, h - 3), (w - 3, h - 3)):
        rs = gs = bs = n = 0
        for dx in range(3):
            for dy in range(3):
                r, g, b, _ = px[cx + dx, cy + dy]
                rs += r; gs += g; bs += b; n += 1
        corners.append((rs / n, gs / n, bs / n))

    bg_r = sum(c[0] for c in corners) / 4.0
    bg_g = sum(c[1] for c in corners) / 4.0
    bg_b = sum(c[2] for c in corners) / 4.0

    # Require at least 3 of 4 corners to be close to the mean background color
    close_corners = sum(
        1 for c in corners
        if (abs(c[0] - bg_r) + abs(c[1] - bg_g) + abs(c[2] - bg_b)) <= 90.0
    )
    if close_corners < 3:
        return rgba

    # Flood-fill from outer border using Manhattan RGB distance
    tol_hard = 48.0
    tol_soft = 84.0
    visited = bytearray(w * h)
    q = deque()

    def _dist(x: int, y: int) -> float:
        r, g, b, _ = px[x, y]
        return abs(r - bg_r) + abs(g - bg_g) + abs(b - bg_b)

    def _try_push(x: int, y: int) -> None:
        idx = y * w + x
        if visited[idx]:
            return
        d = _dist(x, y)
        if d <= tol_soft:
            visited[idx] = 1
            q.append((x, y, d))

    for x in range(w):
        _try_push(x, 0)
        _try_push(x, h - 1)
    for y in range(1, h - 1):
        _try_push(0, y)
        _try_push(w - 1, y)

    while q:
        x, y, d = q.popleft()
        r, g, b, a = px[x, y]
        if d <= tol_hard:
            px[x, y] = (r, g, b, 0)
            if x > 0:
                _try_push(x - 1, y)
            if x + 1 < w:
                _try_push(x + 1, y)
            if y > 0:
                _try_push(x, y - 1)
            if y + 1 < h:
                _try_push(x, y + 1)
        else:
            # Soft anti-aliased transition at silhouette edge
            frac = (d - tol_hard) / (tol_soft - tol_hard)
            new_a = max(0, min(a, int(round(a * frac))))
            px[x, y] = (r, g, b, new_a)

    # Auto-crop to visible subject with a small breathing margin
    bbox = rgba.getbbox()
    if bbox:
        x0, y0, x1, y1 = bbox
        bw, bh = x1 - x0, y1 - y0
        # Sanity guard: if removal wiped >95% of image, keep original
        if bw * bh > (w * h) * 0.05:
            pad_x = max(4, int(round(bw * 0.06)))
            pad_y = max(4, int(round(bh * 0.06)))
            crop_box = (max(0, x0 - pad_x), max(0, y0 - pad_y), min(w, x1 + pad_x), min(h, y1 + pad_y))
            rgba = rgba.crop(crop_box)
        else:
            return img.convert("RGBA")
    return rgba


def _save_image_bytes(raw_bytes: bytes, dest: Path, remove_bg: bool = False) -> Path:
    dest.parent.mkdir(parents=True, exist_ok=True)
    try:
        from PIL import Image  # type: ignore

        with Image.open(io.BytesIO(raw_bytes)) as img:
            img = img.convert("RGBA")
            img.thumbnail(MAX_ARTWORK_DIM, Image.Resampling.LANCZOS)
            if remove_bg:
                img = _remove_uniform_background(img)
            fd, tmp = tempfile.mkstemp(prefix=".tmp-img-", suffix=".png", dir=str(dest.parent))
            os.close(fd)
            try:
                img.save(tmp, format="PNG", optimize=True)
                os.replace(tmp, dest)
            except Exception:
                try:
                    os.unlink(tmp)
                except OSError:
                    pass
                raise
        return dest
    except ImportError:
        ext = _detect_image_ext(raw_bytes)
        if not ext:
            raise ValueError("unsupported_image_format")
        final_dest = dest.with_suffix(ext)
        fd, tmp = tempfile.mkstemp(prefix=".tmp-img-", suffix=ext, dir=str(final_dest.parent))
        try:
            with os.fdopen(fd, "wb") as handle:
                handle.write(raw_bytes)
                handle.flush()
                os.fsync(handle.fileno())
            os.replace(tmp, final_dest)
        except Exception:
            try:
                os.unlink(tmp)
            except OSError:
                pass
            raise
        return final_dest


def _http_get_bytes(url: str, max_bytes: int = MAX_DOWNLOAD_BYTES) -> bytes:
    parsed = urllib.parse.urlparse(url)
    if parsed.scheme not in ("http", "https") or not parsed.netloc:
        raise ValueError("invalid_url")
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT, "Accept": "*/*"})
    with urllib.request.urlopen(req, timeout=REQUEST_TIMEOUT) as resp:
        chunks = []
        total = 0
        while True:
            chunk = resp.read(65536)
            if not chunk:
                break
            total += len(chunk)
            if total > max_bytes:
                raise ValueError("file_too_large")
            chunks.append(chunk)
        return b"".join(chunks)


def search_wikimedia(query: str, limit: int = 8) -> list[dict]:
    params = urllib.parse.urlencode({
        "action": "query",
        "format": "json",
        "generator": "search",
        "gsrnamespace": "6",
        "gsrsearch": query,
        "gsrlimit": str(max(1, min(12, limit))),
        "prop": "imageinfo",
        "iiprop": "url|mime",
        "iiurlwidth": "320",
    })
    url = f"https://commons.wikimedia.org/w/api.php?{params}"
    data = json.loads(_http_get_bytes(url, max_bytes=1024 * 1024).decode("utf-8", errors="replace"))
    pages = (data.get("query") or {}).get("pages") or {}
    out: list[dict] = []
    for page in pages.values():
        if not isinstance(page, dict):
            continue
        infos = page.get("imageinfo") or []
        if not infos or not isinstance(infos[0], dict):
            continue
        info = infos[0]
        mime = str(info.get("mime") or "")
        if not mime.startswith("image/") or mime == "image/tiff":
            continue
        thumb = str(info.get("thumburl") or info.get("url") or "")
        full = str(info.get("url") or thumb)
        if not thumb or not full:
            continue
        title = str(page.get("title") or "").replace("File:", "").rsplit(".", 1)[0]
        out.append({
            "title": title[:64],
            "thumbUrl": thumb,
            "imageUrl": full,
            "source": "Wikimedia",
        })
    return out


def search_openverse(query: str, limit: int = 8) -> list[dict]:
    params = urllib.parse.urlencode({
        "q": query,
        "page_size": str(max(1, min(12, limit))),
    })
    url = f"https://api.openverse.org/v1/images/?{params}"
    data = json.loads(_http_get_bytes(url, max_bytes=1024 * 1024).decode("utf-8", errors="replace"))
    results = data.get("results") or []
    out: list[dict] = []
    for item in results:
        if not isinstance(item, dict):
            continue
        thumb = str(item.get("thumbnail") or item.get("url") or "")
        full = str(item.get("url") or thumb)
        if not thumb or not full:
            continue
        out.append({
            "title": str(item.get("title") or query)[:64],
            "thumbUrl": thumb,
            "imageUrl": full,
            "source": "Openverse",
        })
    return out


def search_bing_thumbs(query: str, limit: int = 8) -> list[dict]:
    """Lightweight public web image search (gracefully skipped on block/timeout)."""
    params = urllib.parse.urlencode({"q": query, "form": "HDRSC2", "first": "1"})
    url = f"https://www.bing.com/images/async?{params}"
    html = _http_get_bytes(url, max_bytes=1024 * 1024).decode("utf-8", errors="replace")
    out: list[dict] = []
    seen: set[str] = set()
    for match in re.finditer(r'm="(\{[^"]+\})"', html):
        raw = (
            match.group(1)
            .replace("&quot;", '"')
            .replace("&amp;", "&")
            .replace("&#39;", "'")
        )
        try:
            obj = json.loads(raw)
        except ValueError:
            continue
        murl = str(obj.get("murl") or "").strip()
        turl = str(obj.get("turl") or murl).strip()
        if not murl.startswith(("http://", "https://")) or murl in seen:
            continue
        seen.add(murl)
        out.append({
            "title": str(obj.get("t") or query)[:64],
            "thumbUrl": turl,
            "imageUrl": murl,
            "source": "Web",
        })
        if len(out) >= limit:
            break
    return out


def search_hybrid(query: str, limit: int = 8) -> tuple[list[dict], list[str]]:
    clean_q = query.strip()
    if not clean_q:
        return [], ["empty_query"]
    combined: list[dict] = []
    seen: set[str] = set()
    warnings: list[str] = []

    for label, fn in (
        ("web", lambda: search_bing_thumbs(clean_q, limit)),
        ("wikimedia", lambda: search_wikimedia(clean_q, max(4, limit // 2))),
        ("openverse", lambda: search_openverse(clean_q, max(4, limit // 2))),
    ):
        if len(combined) >= limit:
            break
        try:
            items = fn()
            for it in items:
                u = it.get("imageUrl", "")
                if u and u not in seen:
                    seen.add(u)
                    combined.append(it)
                    if len(combined) >= limit:
                        break
        except Exception as exc:
            warnings.append(f"{label}:{type(exc).__name__}")
    return combined[:limit], warnings


def _replace_index_entry(device_key: str, dest: Path, root_override: str | Path | None = None) -> None:
    key = device_key.strip()
    idx = load_index(root_override)
    old = idx.get(key)
    idx[key] = str(dest)
    _write_json_atomic(index_path(root_override), idx)
    if old and old != str(dest):
        try:
            Path(old).unlink(missing_ok=True)
        except OSError:
            pass


def set_from_url(device_key: str, url: str, root_override: str | Path | None = None, remove_bg: bool = False) -> Path:
    raw = _http_get_bytes(url.strip())
    dest = _save_image_bytes(raw, artworks_dir(root_override) / _safe_filename(device_key), remove_bg=remove_bg)
    _replace_index_entry(device_key, dest, root_override)
    return dest


def set_from_file(device_key: str, src_path: str, root_override: str | Path | None = None, remove_bg: bool = False) -> Path:
    src = Path(src_path.strip()).expanduser()
    if not src.is_file():
        raise FileNotFoundError("source_not_found")
    dest = artworks_dir(root_override) / _safe_filename(device_key)
    if src.suffix.lower() == ".svg":
        dest = dest.with_suffix(".svg")
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(src.read_bytes())
    else:
        dest = _save_image_bytes(src.read_bytes(), dest, remove_bg=remove_bg)
    _replace_index_entry(device_key, dest, root_override)
    return dest


def clear_device(device_key: str, root_override: str | Path | None = None) -> dict[str, str]:
    idx = load_index(root_override)
    old = idx.pop(device_key.strip(), None)
    if old:
        try:
            Path(old).unlink(missing_ok=True)
        except OSError:
            pass
    _write_json_atomic(index_path(root_override), idx)
    return idx


def emit(obj: dict) -> None:
    sys.stdout.write(json.dumps(obj, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="EdgeDeck device artwork manager")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_list = sub.add_parser("list")
    p_list.add_argument("--root", default="")

    p_search = sub.add_parser("search")
    p_search.add_argument("--query", required=True)
    p_search.add_argument("--limit", type=int, default=8)

    p_dl = sub.add_parser("download")
    p_dl.add_argument("--device", required=True)
    p_dl.add_argument("--url", required=True)
    p_dl.add_argument("--remove-bg", action="store_true")
    p_dl.add_argument("--root", default="")

    p_file = sub.add_parser("set-file")
    p_file.add_argument("--device", required=True)
    p_file.add_argument("--path", required=True)
    p_file.add_argument("--remove-bg", action="store_true")
    p_file.add_argument("--root", default="")

    p_clr = sub.add_parser("clear")
    p_clr.add_argument("--device", required=True)
    p_clr.add_argument("--root", default="")

    args = parser.parse_args(argv)
    root = getattr(args, "root", "") or None

    try:
        if args.cmd == "list":
            emit({"ok": True, "artworks": load_index(root)})
            return 0
        if args.cmd == "search":
            results, warnings = search_hybrid(args.query, max(1, min(12, args.limit)))
            emit({"ok": True, "results": results, "warnings": warnings})
            return 0
        if args.cmd == "download":
            dest = set_from_url(args.device, args.url, root, remove_bg=bool(args.remove_bg))
            emit({"ok": True, "device": args.device, "path": str(dest), "artworks": load_index(root)})
            return 0
        if args.cmd == "set-file":
            dest = set_from_file(args.device, args.path, root, remove_bg=bool(args.remove_bg))
            emit({"ok": True, "device": args.device, "path": str(dest), "artworks": load_index(root)})
            return 0
        if args.cmd == "clear":
            idx = clear_device(args.device, root)
            emit({"ok": True, "device": args.device, "artworks": idx})
            return 0
    except Exception as exc:
        emit({"ok": False, "error": str(exc)})
        return 1
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
