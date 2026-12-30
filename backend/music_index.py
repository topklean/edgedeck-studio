#!/usr/bin/env python3
"""Incremental SQLite music library index for 50K+ tracks, deep folders & parent cover art.

Standard-library only (sqlite3, os.scandir, unicodedata). Never mutates or renames
user audio files; all inferred tags and covers stay strictly in EdgeDeck's local cache.
"""
import hashlib
import json
import os
from pathlib import Path
import re
import sqlite3
import sys
import time
import unicodedata

_BACKEND_DIR = str(Path(__file__).resolve().parent)
if _BACKEND_DIR not in sys.path:
    sys.path.insert(0, _BACKEND_DIR)

import music_metadata
import music_thumbs

MAX_INDEX_DEPTH = 24
MAX_INDEX_TRACKS = 500000
SCHEMA_VERSION = 1

COVER_SUBDIR_NAMES = frozenset((
    'covers', 'cover', 'scans', 'scan', 'artwork', 'art', 'images', 'booklet', 'booklets',
))

DISC_DIR_RE = re.compile(
    r'^(?:cd|disc|disk|disque|side|vinyl|part|pt|volume|vol)\s*[-_.]?\s*([0-9]{1,2}|[a-d])(?:\b.*)?$'
    r'|^(?:bonus(?:\s+disc)?|extras?|flac|mp3|wav|alac|aac|opus|ogg|24[\s-]?bit|hi[\s-]?res|lossless|audio)$',
    re.IGNORECASE,
)
YEAR_IN_NAME_RE = re.compile(r'[\(\[\{]\s*((?:19|20)\d{2})\s*[\)\]\}]|^((?:19|20)\d{2})\s*[-._\s]+')
TRACK_PREFIX_RE = re.compile(r'^(?:\d{1,2}\s*[-.]\s*)?(\d{1,3})\s*[-._)\s]+\s*(.+)$')


def normalize_search_text(value):
    if not value:
        return ''
    s = unicodedata.normalize('NFKD', str(value))
    s = ''.join(ch for ch in s if not unicodedata.combining(ch))
    return ' '.join(s.lower().split())


def default_index_path(cache_root=None):
    root = music_metadata.music_cache_root(cache_root)
    return root / 'music-index.sqlite'


_PERSISTENT_MODE = False
_READ_CONN_CACHE = {}  # db_path_str -> (conn, dev_ino_tuple)


def enable_persistent_connections(enabled=True):
    """Enable/disable warm persistent SQLite read connections (used by music_worker.py)."""
    global _PERSISTENT_MODE
    _PERSISTENT_MODE = bool(enabled)
    if not _PERSISTENT_MODE:
        close_cached_connections()


def close_cached_connections():
    """Close all cached persistent SQLite connections cleanly."""
    for _k, (conn, _ident) in list(_READ_CONN_CACHE.items()):
        try:
            conn.close()
        except Exception:
            pass
    _READ_CONN_CACHE.clear()


def _db_identity(db_path):
    try:
        st = os.stat(str(db_path))
        return (st.st_dev, st.st_ino)
    except OSError:
        return None


def open_db(db_path):
    p = Path(db_path)
    p.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(str(p), timeout=15.0)
    conn.row_factory = sqlite3.Row
    conn.create_function('folder_basename', 1, lambda val: os.path.basename(str(val or '').rstrip('/\\')) or str(val or ''))
    conn.create_function('norm_sort_key', 1, normalize_search_text)
    conn.execute('PRAGMA journal_mode=WAL')
    conn.execute('PRAGMA synchronous=NORMAL')
    conn.execute('PRAGMA temp_store=MEMORY')
    conn.execute('PRAGMA cache_size=-16000')
    conn.execute('PRAGMA mmap_size=67108864')
    conn.executescript('''
        CREATE TABLE IF NOT EXISTS scan_meta (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS tracks (
            path TEXT PRIMARY KEY,
            source_root TEXT NOT NULL DEFAULT '',
            folder_path TEXT NOT NULL DEFAULT '',
            album_folder TEXT NOT NULL DEFAULT '',
            file_name TEXT NOT NULL DEFAULT '',
            mtime_ns INTEGER NOT NULL DEFAULT 0,
            size INTEGER NOT NULL DEFAULT 0,
            title TEXT NOT NULL DEFAULT '',
            artist TEXT NOT NULL DEFAULT '',
            album_artist TEXT NOT NULL DEFAULT '',
            album TEXT NOT NULL DEFAULT '',
            album_key TEXT NOT NULL DEFAULT '',
            disc_number INTEGER NOT NULL DEFAULT 0,
            track_number INTEGER NOT NULL DEFAULT 0,
            year TEXT NOT NULL DEFAULT '',
            genre TEXT NOT NULL DEFAULT '',
            duration REAL NOT NULL DEFAULT 0,
            format TEXT NOT NULL DEFAULT '',
            codec TEXT NOT NULL DEFAULT '',
            lossless INTEGER NOT NULL DEFAULT 0,
            sample_rate INTEGER NOT NULL DEFAULT 0,
            bit_depth INTEGER NOT NULL DEFAULT 0,
            bitrate_kbps INTEGER NOT NULL DEFAULT 0,
            channels INTEGER NOT NULL DEFAULT 0,
            cover_path TEXT NOT NULL DEFAULT '',
            cover_source TEXT NOT NULL DEFAULT '',
            back_cover_path TEXT NOT NULL DEFAULT '',
            search_blob TEXT NOT NULL DEFAULT ''
        );
        CREATE INDEX IF NOT EXISTS idx_tracks_source ON tracks(source_root);
        CREATE INDEX IF NOT EXISTS idx_tracks_folder ON tracks(folder_path);
        CREATE INDEX IF NOT EXISTS idx_tracks_album_key ON tracks(album_key);
        CREATE INDEX IF NOT EXISTS idx_tracks_lossless ON tracks(lossless);
        CREATE INDEX IF NOT EXISTS idx_tracks_title ON tracks(title COLLATE NOCASE);
        CREATE INDEX IF NOT EXISTS idx_tracks_artist ON tracks(artist COLLATE NOCASE);
        CREATE INDEX IF NOT EXISTS idx_tracks_duration ON tracks(duration);
        CREATE TABLE IF NOT EXISTS enrich_overrides (
            path TEXT PRIMARY KEY,
            title TEXT NOT NULL DEFAULT '',
            artist TEXT NOT NULL DEFAULT '',
            album_artist TEXT NOT NULL DEFAULT '',
            album TEXT NOT NULL DEFAULT '',
            year TEXT NOT NULL DEFAULT '',
            genre TEXT NOT NULL DEFAULT '',
            cover_path TEXT NOT NULL DEFAULT '',
            mbid TEXT NOT NULL DEFAULT '',
            source TEXT NOT NULL DEFAULT '',
            override_tags INTEGER NOT NULL DEFAULT 0,
            updated_at INTEGER NOT NULL DEFAULT 0
        );
        CREATE TABLE IF NOT EXISTS enrich_cache (
            cache_key TEXT PRIMARY KEY,
            status TEXT NOT NULL DEFAULT '',
            source TEXT NOT NULL DEFAULT '',
            payload TEXT NOT NULL DEFAULT '',
            attempted_at INTEGER NOT NULL DEFAULT 0
        );
    ''')
    cols = {r['name'] for r in conn.execute('PRAGMA table_info(tracks)')}
    if 'back_cover_path' not in cols:
        conn.execute("ALTER TABLE tracks ADD COLUMN back_cover_path TEXT NOT NULL DEFAULT ''")
    return conn


def get_read_db(db_path):
    """Return a warm cached SQLite connection in persistent worker mode, or open a fresh one."""
    if not _PERSISTENT_MODE:
        return open_db(db_path)
    key = str(Path(db_path).resolve())
    ident = _db_identity(key)
    cached = _READ_CONN_CACHE.get(key)
    if cached is not None:
        conn, cached_ident = cached
        if ident is not None and cached_ident == ident:
            return conn
        try:
            conn.close()
        except Exception:
            pass
        _READ_CONN_CACHE.pop(key, None)
    conn = open_db(db_path)
    _READ_CONN_CACHE[key] = (conn, _db_identity(key))
    return conn


def release_read_db(conn):
    """Close a read connection only when persistent worker mode is off."""
    if not _PERSISTENT_MODE and conn is not None:
        try:
            conn.close()
        except Exception:
            pass


def _strictly_below_root(path_str, root_str):
    if not path_str or not root_str:
        return False
    ap = os.path.normpath(os.path.abspath(path_str))
    ar = os.path.normpath(os.path.abspath(root_str))
    return ap != ar and ap.startswith(ar.rstrip(os.sep) + os.sep)


def _parse_disc_dir(dir_name):
    m = DISC_DIR_RE.match((dir_name or '').strip())
    if not m:
        return False, 0
    token = m.group(1)
    if token:
        if token.isdigit():
            return True, int(token)
        low = token.lower()
        if len(low) == 1 and 'a' <= low <= 'd':
            return True, ord(low) - ord('a') + 1
    return True, 0


def _clean_album_dir_name(name):
    raw = (name or '').strip()
    year = ''
    m = YEAR_IN_NAME_RE.search(raw)
    if m:
        year = m.group(1) or m.group(2) or ''
        raw = (raw[:m.start()] + ' ' + raw[m.end():]).strip(' -_.')
    return raw, year


def infer_path_metadata(track_path, source_root, raw_meta):
    """Fill missing title/artist/album/year/discNumber/trackNumber from folder hierarchy.

    Embedded tags always take precedence; path heuristics only fill empty fields and
    unify multi-disc folders (Album/CD1, Album/Disc 2) under a single album_folder.
    """
    folder_path = os.path.normpath(os.path.dirname(track_path))
    folder_name = os.path.basename(folder_path)
    parent_path = os.path.normpath(os.path.dirname(folder_path))
    parent_name = os.path.basename(parent_path)

    is_disc_sub, inferred_disc = _parse_disc_dir(folder_name)
    if is_disc_sub and parent_path != folder_path and (not source_root or _strictly_below_root(parent_path, source_root)):
        album_folder = parent_path
        album_dir_name = parent_name
        artist_dir_path = os.path.normpath(os.path.dirname(parent_path))
    else:
        album_folder = folder_path
        album_dir_name = folder_name
        artist_dir_path = parent_path

    title = (raw_meta.get('title') or '').strip()
    artist = (raw_meta.get('artist') or '').strip()
    album_artist = (raw_meta.get('albumArtist') or '').strip()
    album = (raw_meta.get('album') or '').strip()
    year = str(raw_meta.get('year') or '').strip()
    track_number = int(raw_meta.get('trackNumber') or 0)
    disc_number = int(raw_meta.get('discNumber') or 0) or inferred_disc

    stem = Path(track_path).stem
    if not title or track_number <= 0:
        m_tr = TRACK_PREFIX_RE.match(stem)
        if m_tr:
            if track_number <= 0:
                try:
                    track_number = int(m_tr.group(1))
                except ValueError:
                    pass
            remainder = m_tr.group(2).strip()
        else:
            remainder = stem
        if not title:
            if ' - ' in remainder and not artist:
                a_part, t_part = remainder.split(' - ', 1)
                artist = a_part.strip()
                title = t_part.strip() or stem
            else:
                title = remainder or stem

    if album_dir_name and (not source_root or _strictly_below_root(album_folder, source_root)):
        cleaned_dir, dir_year = _clean_album_dir_name(album_dir_name)
        if not year and dir_year:
            year = dir_year
        if not album and cleaned_dir:
            if ' - ' in cleaned_dir:
                a_dir, al_dir = cleaned_dir.split(' - ', 1)
                if not artist:
                    artist = a_dir.strip()
                album = al_dir.strip() or cleaned_dir
            else:
                album = cleaned_dir
        if not artist and artist_dir_path and artist_dir_path != album_folder:
            if not source_root or _strictly_below_root(artist_dir_path, source_root):
                cand_artist = os.path.basename(artist_dir_path).strip()
                if cand_artist and not _parse_disc_dir(cand_artist)[0]:
                    artist = cand_artist

    if album:
        album_key = 'alb:' + normalize_search_text(album)
    elif album_folder:
        album_key = 'albdir:' + album_folder.lower()
    else:
        album_key = 'alb:__singles__'

    return {
        'folder_path': folder_path,
        'album_folder': album_folder,
        'title': title or stem,
        'artist': artist,
        'album_artist': album_artist,
        'album': album,
        'album_key': album_key,
        'disc_number': disc_number,
        'track_number': track_number,
        'year': year,
    }


BACK_COVER_STEMS = (
    'back', 'rear', 'verso', 'backcover', 'coverback', 'albumback',
    'inlay', 'tray', 'traycard',
)


def _is_back_cover_compact(compact):
    if not compact or 'front' in compact:
        return False
    if compact in BACK_COVER_STEMS:
        return True
    return (
        compact.endswith('back')
        or compact.startswith('back')
        or compact.endswith('rear')
        or compact.endswith('verso')
    )


def _scan_dir_images(dir_path, is_cover_fn, cover_priority_stems, cover_keywords, dir_img_cache):
    if dir_path in dir_img_cache:
        return dir_img_cache[dir_path]
    entries = []
    try:
        with os.scandir(dir_path) as it:
            for de in it:
                name = de.name
                if name.startswith('.'):
                    continue
                if not is_cover_fn(name):
                    continue
                try:
                    if not de.is_file() or de.stat().st_size <= 0:
                        continue
                except OSError:
                    continue
                stem = os.path.splitext(name)[0].lower()
                compact = re.sub(r'[\s_\-\.]+', '', stem)
                if _is_back_cover_compact(compact):
                    back_idx = BACK_COVER_STEMS.index(compact) if compact in BACK_COVER_STEMS else len(BACK_COVER_STEMS)
                    rank = (4, back_idx, name.lower())
                elif compact in cover_priority_stems:
                    rank = (1, cover_priority_stems.index(compact), name.lower())
                elif any(k in compact for k in cover_keywords):
                    rank = (2, 0, name.lower())
                else:
                    rank = (3, 0, name.lower())
                entries.append((rank, stem, de.path))
    except OSError:
        entries = []
    entries.sort(key=lambda item: item[0])
    dir_img_cache[dir_path] = entries
    return entries


def _first_front_image(entries):
    for rank, _stem, full in entries:
        if rank[0] < 4:
            return full
    return ''


def _first_back_image(entries):
    for rank, _stem, full in entries:
        if rank[0] == 4:
            return full
    return ''


def find_cover_with_parents(track_path, source_root, is_cover_fn, cover_priority_stems, cover_keywords, dir_img_cache=None, max_parent_levels=2):
    """Find best local front cover art for a track:
    1) Track-named image in same folder
    2) Best front cover image in same folder (excludes back/rear/verso)
    3) Dedicated artwork subfolder (Covers/, Scans/, Artwork/...) in same or parent folder
    4) Cover image in parent folder(s) up to max_parent_levels, strictly below source_root.
    """
    cache = dir_img_cache if dir_img_cache is not None else {}
    folder = os.path.normpath(os.path.dirname(track_path))
    track_stem = os.path.splitext(os.path.basename(track_path))[0].lower()

    # 1 & 2: Immediate directory
    local_imgs = _scan_dir_images(folder, is_cover_fn, cover_priority_stems, cover_keywords, cache)
    for rank, stem, full in local_imgs:
        if rank[0] < 4 and stem == track_stem:
            return full, 'folder'
    front = _first_front_image(local_imgs)
    if front:
        return front, 'folder'

    # 3: Artwork subfolder directly inside current folder (e.g. Album/Scans/cover.jpg)
    def _check_art_subdirs(base_dir):
        sub_key = ('__artsub__', base_dir)
        if sub_key in cache:
            return cache[sub_key]
        best = ''
        try:
            with os.scandir(base_dir) as it:
                subdirs = sorted(
                    (de.path for de in it if not de.name.startswith('.') and de.name.lower() in COVER_SUBDIR_NAMES and de.is_dir()),
                    key=lambda p: p.lower(),
                )
        except OSError:
            subdirs = []
        for sd in subdirs:
            imgs = _scan_dir_images(sd, is_cover_fn, cover_priority_stems, cover_keywords, cache)
            cand = _first_front_image(imgs)
            if cand:
                best = cand
                break
        cache[sub_key] = best
        return best

    art_sub = _check_art_subdirs(folder)
    if art_sub:
        return art_sub, 'folder'

    # 4: Walk up to parent folder(s), strictly below source_root (never match root-level random images)
    cur = folder
    for _ in range(max_parent_levels):
        parent = os.path.normpath(os.path.dirname(cur))
        if not parent or parent == cur:
            break
        if source_root and not _strictly_below_root(parent, source_root):
            break
        p_imgs = _scan_dir_images(parent, is_cover_fn, cover_priority_stems, cover_keywords, cache)
        p_front = _first_front_image(p_imgs)
        if p_front:
            return p_front, 'parent'
        p_sub = _check_art_subdirs(parent)
        if p_sub:
            return p_sub, 'parent'
        cur = parent

    return '', ''


def find_back_cover_with_parents(track_path, source_root, is_cover_fn, cover_priority_stems, cover_keywords, dir_img_cache=None, max_parent_levels=2):
    """Find best local back/rear cover art (back.jpg, rear.jpg, verso.jpg, etc.) reusing dir_img_cache."""
    cache = dir_img_cache if dir_img_cache is not None else {}
    folder = os.path.normpath(os.path.dirname(track_path))

    local_imgs = _scan_dir_images(folder, is_cover_fn, cover_priority_stems, cover_keywords, cache)
    back = _first_back_image(local_imgs)
    if back:
        return back

    def _check_back_subdirs(base_dir):
        sub_key = ('__backsub__', base_dir)
        if sub_key in cache:
            return cache[sub_key]
        best = ''
        try:
            with os.scandir(base_dir) as it:
                subdirs = sorted(
                    (de.path for de in it if not de.name.startswith('.') and de.name.lower() in COVER_SUBDIR_NAMES and de.is_dir()),
                    key=lambda p: p.lower(),
                )
        except OSError:
            subdirs = []
        for sd in subdirs:
            imgs = _scan_dir_images(sd, is_cover_fn, cover_priority_stems, cover_keywords, cache)
            cand = _first_back_image(imgs)
            if cand:
                best = cand
                break
        cache[sub_key] = best
        return best

    art_sub = _check_back_subdirs(folder)
    if art_sub:
        return art_sub

    cur = folder
    for _ in range(max_parent_levels):
        parent = os.path.normpath(os.path.dirname(cur))
        if not parent or parent == cur:
            break
        if source_root and not _strictly_below_root(parent, source_root):
            break
        p_imgs = _scan_dir_images(parent, is_cover_fn, cover_priority_stems, cover_keywords, cache)
        p_back = _first_back_image(p_imgs)
        if p_back:
            return p_back
        p_sub = _check_back_subdirs(parent)
        if p_sub:
            return p_sub
        cur = parent

    return ''


def _walk_audio_files(source_folders, excluded_set, is_audio_fn, max_depth=MAX_INDEX_DEPTH, max_tracks=MAX_INDEX_TRACKS, progress_cb=None):
    """Fast os.scandir walk supporting deep trees + symlink cycle protection."""
    visited_dirs = set()
    seen_files = set()
    results = []
    last_emit = 0.0

    def _is_excl(p):
        if not excluded_set:
            return False
        ap = os.path.normpath(os.path.abspath(p))
        if ap in excluded_set:
            return True
        try:
            rp = os.path.normpath(os.path.realpath(p))
            return rp in excluded_set
        except OSError:
            return False

    for src in (source_folders or []):
        if len(results) >= max_tracks:
            break
        root_norm = os.path.normpath(os.path.abspath(src))
        if not os.path.isdir(root_norm) or _is_excl(root_norm):
            continue
        stack = [(root_norm, 0)]
        while stack and len(results) < max_tracks:
            cur_dir, depth = stack.pop()
            try:
                st_dir = os.stat(cur_dir)
                dir_id = (st_dir.st_dev, st_dir.st_ino)
            except OSError:
                continue
            if dir_id in visited_dirs:
                continue
            visited_dirs.add(dir_id)

            subdirs = []
            files = []
            try:
                with os.scandir(cur_dir) as it:
                    for de in it:
                        name = de.name
                        if name.startswith('.'):
                            continue
                        try:
                            if de.is_dir(follow_symlinks=True):
                                if depth < max_depth and not _is_excl(de.path):
                                    subdirs.append(de.path)
                            elif de.is_file(follow_symlinks=True) and is_audio_fn(name):
                                st = de.stat(follow_symlinks=True)
                                if st.st_size > 0:
                                    files.append((de.path, st.st_mtime_ns, st.st_size))
                        except OSError:
                            continue
            except OSError:
                continue

            files.sort(key=lambda item: item[0].lower())
            for fpath, mtime_ns, size in files:
                ap = os.path.normpath(os.path.abspath(fpath))
                if ap in seen_files:
                    continue
                seen_files.add(ap)
                results.append((ap, root_norm, mtime_ns, size))
                if len(results) >= max_tracks:
                    break

            if progress_cb is not None:
                now = time.monotonic()
                if (now - last_emit) >= 0.22:
                    last_emit = now
                    progress_cb({
                        'event': 'progress',
                        'phase': 'discovering',
                        'discovered': len(results),
                        'processed': 0,
                        'total': 0,
                        'percent': -1,
                        'currentFolder': os.path.basename(cur_dir.rstrip(os.sep)) or cur_dir,
                    })

            subdirs.sort(key=lambda s: s.lower(), reverse=True)
            for sd in subdirs:
                stack.append((sd, depth + 1))

    return results


def _sources_signature(source_folders, excluded_folders):
    payload = {
        'v': SCHEMA_VERSION,
        'sources': [os.path.normpath(os.path.abspath(p)) for p in (source_folders or [])],
        'excluded': sorted(os.path.normpath(os.path.abspath(p)) for p in (excluded_folders or [])),
    }
    return hashlib.sha1(json.dumps(payload, sort_keys=True).encode('utf-8')).hexdigest()


def sync_index(
    source_folders,
    excluded_folders=None,
    *,
    is_audio_fn,
    format_info_fn,
    is_cover_fn,
    cover_priority_stems,
    cover_keywords,
    cache_root=None,
    max_depth=MAX_INDEX_DEPTH,
    max_tracks=MAX_INDEX_TRACKS,
    progress_cb=None,
):
    """Incrementally synchronize the SQLite index against active source folders."""
    t0 = time.monotonic()
    db_path = default_index_path(cache_root=cache_root)
    conn = open_db(db_path)

    excl_set = set()
    for p in (excluded_folders or []):
        if isinstance(p, str) and p:
            excl_set.add(os.path.normpath(os.path.abspath(p)))
            try:
                excl_set.add(os.path.normpath(os.path.realpath(p)))
            except OSError:
                pass

    if progress_cb is not None:
        progress_cb({
            'event': 'progress',
            'phase': 'discovering',
            'discovered': 0,
            'processed': 0,
            'total': 0,
            'percent': -1,
            'currentFolder': '',
        })

    discovered = _walk_audio_files(
        source_folders, excl_set, is_audio_fn,
        max_depth=max_depth, max_tracks=max_tracks, progress_cb=progress_cb,
    )

    existing = {}
    for row in conn.execute('SELECT path, mtime_ns, size, source_root, cover_path, cover_source, back_cover_path FROM tracks'):
        existing[row['path']] = (
            row['mtime_ns'], row['size'], row['source_root'],
            row['cover_path'] or '', row['cover_source'] or '', row['back_cover_path'] or '',
        )

    overrides = {}
    for row in conn.execute('SELECT * FROM enrich_overrides'):
        overrides[row['path']] = dict(row)

    total_discovered = len(discovered)
    if progress_cb is not None:
        progress_cb({
            'event': 'progress',
            'phase': 'indexing',
            'discovered': total_discovered,
            'processed': 0,
            'total': total_discovered,
            'percent': 0 if total_discovered > 0 else 100,
            'added': 0,
            'updated': 0,
            'unchanged': 0,
            'currentFolder': '',
        })

    seen_paths = set()
    to_upsert = []
    cover_updates = []
    added = 0
    updated = 0
    unchanged = 0
    processed = 0
    last_emit = time.monotonic()
    dir_img_cache = {}

    upsert_sql = '''
        INSERT OR REPLACE INTO tracks (
            path, source_root, folder_path, album_folder, file_name,
            mtime_ns, size, title, artist, album_artist, album, album_key,
            disc_number, track_number, year, genre, duration, format, codec,
            lossless, sample_rate, bit_depth, bitrate_kbps, channels,
            cover_path, cover_source, back_cover_path, search_blob
        ) VALUES (
            ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?
        )
    '''

    for (fpath, src_root, mtime_ns, size) in discovered:
        seen_paths.add(fpath)
        processed += 1
        prev = existing.get(fpath)
        if prev is not None and prev[0] == mtime_ns and prev[1] == size and prev[2] == src_root:
            prev_cov, prev_src, prev_back = prev[3], prev[4], prev[5]
            # Confirm cached cover file still exists if one was recorded (embedded/online)
            if not prev_cov or os.path.isfile(prev_cov):
                new_cov, new_src = prev_cov, prev_src
                # Lightweight folder cover refresh (cached per-directory in dir_img_cache):
                # lets manually dropped cover.jpg / folder.jpg be picked up on Re-index without re-reading audio tags.
                # Never overwrites a manual cover override chosen in the Cover Picker (prev_src == 'manual').
                if prev_src in ('', 'folder', 'parent', 'online'):
                    f_cov, f_src = find_cover_with_parents(
                        fpath, src_root, is_cover_fn, cover_priority_stems, cover_keywords,
                        dir_img_cache=dir_img_cache,
                    )
                    if f_cov:
                        new_cov, new_src = f_cov, f_src
                    elif prev_src in ('folder', 'parent'):
                        ov = overrides.get(fpath)
                        ov_cov = (ov.get('cover_path') or '') if ov else ''
                        if ov_cov and os.path.isfile(ov_cov):
                            new_cov, new_src = ov_cov, 'online'
                        else:
                            new_cov, new_src = '', ''
                new_back = find_back_cover_with_parents(
                    fpath, src_root, is_cover_fn, cover_priority_stems, cover_keywords,
                    dir_img_cache=dir_img_cache,
                )
                if new_cov != prev_cov or new_src != prev_src or new_back != prev_back:
                    cover_updates.append((new_cov, new_src, new_back, fpath))
                    updated += 1
                else:
                    unchanged += 1
                if progress_cb is not None:
                    now = time.monotonic()
                    if (now - last_emit) >= 0.22:
                        last_emit = now
                        pct = int(round((processed * 100.0) / max(1, total_discovered)))
                        progress_cb({
                            'event': 'progress',
                            'phase': 'indexing',
                            'discovered': total_discovered,
                            'processed': processed,
                            'total': total_discovered,
                            'percent': min(99, max(0, pct)),
                            'added': added,
                            'updated': updated,
                            'unchanged': unchanged,
                            'currentFolder': os.path.basename(os.path.dirname(fpath)) or '',
                        })
                continue

        if prev is None:
            added += 1
        else:
            updated += 1

        fmt, static_lossless = format_info_fn(fpath)
        raw_meta = music_metadata.extract_file_metadata(fpath, cache_root=cache_root)
        inferred = infer_path_metadata(fpath, src_root, raw_meta)

        if raw_meta.get('format'):
            fmt = raw_meta['format']
        lossless = raw_meta['lossless'] if isinstance(raw_meta.get('lossless'), bool) else bool(static_lossless)
        codec = str(raw_meta.get('codec') or fmt)
        if codec == 'ALAC':
            fmt = 'ALAC'
            lossless = True

        cover_path = ''
        cover_source = ''
        emb = str(raw_meta.get('embeddedCoverPath') or '')
        if emb and os.path.isfile(emb):
            cover_path = emb
            cover_source = 'embedded'
        else:
            cover_path, cover_source = find_cover_with_parents(
                fpath, src_root, is_cover_fn, cover_priority_stems, cover_keywords,
                dir_img_cache=dir_img_cache,
            )

        back_cover_path = find_back_cover_with_parents(
            fpath, src_root, is_cover_fn, cover_priority_stems, cover_keywords,
            dir_img_cache=dir_img_cache,
        )

        file_name = os.path.basename(fpath)
        genre = (raw_meta.get('genre') or '').strip()
        title_val = inferred['title']
        artist_val = inferred['artist']
        album_artist_val = inferred['album_artist']
        album_val = inferred['album']
        album_key_val = inferred['album_key']
        year_val = inferred['year']

        ov = overrides.get(fpath)
        if ov:
            force_tags = bool(ov.get('override_tags'))
            if ov.get('title') and (force_tags or not (raw_meta.get('title') or '').strip()):
                title_val = ov['title']
            if ov.get('artist') and (force_tags or not artist_val):
                artist_val = ov['artist']
            if ov.get('album_artist') and (force_tags or not album_artist_val):
                album_artist_val = ov['album_artist']
            if ov.get('album') and (force_tags or not album_val):
                album_val = ov['album']
                album_key_val = 'alb:' + normalize_search_text(album_val)
            if ov.get('year') and (force_tags or not year_val):
                year_val = ov['year']
            if ov.get('genre') and (force_tags or not genre):
                genre = ov['genre']
            ov_cov = ov.get('cover_path') or ''
            ov_src = str(ov.get('source') or '').strip()
            if ov_cov and os.path.isfile(ov_cov):
                if ov_src == 'manual':
                    cover_path = ov_cov
                    cover_source = 'manual'
                elif not cover_path:
                    cover_path = ov_cov
                    cover_source = 'online'

        search_blob = normalize_search_text(' '.join((
            title_val,
            artist_val,
            album_artist_val,
            album_val,
            genre,
            year_val,
            fmt,
            codec,
            file_name,
            os.path.basename(inferred['folder_path']),
        )))

        to_upsert.append((
            fpath,
            src_root,
            inferred['folder_path'],
            inferred['album_folder'],
            file_name,
            mtime_ns,
            size,
            title_val,
            artist_val,
            album_artist_val,
            album_val,
            album_key_val,
            inferred['disc_number'],
            inferred['track_number'],
            year_val,
            genre,
            round(float(raw_meta.get('duration') or 0.0), 2),
            fmt,
            codec,
            1 if lossless else 0,
            int(raw_meta.get('sampleRate') or 0),
            int(raw_meta.get('bitDepth') or 0),
            int(raw_meta.get('bitrateKbps') or 0),
            int(raw_meta.get('channels') or 0),
            cover_path,
            cover_source,
            back_cover_path,
            search_blob,
        ))

        # Periodic batch flush so Stop preserves progress without losing already-scanned albums
        if len(to_upsert) >= 1000:
            with conn:
                conn.executemany(upsert_sql, to_upsert)
            to_upsert = []

        if progress_cb is not None:
            now = time.monotonic()
            if (now - last_emit) >= 0.22:
                last_emit = now
                pct = int(round((processed * 100.0) / max(1, total_discovered)))
                progress_cb({
                    'event': 'progress',
                    'phase': 'indexing',
                    'discovered': total_discovered,
                    'processed': processed,
                    'total': total_discovered,
                    'percent': min(99, max(0, pct)),
                    'added': added,
                    'updated': updated,
                    'unchanged': unchanged,
                    'currentFolder': os.path.basename(inferred['folder_path']) or '',
                })

    to_delete = [p for p in existing.keys() if p not in seen_paths]
    removed = len(to_delete)

    with conn:
        if to_upsert:
            conn.executemany(upsert_sql, to_upsert)
        if cover_updates:
            conn.executemany(
                'UPDATE tracks SET cover_path = ?, cover_source = ?, back_cover_path = ? WHERE path = ?',
                cover_updates,
            )
        if to_delete:
            conn.executemany('DELETE FROM tracks WHERE path = ?', [(p,) for p in to_delete])
        sig = _sources_signature(source_folders, excluded_folders)
        conn.execute('INSERT OR REPLACE INTO scan_meta(key, value) VALUES (?, ?)', ('sources_signature', sig))
        conn.execute('INSERT OR REPLACE INTO scan_meta(key, value) VALUES (?, ?)', ('last_scan_at', str(int(time.time()))))
        conn.execute('INSERT OR REPLACE INTO scan_meta(key, value) VALUES (?, ?)', ('schema_version', str(SCHEMA_VERSION)))

    total = len(seen_paths)
    conn.close()
    elapsed_ms = int(round((time.monotonic() - t0) * 1000))
    return {
        'ok': True,
        'event': 'done',
        'total': total,
        'added': added,
        'updated': updated,
        'removed': removed,
        'unchanged': unchanged,
        'elapsedMs': elapsed_ms,
    }


def _row_to_track(row, original_index=None, cache_root=None):
    path_str = row['path']
    cover_path = row['cover_path'] or ''
    back_cover_path = row['back_cover_path'] if 'back_cover_path' in row.keys() and row['back_cover_path'] else ''
    url = Path(path_str).as_uri() if path_str else ''
    cover_url = music_thumbs.thumbnail_url(cover_path, cache_root=cache_root) if cover_path else ''
    cover_full_url = Path(cover_path).as_uri() if cover_path else ''
    back_cover_url = Path(back_cover_path).as_uri() if back_cover_path else ''
    out = {
        'path': path_str,
        'url': url,
        'fileName': row['file_name'],
        'title': row['title'],
        'artist': row['artist'],
        'albumArtist': row['album_artist'],
        'album': row['album'],
        'albumKey': row['album_key'],
        'folderPath': row['folder_path'],
        'discNumber': row['disc_number'],
        'trackNumber': row['track_number'],
        'year': row['year'],
        'genre': row['genre'],
        'duration': row['duration'],
        'format': row['format'],
        'codec': row['codec'],
        'lossless': bool(row['lossless']),
        'sampleRate': row['sample_rate'],
        'bitDepth': row['bit_depth'],
        'bitrateKbps': row['bitrate_kbps'],
        'channels': row['channels'],
        'coverPath': cover_path,
        'coverUrl': cover_url,
        'coverFullUrl': cover_full_url,
        'coverSource': row['cover_source'],
        'backCoverPath': back_cover_path,
        'backCoverUrl': back_cover_url,
        'exists': True,
        'empty': False,
    }
    if original_index is not None:
        out['originalIndex'] = original_index
    return out


def _build_where(search='', lossless_only=False, genre=''):
    clauses = []
    params = []
    if lossless_only:
        clauses.append('lossless = 1')
    g_clean = str(genre or '').strip()
    if g_clean:
        clauses.append('LOWER(genre) = LOWER(?)')
        params.append(g_clean)
    norm_q = normalize_search_text(search)
    if norm_q:
        for term in norm_q.split():
            clauses.append('search_blob LIKE ?')
            params.append(f'%{term}%')
    where = ('WHERE ' + ' AND '.join(clauses)) if clauses else ''
    return where, params


def _order_by_sql(sort_mode):
    if sort_mode == 'title':
        return 'title COLLATE NOCASE ASC, artist COLLATE NOCASE ASC, path ASC'
    if sort_mode == 'artist':
        return "CASE WHEN artist = '' THEN 1 ELSE 0 END ASC, artist COLLATE NOCASE ASC, album COLLATE NOCASE ASC, disc_number ASC, CASE WHEN track_number <= 0 THEN 999999 ELSE track_number END ASC, title COLLATE NOCASE ASC"
    if sort_mode == 'album':
        return "CASE WHEN album = '' THEN 1 ELSE 0 END ASC, album COLLATE NOCASE ASC, disc_number ASC, CASE WHEN track_number <= 0 THEN 999999 ELSE track_number END ASC, title COLLATE NOCASE ASC"
    if sort_mode == 'duration':
        return 'CASE WHEN duration <= 0 THEN 999999999 ELSE duration END ASC, title COLLATE NOCASE ASC'
    if sort_mode == 'lossless':
        return 'lossless DESC, bit_depth DESC, sample_rate DESC, bitrate_kbps DESC, title COLLATE NOCASE ASC'
    return 'path COLLATE NOCASE ASC'


def library_stats(cache_root=None):
    db_path = default_index_path(cache_root=cache_root)
    if not db_path.is_file():
        return {
            'exists': False,
            'totalCount': 0,
            'totalDuration': 0.0,
            'losslessCount': 0,
            'losslessDuration': 0.0,
            'albumCount': 0,
            'folderCount': 0,
            'signature': '',
        }
    conn = get_read_db(db_path)
    try:
        row = conn.execute('''
            SELECT
                COUNT(*) AS total_count,
                COALESCE(SUM(duration), 0) AS total_duration,
                COALESCE(SUM(lossless), 0) AS lossless_count,
                COALESCE(SUM(CASE WHEN lossless = 1 THEN duration ELSE 0 END), 0) AS lossless_duration,
                COUNT(DISTINCT album_key) AS album_count,
                COUNT(DISTINCT folder_path) AS folder_count
            FROM tracks
        ''').fetchone()
        sig_row = conn.execute("SELECT value FROM scan_meta WHERE key = 'sources_signature'").fetchone()
        return {
            'exists': True,
            'totalCount': int(row['total_count'] or 0),
            'totalDuration': round(float(row['total_duration'] or 0.0), 1),
            'losslessCount': int(row['lossless_count'] or 0),
            'losslessDuration': round(float(row['lossless_duration'] or 0.0), 1),
            'albumCount': int(row['album_count'] or 0),
            'folderCount': int(row['folder_count'] or 0),
            'signature': sig_row['value'] if sig_row else '',
        }
    finally:
        release_read_db(conn)


def _normalize_jump_letter(letter):
    raw = str(letter or '').strip().upper()
    if not raw:
        return ''
    ch = raw[0]
    if ch == '#':
        return '#'
    if 'A' <= ch <= 'Z':
        return ch
    return ''


def query_tracks(search='', sort_mode='custom', lossless_only=False, offset=0, limit=300, letter='', genre='', cache_root=None):
    db_path = default_index_path(cache_root=cache_root)
    if not db_path.is_file():
        return {'ok': True, 'totalCount': 0, 'totalDuration': 0.0, 'offset': 0, 'limit': limit, 'letter': '', 'hasPrev': False, 'hasMore': False, 'tracks': []}
    off = max(0, int(offset or 0))
    lim = max(1, min(2000, int(limit or 300)))
    jump_letter = _normalize_jump_letter(letter)
    eff_sort = sort_mode
    if jump_letter and eff_sort not in ('title', 'artist', 'album'):
        eff_sort = 'title'
    where, params = _build_where(search=search, lossless_only=lossless_only, genre=genre)
    order_sql = _order_by_sql(eff_sort)

    conn = get_read_db(db_path)
    try:
        agg = conn.execute(f'SELECT COUNT(*) AS cnt, COALESCE(SUM(duration), 0) AS dur FROM tracks {where}', params).fetchone()
        total_count = int(agg['cnt'] or 0)
        total_dur = round(float(agg['dur'] or 0.0), 1)
        jump_index = -1
        if jump_letter:
            if jump_letter == '#':
                jump_index = 0
            else:
                col = 'artist' if eff_sort == 'artist' else ('album' if eff_sort == 'album' else 'title')
                extra = f"norm_sort_key({col}) < ?" if col == 'title' else f"({col} != '' AND norm_sort_key({col}) < ?)"
                c_where = f"{where} AND {extra}" if where else f"WHERE {extra}"
                pos_row = conn.execute(f'SELECT COUNT(*) AS cnt FROM tracks {c_where}', params + [jump_letter.lower()]).fetchone()
                jump_index = int(pos_row['cnt'] or 0)
                if total_count > 0 and jump_index >= total_count:
                    jump_index = total_count - 1
            off = (jump_index // lim) * lim if jump_index >= 0 else 0
        rows = conn.execute(
            f'SELECT * FROM tracks {where} ORDER BY {order_sql} LIMIT ? OFFSET ?',
            params + [lim, off],
        ).fetchall()
        tracks = [_row_to_track(r, original_index=off + i, cache_root=cache_root) for i, r in enumerate(rows)]
        return {
            'ok': True,
            'totalCount': total_count,
            'totalDuration': total_dur,
            'offset': off,
            'limit': lim,
            'jumpIndex': jump_index,
            'sortMode': eff_sort,
            'letter': jump_letter,
            'hasPrev': off > 0,
            'hasMore': (off + len(tracks)) < total_count,
            'tracks': tracks,
        }
    finally:
        release_read_db(conn)


def query_groups(mode='albums', search='', lossless_only=False, offset=0, limit=160, letter='', genre='', cache_root=None):
    db_path = default_index_path(cache_root=cache_root)
    if not db_path.is_file():
        return {'ok': True, 'mode': mode, 'totalCount': 0, 'offset': 0, 'limit': limit, 'letter': '', 'hasPrev': False, 'hasMore': False, 'groups': []}
    off = max(0, int(offset or 0))
    lim = max(1, min(1000, int(limit or 160)))
    jump_letter = _normalize_jump_letter(letter)
    where, params = _build_where(search=search, lossless_only=lossless_only, genre=genre)
    is_folders = (mode == 'folders')
    is_artists = (mode == 'artists')
    artist_expr = "norm_sort_key(COALESCE(NULLIF(album_artist, ''), NULLIF(artist, ''), 'artiste inconnu'))"
    group_col = 'folder_path' if is_folders else (artist_expr if is_artists else 'album_key')
    sort_label_expr = (
        'folder_basename(MAX(folder_path))'
        if is_folders
        else (
            "COALESCE(NULLIF(MAX(COALESCE(NULLIF(album_artist, ''), artist)), ''), 'Artiste inconnu')"
            if is_artists
            else "COALESCE(NULLIF(MAX(CASE WHEN album != '' THEN album ELSE '' END), ''), folder_basename(MAX(album_folder)))"
        )
    )

    conn = get_read_db(db_path)
    try:
        total_row = conn.execute(f'SELECT COUNT(DISTINCT {group_col}) AS cnt FROM tracks {where}', params).fetchone()
        total_count = int(total_row['cnt'] or 0)

        grouped_cte = f'''
            SELECT
                {group_col} AS gkey,
                MAX(CASE WHEN album != '' THEN album ELSE '' END) AS album_title,
                MAX(album_folder) AS album_folder,
                MAX(folder_path) AS folder_path,
                COUNT(*) AS cnt,
                COUNT(DISTINCT album_key) AS album_cnt,
                COALESCE(SUM(duration), 0) AS total_dur,
                COALESCE(SUM(lossless), 0) AS lossless_cnt,
                COALESCE(
                    NULLIF(MAX(CASE WHEN cover_source = 'manual' AND cover_path != '' THEN cover_path ELSE '' END), ''),
                    MAX(CASE WHEN cover_path != '' THEN cover_path ELSE '' END)
                ) AS cover_path,
                MIN(CASE WHEN year != '' THEN year ELSE NULL END) AS year_min,
                COUNT(DISTINCT NULLIF(LOWER(COALESCE(NULLIF(album_artist, ''), artist)), '')) AS artist_cnt,
                MAX(COALESCE(NULLIF(album_artist, ''), artist)) AS sample_artist,
                norm_sort_key({sort_label_expr}) AS sort_key
            FROM tracks
            {where}
            GROUP BY {group_col}
        '''

        jump_index = -1
        if jump_letter:
            if jump_letter == '#':
                jump_index = 0
            else:
                pos_row = conn.execute(
                    f'SELECT COUNT(*) AS cnt FROM ({grouped_cte}) WHERE sort_key < ?',
                    params + [jump_letter.lower()],
                ).fetchone()
                jump_index = int(pos_row['cnt'] or 0)
                if total_count > 0 and jump_index >= total_count:
                    jump_index = total_count - 1
            off = (jump_index // lim) * lim if jump_index >= 0 else 0

        rows = conn.execute(
            f'''SELECT * FROM ({grouped_cte})
                ORDER BY sort_key ASC, gkey COLLATE NOCASE ASC
                LIMIT ? OFFSET ?''',
            params + [lim, off],
        ).fetchall()

        groups = []
        for r in rows:
            gkey = r['gkey']
            if is_folders:
                title = os.path.basename(r['folder_path'].rstrip(os.sep)) or 'Dossier racine'
                subtitle = r['sample_artist'] if int(r['artist_cnt'] or 0) == 1 and r['sample_artist'] else (r['folder_path'] or '')
                key = 'dir:' + gkey.lower()
            elif is_artists:
                title = r['sample_artist'] or 'Artiste inconnu'
                alb_cnt = int(r['album_cnt'] or 0)
                subtitle = f'{alb_cnt} album' + ('s' if alb_cnt > 1 else '') if alb_cnt > 0 else ''
                key = 'art:' + gkey.lower()
            else:
                title = r['album_title'] or os.path.basename((r['album_folder'] or '').rstrip(os.sep)) or 'Singles / Sans album'
                year = r['year_min'] or ''
                acnt = int(r['artist_cnt'] or 0)
                if acnt == 1 and r['sample_artist']:
                    subtitle = r['sample_artist'] + (f' · {year}' if year else '')
                elif acnt > 1:
                    subtitle = 'Divers artistes' + (f' · {year}' if year else '')
                else:
                    subtitle = year
                key = gkey

            cover_path = r['cover_path'] or ''
            cnt = int(r['cnt'] or 0)
            lcnt = int(r['lossless_cnt'] or 0)
            eff_mode = 'folders' if is_folders else ('artists' if is_artists else 'albums')
            groups.append({
                'key': key,
                'rawKey': gkey,
                'mode': eff_mode,
                'title': title,
                'subtitle': subtitle,
                'folderPath': '' if is_artists else (r['folder_path'] if is_folders else (r['album_folder'] or r['folder_path'])),
                'coverUrl': music_thumbs.thumbnail_url(cover_path, cache_root=cache_root) if cover_path else '',
                'year': r['year_min'] or '',
                'count': cnt,
                'totalDuration': round(float(r['total_dur'] or 0.0), 1),
                'allLossless': cnt > 0 and lcnt == cnt,
                'hasLossless': lcnt > 0,
            })

        return {
            'ok': True,
            'mode': 'folders' if is_folders else ('artists' if is_artists else 'albums'),
            'totalCount': total_count,
            'offset': off,
            'limit': lim,
            'jumpIndex': jump_index,
            'letter': jump_letter,
            'hasPrev': off > 0,
            'hasMore': (off + len(groups)) < total_count,
            'groups': groups,
        }
    finally:
        release_read_db(conn)


def query_group_tracks(mode='albums', group_key='', lossless_only=False, genre='', cache_root=None):
    db_path = default_index_path(cache_root=cache_root)
    if not db_path.is_file() or not group_key:
        return {'ok': True, 'mode': mode, 'groupKey': group_key, 'count': 0, 'totalDuration': 0.0, 'tracks': []}
    is_folders = (mode == 'folders')
    is_artists = (mode == 'artists')
    conn = get_read_db(db_path)
    try:
        if is_folders:
            raw_dir = group_key[4:] if group_key.startswith('dir:') else group_key
            clauses = ['LOWER(folder_path) = ?']
            params = [raw_dir.lower()]
        elif is_artists:
            raw_art = group_key[4:] if group_key.startswith('art:') else group_key
            clauses = ["norm_sort_key(COALESCE(NULLIF(album_artist, ''), NULLIF(artist, ''), 'artiste inconnu')) = ?"]
            params = [normalize_search_text(raw_art)]
        else:
            clauses = ['album_key = ?']
            params = [group_key]
        if lossless_only:
            clauses.append('lossless = 1')
        g_clean = str(genre or '').strip()
        if g_clean:
            clauses.append('LOWER(genre) = LOWER(?)')
            params.append(g_clean)
        where = 'WHERE ' + ' AND '.join(clauses)
        order_sql = (
            '''album COLLATE NOCASE ASC,
               disc_number ASC,
               CASE WHEN track_number <= 0 THEN 999999 ELSE track_number END ASC,
               title COLLATE NOCASE ASC,
               path ASC'''
            if is_artists
            else '''disc_number ASC,
                    CASE WHEN track_number <= 0 THEN 999999 ELSE track_number END ASC,
                    title COLLATE NOCASE ASC,
                    path ASC'''
        )
        rows = conn.execute(f'SELECT * FROM tracks {where} ORDER BY {order_sql}', params).fetchall()
        tracks = [_row_to_track(r, original_index=i, cache_root=cache_root) for i, r in enumerate(rows)]
        return {
            'ok': True,
            'mode': 'folders' if is_folders else ('artists' if is_artists else 'albums'),
            'groupKey': group_key,
            'count': len(tracks),
            'totalDuration': round(sum(t.get('duration', 0) for t in tracks), 1),
            'tracks': tracks,
        }
    finally:
        release_read_db(conn)


def query_random_tracks(search='', lossless_only=False, limit=50, exclude_path='', genre='', cache_root=None):
    """Return a random sample of tracks across the entire SQLite library (50K+ safe)."""
    db_path = default_index_path(cache_root=cache_root)
    if not db_path.is_file():
        return {'ok': True, 'totalCount': 0, 'tracks': []}
    lim = max(1, min(500, int(limit or 50)))
    where, params = _build_where(search=search, lossless_only=lossless_only, genre=genre)
    excl = os.path.normpath(os.path.abspath(exclude_path)) if exclude_path else ''
    conn = get_read_db(db_path)
    try:
        agg = conn.execute(f'SELECT COUNT(*) AS cnt FROM tracks {where}', params).fetchone()
        total_count = int(agg['cnt'] or 0)
        if total_count <= 0:
            return {'ok': True, 'totalCount': 0, 'tracks': []}
        q_where = where
        q_params = list(params)
        if excl and total_count > 1:
            q_where = (f'{where} AND path != ?' if where else 'WHERE path != ?')
            q_params.append(excl)
        rows = conn.execute(
            f'SELECT * FROM tracks {q_where} ORDER BY RANDOM() LIMIT ?',
            q_params + [lim],
        ).fetchall()
        tracks = [_row_to_track(r, cache_root=cache_root) for r in rows]
        return {
            'ok': True,
            'totalCount': total_count,
            'tracks': tracks,
        }
    finally:
        release_read_db(conn)


def list_genres(lossless_only=False, limit=40, cache_root=None):
    """Return distinct genres present in the SQLite library ordered by track count."""
    db_path = default_index_path(cache_root=cache_root)
    if not db_path.is_file():
        return {'ok': True, 'genres': []}
    lim = max(1, min(200, int(limit or 40)))
    clauses = ["TRIM(genre) != ''"]
    if lossless_only:
        clauses.append('lossless = 1')
    where = 'WHERE ' + ' AND '.join(clauses)
    conn = get_read_db(db_path)
    try:
        rows = conn.execute(
            f'''SELECT MIN(TRIM(genre)) AS name, COUNT(*) AS cnt
                FROM tracks {where}
                GROUP BY LOWER(TRIM(genre))
                ORDER BY cnt DESC, name COLLATE NOCASE ASC
                LIMIT ?''',
            [lim],
        ).fetchall()
        return {
            'ok': True,
            'genres': [{'name': r['name'], 'count': int(r['cnt'] or 0)} for r in rows if r['name']],
        }
    finally:
        release_read_db(conn)
