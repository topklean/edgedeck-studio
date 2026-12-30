#!/usr/bin/env python3
"""Disk-cached cover art thumbnails (320px WebP/JPEG via Pillow) for fast QML scrolling.

Shrinks multi-megabyte album covers (e.g. 2000x2000 PNG/JPG) into ~10-20 KB
cached thumbnails while falling back transparently to the original file URL if
Pillow is unavailable, if the source is SVG, or if the image is already small.
"""

import hashlib
import os
from pathlib import Path
import sys
import tempfile

_BACKEND_DIR = str(Path(__file__).resolve().parent)
if _BACKEND_DIR not in sys.path:
    sys.path.insert(0, _BACKEND_DIR)

import music_metadata  # noqa: E402

try:
    from PIL import Image, ImageOps  # type: ignore
    _HAS_PIL = True
except Exception:
    Image = None
    ImageOps = None
    _HAS_PIL = False

SMALL_FILE_THRESHOLD_BYTES = 48 * 1024
DEFAULT_MAX_SIZE = 512
QT_NATIVE_EXTS = frozenset(('.jpg', '.jpeg', '.png', '.gif', '.bmp', '.ico', '.svg'))
_MEM_CACHE = {}  # (abs_path, size, mtime_ns, max_size, cache_dir_str) -> uri
_MEM_CACHE_MAX = 4096


def thumb_cache_dir(cache_root=None):
    return music_metadata.music_cache_root(cache_root) / 'thumbs'


def clear_memory_cache():
    _MEM_CACHE.clear()


def thumbnail_url(cover_path, max_size=DEFAULT_MAX_SIZE, cache_root=None):
    """Return a file:// URI for a Qt6-native cached thumbnail (.jpg/.png), or original fallback.

    Always emits JPEG (or PNG when alpha is present) rather than WebP so QML Image
    renders reliably on Qt6 installations without the optional qt6-imageformats plugin.
    """
    if not cover_path:
        return ''
    try:
        abs_path = os.path.abspath(str(cover_path))
        st = os.stat(abs_path)
    except OSError:
        return ''

    orig_uri = Path(abs_path).as_uri()
    ext = os.path.splitext(abs_path)[1].lower()
    if ext == '.svg' or not _HAS_PIL:
        return orig_uri
    if ext in QT_NATIVE_EXTS and st.st_size <= SMALL_FILE_THRESHOLD_BYTES:
        return orig_uri

    target = max(64, min(1024, int(max_size or DEFAULT_MAX_SIZE)))
    cdir = thumb_cache_dir(cache_root)
    mem_key = (abs_path, st.st_size, st.st_mtime_ns, target, str(cdir))
    cached_uri = _MEM_CACHE.get(mem_key)
    if cached_uri is not None:
        return cached_uri

    key_raw = f'{abs_path}|{st.st_size}|{st.st_mtime_ns}|{target}'
    digest = hashlib.sha256(key_raw.encode('utf-8')).hexdigest()[:24]
    thumb_jpg = cdir / f'{digest}.jpg'
    thumb_png = cdir / f'{digest}.png'

    for candidate in (thumb_jpg, thumb_png):
        if candidate.is_file():
            uri = candidate.as_uri()
            _remember(mem_key, uri)
            return uri

    try:
        cdir.mkdir(parents=True, exist_ok=True)
        with Image.open(abs_path) as img:
            img = ImageOps.exif_transpose(img)
            w, h = img.size
            if ext in QT_NATIVE_EXTS and w <= target and h <= target and st.st_size <= 128 * 1024:
                _remember(mem_key, orig_uri)
                return orig_uri
            img.thumbnail((target, target), Image.Resampling.LANCZOS)
            has_alpha = (
                img.mode in ('RGBA', 'LA', 'PA')
                or (img.mode == 'P' and 'transparency' in img.info)
            )
            fd, tmp_name = tempfile.mkstemp(prefix='.thumb-', suffix='.tmp', dir=str(cdir))
            os.close(fd)
            try:
                if has_alpha:
                    out_path = thumb_png
                    if img.mode != 'RGBA':
                        img = img.convert('RGBA')
                    img.save(tmp_name, format='PNG', optimize=True)
                else:
                    out_path = thumb_jpg
                    if img.mode != 'RGB':
                        img = img.convert('RGB')
                    img.save(tmp_name, format='JPEG', quality=92, optimize=True)
                os.replace(tmp_name, out_path)
            finally:
                if os.path.exists(tmp_name):
                    try:
                        os.unlink(tmp_name)
                    except OSError:
                        pass
            uri = out_path.as_uri()
            _remember(mem_key, uri)
            return uri
    except Exception:
        _remember(mem_key, orig_uri)
        return orig_uri


def _remember(key, uri):
    if len(_MEM_CACHE) >= _MEM_CACHE_MAX:
        _MEM_CACHE.clear()
    _MEM_CACHE[key] = uri
