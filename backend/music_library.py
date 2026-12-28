#!/usr/bin/env python3
"""Local music library, standard playlists (M3U/M3U8/PLS/XSPF) and track waveform extractor.

Prints one JSON object on stdout for each CLI subcommand. No third-party Python
dependencies are required; ffmpeg is used opportunistically for non-WAV waveforms.
"""
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import time
import urllib.parse
import wave
import xml.etree.ElementTree as ET

AUDIO_FORMATS = {
    '.mp3': ('MP3', False),
    '.wav': ('WAV', True),
    '.flac': ('FLAC', True),
    '.alac': ('ALAC', True),
    '.m4a': ('M4A', False),
    '.aac': ('AAC', False),
    '.ogg': ('OGG', False),
    '.oga': ('OGG', False),
    '.opus': ('OPUS', False),
    '.aiff': ('AIFF', True),
    '.aif': ('AIFF', True),
    '.aifc': ('AIFF', True),
    '.wv': ('WV', True),
    '.ape': ('APE', True),
    '.wma': ('WMA', False),
    '.mpc': ('MPC', False),
    '.mp2': ('MP2', False),
    '.dsf': ('DSD', True),
    '.dff': ('DSD', True),
    '.caf': ('CAF', True),
    '.mka': ('MKA', False),
}

PLAYLIST_EXTS = ('.m3u8', '.m3u', '.pls', '.xspf')
COVER_IMAGE_EXTS = (
    '.jpg', '.jpeg', '.png', '.webp', '.bmp', '.gif', '.avif',
    '.tiff', '.tif', '.jfif', '.jxl', '.heic', '.heif', '.svg', '.ico',
)
COVER_PRIORITY_STEMS = (
    'cover', 'folder', 'front', 'album', 'albumart', 'albumartlarge',
    'artwork', 'jacket', 'jaquette', 'pochette', 'frontcover',
    'coverart', 'albumartsmall', 'thumb', 'thumbnail', 'disc', 'cd',
    'art', 'scan', 'booklet',
)
COVER_KEYWORDS = (
    'cover', 'front', 'folder', 'album', 'artwork', 'jacket', 'jaquette', 'pochette',
)
MAX_TRACKS = 100000
MAX_SCAN_DEPTH = 24
FAVORITES_NAME = 'Favoris'
FAVORITES_FILENAME = 'Favoris.m3u8'
FAVORITES_ID = 'managed:' + FAVORITES_FILENAME
SMART_RECENT_ID = 'smart:recent'
SMART_MOST_PLAYED_ID = 'smart:most_played'
SMART_LOSSLESS_ID = 'smart:lossless'
MAX_HISTORY_RECENT = 100
MAX_QUEUE_PATHS = 200


_BACKEND_DIR = str(Path(__file__).resolve().parent)
if _BACKEND_DIR not in sys.path:
    sys.path.insert(0, _BACKEND_DIR)
from profile_paths import studio_config_dir
import music_metadata
import music_index
import music_enrich

try:
    from i18n import tr
except ImportError:
    from backend.i18n import tr


def config_dir():
    return studio_config_dir()


def playlists_dir(override=None):
    if override is not None:
        return Path(override)
    return config_dir() / 'playlists'


def orders_file(pl_dir=None):
    if pl_dir is not None:
        return Path(pl_dir) / '.playlist-orders.json'
    return config_dir() / 'playlist-orders.json'


def state_file(pl_dir=None):
    if pl_dir is not None:
        return Path(pl_dir) / '.music-state.json'
    return config_dir() / 'music-state.json'


def history_file(pl_dir=None):
    if pl_dir is not None:
        return Path(pl_dir) / '.music-history.json'
    return config_dir() / 'music-history.json'


def library_config_file(pl_dir=None):
    if pl_dir is not None:
        return Path(pl_dir) / '.music-library.json'
    return config_dir() / 'music-library.json'


def _normalize_folder_list(raw_list, limit=64):
    if not isinstance(raw_list, (list, tuple)):
        return []
    seen = set()
    out = []
    for item in raw_list:
        if not isinstance(item, str):
            continue
        p = clean_path(item)
        if not p:
            continue
        ap = os.path.normpath(os.path.abspath(p))
        if ap in seen:
            continue
        seen.add(ap)
        out.append(ap)
        if len(out) >= limit:
            break
    return out


def _default_library_config():
    return {
        'version': 1,
        'folders': [],
        'excludedFolders': [],
        'useDefaultMusicDir': True,
    }


def load_library_config(pl_dir=None):
    path = library_config_file(pl_dir)
    if not path.is_file():
        return {'exists': False, **_default_library_config()}
    try:
        data = json.loads(path.read_text(encoding='utf-8'))
    except (OSError, json.JSONDecodeError):
        return {'exists': False, **_default_library_config()}
    if not isinstance(data, dict):
        return {'exists': False, **_default_library_config()}
    return {
        'exists': True,
        'version': 1,
        'folders': _normalize_folder_list(data.get('folders'), limit=32),
        'excludedFolders': _normalize_folder_list(data.get('excludedFolders'), limit=128),
        'useDefaultMusicDir': bool(data.get('useDefaultMusicDir', True)),
    }


def _seed_library_config_if_missing(pl_dir=None, seed_folder=''):
    cfg = load_library_config(pl_dir=pl_dir)
    if cfg['exists']:
        return {
            'version': 1,
            'folders': list(cfg['folders']),
            'excludedFolders': list(cfg['excludedFolders']),
            'useDefaultMusicDir': bool(cfg['useDefaultMusicDir']),
        }
    seeded = _default_library_config()
    if seed_folder:
        sp = clean_path(seed_folder)
        if sp:
            seeded['folders'] = _normalize_folder_list([sp], limit=32)
    return seeded


def save_library_config(payload, pl_dir=None):
    if not isinstance(payload, dict):
        return {'ok': False, 'error': 'invalid-config'}
    cfg = {
        'version': 1,
        'folders': _normalize_folder_list(payload.get('folders'), limit=32),
        'excludedFolders': _normalize_folder_list(payload.get('excludedFolders'), limit=128),
        'useDefaultMusicDir': bool(payload.get('useDefaultMusicDir', True)),
    }
    try:
        _atomic_write_text(library_config_file(pl_dir), json.dumps(cfg, ensure_ascii=False, indent=2) + '\n')
    except OSError as exc:
        return {'ok': False, 'error': str(exc)}
    return {'ok': True, 'config': cfg}


def add_source_folder(path_str, pl_dir=None, seed_folder=''):
    cleaned = clean_path(path_str)
    if not cleaned:
        return {'ok': False, 'error': 'invalid-path'}
    ap = os.path.normpath(os.path.abspath(cleaned))
    cfg = _seed_library_config_if_missing(pl_dir=pl_dir, seed_folder=seed_folder)
    if ap not in cfg['folders'] and len(cfg['folders']) < 32:
        cfg['folders'].append(ap)
    cfg['excludedFolders'] = [p for p in cfg['excludedFolders'] if p != ap]
    return save_library_config(cfg, pl_dir=pl_dir)


def remove_source_folder(path_str, pl_dir=None, seed_folder=''):
    cleaned = clean_path(path_str)
    if not cleaned:
        return {'ok': False, 'error': 'invalid-path'}
    ap = os.path.normpath(os.path.abspath(cleaned))
    cfg = _seed_library_config_if_missing(pl_dir=pl_dir, seed_folder=seed_folder)
    cfg['folders'] = [p for p in cfg['folders'] if p != ap]
    if not cfg['folders']:
        cfg['useDefaultMusicDir'] = False
    return save_library_config(cfg, pl_dir=pl_dir)


def set_use_default_dir(enabled, pl_dir=None, seed_folder=''):
    cfg = _seed_library_config_if_missing(pl_dir=pl_dir, seed_folder=seed_folder)
    cfg['useDefaultMusicDir'] = bool(enabled)
    return save_library_config(cfg, pl_dir=pl_dir)


def exclude_folder(path_str, pl_dir=None, seed_folder=''):
    cleaned = clean_path(path_str)
    if not cleaned:
        return {'ok': False, 'error': 'invalid-path'}
    ap = os.path.normpath(os.path.abspath(cleaned))
    cfg = _seed_library_config_if_missing(pl_dir=pl_dir, seed_folder=seed_folder)
    if ap not in cfg['excludedFolders'] and len(cfg['excludedFolders']) < 128:
        cfg['excludedFolders'].append(ap)
    return save_library_config(cfg, pl_dir=pl_dir)


def restore_excluded_folder(path_str, pl_dir=None):
    cleaned = clean_path(path_str)
    if not cleaned:
        return {'ok': False, 'error': 'invalid-path'}
    ap = os.path.normpath(os.path.abspath(cleaned))
    cfg = _seed_library_config_if_missing(pl_dir=pl_dir)
    cfg['excludedFolders'] = [p for p in cfg['excludedFolders'] if p != ap]
    return save_library_config(cfg, pl_dir=pl_dir)


def clear_excluded_folders(pl_dir=None):
    cfg = _seed_library_config_if_missing(pl_dir=pl_dir)
    cfg['excludedFolders'] = []
    return save_library_config(cfg, pl_dir=pl_dir)


def _default_session_state():
    return {
        'playlistId': '',
        'trackPath': '',
        'positionMs': 0,
        'viewMode': 'tracks',
        'selectedGroupKey': '',
        'sortMode': 'custom',
        'volume': 75,
        'muted': False,
        'shuffle': False,
        'repeatMode': 'all',
        'queuePaths': [],
        'updatedAt': 0,
    }


def _normalize_session_state(raw):
    base = _default_session_state()
    if not isinstance(raw, dict):
        return base
    pl_id = raw.get('playlistId')
    if isinstance(pl_id, str) and len(pl_id) <= 512:
        base['playlistId'] = pl_id
    tp = raw.get('trackPath')
    if isinstance(tp, str) and len(tp) <= 4096:
        cleaned = clean_path(tp)
        base['trackPath'] = os.path.abspath(cleaned) if cleaned else ''
    pos = raw.get('positionMs', 0)
    if isinstance(pos, (int, float)) and not isinstance(pos, bool) and math.isfinite(pos) and pos >= 0:
        base['positionMs'] = int(round(pos))
    vm = raw.get('viewMode')
    if vm in ('tracks', 'albums', 'folders'):
        base['viewMode'] = vm
    gk = raw.get('selectedGroupKey')
    if isinstance(gk, str) and len(gk) <= 1024 and not any(ord(ch) < 32 for ch in gk):
        base['selectedGroupKey'] = gk
    sm = raw.get('sortMode')
    if sm in ('custom', 'title', 'artist', 'album', 'duration', 'lossless'):
        base['sortMode'] = sm
    vol = raw.get('volume', 75)
    if isinstance(vol, (int, float)) and not isinstance(vol, bool) and math.isfinite(vol):
        base['volume'] = int(max(0, min(100, round(vol))))
    if isinstance(raw.get('muted'), bool):
        base['muted'] = raw['muted']
    if isinstance(raw.get('shuffle'), bool):
        base['shuffle'] = raw['shuffle']
    rep = raw.get('repeatMode')
    if rep in ('none', 'all', 'one'):
        base['repeatMode'] = rep
    qraw = raw.get('queuePaths')
    if isinstance(qraw, list):
        cleaned_q = []
        seen_q = set()
        for item in qraw:
            if not isinstance(item, str):
                continue
            cp = clean_path(item)
            if not cp:
                continue
            ap = os.path.abspath(cp)
            if ap not in seen_q:
                seen_q.add(ap)
                cleaned_q.append(ap)
            if len(cleaned_q) >= MAX_QUEUE_PATHS:
                break
        base['queuePaths'] = cleaned_q
    upd = raw.get('updatedAt', 0)
    if isinstance(upd, (int, float)) and not isinstance(upd, bool) and upd >= 0:
        base['updatedAt'] = int(upd)
    return base


def load_session_state(pl_dir=None, hydrate_queue=False, meta_cache=None, cache_root=None):
    path = state_file(pl_dir)
    state = _default_session_state()
    if path.is_file():
        try:
            data = json.loads(path.read_text(encoding='utf-8'))
            state = _normalize_session_state(data)
        except (OSError, json.JSONDecodeError):
            state = _default_session_state()
    # Drop missing files from restored queuePaths so stale entries never break playback
    existing_q = [p for p in state['queuePaths'] if os.path.isfile(p) and is_audio_file(p)]
    state['queuePaths'] = existing_q
    if state['trackPath'] and not (os.path.isfile(state['trackPath']) and is_audio_file(state['trackPath'])):
        state['trackPath'] = ''
        state['positionMs'] = 0
    if hydrate_queue:
        own_cache = meta_cache is None
        mc = music_metadata.MetadataCache(cache_root=cache_root) if own_cache else meta_cache
        cover_cache = {}
        state['queueTracks'] = [probe_track(p, cover_cache=cover_cache, meta_cache=mc) for p in existing_q]
        state['track'] = probe_track(state['trackPath'], cover_cache=cover_cache, meta_cache=mc) if state['trackPath'] else None
        if own_cache:
            mc.save()
    return {'ok': True, 'state': state}


def save_session_state(payload, pl_dir=None):
    if not isinstance(payload, dict):
        return {'ok': False, 'error': 'invalid-state'}
    state = _normalize_session_state(payload)
    state['updatedAt'] = int(time.time())
    try:
        _atomic_write_text(state_file(pl_dir), json.dumps(state, ensure_ascii=False, indent=2) + '\n')
    except OSError as exc:
        return {'ok': False, 'error': str(exc)}
    return {'ok': True, 'state': state}


def _load_history(pl_dir=None):
    path = history_file(pl_dir)
    if not path.is_file():
        return {'version': 1, 'recent': [], 'counts': {}}
    try:
        data = json.loads(path.read_text(encoding='utf-8'))
        if not isinstance(data, dict):
            return {'version': 1, 'recent': [], 'counts': {}}
        recent = [p for p in (data.get('recent') or []) if isinstance(p, str)]
        counts = data.get('counts') if isinstance(data.get('counts'), dict) else {}
        return {'version': 1, 'recent': recent[:MAX_HISTORY_RECENT], 'counts': counts}
    except (OSError, json.JSONDecodeError):
        return {'version': 1, 'recent': [], 'counts': {}}


def record_play(track_path, pl_dir=None, now=None):
    p = clean_path(track_path)
    if not p:
        return {'ok': False, 'error': 'invalid-track'}
    abs_p = os.path.abspath(p)
    if not os.path.isfile(abs_p) or not is_audio_file(abs_p):
        return {'ok': False, 'error': 'invalid-track'}
    hist = _load_history(pl_dir=pl_dir)
    ts = int(time.time()) if now is None else int(now)
    recent = [x for x in hist['recent'] if x != abs_p]
    recent.insert(0, abs_p)
    hist['recent'] = recent[:MAX_HISTORY_RECENT]
    entry = hist['counts'].get(abs_p)
    prev_count = int(entry.get('count', 0)) if isinstance(entry, dict) else 0
    new_count = prev_count + 1
    hist['counts'][abs_p] = {'count': new_count, 'lastPlayed': ts}
    try:
        _atomic_write_text(history_file(pl_dir), json.dumps(hist, ensure_ascii=False, indent=2) + '\n')
    except OSError as exc:
        return {'ok': False, 'error': str(exc)}
    return {'ok': True, 'path': abs_p, 'playCount': new_count, 'recentCount': len(hist['recent'])}


def _smart_recent_paths(pl_dir=None):
    hist = _load_history(pl_dir=pl_dir)
    return [p for p in hist['recent'] if os.path.isfile(p) and is_audio_file(p)]


def _smart_most_played_entries(pl_dir=None):
    hist = _load_history(pl_dir=pl_dir)
    rows = []
    for p, meta in hist['counts'].items():
        if not isinstance(meta, dict):
            continue
        cnt = int(meta.get('count', 0))
        lp = int(meta.get('lastPlayed', 0))
        if cnt > 0 and os.path.isfile(p) and is_audio_file(p):
            rows.append((p, cnt, lp))
    rows.sort(key=lambda r: (-r[1], -r[2], r[0].lower()))
    return [(r[0], r[1]) for r in rows[:MAX_HISTORY_RECENT]]


def _is_track_lossless(path_str, meta_cache=None):
    _fmt, static_lossless = format_info(path_str)
    if static_lossless:
        return True
    ext = os.path.splitext(path_str)[1].lower()
    if ext in ('.m4a', '.mp4', '.mka'):
        cached = meta_cache.get(path_str) if meta_cache is not None else None
        if cached is not None:
            return bool(cached.get('lossless'))
        meta = music_metadata.extract_metadata(path_str, meta_cache=meta_cache)
        return bool(meta.get('lossless'))
    return False


def _smart_lossless_paths(folder_files, meta_cache=None):
    return [p for p in folder_files if _is_track_lossless(p, meta_cache=meta_cache)]


def _playlist_order_key(playlist_id, folder=''):
    if not playlist_id or playlist_id == '__folder__':
        return 'folder:' + os.path.abspath(clean_path(folder) or default_music_dir())
    if playlist_id.startswith('file:'):
        return 'file:' + os.path.abspath(playlist_id[5:])
    return str(playlist_id)


def _load_saved_orders(pl_dir=None):
    path = orders_file(pl_dir)
    if not path.is_file():
        return {}
    try:
        data = json.loads(path.read_text(encoding='utf-8'))
        if isinstance(data, dict):
            return {k: v for k, v in data.items() if isinstance(k, str) and isinstance(v, list)}
    except Exception:
        pass
    return {}


def _save_playlist_order(key, paths, pl_dir=None):
    orders = _load_saved_orders(pl_dir)
    orders[key] = [p for p in paths if isinstance(p, str) and p][:MAX_TRACKS]
    _atomic_write_text(orders_file(pl_dir), json.dumps(orders, ensure_ascii=False, indent=2) + '\n')


def _apply_saved_order(items, key, path_fn, pl_dir=None):
    orders = _load_saved_orders(pl_dir)
    saved = orders.get(key)
    if not saved:
        return items
    rank = {p: idx for idx, p in enumerate(saved)}
    return sorted(items, key=lambda item: (0, rank[path_fn(item)]) if path_fn(item) in rank else (1, 0))


def waveform_cache_dir(override=None):
    if override is not None:
        return Path(override)
    xdg = os.environ.get('XDG_CACHE_HOME', '').strip()
    base = Path(xdg) if xdg else (Path.home() / '.cache')
    return base / 'edge-deck-studio' / 'waveforms'


def default_music_dir():
    env = os.environ.get('EDGE_MUSIC', '').strip()
    if env:
        return env
    for candidate in (Path.home() / 'Music', Path.home() / 'Musique'):
        if candidate.is_dir():
            return str(candidate)
    return str(Path.home() / 'Music')


def clean_path(raw):
    if not isinstance(raw, str):
        return ''
    p = raw.strip()
    if p.startswith('file://'):
        parsed = urllib.parse.urlparse(p)
        p = urllib.parse.unquote(parsed.path)
    if not p or len(p) > 2048 or any(ord(c) < 32 or ord(c) == 127 for c in p):
        return ''
    if p.startswith('~'):
        p = os.path.expanduser(p)
    return p


def path_to_file_url(path_str):
    return Path(path_str).resolve().as_uri() if path_str else ''


def is_audio_file(path_str):
    ext = os.path.splitext(str(path_str))[1].lower()
    return ext in AUDIO_FORMATS


def is_playlist_file(path_str):
    ext = os.path.splitext(str(path_str))[1].lower()
    return ext in PLAYLIST_EXTS


def is_cover_image_file(path_str):
    ext = os.path.splitext(str(path_str))[1].lower()
    return ext in COVER_IMAGE_EXTS


def find_folder_cover(track_path, cache=None):
    """Find best cover art image in the track's directory (most common image formats)."""
    abs_track = os.path.abspath(track_path)
    directory = os.path.dirname(abs_track)
    if not directory or not os.path.isdir(directory):
        return ''

    track_stem = Path(abs_track).stem.lower()
    folder_stem = Path(directory).name.lower()

    # Cache the directory image listing once per folder during playlist load.
    dir_images = None
    if cache is not None and directory in cache:
        dir_images = cache[directory]
    else:
        dir_images = []
        try:
            for entry in os.scandir(directory):
                if entry.name.startswith('.') or not entry.is_file():
                    continue
                if not is_cover_image_file(entry.name):
                    continue
                try:
                    st = entry.stat()
                    if st.st_size <= 0:
                        continue
                except OSError:
                    continue
                dir_images.append((entry.path, Path(entry.name).stem.lower(), st.st_size))
        except OSError:
            dir_images = []
        dir_images.sort(key=lambda item: item[0].lower())
        if cache is not None:
            cache[directory] = dir_images

    if not dir_images:
        # Fallback: check dedicated artwork subfolder (Covers/, Scans/, Artwork/...) and parent folder(s)
        found_parent, _src = music_index.find_cover_with_parents(
            track_path,
            '',
            is_cover_image_file,
            COVER_PRIORITY_STEMS,
            COVER_KEYWORDS,
            max_parent_levels=1,
        )
        # Only inherit parent cover when inside a disc subfolder (CD1/Disc 2/...) unless source_root bounds it
        if found_parent:
            parent_dir = os.path.normpath(os.path.dirname(found_parent))
            if parent_dir == directory or os.path.dirname(parent_dir) == directory:
                return found_parent
            is_disc_sub, _ = music_index._parse_disc_dir(os.path.basename(directory))
            if is_disc_sub:
                return found_parent
        return ''

    best_path = ''
    best_score = (999, 0, '')
    for img_path, stem, size in dir_images:
        if stem == track_stem:
            rank = 0
        elif stem in COVER_PRIORITY_STEMS:
            rank = 1 + COVER_PRIORITY_STEMS.index(stem)
        elif stem == folder_stem:
            rank = 40
        elif any(kw in stem for kw in COVER_KEYWORDS):
            rank = 50
        else:
            rank = 80
        # Prefer lower rank, then larger image (higher quality cover), then name.
        score = (rank, -size, img_path.lower())
        if score < best_score:
            best_score = score
            best_path = img_path
    return best_path


def format_info(path_str):
    ext = os.path.splitext(str(path_str))[1].lower()
    label, lossless = AUDIO_FORMATS.get(ext, (ext.lstrip('.').upper() or 'AUDIO', False))
    return label, lossless


def sanitize_playlist_name(name):
    if not isinstance(name, str):
        return ''
    cleaned = re.sub(r'[\\/\x00-\x1f\x7f:*?"<>|]+', ' ', name).strip()
    cleaned = re.sub(r'\s+', ' ', cleaned)
    return cleaned[:80].strip('.')


def _slug_for_name(name):
    cleaned = sanitize_playlist_name(name)
    if not cleaned:
        return ''
    # Keep readable Unicode names while avoiding unsafe path characters.
    return cleaned


def _atomic_write_text(path, text):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(f'.{path.name}.{os.getpid()}.tmp')
    tmp.write_text(text, encoding='utf-8')
    os.replace(tmp, path)


def _split_filename_meta(path_str):
    stem = Path(path_str).stem
    # Strip common leading track numbers like "01 - ", "01. ", "1_ "
    cleaned = re.sub(r'^\s*\d{1,3}\s*[-._)]\s+', '', stem).strip() or stem
    if ' - ' in cleaned:
        parts = cleaned.split(' - ', 1)
        artist = parts[0].strip()
        title = parts[1].strip()
        if artist and title:
            return title, artist
    return cleaned, ''


def probe_track(path_str, hint_title='', hint_artist='', hint_duration=-1, cover_cache=None, meta_cache=None, cache_root=None):
    abs_path = os.path.abspath(path_str)
    st = None
    is_file = False
    size = 0
    try:
        st = os.stat(abs_path)
        is_file = os.path.isfile(abs_path)
        size = st.st_size if is_file else 0
    except OSError:
        is_file = False
        size = 0
    exists = is_file and size > 0
    fmt, lossless = format_info(abs_path)
    fallback_title, fallback_artist = _split_filename_meta(abs_path)

    meta = {}
    if exists:
        if meta_cache is not None:
            meta = meta_cache.get_or_extract(abs_path, st=st)
        else:
            meta = music_metadata.extract_file_metadata(abs_path, cache_root=cache_root)

    if meta.get('format'):
        fmt = meta['format']
    if 'lossless' in meta and isinstance(meta['lossless'], bool):
        lossless = meta['lossless']

    title = meta.get('title') or hint_title or fallback_title
    artist = meta.get('artist') or hint_artist or fallback_artist
    album = meta.get('album') or ''
    album_artist = meta.get('albumArtist') or ''
    track_number = int(meta.get('trackNumber') or 0)
    year = str(meta.get('year') or '')
    genre = str(meta.get('genre') or '')
    duration = meta.get('duration', -1)
    if (duration is None or duration <= 0) and isinstance(hint_duration, (int, float)) and hint_duration > 0:
        duration = round(float(hint_duration), 2)

    embedded_cover = str(meta.get('embeddedCoverPath') or '')
    if embedded_cover and os.path.isfile(embedded_cover):
        cover_path = embedded_cover
        cover_source = 'embedded'
    else:
        cover_path = find_folder_cover(abs_path, cache=cover_cache) if is_file else ''
        cover_source = 'folder' if cover_path else ''

    return {
        'path': abs_path,
        'url': path_to_file_url(abs_path) if exists else '',
        'coverPath': cover_path,
        'coverUrl': path_to_file_url(cover_path) if cover_path else '',
        'coverSource': cover_source,
        'fileName': os.path.basename(abs_path),
        'title': title,
        'artist': artist,
        'albumArtist': album_artist,
        'album': album,
        'trackNumber': track_number,
        'year': year,
        'genre': genre,
        'duration': duration if isinstance(duration, (int, float)) and duration > 0 else 0,
        'format': fmt,
        'codec': str(meta.get('codec') or fmt),
        'lossless': lossless,
        'sampleRate': int(meta.get('sampleRate') or 0),
        'bitDepth': int(meta.get('bitDepth') or 0),
        'channels': int(meta.get('channels') or 0),
        'bitrateKbps': int(meta.get('bitrateKbps') or 0),
        'size': size,
        'empty': is_file and size == 0,
        'exists': exists,
    }


def _resolve_entry_path(raw_entry, base_dir):
    entry = raw_entry.strip()
    if not entry:
        return ''
    if re.match(r'^https?://', entry, re.IGNORECASE):
        return ''
    if entry.lower().startswith('file://'):
        parsed = urllib.parse.urlparse(entry)
        entry = urllib.parse.unquote(parsed.path)
    entry = entry.replace('\\', os.sep) if not os.path.isabs(entry) else entry
    if os.path.isabs(entry):
        return os.path.normpath(entry)
    return os.path.normpath(os.path.join(base_dir, entry))


def _read_text_auto(path_str):
    raw = Path(path_str).read_bytes()
    for enc in ('utf-8-sig', 'utf-8', 'latin-1'):
        try:
            return raw.decode(enc)
        except UnicodeDecodeError:
            continue
    return raw.decode('utf-8', errors='replace')


def parse_m3u(path_str):
    base_dir = os.path.dirname(os.path.abspath(path_str))
    text = _read_text_auto(path_str)
    entries = []
    pending_title = ''
    pending_artist = ''
    pending_dur = -1
    for raw_line in text.splitlines():
        line = raw_line.strip()
        if not line:
            continue
        if line.startswith('#'):
            if line.upper().startswith('#EXTINF:'):
                body = line[8:]
                dur_part, _, label_part = body.partition(',')
                try:
                    pending_dur = float(dur_part.strip().split()[0])
                except Exception:
                    pending_dur = -1
                label = label_part.strip()
                if ' - ' in label:
                    a, t = label.split(' - ', 1)
                    pending_artist = a.strip()
                    pending_title = t.strip()
                else:
                    pending_title = label
                    pending_artist = ''
            continue
        resolved = _resolve_entry_path(line, base_dir)
        if resolved:
            entries.append((resolved, pending_title, pending_artist, pending_dur))
        pending_title = ''
        pending_artist = ''
        pending_dur = -1
        if len(entries) >= MAX_TRACKS:
            break
    return entries


def parse_pls(path_str):
    base_dir = os.path.dirname(os.path.abspath(path_str))
    text = _read_text_auto(path_str)
    files = {}
    titles = {}
    lengths = {}
    for raw_line in text.splitlines():
        line = raw_line.strip()
        if not line or line.startswith(';') or line.startswith('#') or line.startswith('['):
            continue
        if '=' not in line:
            continue
        key, value = line.split('=', 1)
        k = key.strip().lower()
        v = value.strip()
        m_file = re.match(r'^file(\d+)$', k)
        if m_file:
            files[int(m_file.group(1))] = v
            continue
        m_title = re.match(r'^title(\d+)$', k)
        if m_title:
            titles[int(m_title.group(1))] = v
            continue
        m_len = re.match(r'^length(\d+)$', k)
        if m_len:
            try:
                lengths[int(m_len.group(1))] = float(v)
            except ValueError:
                pass
    entries = []
    for idx in sorted(files.keys()):
        resolved = _resolve_entry_path(files[idx], base_dir)
        if not resolved:
            continue
        label = titles.get(idx, '')
        artist, title = '', label
        if ' - ' in label:
            a, t = label.split(' - ', 1)
            artist, title = a.strip(), t.strip()
        entries.append((resolved, title, artist, lengths.get(idx, -1)))
        if len(entries) >= MAX_TRACKS:
            break
    return entries


def parse_xspf(path_str):
    base_dir = os.path.dirname(os.path.abspath(path_str))
    text = _read_text_auto(path_str)
    entries = []
    try:
        root = ET.fromstring(text)
    except ET.ParseError:
        return entries

    def _local(tag):
        return tag.rsplit('}', 1)[-1].lower() if '}' in tag else tag.lower()

    for elem in root.iter():
        if _local(elem.tag) != 'track':
            continue
        location = ''
        title = ''
        creator = ''
        duration_sec = -1
        for child in elem:
            name = _local(child.tag)
            val = (child.text or '').strip()
            if name == 'location' and val and not location:
                location = val
            elif name == 'title' and val:
                title = val
            elif name == 'creator' and val:
                creator = val
            elif name == 'duration' and val:
                try:
                    # XSPF duration is in milliseconds.
                    duration_sec = float(val) / 1000.0
                except ValueError:
                    pass
        if location:
            resolved = _resolve_entry_path(location, base_dir)
            if resolved:
                entries.append((resolved, title, creator, duration_sec))
        if len(entries) >= MAX_TRACKS:
            break
    return entries


def parse_playlist_file(path_str):
    ext = os.path.splitext(path_str)[1].lower()
    if ext in ('.m3u', '.m3u8'):
        return parse_m3u(path_str)
    if ext == '.pls':
        return parse_pls(path_str)
    if ext == '.xspf':
        return parse_xspf(path_str)
    return []


def format_m3u8(tracks):
    lines = ['#EXTM3U']
    for tr in tracks:
        path = tr.get('path', '')
        if not path:
            continue
        dur = int(round(tr.get('duration') or 0))
        dur_val = dur if dur > 0 else -1
        artist = (tr.get('artist') or '').strip()
        title = (tr.get('title') or Path(path).stem).strip()
        display = f'{artist} - {title}' if artist else title
        lines.append(f'#EXTINF:{dur_val},{display}')
        lines.append(path)
    return '\n'.join(lines) + '\n'


def format_pls(tracks):
    lines = ['[playlist]']
    valid = [t for t in tracks if t.get('path')]
    for idx, tr in enumerate(valid, start=1):
        path = tr['path']
        artist = (tr.get('artist') or '').strip()
        title = (tr.get('title') or Path(path).stem).strip()
        display = f'{artist} - {title}' if artist else title
        dur = int(round(tr.get('duration') or 0))
        lines.append(f'File{idx}={path}')
        lines.append(f'Title{idx}={display}')
        lines.append(f'Length{idx}={dur if dur > 0 else -1}')
    lines.append(f'NumberOfEntries={len(valid)}')
    lines.append('Version=2')
    return '\n'.join(lines) + '\n'


def format_xspf(tracks, title=''):
    root = ET.Element('playlist', {'version': '1', 'xmlns': 'http://xspf.org/ns/0/'})
    if title:
        t_el = ET.SubElement(root, 'title')
        t_el.text = title
    tl = ET.SubElement(root, 'trackList')
    for tr in tracks:
        path = tr.get('path', '')
        if not path:
            continue
        t_node = ET.SubElement(tl, 'track')
        ET.SubElement(t_node, 'location').text = Path(path).as_uri()
        if tr.get('title'):
            ET.SubElement(t_node, 'title').text = str(tr['title'])
        if tr.get('artist'):
            ET.SubElement(t_node, 'creator').text = str(tr['artist'])
        if tr.get('album'):
            ET.SubElement(t_node, 'album').text = str(tr['album'])
        dur = tr.get('duration') or 0
        if dur > 0:
            ET.SubElement(t_node, 'duration').text = str(int(round(dur * 1000)))
    return '<?xml version="1.0" encoding="UTF-8"?>\n' + ET.tostring(root, encoding='unicode') + '\n'


def _normalize_dir_set(paths):
    out = set()
    if not paths:
        return out
    for raw in paths:
        if not isinstance(raw, str):
            continue
        p = clean_path(raw)
        if not p:
            continue
        out.add(os.path.normpath(os.path.abspath(p)))
        try:
            out.add(os.path.normpath(os.path.realpath(p)))
        except OSError:
            pass
    return out


def _is_excluded_dir(dir_path, excluded_set):
    if not excluded_set or not dir_path:
        return False
    ap = os.path.normpath(os.path.abspath(dir_path))
    if ap in excluded_set:
        return True
    try:
        rp = os.path.normpath(os.path.realpath(dir_path))
        if rp in excluded_set:
            return True
    except OSError:
        pass
    return False


def _resolve_source_folders(folder_path='', extra_folders=None, use_default_dir=True):
    primary = clean_path(folder_path) if folder_path else ''
    single_playlist = ''
    folders = []
    seen = set()

    def _add_dir(raw):
        p = clean_path(raw) if isinstance(raw, str) else ''
        if not p or not os.path.isdir(p):
            return
        ap = os.path.normpath(os.path.abspath(p))
        if ap not in seen:
            seen.add(ap)
            folders.append(ap)

    if primary:
        if os.path.isfile(primary) and is_playlist_file(primary):
            single_playlist = os.path.abspath(primary)
            _add_dir(os.path.dirname(single_playlist))
        else:
            _add_dir(primary)

    if isinstance(extra_folders, (list, tuple)):
        for ef in extra_folders:
            _add_dir(ef)

    if not folders and not primary and use_default_dir:
        _add_dir(default_music_dir())

    return single_playlist, folders


def scan_audio_folder(folder_path, max_tracks=MAX_TRACKS, excluded_dirs=None):
    folder = clean_path(folder_path)
    if not folder or not os.path.isdir(folder):
        return []
    excl = _normalize_dir_set(excluded_dirs)
    if _is_excluded_dir(folder, excl):
        return []
    found = []
    base_depth = folder.rstrip(os.sep).count(os.sep)
    for root_dir, dirnames, filenames in os.walk(folder):
        if _is_excluded_dir(root_dir, excl):
            dirnames[:] = []
            continue
        depth = root_dir.rstrip(os.sep).count(os.sep) - base_depth
        dirnames[:] = sorted(
            d for d in dirnames
            if not d.startswith('.') and not _is_excluded_dir(os.path.join(root_dir, d), excl)
        )
        if depth >= MAX_SCAN_DEPTH:
            dirnames[:] = []
        for fname in sorted(filenames, key=lambda s: s.lower()):
            if fname.startswith('.'):
                continue
            full = os.path.join(root_dir, fname)
            if is_audio_file(full):
                try:
                    if os.path.getsize(full) <= 0:
                        continue
                except OSError:
                    continue
                found.append(full)
                if len(found) >= max_tracks:
                    return found
    return found


def scan_audio_folders(folders, max_tracks=MAX_TRACKS, excluded_dirs=None):
    found = []
    seen = set()
    for folder in (folders or []):
        if len(found) >= max_tracks:
            break
        for full in scan_audio_folder(folder, max_tracks=max_tracks - len(found), excluded_dirs=excluded_dirs):
            ap = os.path.abspath(full)
            if ap in seen:
                continue
            seen.add(ap)
            found.append(ap)
            if len(found) >= max_tracks:
                break
    return found


def scan_folder_playlists(folder_path, excluded_dirs=None):
    folder = clean_path(folder_path)
    if not folder or not os.path.isdir(folder):
        return []
    excl = _normalize_dir_set(excluded_dirs)
    if _is_excluded_dir(folder, excl):
        return []
    found = []
    base_depth = folder.rstrip(os.sep).count(os.sep)
    for root_dir, dirnames, filenames in os.walk(folder):
        if _is_excluded_dir(root_dir, excl):
            dirnames[:] = []
            continue
        depth = root_dir.rstrip(os.sep).count(os.sep) - base_depth
        dirnames[:] = sorted(
            d for d in dirnames
            if not d.startswith('.') and not _is_excluded_dir(os.path.join(root_dir, d), excl)
        )
        if depth >= 3:
            dirnames[:] = []
        for fname in sorted(filenames, key=lambda s: s.lower()):
            if fname.startswith('.'):
                continue
            full = os.path.join(root_dir, fname)
            if is_playlist_file(full):
                found.append(full)
    return found


def _managed_playlist_path(playlist_id, pl_dir):
    if not isinstance(playlist_id, str) or not playlist_id.startswith('managed:'):
        return None
    fname = playlist_id[8:]
    if not fname or '/' in fname or '\\' in fname or fname in ('.', '..') or not fname.endswith('.m3u8'):
        return None
    target = (Path(pl_dir) / fname).resolve()
    root = Path(pl_dir).resolve()
    try:
        target.relative_to(root)
    except ValueError:
        return None
    return target


def favorites_paths(pl_dir=None):
    pdir = playlists_dir(pl_dir)
    fav_path = pdir / FAVORITES_FILENAME
    if not fav_path.is_file():
        return []
    seen = set()
    out = []
    for (p, _t, _a, _d) in parse_m3u(str(fav_path)):
        if not p:
            continue
        ap = os.path.abspath(p)
        if ap not in seen:
            seen.add(ap)
            out.append(ap)
    return out


def _estimate_entries_duration(entries, meta_cache):
    total = 0.0
    for item in entries:
        if isinstance(item, tuple):
            p = item[0]
            hint = item[3] if len(item) > 3 else 0.0
        else:
            p = item
            hint = 0.0
        if hint and hint > 0:
            total += float(hint)
            continue
        if not p or not os.path.isfile(p):
            continue
        try:
            cached = meta_cache.get(p) if meta_cache is not None else None
            if cached and cached.get('duration', 0) > 0:
                total += float(cached['duration'])
                continue
            meta = music_metadata.extract_metadata(p, meta_cache=meta_cache)
            if meta.get('duration', 0) > 0:
                total += float(meta['duration'])
        except Exception:
            continue
    return round(total, 1)


def _resolve_effective_sources(folder_path='', pl_dir=None, extra_folders=None, excluded_folders=None, use_default_dir=None):
    """Resolve active source folders, exclusions and exposed profile libraryConfig.

    Profile-level music-library.json is the shared authority across all music_player
    widgets in the active profile (persisted even if widgets are deleted).
    Explicit Python/CLI overrides remain honored when no profile file overrides them.
    """
    explicit_override = (
        extra_folders is not None
        or excluded_folders is not None
        or use_default_dir is not None
    )
    cfg = load_library_config(pl_dir=pl_dir)
    if cfg['exists'] and not explicit_override:
        folders_in = list(cfg['folders'])
        primary = folders_in[0] if folders_in else ''
        extras = folders_in[1:] if len(folders_in) > 1 else []
        excl = list(cfg['excludedFolders'])
        use_def = bool(cfg['useDefaultMusicDir'])
        single_pl, src_folders = _resolve_source_folders(primary, extra_folders=extras, use_default_dir=use_def)
        exposed = {
            'folders': folders_in,
            'excludedFolders': excl,
            'useDefaultMusicDir': use_def,
            'persisted': True,
        }
        return single_pl, src_folders, excl, exposed

    use_def = True if use_default_dir is None else bool(use_default_dir)
    excl = _normalize_folder_list(excluded_folders or [], limit=128)
    single_pl, src_folders = _resolve_source_folders(folder_path, extra_folders=extra_folders, use_default_dir=use_def)
    raw_folders = []
    if folder_path:
        cp = clean_path(folder_path)
        if cp:
            raw_folders.append(os.path.normpath(os.path.abspath(cp)))
    for ef in _normalize_folder_list(extra_folders or [], limit=32):
        if ef not in raw_folders:
            raw_folders.append(ef)
    exposed = {
        'folders': raw_folders,
        'excludedFolders': excl,
        'useDefaultMusicDir': use_def,
        'persisted': bool(cfg['exists']),
    }
    return single_pl, src_folders, excl, exposed


def _effective_cache_root(pl_dir=None, cache_root=None):
    if cache_root is not None:
        return cache_root
    if pl_dir is not None:
        return Path(pl_dir) / '.cache'
    return None


def sync_library_index(folder_path='', pl_dir=None, cache_root=None, extra_folders=None, excluded_folders=None, use_default_dir=None, progress_cb=None):
    croot = _effective_cache_root(pl_dir=pl_dir, cache_root=cache_root)
    _single_pl, source_folders, effective_excluded, _lib_cfg = _resolve_effective_sources(
        folder_path, pl_dir=pl_dir, extra_folders=extra_folders,
        excluded_folders=excluded_folders, use_default_dir=use_default_dir,
    )
    res = music_index.sync_index(
        source_folders,
        excluded_folders=effective_excluded,
        is_audio_fn=is_audio_file,
        format_info_fn=format_info,
        is_cover_fn=is_cover_image_file,
        cover_priority_stems=COVER_PRIORITY_STEMS,
        cover_keywords=COVER_KEYWORDS,
        cache_root=croot,
        progress_cb=progress_cb,
    )
    res['folders'] = source_folders
    res['stats'] = music_index.library_stats(cache_root=croot)
    return res


def _ensure_index_ready(source_folders, effective_excluded, pl_dir=None, cache_root=None):
    croot = _effective_cache_root(pl_dir=pl_dir, cache_root=cache_root)
    expected_sig = music_index._sources_signature(source_folders, effective_excluded)
    stats = music_index.library_stats(cache_root=croot)
    if not stats['exists'] or stats['signature'] != expected_sig:
        music_index.sync_index(
            source_folders,
            excluded_folders=effective_excluded,
            is_audio_fn=is_audio_file,
            format_info_fn=format_info,
            is_cover_fn=is_cover_image_file,
            cover_priority_stems=COVER_PRIORITY_STEMS,
            cover_keywords=COVER_KEYWORDS,
            cache_root=croot,
        )
        stats = music_index.library_stats(cache_root=croot)
    return stats


def query_library_tracks(playlist_id='__folder__', search='', sort_mode='custom', offset=0, limit=300, folder_path='', letter='', pl_dir=None, cache_root=None, extra_folders=None, excluded_folders=None, use_default_dir=None):
    croot = _effective_cache_root(pl_dir=pl_dir, cache_root=cache_root)
    _single_pl, source_folders, effective_excluded, _lib_cfg = _resolve_effective_sources(
        folder_path, pl_dir=pl_dir, extra_folders=extra_folders,
        excluded_folders=excluded_folders, use_default_dir=use_default_dir,
    )
    _ensure_index_ready(source_folders, effective_excluded, pl_dir=pl_dir, cache_root=croot)
    lossless_only = (playlist_id == SMART_LOSSLESS_ID)
    res = music_index.query_tracks(
        search=search, sort_mode=sort_mode, lossless_only=lossless_only,
        offset=offset, limit=limit, letter=letter, cache_root=croot,
    )
    res['playlistId'] = SMART_LOSSLESS_ID if lossless_only else '__folder__'
    if lossless_only:
        res['name'] = tr('backend.music.smartLossless', 'Lossless')
    elif len(source_folders) > 1:
        res['name'] = tr('backend.music.libraryFoldersCount', f'Bibliothèque ({len(source_folders)} dossiers)', count=len(source_folders))
    elif len(source_folders) == 1:
        res['name'] = Path(source_folders[0]).name or tr('backend.music.musicFolder', 'Dossier musical')
    else:
        res['name'] = tr('backend.music.libraryNoFolders', 'Bibliothèque (aucun dossier)')
    res['editable'] = False
    res['isSmart'] = lossless_only
    res['favoritesPaths'] = favorites_paths(pl_dir=pl_dir)
    return res


def query_library_groups(playlist_id='__folder__', mode='albums', search='', offset=0, limit=160, folder_path='', letter='', pl_dir=None, cache_root=None, extra_folders=None, excluded_folders=None, use_default_dir=None):
    croot = _effective_cache_root(pl_dir=pl_dir, cache_root=cache_root)
    _single_pl, source_folders, effective_excluded, _lib_cfg = _resolve_effective_sources(
        folder_path, pl_dir=pl_dir, extra_folders=extra_folders,
        excluded_folders=excluded_folders, use_default_dir=use_default_dir,
    )
    _ensure_index_ready(source_folders, effective_excluded, pl_dir=pl_dir, cache_root=croot)
    lossless_only = (playlist_id == SMART_LOSSLESS_ID)
    res = music_index.query_groups(
        mode=mode, search=search, lossless_only=lossless_only,
        offset=offset, limit=limit, letter=letter, cache_root=croot,
    )
    res['playlistId'] = SMART_LOSSLESS_ID if lossless_only else '__folder__'
    return res


def query_library_group_tracks(playlist_id='__folder__', mode='albums', group_key='', folder_path='', pl_dir=None, cache_root=None, extra_folders=None, excluded_folders=None, use_default_dir=None):
    croot = _effective_cache_root(pl_dir=pl_dir, cache_root=cache_root)
    _single_pl, source_folders, effective_excluded, _lib_cfg = _resolve_effective_sources(
        folder_path, pl_dir=pl_dir, extra_folders=extra_folders,
        excluded_folders=excluded_folders, use_default_dir=use_default_dir,
    )
    _ensure_index_ready(source_folders, effective_excluded, pl_dir=pl_dir, cache_root=croot)
    lossless_only = (playlist_id == SMART_LOSSLESS_ID)
    res = music_index.query_group_tracks(
        mode=mode, group_key=group_key, lossless_only=lossless_only, cache_root=croot,
    )
    res['playlistId'] = SMART_LOSSLESS_ID if lossless_only else '__folder__'
    return res


def query_library_random_tracks(playlist_id='__folder__', search='', limit=50, exclude_path='', folder_path='', pl_dir=None, cache_root=None, extra_folders=None, excluded_folders=None, use_default_dir=None):
    croot = _effective_cache_root(pl_dir=pl_dir, cache_root=cache_root)
    _single_pl, source_folders, effective_excluded, _lib_cfg = _resolve_effective_sources(
        folder_path, pl_dir=pl_dir, extra_folders=extra_folders,
        excluded_folders=excluded_folders, use_default_dir=use_default_dir,
    )
    _ensure_index_ready(source_folders, effective_excluded, pl_dir=pl_dir, cache_root=croot)
    lossless_only = (playlist_id == SMART_LOSSLESS_ID)
    res = music_index.query_random_tracks(
        search=search, lossless_only=lossless_only, limit=limit, exclude_path=exclude_path, cache_root=croot,
    )
    res['playlistId'] = SMART_LOSSLESS_ID if lossless_only else '__folder__'
    return res


def list_playlists(folder_path='', pl_dir=None, cache_root=None, extra_folders=None, excluded_folders=None, use_default_dir=None, fast=False):
    pdir = playlists_dir(pl_dir)
    croot = _effective_cache_root(pl_dir=pl_dir, cache_root=cache_root)
    single_playlist, source_folders, effective_excluded, lib_cfg = _resolve_effective_sources(
        folder_path, pl_dir=pl_dir, extra_folders=extra_folders,
        excluded_folders=excluded_folders, use_default_dir=use_default_dir,
    )
    folder = source_folders[0] if source_folders else ''

    meta_cache = music_metadata.MetadataCache(cache_root=croot)
    favs = favorites_paths(pl_dir=pl_dir)

    expected_sig = music_index._sources_signature(source_folders, effective_excluded)
    idx_stats = music_index.library_stats(cache_root=croot)
    needs_index_sync = (not idx_stats['exists']) or (idx_stats['signature'] != expected_sig)
    if needs_index_sync and not fast:
        if source_folders:
            music_index.sync_index(
                source_folders,
                excluded_folders=effective_excluded,
                is_audio_fn=is_audio_file,
                format_info_fn=format_info,
                is_cover_fn=is_cover_image_file,
                cover_priority_stems=COVER_PRIORITY_STEMS,
                cover_keywords=COVER_KEYWORDS,
                cache_root=croot,
            )
            idx_stats = music_index.library_stats(cache_root=croot)
            needs_index_sync = False
        else:
            idx_stats = {'exists': True, 'totalCount': 0, 'totalDuration': 0.0, 'losslessCount': 0, 'losslessDuration': 0.0, 'albumCount': 0, 'folderCount': 0, 'signature': expected_sig}
            needs_index_sync = False

    items = []
    if single_playlist:
        entries = parse_playlist_file(single_playlist)
        items.append({
            'id': 'file:' + single_playlist,
            'name': Path(single_playlist).stem,
            'kind': 'file',
            'path': single_playlist,
            'format': Path(single_playlist).suffix.lstrip('.').upper(),
            'editable': False,
            'isFavorites': False,
            'isSmart': False,
            'count': len(entries),
            'totalDuration': _estimate_entries_duration(entries, meta_cache),
        })

    if len(source_folders) > 1:
        folder_label = tr('backend.music.libraryFoldersCount', f'Bibliothèque ({len(source_folders)} dossiers)', count=len(source_folders))
    elif len(source_folders) == 1:
        folder_label = Path(source_folders[0]).name or tr('backend.music.musicFolder', 'Dossier musical')
    else:
        folder_label = tr('backend.music.libraryNoFolders', 'Bibliothèque (aucun dossier)')
    folder_count = idx_stats['totalCount'] if source_folders else 0
    folder_dur = idx_stats['totalDuration'] if source_folders else 0.0
    items.append({
        'id': '__folder__',
        'name': folder_label,
        'kind': 'folder',
        'path': folder,
        'folders': source_folders,
        'format': 'DIR',
        'editable': False,
        'isFavorites': False,
        'isSmart': False,
        'indexed': True,
        'count': folder_count,
        'totalDuration': folder_dur,
    })

    # Managed .m3u8 playlists (created/imported in EdgeDeck; Favoris pinned first)
    if pdir.is_dir():
        managed_entries = [
            entry for entry in pdir.iterdir()
            if entry.is_file() and entry.suffix.lower() == '.m3u8' and not entry.name.startswith('.')
        ]
        managed_entries.sort(key=lambda p: (0 if p.name == FAVORITES_FILENAME else 1, p.name.lower()))
        for entry in managed_entries:
            parsed = parse_m3u(str(entry))
            items.append({
                'id': 'managed:' + entry.name,
                'name': entry.stem,
                'kind': 'managed',
                'path': str(entry.resolve()),
                'format': 'M3U8',
                'editable': True,
                'isFavorites': entry.name == FAVORITES_FILENAME,
                'isSmart': False,
                'count': len(parsed),
                'totalDuration': _estimate_entries_duration(parsed, meta_cache),
            })

    # Smart dynamic views (recent, most played, lossless)
    recent_paths = _smart_recent_paths(pl_dir=pl_dir)
    most_played_entries = _smart_most_played_entries(pl_dir=pl_dir)
    most_played_paths = [p for (p, _c) in most_played_entries]
    lossless_count = idx_stats['losslessCount'] if source_folders else 0
    lossless_dur = idx_stats['losslessDuration'] if source_folders else 0.0
    items.extend([
        {
            'id': SMART_RECENT_ID,
            'name': tr('backend.music.smartRecent', 'Récemment écoutés'),
            'kind': 'smart',
            'smartKind': 'recent',
            'path': '',
            'format': 'SMART',
            'editable': False,
            'isFavorites': False,
            'isSmart': True,
            'count': len(recent_paths),
            'totalDuration': _estimate_entries_duration(recent_paths, meta_cache),
        },
        {
            'id': SMART_MOST_PLAYED_ID,
            'name': tr('backend.music.smartMostPlayed', 'Les plus joués'),
            'kind': 'smart',
            'smartKind': 'most_played',
            'path': '',
            'format': 'SMART',
            'editable': False,
            'isFavorites': False,
            'isSmart': True,
            'count': len(most_played_paths),
            'totalDuration': _estimate_entries_duration(most_played_paths, meta_cache),
        },
        {
            'id': SMART_LOSSLESS_ID,
            'name': tr('backend.music.smartLossless', 'Lossless'),
            'kind': 'smart',
            'smartKind': 'lossless',
            'path': folder,
            'format': 'HD',
            'editable': False,
            'isFavorites': False,
            'isSmart': True,
            'indexed': True,
            'count': lossless_count,
            'totalDuration': lossless_dur,
        },
    ])

    # Standard playlists discovered in the configured music folders (skip when --fast on unindexed giant trees)
    seen_paths = {it['path'] for it in items if it.get('path')}
    if not (fast and needs_index_sync):
        for src_dir in source_folders:
            for pl_file in scan_folder_playlists(src_dir, excluded_dirs=effective_excluded):
                abs_pl = os.path.abspath(pl_file)
                if abs_pl in seen_paths:
                    continue
                seen_paths.add(abs_pl)
                parsed = parse_playlist_file(abs_pl)
                items.append({
                    'id': 'file:' + abs_pl,
                    'name': Path(abs_pl).stem,
                    'kind': 'file',
                    'path': abs_pl,
                    'format': Path(abs_pl).suffix.lstrip('.').upper(),
                    'editable': False,
                    'isFavorites': False,
                    'isSmart': False,
                    'count': len(parsed),
                    'totalDuration': _estimate_entries_duration(parsed, meta_cache),
                })

    session_res = load_session_state(pl_dir=pl_dir, hydrate_queue=True, meta_cache=meta_cache)
    meta_cache.save()
    return {
        'ok': True,
        'folder': folder,
        'folders': source_folders,
        'folderExists': bool(source_folders),
        'defaultDir': default_music_dir(),
        'playlistsDir': str(pdir),
        'ffmpeg': bool(shutil.which('ffmpeg')),
        'favoritesPaths': favs,
        'libraryConfig': lib_cfg,
        'indexStats': idx_stats,
        'needsIndexSync': needs_index_sync,
        'session': session_res['state'],
        'playlists': items,
    }


def load_playlist(playlist_id, folder_path='', pl_dir=None, cache_root=None, extra_folders=None, excluded_folders=None, use_default_dir=None):
    pdir = playlists_dir(pl_dir)
    _single_pl, source_folders, effective_excluded, _lib_cfg = _resolve_effective_sources(
        folder_path, pl_dir=pl_dir, extra_folders=extra_folders,
        excluded_folders=excluded_folders, use_default_dir=use_default_dir,
    )
    folder = source_folders[0] if source_folders else ''

    cover_cache = {}
    meta_cache = music_metadata.MetadataCache(cache_root=cache_root)
    favs = favorites_paths(pl_dir=pl_dir)
    if playlist_id == SMART_RECENT_ID:
        paths = _smart_recent_paths(pl_dir=pl_dir)
        tracks = [probe_track(f, cover_cache=cover_cache, meta_cache=meta_cache) for f in paths]
        meta_cache.save()
        return {
            'ok': True,
            'playlistId': SMART_RECENT_ID,
            'name': tr('backend.music.smartRecent', 'Récemment écoutés'),
            'editable': False,
            'isSmart': True,
            'smartKind': 'recent',
            'tracks': tracks,
            'count': len(tracks),
            'totalDuration': round(sum(t.get('duration', 0) for t in tracks), 2),
            'favoritesPaths': favs,
        }

    if playlist_id == SMART_MOST_PLAYED_ID:
        entries = _smart_most_played_entries(pl_dir=pl_dir)
        tracks = []
        for (f, cnt) in entries:
            track = probe_track(f, cover_cache=cover_cache, meta_cache=meta_cache)
            track['playCount'] = cnt
            tracks.append(track)
        meta_cache.save()
        return {
            'ok': True,
            'playlistId': SMART_MOST_PLAYED_ID,
            'name': tr('backend.music.smartMostPlayed', 'Les plus joués'),
            'editable': False,
            'isSmart': True,
            'smartKind': 'most_played',
            'tracks': tracks,
            'count': len(tracks),
            'totalDuration': round(sum(t.get('duration', 0) for t in tracks), 2),
            'favoritesPaths': favs,
        }

    if playlist_id == SMART_LOSSLESS_ID:
        folder_files = scan_audio_folders(source_folders, excluded_dirs=effective_excluded)
        paths = _smart_lossless_paths(folder_files, meta_cache=meta_cache)
        tracks = [probe_track(f, cover_cache=cover_cache, meta_cache=meta_cache) for f in paths]
        meta_cache.save()
        return {
            'ok': True,
            'playlistId': SMART_LOSSLESS_ID,
            'name': tr('backend.music.smartLossless', 'Lossless'),
            'editable': False,
            'isSmart': True,
            'smartKind': 'lossless',
            'tracks': tracks,
            'count': len(tracks),
            'totalDuration': round(sum(t.get('duration', 0) for t in tracks), 2),
            'favoritesPaths': favs,
        }

    if not playlist_id or playlist_id == '__folder__':
        files = scan_audio_folders(source_folders, excluded_dirs=effective_excluded)
        order_key = _playlist_order_key('__folder__', '|'.join(source_folders) if len(source_folders) > 1 else folder)
        files = _apply_saved_order(files, order_key, lambda p: os.path.abspath(p), pl_dir=pl_dir)
        tracks = [probe_track(f, cover_cache=cover_cache, meta_cache=meta_cache) for f in files]
        meta_cache.save()
        if len(source_folders) > 1:
            folder_name = tr('backend.music.libraryFoldersCount', f'Bibliothèque ({len(source_folders)} dossiers)', count=len(source_folders))
        elif len(source_folders) == 1:
            folder_name = Path(source_folders[0]).name or tr('backend.music.musicFolder', 'Dossier musical')
        else:
            folder_name = tr('backend.music.libraryNoFolders', 'Bibliothèque (aucun dossier)')
        return {
            'ok': True,
            'playlistId': '__folder__',
            'name': folder_name,
            'editable': False,
            'tracks': tracks,
            'count': len(tracks),
            'totalDuration': round(sum(t.get('duration', 0) for t in tracks), 2),
            'favoritesPaths': favs,
        }

    if playlist_id.startswith('managed:'):
        pl_path = _managed_playlist_path(playlist_id, pdir)
        if pl_path is None or not pl_path.is_file():
            return {'ok': False, 'error': 'playlist-not-found', 'tracks': []}
        entries = parse_m3u(str(pl_path))
        tracks = [probe_track(p, t, a, d, cover_cache=cover_cache, meta_cache=meta_cache) for (p, t, a, d) in entries]
        meta_cache.save()
        return {
            'ok': True,
            'playlistId': playlist_id,
            'name': pl_path.stem,
            'path': str(pl_path),
            'editable': True,
            'isFavorites': pl_path.name == FAVORITES_FILENAME,
            'tracks': tracks,
            'count': len(tracks),
            'totalDuration': round(sum(t.get('duration', 0) for t in tracks), 2),
            'favoritesPaths': favs,
        }

    file_path = playlist_id[5:] if playlist_id.startswith('file:') else playlist_id
    file_path = clean_path(file_path)
    if not file_path or not os.path.isfile(file_path) or not is_playlist_file(file_path):
        return {'ok': False, 'error': 'playlist-not-found', 'tracks': []}
    entries = parse_playlist_file(file_path)
    abs_pl = os.path.abspath(file_path)
    order_key = _playlist_order_key('file:' + abs_pl, folder)
    entries = _apply_saved_order(entries, order_key, lambda e: os.path.abspath(e[0]), pl_dir=pl_dir)
    tracks = [probe_track(p, t, a, d, cover_cache=cover_cache, meta_cache=meta_cache) for (p, t, a, d) in entries]
    meta_cache.save()
    return {
        'ok': True,
        'playlistId': 'file:' + abs_pl,
        'name': Path(file_path).stem,
        'path': abs_pl,
        'editable': False,
        'tracks': tracks,
        'count': len(tracks),
        'totalDuration': round(sum(t.get('duration', 0) for t in tracks), 2),
        'favoritesPaths': favs,
    }


def create_playlist(name, pl_dir=None):
    pdir = playlists_dir(pl_dir)
    slug = _slug_for_name(name)
    if not slug:
        return {'ok': False, 'error': 'invalid-name'}
    pdir.mkdir(parents=True, exist_ok=True)
    candidate = pdir / f'{slug}.m3u8'
    suffix = 2
    while candidate.exists():
        candidate = pdir / f'{slug} ({suffix}).m3u8'
        suffix += 1
    _atomic_write_text(candidate, '#EXTM3U\n')
    return {
        'ok': True,
        'playlistId': 'managed:' + candidate.name,
        'name': candidate.stem,
        'path': str(candidate.resolve()),
    }


def rename_playlist(playlist_id, new_name, pl_dir=None):
    pdir = playlists_dir(pl_dir)
    src = _managed_playlist_path(playlist_id, pdir)
    if src is None or not src.is_file():
        return {'ok': False, 'error': 'playlist-not-found'}
    slug = _slug_for_name(new_name)
    if not slug:
        return {'ok': False, 'error': 'invalid-name'}
    dst = pdir / f'{slug}.m3u8'
    if dst.resolve() == src.resolve():
        return {'ok': True, 'oldPlaylistId': playlist_id, 'playlistId': playlist_id, 'name': src.stem, 'path': str(src)}
    if dst.exists():
        return {'ok': False, 'error': 'already-exists'}
    os.replace(src, dst)
    new_id = 'managed:' + dst.name
    orders = _load_saved_orders(pl_dir=pl_dir)
    if playlist_id in orders:
        orders[new_id] = orders.pop(playlist_id)
        try:
            _atomic_write_text(orders_file(pl_dir), json.dumps(orders, ensure_ascii=False, indent=2) + '\n')
        except OSError:
            pass
    return {
        'ok': True,
        'oldPlaylistId': playlist_id,
        'playlistId': new_id,
        'name': dst.stem,
        'path': str(dst.resolve()),
    }


def duplicate_playlist(playlist_id, new_name='', folder_path='', pl_dir=None, cache_root=None, extra_folders=None, excluded_folders=None, use_default_dir=None):
    loaded = load_playlist(
        playlist_id, folder_path=folder_path, pl_dir=pl_dir, cache_root=cache_root,
        extra_folders=extra_folders, excluded_folders=excluded_folders, use_default_dir=use_default_dir,
    )
    if not loaded.get('ok'):
        return loaded
    desired = (new_name or '').strip() or f"{loaded.get('name') or 'Playlist'} (copie)"
    created = create_playlist(desired, pl_dir=pl_dir)
    if not created.get('ok'):
        return created
    tracks = loaded.get('tracks') or []
    _atomic_write_text(created['path'], format_m3u8(tracks))
    created['count'] = len(tracks)
    created['totalDuration'] = round(sum(t.get('duration', 0) for t in tracks), 2)
    return created


def toggle_favorite(track_path, pl_dir=None, cache_root=None):
    p = clean_path(track_path)
    if not p:
        return {'ok': False, 'error': 'invalid-track'}
    abs_p = os.path.abspath(p)
    pdir = playlists_dir(pl_dir)
    fav_path = pdir / FAVORITES_FILENAME
    cover_cache = {}
    meta_cache = music_metadata.MetadataCache(cache_root=cache_root)

    existing_entries = parse_m3u(str(fav_path)) if fav_path.is_file() else []
    kept_entries = []
    removed = False
    for entry in existing_entries:
        ep = entry[0]
        if ep and os.path.abspath(ep) == abs_p:
            removed = True
            continue
        kept_entries.append(entry)

    if removed:
        tracks = [probe_track(ep, et, ea, ed, cover_cache=cover_cache, meta_cache=meta_cache) for (ep, et, ea, ed) in kept_entries]
        meta_cache.save()
        pdir.mkdir(parents=True, exist_ok=True)
        _atomic_write_text(fav_path, format_m3u8(tracks))
        return {
            'ok': True,
            'favorited': False,
            'playlistId': FAVORITES_ID,
            'path': abs_p,
            'count': len(tracks),
            'favoritesPaths': [os.path.abspath(t['path']) for t in tracks if t.get('path')],
        }

    if not os.path.isfile(abs_p) or not is_audio_file(abs_p):
        return {'ok': False, 'error': 'invalid-track'}
    tracks = [probe_track(ep, et, ea, ed, cover_cache=cover_cache, meta_cache=meta_cache) for (ep, et, ea, ed) in existing_entries]
    if len(tracks) < MAX_TRACKS:
        tracks.append(probe_track(abs_p, cover_cache=cover_cache, meta_cache=meta_cache))
    meta_cache.save()
    pdir.mkdir(parents=True, exist_ok=True)
    _atomic_write_text(fav_path, format_m3u8(tracks))
    return {
        'ok': True,
        'favorited': True,
        'playlistId': FAVORITES_ID,
        'path': abs_p,
        'count': len(tracks),
        'favoritesPaths': [os.path.abspath(t['path']) for t in tracks if t.get('path')],
    }


def delete_playlist(playlist_id, pl_dir=None):
    pdir = playlists_dir(pl_dir)
    target = _managed_playlist_path(playlist_id, pdir)
    if target is None or not target.is_file():
        return {'ok': False, 'error': 'playlist-not-found'}
    target.unlink()
    return {'ok': True, 'playlistId': playlist_id}


def import_playlist(source_path, name='', pl_dir=None):
    src = clean_path(source_path)
    if not src or not os.path.isfile(src) or not is_playlist_file(src):
        return {'ok': False, 'error': 'invalid-playlist-file'}
    entries = parse_playlist_file(src)
    tracks = [probe_track(p, t, a, d) for (p, t, a, d) in entries]
    desired_name = name or Path(src).stem
    created = create_playlist(desired_name, pl_dir=pl_dir)
    if not created.get('ok'):
        return created
    _atomic_write_text(created['path'], format_m3u8(tracks))
    created['count'] = len(tracks)
    return created


def add_tracks(playlist_id, paths, pl_dir=None, dedup=True, cache_root=None):
    pdir = playlists_dir(pl_dir)
    target = _managed_playlist_path(playlist_id, pdir)
    if target is None or not target.is_file():
        return {'ok': False, 'error': 'playlist-not-found'}
    cover_cache = {}
    meta_cache = music_metadata.MetadataCache(cache_root=cache_root)
    existing_entries = parse_m3u(str(target))
    tracks = [probe_track(p, t, a, d, cover_cache=cover_cache, meta_cache=meta_cache) for (p, t, a, d) in existing_entries]
    seen = {os.path.abspath(t['path']) for t in tracks if t.get('path')} if dedup else set()
    added = 0
    skipped_duplicates = 0

    def _try_append(path_str, hint_title='', hint_artist='', hint_dur=0.0):
        nonlocal added, skipped_duplicates
        if len(tracks) >= MAX_TRACKS:
            return
        abs_p = os.path.abspath(path_str)
        if dedup and abs_p in seen:
            skipped_duplicates += 1
            return
        tracks.append(probe_track(abs_p, hint_title, hint_artist, hint_dur, cover_cache=cover_cache, meta_cache=meta_cache))
        if dedup:
            seen.add(abs_p)
        added += 1

    for raw in paths:
        p = clean_path(raw)
        if not p:
            continue
        if os.path.isdir(p):
            for f in scan_audio_folder(p, max_tracks=max(0, MAX_TRACKS - len(tracks))):
                _try_append(f)
        elif os.path.isfile(p) and is_audio_file(p):
            _try_append(p)
        elif os.path.isfile(p) and is_playlist_file(p):
            for (ep, et, ea, ed) in parse_playlist_file(p):
                if len(tracks) >= MAX_TRACKS:
                    break
                _try_append(ep, et, ea, ed)

    meta_cache.save()
    if added > 0:
        _atomic_write_text(target, format_m3u8(tracks))
    return {
        'ok': True,
        'playlistId': playlist_id,
        'name': target.stem,
        'added': added,
        'skippedDuplicates': skipped_duplicates,
        'count': len(tracks),
        'totalDuration': round(sum(t.get('duration', 0) for t in tracks), 2),
    }


def remove_track(playlist_id, index, pl_dir=None):
    pdir = playlists_dir(pl_dir)
    target = _managed_playlist_path(playlist_id, pdir)
    if target is None or not target.is_file():
        return {'ok': False, 'error': 'playlist-not-found'}
    entries = parse_m3u(str(target))
    if not isinstance(index, int) or index < 0 or index >= len(entries):
        return {'ok': False, 'error': 'invalid-index'}
    entries.pop(index)
    tracks = [probe_track(p, t, a, d) for (p, t, a, d) in entries]
    _atomic_write_text(target, format_m3u8(tracks))
    return {'ok': True, 'playlistId': playlist_id, 'count': len(tracks)}


def move_track(playlist_id, from_index, to_index, folder_path='', pl_dir=None, extra_folders=None, excluded_folders=None, use_default_dir=None):
    if not isinstance(from_index, int) or not isinstance(to_index, int):
        return {'ok': False, 'error': 'invalid-index'}
    if isinstance(playlist_id, str) and playlist_id.startswith('smart:'):
        return {'ok': False, 'error': 'smart-playlist-read-only'}
    pdir = playlists_dir(pl_dir)

    if isinstance(playlist_id, str) and playlist_id.startswith('managed:'):
        target = _managed_playlist_path(playlist_id, pdir)
        if target is None or not target.is_file():
            return {'ok': False, 'error': 'playlist-not-found'}
        entries = parse_m3u(str(target))
        if from_index < 0 or from_index >= len(entries) or to_index < 0 or to_index >= len(entries):
            return {'ok': False, 'error': 'invalid-index'}
        if from_index != to_index:
            item = entries.pop(from_index)
            entries.insert(to_index, item)
            tracks = [probe_track(p, t, a, d) for (p, t, a, d) in entries]
            _atomic_write_text(target, format_m3u8(tracks))
        return {'ok': True, 'playlistId': playlist_id, 'count': len(entries)}

    # Folder or external playlist: persist custom order in playlist-orders.json without mutating external files.
    loaded = load_playlist(
        playlist_id, folder_path=folder_path, pl_dir=pl_dir,
        extra_folders=extra_folders, excluded_folders=excluded_folders, use_default_dir=use_default_dir,
    )
    if not loaded.get('ok'):
        return loaded
    tracks = list(loaded.get('tracks') or [])
    if from_index < 0 or from_index >= len(tracks) or to_index < 0 or to_index >= len(tracks):
        return {'ok': False, 'error': 'invalid-index'}
    if from_index != to_index:
        moved = tracks.pop(from_index)
        tracks.insert(to_index, moved)
    _sp, source_folders, _excl, _cfg = _resolve_effective_sources(
        folder_path, pl_dir=pl_dir, extra_folders=extra_folders,
        excluded_folders=excluded_folders, use_default_dir=use_default_dir,
    )
    order_folder = '|'.join(source_folders) if len(source_folders) > 1 else (source_folders[0] if source_folders else '')
    key = _playlist_order_key(loaded.get('playlistId') or playlist_id, order_folder)
    _save_playlist_order(key, [t['path'] for t in tracks if t.get('path')], pl_dir=pl_dir)
    return {'ok': True, 'playlistId': loaded.get('playlistId') or playlist_id, 'count': len(tracks)}


def export_playlist(playlist_id, dest_path, folder_path='', pl_dir=None, extra_folders=None, excluded_folders=None, use_default_dir=None):
    dst = clean_path(dest_path)
    if not dst or not os.path.isabs(dst):
        return {'ok': False, 'error': 'invalid-destination'}
    loaded = load_playlist(
        playlist_id, folder_path=folder_path, pl_dir=pl_dir,
        extra_folders=extra_folders, excluded_folders=excluded_folders, use_default_dir=use_default_dir,
    )
    if not loaded.get('ok'):
        return loaded
    ext = os.path.splitext(dst)[1].lower()
    if ext == '.pls':
        content = format_pls(loaded['tracks'])
    elif ext == '.xspf':
        content = format_xspf(loaded['tracks'], title=loaded.get('name', ''))
    else:
        if ext not in ('.m3u', '.m3u8'):
            dst += '.m3u8'
        content = format_m3u8(loaded['tracks'])
    _atomic_write_text(dst, content)
    return {'ok': True, 'path': dst, 'count': len(loaded['tracks'])}


def _normalize_bars(raw_bars, target_count):
    if not raw_bars:
        return [0.08] * target_count
    # Resample to exact target_count if needed.
    n = len(raw_bars)
    if n == target_count:
        bars = list(raw_bars)
    else:
        bars = []
        for i in range(target_count):
            lo = int(i * n / target_count)
            hi = max(lo + 1, int((i + 1) * n / target_count))
            bars.append(max(raw_bars[lo:hi]))
    peak = max(bars) if bars else 0.0
    if peak <= 1e-9:
        return [0.04] * target_count
    out = []
    for v in bars:
        # Gentle power curve improves visual readability of quiet musical passages.
        norm = math.pow(max(0.0, min(1.0, v / peak)), 0.78)
        out.append(round(max(0.04, min(1.0, norm)), 3))
    return out


def _extract_wav_waveform(path_str, bar_count):
    try:
        with wave.open(path_str, 'rb') as wf:
            channels = wf.getnchannels()
            sampwidth = wf.getsampwidth()
            framerate = wf.getframerate()
            total_frames = wf.getnframes()
            if channels <= 0 or sampwidth not in (1, 2, 3, 4) or total_frames <= 0:
                return None, 0.0
            duration = total_frames / framerate if framerate > 0 else 0.0
            frames_per_bar = max(1, total_frames // bar_count)
            scale = float((1 << (sampwidth * 8 - 1)) if sampwidth > 1 else 128)
            raw_bars = []
            for _ in range(bar_count):
                raw = wf.readframes(frames_per_bar)
                if not raw:
                    break
                n_frames = len(raw) // (channels * sampwidth)
                if n_frames <= 0:
                    raw_bars.append(0.0)
                    continue
                # Sample up to 512 frames per bar for bounded O(bar_count) speed even on huge WAVs.
                step_frames = max(1, n_frames // 512)
                stride = channels * sampwidth
                acc_sq = 0.0
                peak_val = 0.0
                count = 0
                for fi in range(0, n_frames, step_frames):
                    offset = fi * stride
                    sample = 0.0
                    if sampwidth == 1:
                        sample = abs(raw[offset] - 128) / scale
                    elif sampwidth == 2:
                        val = struct.unpack_from('<h', raw, offset)[0]
                        sample = abs(val) / scale
                    elif sampwidth == 3:
                        b0, b1, b2 = raw[offset], raw[offset + 1], raw[offset + 2]
                        val = b0 | (b1 << 8) | (b2 << 16)
                        if val & 0x800000:
                            val -= 0x1000000
                        sample = abs(val) / scale
                    elif sampwidth == 4:
                        val = struct.unpack_from('<i', raw, offset)[0]
                        sample = abs(val) / scale
                    acc_sq += sample * sample
                    if sample > peak_val:
                        peak_val = sample
                    count += 1
                rms = math.sqrt(acc_sq / count) if count else 0.0
                raw_bars.append(0.65 * rms + 0.35 * peak_val)
            return _normalize_bars(raw_bars, bar_count), round(duration, 2)
    except Exception:
        return None, 0.0


def _extract_ffmpeg_waveform(path_str, bar_count, ffmpeg_bin=None):
    ffmpeg = ffmpeg_bin or shutil.which('ffmpeg')
    if not ffmpeg:
        return None, 0.0
    sample_rate = 4000
    cmd = [
        ffmpeg, '-v', 'error', '-i', path_str,
        '-vn', '-ac', '1', '-ar', str(sample_rate), '-f', 's16le', '-',
    ]
    try:
        proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        chunk_energies = []
        total_samples = 0
        remainder = b''
        # Read 16 KiB chunks (8192 s16le samples = ~2 s of audio per chunk),
        # computing fine-grained 256-sample buckets (~64 ms) with constant RAM.
        bucket_size = 256
        while True:
            chunk = proc.stdout.read(32768)
            if not chunk:
                break
            data = remainder + chunk
            even_len = len(data) - (len(data) % 2)
            remainder = data[even_len:]
            n_samples = even_len // 2
            if n_samples <= 0:
                continue
            total_samples += n_samples
            samples = struct.unpack(f'<{n_samples}h', data[:even_len])
            for start in range(0, n_samples, bucket_size):
                seg = samples[start:start + bucket_size]
                if not seg:
                    continue
                sq = 0.0
                pk = 0.0
                for s in seg:
                    v = abs(s) / 32768.0
                    sq += v * v
                    if v > pk:
                        pk = v
                rms = math.sqrt(sq / len(seg))
                chunk_energies.append(0.65 * rms + 0.35 * pk)
        proc.wait(timeout=25)
        if proc.returncode != 0 or not chunk_energies:
            return None, 0.0
        duration = round(total_samples / sample_rate, 2)
        return _normalize_bars(chunk_energies, bar_count), duration
    except Exception:
        try:
            proc.kill()
        except Exception:
            pass
        return None, 0.0


def _fallback_waveform(path_str, bar_count):
    digest = hashlib.sha256(os.path.basename(path_str).encode('utf-8')).digest()
    seed = int.from_bytes(digest[:4], 'big')
    bars = []
    for i in range(bar_count):
        u = i / max(1, bar_count - 1)
        envelope = math.sin(math.pi * u) ** 0.45
        wave_a = 0.5 + 0.5 * math.sin(u * 23.0 + (seed % 97) * 0.1)
        wave_b = 0.5 + 0.5 * math.cos(u * 53.0 + ((seed >> 8) % 89) * 0.1)
        val = 0.14 + 0.78 * envelope * (0.62 * wave_a + 0.38 * wave_b)
        bars.append(round(max(0.06, min(0.95, val)), 3))
    return bars


def extract_waveform(path_str, bar_count=120, cache_dir=None, ffmpeg_bin=None):
    abs_path = clean_path(path_str)
    if not abs_path or not os.path.isfile(abs_path):
        return {'ok': False, 'error': 'file-not-found', 'bars': []}
    bars_n = max(24, min(256, int(bar_count)))
    st = os.stat(abs_path)
    cache_key_raw = f'{abs_path}|{st.st_size}|{st.st_mtime_ns}|{bars_n}'
    cache_key = hashlib.sha256(cache_key_raw.encode('utf-8')).hexdigest()
    cdir = waveform_cache_dir(cache_dir)
    cache_file = cdir / f'{cache_key}.json'

    if cache_file.is_file():
        try:
            cached = json.loads(cache_file.read_text(encoding='utf-8'))
            if isinstance(cached, dict) and isinstance(cached.get('bars'), list) and len(cached['bars']) == bars_n:
                cached['cached'] = True
                return cached
        except Exception:
            pass

    ext = os.path.splitext(abs_path)[1].lower()
    fmt, lossless = format_info(abs_path)
    bars = None
    duration = 0.0
    source = 'fallback'

    if ext == '.wav':
        bars, duration = _extract_wav_waveform(abs_path, bars_n)
        if bars is not None:
            source = 'wav'

    if bars is None:
        bars, duration = _extract_ffmpeg_waveform(abs_path, bars_n, ffmpeg_bin=ffmpeg_bin)
        if bars is not None:
            source = 'ffmpeg'

    if bars is None:
        bars = _fallback_waveform(abs_path, bars_n)
        source = 'fallback'

    result = {
        'ok': True,
        'path': abs_path,
        'bars': bars,
        'duration': duration,
        'source': source,
        'format': fmt,
        'lossless': lossless,
        'cached': False,
    }
    if source in ('wav', 'ffmpeg'):
        try:
            _atomic_write_text(cache_file, json.dumps(result, ensure_ascii=False))
        except OSError:
            pass
    return result


def _run_picker(cmd):
    try:
        res = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
        return res.returncode, res.stdout.strip(), res.stderr.strip()
    except Exception as exc:
        return -1, '', str(exc)


def _unpack_picker_result(raw):
    # Support legacy test mocks returning plain str as well as (rc, stdout, stderr).
    if isinstance(raw, tuple) and len(raw) == 3:
        return raw
    if isinstance(raw, str):
        return (0 if raw else 1), raw, ''
    return 1, '', ''


def pick_folder(start_dir='', runner=None, which=None):
    initial = clean_path(start_dir) if start_dir else default_music_dir()
    if not initial or not os.path.isdir(initial):
        initial = os.path.expanduser('~')
    run_cmd = _run_picker if runner is None else runner
    find_bin = shutil.which if which is None else which
    initial_slash = initial.rstrip('/') + '/'

    chosen = ''
    tried = False
    cancelled = False
    last_err = ''
    dir_title = tr('backend.music.pickFolderTitle', 'Choisir un dossier musical')
    for tool, cmd in (
        ('zenity', ['zenity', '--file-selection', '--directory', f'--title={dir_title}', f'--filename={initial_slash}']),
        ('kdialog', ['kdialog', '--title', dir_title, '--getexistingdirectory', initial]),
        ('yad', ['yad', '--file', '--directory', f'--title={dir_title}', f'--filename={initial_slash}']),
    ):
        if not find_bin(tool):
            continue
        tried = True
        rc, out, err = _unpack_picker_result(run_cmd(cmd))
        if rc == 0 and out:
            chosen = out
            break
        if rc == 1 and not err:
            cancelled = True
            break
        last_err = err or f'{tool} exit {rc}'

    if not chosen and not cancelled and not tried:
        try:
            import tkinter as tk
            from tkinter import filedialog
            root = tk.Tk()
            root.withdraw()
            try:
                chosen = filedialog.askdirectory(title=dir_title, initialdir=initial) or ''
                if not chosen:
                    cancelled = True
            finally:
                root.destroy()
        except Exception as exc:
            return {'ok': False, 'cancelled': False, 'unavailable': True, 'path': '', 'message': tr('backend.music.noPickerWithErr', f'Aucun sélecteur graphique disponible ({exc}).', error=str(exc))}

    cleaned = clean_path(chosen)
    if not cleaned:
        if cancelled:
            return {'ok': False, 'cancelled': True, 'unavailable': False, 'path': '', 'message': ''}
        return {'ok': False, 'cancelled': False, 'unavailable': True, 'path': '', 'message': last_err or tr('backend.music.folderPickerUnavailable', 'Sélecteur de dossier indisponible.')}
    if not os.path.isdir(cleaned):
        return {'ok': False, 'cancelled': False, 'unavailable': False, 'path': '', 'message': tr('backend.music.invalidFolder', 'Dossier invalide.')}
    return {'ok': True, 'cancelled': False, 'unavailable': False, 'path': cleaned, 'message': ''}


def pick_playlist(start_dir='', runner=None, which=None):
    initial = clean_path(start_dir) if start_dir else default_music_dir()
    if not initial or not os.path.isdir(initial):
        initial = os.path.expanduser('~')
    run_cmd = _run_picker if runner is None else runner
    find_bin = shutil.which if which is None else which
    initial_slash = initial.rstrip('/') + '/'
    pl_patterns = '*.m3u *.m3u8 *.pls *.xspf *.M3U *.M3U8 *.PLS *.XSPF'

    chosen = ''
    tried = False
    cancelled = False
    last_err = ''
    pl_title = tr('backend.music.pickPlaylistTitle', 'Importer une playlist')
    all_files_lbl = tr('backend.music.allFilesFilter', 'Tous les fichiers')
    std_pl_lbl = tr('backend.music.standardPlaylistsFilter', 'Playlists standard')
    for tool, cmd in (
        ('zenity', ['zenity', '--file-selection', f'--title={pl_title}', f'--filename={initial_slash}', f'--file-filter=Playlists | {pl_patterns}', f'--file-filter={all_files_lbl} | *']),
        ('kdialog', ['kdialog', '--title', pl_title, '--getopenfilename', initial, f'{pl_patterns}|Playlists']),
        ('yad', ['yad', '--file', f'--title={pl_title}', f'--filename={initial_slash}', f'--file-filter=Playlists | {pl_patterns}']),
    ):
        if not find_bin(tool):
            continue
        tried = True
        rc, out, err = _unpack_picker_result(run_cmd(cmd))
        if rc == 0 and out:
            chosen = out
            break
        if rc == 1 and not err:
            cancelled = True
            break
        last_err = err or f'{tool} exit {rc}'

    if not chosen and not cancelled and not tried:
        try:
            import tkinter as tk
            from tkinter import filedialog
            root = tk.Tk()
            root.withdraw()
            try:
                chosen = filedialog.askopenfilename(
                    title=pl_title,
                    initialdir=initial,
                    filetypes=[(std_pl_lbl, '*.m3u *.m3u8 *.pls *.xspf')],
                ) or ''
                if not chosen:
                    cancelled = True
            finally:
                root.destroy()
        except Exception:
            return {'ok': False, 'cancelled': False, 'unavailable': True, 'path': '', 'message': tr('backend.music.noPicker', 'Aucun sélecteur graphique disponible.')}

    cleaned = clean_path(chosen)
    if not cleaned:
        if cancelled:
            return {'ok': False, 'cancelled': True, 'unavailable': False, 'path': '', 'message': ''}
        return {'ok': False, 'cancelled': False, 'unavailable': True, 'path': '', 'message': last_err or tr('backend.music.filePickerUnavailable', 'Sélecteur de fichier indisponible.')}
    if not os.path.isfile(cleaned) or not is_playlist_file(cleaned):
        return {'ok': False, 'cancelled': False, 'unavailable': False, 'path': '', 'message': tr('backend.music.unsupportedPlaylistFormat', 'Format de playlist non supporté.')}
    return {'ok': True, 'cancelled': False, 'unavailable': False, 'path': cleaned, 'message': ''}


def pick_audio_files(start_dir='', runner=None, which=None):
    initial = clean_path(start_dir) if start_dir else default_music_dir()
    if not initial or not os.path.isdir(initial):
        initial = os.path.expanduser('~')
    run_cmd = _run_picker if runner is None else runner
    find_bin = shutil.which if which is None else which
    initial_slash = initial.rstrip('/') + '/'
    patterns = ' '.join(f'*{e} *{e.upper()}' for e in sorted(AUDIO_FORMATS.keys()))

    chosen_list = []
    tried = False
    cancelled = False
    last_err = ''
    tracks_title = tr('backend.music.pickAudioTitle', 'Ajouter des pistes audio')
    audio_lbl = tr('backend.music.audioFilesFilter', 'Fichiers audio')
    all_files_lbl = tr('backend.music.allFilesFilter', 'Tous les fichiers')
    for tool, sep, cmd in (
        ('zenity', '|', ['zenity', '--file-selection', '--multiple', '--separator=|', f'--title={tracks_title}', f'--filename={initial_slash}', f'--file-filter={audio_lbl} | {patterns}', f'--file-filter={all_files_lbl} | *']),
        ('kdialog', '\n', ['kdialog', '--title', tracks_title, '--multiple', '--separate-output', '--getopenfilename', initial, f'{patterns}|{audio_lbl}']),
        ('yad', '|', ['yad', '--file', '--multiple', '--separator=|', f'--title={tracks_title}', f'--filename={initial_slash}', f'--file-filter={audio_lbl} | {patterns}']),
    ):
        if not find_bin(tool):
            continue
        tried = True
        rc, out, err = _unpack_picker_result(run_cmd(cmd))
        if rc == 0 and out:
            parts = out.split(sep) if sep in out else out.splitlines()
            chosen_list = [line.strip() for line in parts if line.strip()]
            break
        if rc == 1 and not err:
            cancelled = True
            break
        last_err = err or f'{tool} exit {rc}'

    if not chosen_list and not cancelled and not tried:
        try:
            import tkinter as tk
            from tkinter import filedialog
            root = tk.Tk()
            root.withdraw()
            try:
                chosen_list = list(filedialog.askopenfilenames(
                    title=tracks_title,
                    initialdir=initial,
                    filetypes=[(audio_lbl, patterns)],
                ) or [])
                if not chosen_list:
                    cancelled = True
            finally:
                root.destroy()
        except Exception:
            return {'ok': False, 'cancelled': False, 'unavailable': True, 'paths': [], 'message': tr('backend.music.noPicker', 'Aucun sélecteur graphique disponible.')}

    valid = [clean_path(p) for p in chosen_list if clean_path(p) and os.path.isfile(clean_path(p)) and is_audio_file(clean_path(p))]
    if not chosen_list:
        if cancelled:
            return {'ok': False, 'cancelled': True, 'unavailable': False, 'paths': [], 'message': ''}
        return {'ok': False, 'cancelled': False, 'unavailable': True, 'paths': [], 'message': last_err or tr('backend.music.filesPickerUnavailable', 'Sélecteur de fichiers indisponible.')}
    return {'ok': True, 'cancelled': False, 'unavailable': False, 'paths': valid, 'message': ''}


def pick_export_path(default_name='playlist', fmt='m3u8', start_dir='', runner=None, which=None):
    ext = (fmt or 'm3u8').lower().lstrip('.')
    if ext not in ('m3u8', 'pls', 'xspf'):
        ext = 'm3u8'
    slug = _slug_for_name(default_name) or 'playlist'
    initial_dir = clean_path(start_dir) if start_dir else default_music_dir()
    if not initial_dir or not os.path.isdir(initial_dir):
        initial_dir = os.path.expanduser('~')
    suggested = os.path.join(initial_dir, f'{slug}.{ext}')
    run_cmd = _run_picker if runner is None else runner
    find_bin = shutil.which if which is None else which

    chosen = ''
    tried = False
    cancelled = False
    last_err = ''
    exp_title = tr('backend.music.exportPlaylistTitle', f'Exporter la playlist (.{ext})', ext=ext)
    std_pl_lbl = tr('backend.music.standardPlaylistsFilter', 'Playlists standard')
    for tool, cmd in (
        ('zenity', [
            'zenity', '--file-selection', '--save', '--confirm-overwrite',
            f'--title={exp_title}',
            f'--filename={suggested}',
            f'--file-filter=Playlist {ext.upper()} | *.{ext}',
            f'--file-filter={std_pl_lbl} | *.m3u8 *.m3u *.pls *.xspf',
        ]),
        ('kdialog', [
            'kdialog', '--title', exp_title,
            '--getsavefilename', suggested,
            f'*.{ext} *.m3u8 *.pls *.xspf|{std_pl_lbl}',
        ]),
        ('yad', [
            'yad', '--file', '--save', '--confirm-overwrite',
            f'--title={exp_title}',
            f'--filename={suggested}',
        ]),
    ):
        if not find_bin(tool):
            continue
        tried = True
        rc, out, err = _unpack_picker_result(run_cmd(cmd))
        if rc == 0 and out:
            chosen = out.splitlines()[0].strip()
            break
        if rc == 1 and not err:
            cancelled = True
            break
        last_err = err or f'{tool} exit {rc}'

    if not chosen and not cancelled and not tried:
        try:
            import tkinter as tk
            from tkinter import filedialog
            root = tk.Tk()
            root.withdraw()
            try:
                chosen = filedialog.asksaveasfilename(
                    title=exp_title,
                    initialdir=initial_dir,
                    initialfile=f'{slug}.{ext}',
                    defaultextension=f'.{ext}',
                    filetypes=[
                        ('Playlist M3U8', '*.m3u8'),
                        ('Playlist PLS', '*.pls'),
                        ('Playlist XSPF', '*.xspf'),
                    ],
                ) or ''
                if not chosen:
                    cancelled = True
            finally:
                root.destroy()
        except Exception:
            return {'ok': False, 'cancelled': False, 'unavailable': True, 'path': '', 'message': tr('backend.music.noPicker', 'Aucun sélecteur graphique disponible.')}

    cleaned = clean_path(chosen)
    if not cleaned:
        if cancelled:
            return {'ok': False, 'cancelled': True, 'unavailable': False, 'path': '', 'message': ''}
        return {'ok': False, 'cancelled': False, 'unavailable': True, 'path': '', 'message': last_err or tr('backend.music.filePickerUnavailable', 'Sélecteur de fichier indisponible.')}
    if os.path.splitext(cleaned)[1].lower() not in ('.m3u', '.m3u8', '.pls', '.xspf'):
        cleaned += f'.{ext}'
    return {'ok': True, 'cancelled': False, 'unavailable': False, 'path': cleaned, 'message': ''}


def _extract_sources_option(args):
    sources = {
        'provided': False, 'extra': None, 'excluded': None, 'useDefaultDir': None,
        'fast': False, 'progress': False, 'force': False, 'fingerprint': False,
        'clearOverrides': False, 'limit': 200, 'letter': '',
    }
    cleaned = []
    i = 0
    while i < len(args):
        if args[i] == '--fast':
            sources['fast'] = True
            i += 1
            continue
        if args[i] == '--progress':
            sources['progress'] = True
            i += 1
            continue
        if args[i] == '--force':
            sources['force'] = True
            i += 1
            continue
        if args[i] == '--fingerprint':
            sources['fingerprint'] = True
            i += 1
            continue
        if args[i] == '--clear-overrides':
            sources['clearOverrides'] = True
            i += 1
            continue
        if args[i] == '--limit' and i + 1 < len(args):
            try:
                sources['limit'] = max(1, min(5000, int(args[i + 1])))
            except ValueError:
                pass
            i += 2
            continue
        if args[i] == '--letter' and i + 1 < len(args):
            sources['letter'] = str(args[i + 1] or '')
            i += 2
            continue
        if args[i] == '--sources' and i + 1 < len(args):
            try:
                raw = json.loads(args[i + 1] or '{}')
                if isinstance(raw, dict):
                    sources['provided'] = True
                    if isinstance(raw.get('extra'), list):
                        sources['extra'] = [p for p in raw['extra'] if isinstance(p, str)]
                    if isinstance(raw.get('excluded'), list):
                        sources['excluded'] = [p for p in raw['excluded'] if isinstance(p, str)]
                    if isinstance(raw.get('useDefaultDir'), bool):
                        sources['useDefaultDir'] = raw['useDefaultDir']
            except json.JSONDecodeError:
                pass
            i += 2
            continue
        cleaned.append(args[i])
        i += 1
    return cleaned, sources


def main(argv=None):
    raw_args = list(sys.argv[1:] if argv is None else argv)
    args, src_opts = _extract_sources_option(raw_args)
    if not args:
        print(json.dumps({'ok': False, 'error': 'missing-command'}))
        return 1
    cmd = args[0]
    rest = args[1:]
    src_kw = {}
    if src_opts['provided']:
        src_kw = {
            'extra_folders': src_opts['extra'],
            'excluded_folders': src_opts['excluded'],
            'use_default_dir': src_opts['useDefaultDir'],
        }

    if cmd == 'list':
        folder = rest[0] if rest else ''
        res = list_playlists(folder, fast=src_opts['fast'], **src_kw)
    elif cmd == 'scan-index':
        folder = rest[0] if rest else ''
        cb = (lambda ev: print(json.dumps(ev, ensure_ascii=False), flush=True)) if src_opts['progress'] else None
        res = sync_library_index(folder, progress_cb=cb, **src_kw)
    elif cmd == 'enrich-status':
        res = music_enrich.enrich_status()
    elif cmd == 'enrich-save-config':
        raw_line = sys.stdin.readline() if (not rest or rest[0] == '--stdin') else rest[0]
        try:
            payload = json.loads(raw_line or '{}')
        except json.JSONDecodeError:
            res = {'ok': False, 'error': 'invalid-json'}
        else:
            res = music_enrich.save_config(payload)
    elif cmd == 'enrich-batch':
        cb = (lambda ev: print(json.dumps(ev, ensure_ascii=False), flush=True)) if src_opts['progress'] else None
        res = music_enrich.enrich_batch(limit=src_opts['limit'], force=src_opts['force'], progress_cb=cb)
    elif cmd == 'enrich-track':
        if not rest:
            res = {'ok': False, 'error': 'missing-path'}
        else:
            res = music_enrich.enrich_single_track(rest[0], use_fingerprint=src_opts['fingerprint'])
    elif cmd == 'enrich-reset-cache':
        res = music_enrich.reset_enrich_cache(clear_overrides=src_opts['clearOverrides'])
    elif cmd == 'query-tracks':
        pl_id = rest[0] if len(rest) > 0 else '__folder__'
        try:
            off = int(rest[1]) if len(rest) > 1 else 0
            lim = int(rest[2]) if len(rest) > 2 else 300
        except ValueError:
            off, lim = 0, 300
        sort_mode = rest[3] if len(rest) > 3 else 'custom'
        search = rest[4] if len(rest) > 4 else ''
        folder = rest[5] if len(rest) > 5 else ''
        res = query_library_tracks(
            playlist_id=pl_id, search=search, sort_mode=sort_mode,
            offset=off, limit=lim, folder_path=folder, letter=src_opts['letter'], **src_kw,
        )
    elif cmd == 'query-groups':
        pl_id = rest[0] if len(rest) > 0 else '__folder__'
        mode = rest[1] if len(rest) > 1 else 'albums'
        try:
            off = int(rest[2]) if len(rest) > 2 else 0
            lim = int(rest[3]) if len(rest) > 3 else 160
        except ValueError:
            off, lim = 0, 160
        search = rest[4] if len(rest) > 4 else ''
        folder = rest[5] if len(rest) > 5 else ''
        res = query_library_groups(
            playlist_id=pl_id, mode=mode, search=search,
            offset=off, limit=lim, folder_path=folder, letter=src_opts['letter'], **src_kw,
        )
    elif cmd == 'query-group-tracks':
        pl_id = rest[0] if len(rest) > 0 else '__folder__'
        mode = rest[1] if len(rest) > 1 else 'albums'
        gkey = rest[2] if len(rest) > 2 else ''
        folder = rest[3] if len(rest) > 3 else ''
        res = query_library_group_tracks(
            playlist_id=pl_id, mode=mode, group_key=gkey, folder_path=folder, **src_kw,
        )
    elif cmd == 'query-random':
        pl_id = rest[0] if len(rest) > 0 else '__folder__'
        try:
            lim = int(rest[1]) if len(rest) > 1 else 50
        except ValueError:
            lim = 50
        search = rest[2] if len(rest) > 2 else ''
        exclude_path = rest[3] if len(rest) > 3 else ''
        folder = rest[4] if len(rest) > 4 else ''
        res = query_library_random_tracks(
            playlist_id=pl_id, search=search, limit=lim, exclude_path=exclude_path, folder_path=folder, **src_kw,
        )
    elif cmd == 'get-config':
        cfg = load_library_config()
        res = {'ok': True, 'config': cfg}
    elif cmd == 'save-config':
        raw_line = sys.stdin.readline() if (not rest or rest[0] == '--stdin') else rest[0]
        try:
            payload = json.loads(raw_line or '{}')
        except json.JSONDecodeError:
            res = {'ok': False, 'error': 'invalid-json'}
        else:
            res = save_library_config(payload)
    elif cmd == 'add-folder':
        if not rest:
            res = {'ok': False, 'error': 'missing-path'}
        else:
            res = add_source_folder(rest[0], seed_folder=rest[1] if len(rest) > 1 else '')
    elif cmd == 'remove-folder':
        if not rest:
            res = {'ok': False, 'error': 'missing-path'}
        else:
            res = remove_source_folder(rest[0], seed_folder=rest[1] if len(rest) > 1 else '')
    elif cmd == 'set-default-dir':
        if not rest:
            res = {'ok': False, 'error': 'missing-arg'}
        else:
            val = rest[0].strip().lower() in ('1', 'true', 'yes', 'on')
            res = set_use_default_dir(val, seed_folder=rest[1] if len(rest) > 1 else '')
    elif cmd == 'exclude-folder':
        if not rest:
            res = {'ok': False, 'error': 'missing-path'}
        else:
            res = exclude_folder(rest[0], seed_folder=rest[1] if len(rest) > 1 else '')
    elif cmd == 'restore-excluded':
        if not rest:
            res = {'ok': False, 'error': 'missing-path'}
        else:
            res = restore_excluded_folder(rest[0])
    elif cmd == 'clear-excluded':
        res = clear_excluded_folders()
    elif cmd == 'load':
        if not rest:
            res = {'ok': False, 'error': 'missing-playlist-id'}
        else:
            pl_id = rest[0]
            folder = rest[1] if len(rest) > 1 else ''
            res = load_playlist(pl_id, folder, **src_kw)
    elif cmd == 'create':
        name = rest[0] if rest else ''
        res = create_playlist(name)
    elif cmd == 'rename':
        if len(rest) < 2:
            res = {'ok': False, 'error': 'missing-args'}
        else:
            res = rename_playlist(rest[0], rest[1])
    elif cmd == 'duplicate':
        if not rest:
            res = {'ok': False, 'error': 'missing-playlist-id'}
        else:
            new_name = rest[1] if len(rest) > 1 else ''
            folder = rest[2] if len(rest) > 2 else ''
            res = duplicate_playlist(rest[0], new_name=new_name, folder_path=folder, **src_kw)
    elif cmd == 'toggle-favorite':
        if not rest:
            res = {'ok': False, 'error': 'missing-path'}
        else:
            res = toggle_favorite(rest[0])
    elif cmd == 'record-play':
        if not rest:
            res = {'ok': False, 'error': 'missing-path'}
        else:
            res = record_play(rest[0])
    elif cmd == 'load-state':
        res = load_session_state(hydrate_queue=True)
    elif cmd == 'save-state':
        raw_line = ''
        if rest and rest[0] == '--stdin':
            raw_line = sys.stdin.readline()
        elif rest:
            raw_line = rest[0]
        else:
            raw_line = sys.stdin.readline()
        try:
            payload = json.loads(raw_line or '{}')
        except json.JSONDecodeError:
            res = {'ok': False, 'error': 'invalid-json'}
        else:
            res = save_session_state(payload)
    elif cmd == 'delete':
        res = delete_playlist(rest[0]) if rest else {'ok': False, 'error': 'missing-playlist-id'}
    elif cmd == 'import':
        if not rest:
            res = {'ok': False, 'error': 'missing-path'}
        else:
            res = import_playlist(rest[0], rest[1] if len(rest) > 1 else '')
    elif cmd == 'add-tracks':
        if len(rest) < 2:
            res = {'ok': False, 'error': 'missing-args'}
        elif rest[1] == '--stdin':
            line = sys.stdin.readline()
            try:
                payload = json.loads(line or '{}')
            except json.JSONDecodeError:
                res = {'ok': False, 'error': 'invalid-json'}
            else:
                paths = payload if isinstance(payload, list) else (payload.get('paths') if isinstance(payload, dict) else [])
                res = add_tracks(rest[0], paths if isinstance(paths, list) else [])
        else:
            res = add_tracks(rest[0], rest[1:])
    elif cmd == 'remove-track':
        if len(rest) < 2:
            res = {'ok': False, 'error': 'missing-args'}
        else:
            try:
                idx = int(rest[1])
            except ValueError:
                res = {'ok': False, 'error': 'invalid-index'}
            else:
                res = remove_track(rest[0], idx)
    elif cmd == 'move-track':
        if len(rest) < 3:
            res = {'ok': False, 'error': 'missing-args'}
        else:
            try:
                fi, ti = int(rest[1]), int(rest[2])
            except ValueError:
                res = {'ok': False, 'error': 'invalid-index'}
            else:
                folder = rest[3] if len(rest) > 3 else ''
                res = move_track(rest[0], fi, ti, folder_path=folder, **src_kw)
    elif cmd == 'export':
        if len(rest) < 2:
            res = {'ok': False, 'error': 'missing-args'}
        else:
            res = export_playlist(rest[0], rest[1], rest[2] if len(rest) > 2 else '', **src_kw)
    elif cmd == 'waveform':
        if not rest:
            res = {'ok': False, 'error': 'missing-path'}
        else:
            bars = 120
            if len(rest) >= 2:
                try:
                    bars = int(rest[1])
                except ValueError:
                    bars = 120
            res = extract_waveform(rest[0], bar_count=bars)
    elif cmd == 'pick-folder':
        res = pick_folder(rest[0] if rest else '')
    elif cmd == 'pick-playlist':
        res = pick_playlist(rest[0] if rest else '')
    elif cmd == 'pick-files':
        res = pick_audio_files(rest[0] if rest else '')
    elif cmd == 'pick-export':
        default_name = rest[0] if len(rest) > 0 else 'playlist'
        fmt = rest[1] if len(rest) > 1 else 'm3u8'
        start_dir = rest[2] if len(rest) > 2 else ''
        res = pick_export_path(default_name=default_name, fmt=fmt, start_dir=start_dir)
    else:
        res = {'ok': False, 'error': 'unknown-command'}

    print(json.dumps(res, ensure_ascii=False))
    return 0 if res.get('ok', False) or res.get('cancelled', False) else 1


if __name__ == '__main__':
    raise SystemExit(main())
