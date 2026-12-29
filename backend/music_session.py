#!/usr/bin/env python3
"""Music player session persistence (music-state.json), play history (music-history.json) & saved playlist orders."""

import json
import math
import os
import time


def default_session_state():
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
        'dockPosX': -1,
        'dockPosY': -1,
        'updatedAt': 0,
    }


def normalize_session_state(raw, *, clean_path_fn, max_queue_paths=200):
    base = default_session_state()
    if not isinstance(raw, dict):
        return base
    pl_id = raw.get('playlistId')
    if isinstance(pl_id, str) and len(pl_id) <= 512:
        base['playlistId'] = pl_id
    tp = raw.get('trackPath')
    if isinstance(tp, str) and len(tp) <= 4096:
        cleaned = clean_path_fn(tp)
        base['trackPath'] = os.path.abspath(cleaned) if cleaned else ''
    pos = raw.get('positionMs', 0)
    if isinstance(pos, (int, float)) and not isinstance(pos, bool) and math.isfinite(pos) and pos >= 0:
        base['positionMs'] = int(round(pos))
    vm = raw.get('viewMode')
    if vm in ('tracks', 'albums', 'artists', 'folders'):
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
            cp = clean_path_fn(item)
            if not cp:
                continue
            ap = os.path.abspath(cp)
            if ap not in seen_q:
                seen_q.add(ap)
                cleaned_q.append(ap)
            if len(cleaned_q) >= max_queue_paths:
                break
        base['queuePaths'] = cleaned_q
    for dk in ('dockPosX', 'dockPosY'):
        dv = raw.get(dk, -1)
        if isinstance(dv, (int, float)) and not isinstance(dv, bool) and math.isfinite(dv):
            base[dk] = -1 if dv < 0 else round(max(0.0, min(1.0, float(dv))), 3)
    upd = raw.get('updatedAt', 0)
    if isinstance(upd, (int, float)) and not isinstance(upd, bool) and upd >= 0:
        base['updatedAt'] = int(upd)
    return base


def load_session_state(
    *,
    state_file_fn,
    clean_path_fn,
    is_audio_file_fn,
    probe_track_fn,
    metadata_cache_cls,
    max_queue_paths=200,
    pl_dir=None,
    hydrate_queue=False,
    meta_cache=None,
    cache_root=None,
):
    path = state_file_fn(pl_dir)
    state = default_session_state()
    if path.is_file():
        try:
            data = json.loads(path.read_text(encoding='utf-8'))
            state = normalize_session_state(data, clean_path_fn=clean_path_fn, max_queue_paths=max_queue_paths)
        except (OSError, json.JSONDecodeError):
            state = default_session_state()
    existing_q = [p for p in state['queuePaths'] if os.path.isfile(p) and is_audio_file_fn(p)]
    state['queuePaths'] = existing_q
    if state['trackPath'] and not (os.path.isfile(state['trackPath']) and is_audio_file_fn(state['trackPath'])):
        state['trackPath'] = ''
        state['positionMs'] = 0
    if hydrate_queue:
        own_cache = meta_cache is None
        mc = metadata_cache_cls(cache_root=cache_root) if own_cache else meta_cache
        cover_cache = {}
        state['queueTracks'] = [probe_track_fn(p, cover_cache=cover_cache, meta_cache=mc) for p in existing_q]
        state['track'] = probe_track_fn(state['trackPath'], cover_cache=cover_cache, meta_cache=mc) if state['trackPath'] else None
        if own_cache:
            mc.save()
    return {'ok': True, 'state': state}


def save_session_state(payload, *, state_file_fn, clean_path_fn, atomic_write_fn, max_queue_paths=200, pl_dir=None):
    if not isinstance(payload, dict):
        return {'ok': False, 'error': 'invalid-state'}
    state = normalize_session_state(payload, clean_path_fn=clean_path_fn, max_queue_paths=max_queue_paths)
    state['updatedAt'] = int(time.time())
    try:
        atomic_write_fn(state_file_fn(pl_dir), json.dumps(state, ensure_ascii=False, indent=2) + '\n')
    except OSError as exc:
        return {'ok': False, 'error': str(exc)}
    return {'ok': True, 'state': state}


def load_history(*, history_file_fn, max_recent=100, pl_dir=None):
    path = history_file_fn(pl_dir)
    if not path.is_file():
        return {'version': 1, 'recent': [], 'counts': {}}
    try:
        data = json.loads(path.read_text(encoding='utf-8'))
        if not isinstance(data, dict):
            return {'version': 1, 'recent': [], 'counts': {}}
        recent = [p for p in (data.get('recent') or []) if isinstance(p, str)]
        counts = data.get('counts') if isinstance(data.get('counts'), dict) else {}
        return {'version': 1, 'recent': recent[:max_recent], 'counts': counts}
    except (OSError, json.JSONDecodeError):
        return {'version': 1, 'recent': [], 'counts': {}}


def record_play(track_path, *, history_file_fn, clean_path_fn, is_audio_file_fn, atomic_write_fn, max_recent=100, pl_dir=None, now=None):
    p = clean_path_fn(track_path)
    if not p:
        return {'ok': False, 'error': 'invalid-track'}
    abs_p = os.path.abspath(p)
    if not os.path.isfile(abs_p) or not is_audio_file_fn(abs_p):
        return {'ok': False, 'error': 'invalid-track'}
    hist = load_history(history_file_fn=history_file_fn, max_recent=max_recent, pl_dir=pl_dir)
    ts = int(time.time()) if now is None else int(now)
    recent = [x for x in hist['recent'] if x != abs_p]
    recent.insert(0, abs_p)
    hist['recent'] = recent[:max_recent]
    entry = hist['counts'].get(abs_p)
    prev_count = int(entry.get('count', 0)) if isinstance(entry, dict) else 0
    new_count = prev_count + 1
    hist['counts'][abs_p] = {'count': new_count, 'lastPlayed': ts}
    try:
        atomic_write_fn(history_file_fn(pl_dir), json.dumps(hist, ensure_ascii=False, indent=2) + '\n')
    except OSError as exc:
        return {'ok': False, 'error': str(exc)}
    return {'ok': True, 'path': abs_p, 'playCount': new_count, 'recentCount': len(hist['recent'])}


def smart_recent_paths(*, history_file_fn, is_audio_file_fn, max_recent=100, pl_dir=None):
    hist = load_history(history_file_fn=history_file_fn, max_recent=max_recent, pl_dir=pl_dir)
    return [p for p in hist['recent'] if os.path.isfile(p) and is_audio_file_fn(p)]


def smart_most_played_entries(*, history_file_fn, is_audio_file_fn, max_recent=100, pl_dir=None):
    hist = load_history(history_file_fn=history_file_fn, max_recent=max_recent, pl_dir=pl_dir)
    rows = []
    for p, meta in hist['counts'].items():
        if not isinstance(meta, dict):
            continue
        cnt = int(meta.get('count', 0))
        lp = int(meta.get('lastPlayed', 0))
        if cnt > 0 and os.path.isfile(p) and is_audio_file_fn(p):
            rows.append((p, cnt, lp))
    rows.sort(key=lambda r: (-r[1], -r[2], r[0].lower()))
    return [(r[0], r[1]) for r in rows[:max_recent]]


def load_saved_orders(*, orders_file_fn, pl_dir=None):
    path = orders_file_fn(pl_dir)
    if not path.is_file():
        return {}
    try:
        data = json.loads(path.read_text(encoding='utf-8'))
        if isinstance(data, dict):
            return {k: v for k, v in data.items() if isinstance(k, str) and isinstance(v, list)}
    except Exception:
        pass
    return {}


def save_playlist_order(key, paths, *, orders_file_fn, atomic_write_fn, max_tracks=100000, pl_dir=None):
    orders = load_saved_orders(orders_file_fn=orders_file_fn, pl_dir=pl_dir)
    orders[key] = [p for p in paths if isinstance(p, str) and p][:max_tracks]
    atomic_write_fn(orders_file_fn(pl_dir), json.dumps(orders, ensure_ascii=False, indent=2) + '\n')


def apply_saved_order(items, key, path_fn, *, orders_file_fn, pl_dir=None):
    orders = load_saved_orders(orders_file_fn=orders_file_fn, pl_dir=pl_dir)
    saved = orders.get(key)
    if not saved:
        return items
    rank = {p: idx for idx, p in enumerate(saved)}
    return sorted(items, key=lambda item: (0, rank[path_fn(item)]) if path_fn(item) in rank else (1, 0))
