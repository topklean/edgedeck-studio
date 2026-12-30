#!/usr/bin/env python3
"""Persistent JSON-lines worker for EdgeDeck Studio music library.

Replaces repetitive cold-start CLI invocations of ``music_library.py`` with a
long-lived process reading one JSON request per line on ``stdin`` and emitting
one JSON response per line on ``stdout`` via ``backend_protocol.emit``.

Request envelope:
    {"id": <int|str>, "cmd": "<command>", "args": [...], "payload": <any>}

Response envelope:
    {"id": <int|str>, "cmd": "<command>", "ok": <bool>, "result": <dict>}
"""

import json
import os
import sys

_HERE = os.path.dirname(os.path.abspath(__file__))
if _HERE not in sys.path:
    sys.path.insert(0, _HERE)

from backend_protocol import emit  # noqa: E402
import music_enrich  # noqa: E402
import music_index  # noqa: E402
import music_library  # noqa: E402
import music_loudness  # noqa: E402


def _parse_int(val, default):
    try:
        return int(val)
    except (TypeError, ValueError):
        return default


def _parse_bool(val):
    if isinstance(val, bool):
        return val
    return str(val).strip().lower() in ('1', 'true', 'yes', 'on')


def dispatch_command(cmd, args=None, payload=None):
    """Execute one music_library/music_enrich command in-process."""
    raw_args = [str(a) for a in (args or [])]
    rest, src_opts = music_library._extract_sources_option(raw_args)
    src_kw = {}
    if src_opts['provided']:
        src_kw = {
            'extra_folders': src_opts['extra'],
            'excluded_folders': src_opts['excluded'],
            'use_default_dir': src_opts['useDefaultDir'],
        }

    if cmd == 'ping':
        return {'ok': True, 'pong': True}

    if cmd == 'list':
        folder = rest[0] if rest else ''
        return music_library.list_playlists(folder, fast=src_opts['fast'], **src_kw)

    if cmd == 'load':
        if not rest:
            return {'ok': False, 'error': 'missing-playlist-id'}
        pl_id = rest[0]
        folder = rest[1] if len(rest) > 1 else ''
        return music_library.load_playlist(pl_id, folder, **src_kw)

    if cmd == 'query-tracks':
        pl_id = rest[0] if len(rest) > 0 else '__folder__'
        off = _parse_int(rest[1], 0) if len(rest) > 1 else 0
        lim = _parse_int(rest[2], 300) if len(rest) > 2 else 300
        sort_mode = rest[3] if len(rest) > 3 else 'custom'
        search = rest[4] if len(rest) > 4 else ''
        folder = rest[5] if len(rest) > 5 else ''
        return music_library.query_library_tracks(
            playlist_id=pl_id, search=search, sort_mode=sort_mode,
            offset=off, limit=lim, folder_path=folder,
            letter=src_opts['letter'], hd_only=src_opts['hd'], genre=src_opts['genre'], **src_kw,
        )

    if cmd == 'query-groups':
        pl_id = rest[0] if len(rest) > 0 else '__folder__'
        mode = rest[1] if len(rest) > 1 else 'albums'
        off = _parse_int(rest[2], 0) if len(rest) > 2 else 0
        lim = _parse_int(rest[3], 160) if len(rest) > 3 else 160
        search = rest[4] if len(rest) > 4 else ''
        folder = rest[5] if len(rest) > 5 else ''
        return music_library.query_library_groups(
            playlist_id=pl_id, mode=mode, search=search,
            offset=off, limit=lim, folder_path=folder,
            letter=src_opts['letter'], hd_only=src_opts['hd'], genre=src_opts['genre'], **src_kw,
        )

    if cmd == 'query-group-tracks':
        pl_id = rest[0] if len(rest) > 0 else '__folder__'
        mode = rest[1] if len(rest) > 1 else 'albums'
        gkey = rest[2] if len(rest) > 2 else ''
        folder = rest[3] if len(rest) > 3 else ''
        return music_library.query_library_group_tracks(
            playlist_id=pl_id, mode=mode, group_key=gkey,
            folder_path=folder, hd_only=src_opts['hd'], genre=src_opts['genre'], **src_kw,
        )

    if cmd == 'query-random':
        pl_id = rest[0] if len(rest) > 0 else '__folder__'
        lim = _parse_int(rest[1], 50) if len(rest) > 1 else 50
        search = rest[2] if len(rest) > 2 else ''
        exclude_path = rest[3] if len(rest) > 3 else ''
        folder = rest[4] if len(rest) > 4 else ''
        return music_library.query_library_random_tracks(
            playlist_id=pl_id, search=search, limit=lim,
            exclude_path=exclude_path, folder_path=folder,
            hd_only=src_opts['hd'], genre=src_opts['genre'], **src_kw,
        )

    if cmd == 'list-genres':
        pl_id = rest[0] if len(rest) > 0 else '__folder__'
        folder = rest[1] if len(rest) > 1 else ''
        return music_library.list_library_genres(
            playlist_id=pl_id, hd_only=src_opts['hd'], folder_path=folder, **src_kw,
        )

    if cmd == 'waveform':
        if not rest:
            return {'ok': False, 'error': 'missing-path'}
        bars = _parse_int(rest[1], 120) if len(rest) >= 2 else 120
        return music_library.extract_waveform(rest[0], bar_count=bars)

    if cmd == 'analyze-loudness':
        if not rest:
            return {'ok': False, 'error': 'missing-path'}
        measure = (len(rest) < 2) or (str(rest[1]).strip().lower() not in ('0', 'false', 'tags-only'))
        return music_loudness.analyze_track_loudness(
            rest[0], db_path=music_library.index_db_path(), measure_if_missing=measure
        )

    if cmd == 'record-play':
        if not rest:
            return {'ok': False, 'error': 'missing-path'}
        return music_library.record_play(rest[0])

    if cmd == 'load-state':
        return music_library.load_session_state(hydrate_queue=True)

    if cmd == 'save-state':
        data = payload
        if data is None and rest:
            try:
                data = json.loads(rest[0] or '{}')
            except json.JSONDecodeError:
                return {'ok': False, 'error': 'invalid-json'}
        if not isinstance(data, dict):
            data = {}
        return music_library.save_session_state(data)

    if cmd == 'toggle-favorite':
        if not rest:
            return {'ok': False, 'error': 'missing-path'}
        return music_library.toggle_favorite(rest[0])

    if cmd == 'create':
        return music_library.create_playlist(rest[0] if rest else '')

    if cmd == 'rename':
        if len(rest) < 2:
            return {'ok': False, 'error': 'missing-args'}
        return music_library.rename_playlist(rest[0], rest[1])

    if cmd == 'duplicate':
        if not rest:
            return {'ok': False, 'error': 'missing-playlist-id'}
        new_name = rest[1] if len(rest) > 1 else ''
        folder = rest[2] if len(rest) > 2 else ''
        return music_library.duplicate_playlist(
            rest[0], new_name=new_name, folder_path=folder, **src_kw,
        )

    if cmd == 'delete':
        if not rest:
            return {'ok': False, 'error': 'missing-playlist-id'}
        return music_library.delete_playlist(rest[0])

    if cmd == 'import':
        if not rest:
            return {'ok': False, 'error': 'missing-path'}
        return music_library.import_playlist(rest[0], rest[1] if len(rest) > 1 else '')

    if cmd == 'add-tracks':
        if not rest:
            return {'ok': False, 'error': 'missing-args'}
        if payload is not None:
            paths = payload if isinstance(payload, list) else (
                payload.get('paths') if isinstance(payload, dict) else []
            )
            return music_library.add_tracks(rest[0], paths if isinstance(paths, list) else [])
        if len(rest) < 2:
            return {'ok': False, 'error': 'missing-args'}
        return music_library.add_tracks(rest[0], rest[1:])

    if cmd == 'remove-track':
        if len(rest) < 2:
            return {'ok': False, 'error': 'missing-args'}
        try:
            idx = int(rest[1])
        except ValueError:
            return {'ok': False, 'error': 'invalid-index'}
        return music_library.remove_track(rest[0], idx)

    if cmd == 'move-track':
        if len(rest) < 3:
            return {'ok': False, 'error': 'missing-args'}
        try:
            fi, ti = int(rest[1]), int(rest[2])
        except ValueError:
            return {'ok': False, 'error': 'invalid-index'}
        folder = rest[3] if len(rest) > 3 else ''
        return music_library.move_track(rest[0], fi, ti, folder_path=folder, **src_kw)

    if cmd == 'export':
        if len(rest) < 2:
            return {'ok': False, 'error': 'missing-args'}
        return music_library.export_playlist(
            rest[0], rest[1], rest[2] if len(rest) > 2 else '', **src_kw,
        )

    if cmd == 'get-config':
        return {'ok': True, 'config': music_library.load_library_config()}

    if cmd == 'save-config':
        data = payload
        if data is None and rest:
            try:
                data = json.loads(rest[0] or '{}')
            except json.JSONDecodeError:
                return {'ok': False, 'error': 'invalid-json'}
        if not isinstance(data, dict):
            return {'ok': False, 'error': 'invalid-json'}
        return music_library.save_library_config(data)

    if cmd == 'add-folder':
        if not rest:
            return {'ok': False, 'error': 'missing-path'}
        return music_library.add_source_folder(rest[0], seed_folder=rest[1] if len(rest) > 1 else '')

    if cmd == 'remove-folder':
        if not rest:
            return {'ok': False, 'error': 'missing-path'}
        return music_library.remove_source_folder(rest[0], seed_folder=rest[1] if len(rest) > 1 else '')

    if cmd == 'set-default-dir':
        if not rest:
            return {'ok': False, 'error': 'missing-arg'}
        return music_library.set_use_default_dir(
            _parse_bool(rest[0]), seed_folder=rest[1] if len(rest) > 1 else '',
        )

    if cmd == 'exclude-folder':
        if not rest:
            return {'ok': False, 'error': 'missing-path'}
        return music_library.exclude_folder(rest[0], seed_folder=rest[1] if len(rest) > 1 else '')

    if cmd == 'restore-excluded':
        if not rest:
            return {'ok': False, 'error': 'missing-path'}
        return music_library.restore_excluded_folder(rest[0])

    if cmd == 'clear-excluded':
        return music_library.clear_excluded_folders()

    if cmd == 'enrich-status':
        return music_enrich.enrich_status()

    if cmd == 'enrich-save-config':
        data = payload
        if data is None and rest:
            try:
                data = json.loads(rest[0] or '{}')
            except json.JSONDecodeError:
                return {'ok': False, 'error': 'invalid-json'}
        if not isinstance(data, dict):
            return {'ok': False, 'error': 'invalid-json'}
        return music_enrich.save_config(data)

    if cmd == 'enrich-track':
        if not rest:
            return {'ok': False, 'error': 'missing-path'}
        return music_enrich.enrich_single_track(rest[0], use_fingerprint=src_opts['fingerprint'])

    if cmd == 'enrich-reset-cache':
        return music_enrich.reset_enrich_cache(clear_overrides=src_opts['clearOverrides'])

    if cmd == 'cover-candidates':
        if not rest:
            return {'ok': False, 'error': 'missing-path'}
        local_only = '--local-only' in rest[1:]
        return music_enrich.list_cover_candidates(rest[0], include_online=not local_only)

    if cmd == 'set-album-cover':
        if len(rest) < 2:
            return {'ok': False, 'error': 'missing-args'}
        tpath = rest[0]
        mode = rest[1]
        val = rest[2] if len(rest) > 2 else ''
        if mode == 'reset':
            return music_enrich.apply_album_cover(tpath, reset=True)
        if mode == 'local':
            return music_enrich.apply_album_cover(tpath, local_path=val)
        if mode == 'url':
            return music_enrich.apply_album_cover(tpath, image_url=val)
        return {'ok': False, 'error': 'invalid-mode'}

    if cmd == 'pick-cover-image':
        start_dir = rest[0] if rest else ''
        return music_library.pick_cover_image(start_dir)

    return {'ok': False, 'error': 'unknown-command', 'cmd': cmd}


def handle_request_line(raw_line):
    """Parse one JSON request line and return the response dict (or None on shutdown)."""
    line = (raw_line or '').strip()
    if not line:
        return None
    try:
        req = json.loads(line)
    except json.JSONDecodeError:
        return {'id': None, 'cmd': '', 'ok': False, 'result': {'ok': False, 'error': 'invalid-json'}}

    if not isinstance(req, dict):
        return {'id': None, 'cmd': '', 'ok': False, 'result': {'ok': False, 'error': 'invalid-request'}}

    req_id = req.get('id')
    cmd = str(req.get('cmd') or '').strip()
    if cmd == 'shutdown':
        return {'id': req_id, 'cmd': 'shutdown', 'ok': True, 'result': {'ok': True}, '_shutdown': True}

    args = req.get('args') if isinstance(req.get('args'), list) else []
    payload = req.get('payload')
    try:
        res = dispatch_command(cmd, args=args, payload=payload)
        if not isinstance(res, dict):
            res = {'ok': False, 'error': 'invalid-result'}
    except Exception as exc:  # pragma: no cover - defensive worker guard
        res = {'ok': False, 'error': 'worker-exception', 'detail': str(exc)}

    return {
        'id': req_id,
        'cmd': cmd,
        'ok': bool(res.get('ok', False)),
        'result': res,
    }


def main():
    music_index.enable_persistent_connections(True)
    emit({'event': 'ready', 'version': 1})
    try:
        for raw_line in sys.stdin:
            resp = handle_request_line(raw_line)
            if resp is None:
                continue
            shutdown = bool(resp.pop('_shutdown', False))
            emit(resp)
            if shutdown:
                break
    finally:
        music_index.close_cached_connections()
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
