#!/usr/bin/env python3
"""Persistent single-connection OBS WebSocket v5 collector & command runner. JSON lines."""
import base64
import hashlib
import ipaddress
import json
import math
from pathlib import Path
import queue
import sys
import threading
import time

from backend_protocol import emit
from obs_config import (
    DEFAULT_AUTO_RECONNECT,
    DEFAULT_RECONNECT_ATTEMPTS,
    load_config,
)

try:
    from i18n import tr
except ImportError:
    from backend.i18n import tr

POLL_INTERVAL = 2.0
COMMAND_SLICE = 0.05
RPC_VERSION = 1


class ObsAuthError(Exception):
    pass


class ObsProtocolError(Exception):
    pass


def obs_ws_url(host, port):
    try:
        ipaddress.IPv6Address(host)
        return f'ws://[{host}]:{int(port)}'
    except ValueError:
        return f'ws://{host}:{int(port)}'


def compute_auth(password, salt, challenge):
    secret_hash = hashlib.sha256((password + salt).encode('utf-8')).digest()
    secret = base64.b64encode(secret_hash).decode('ascii')
    auth_hash = hashlib.sha256((secret + challenge).encode('utf-8')).digest()
    return base64.b64encode(auth_hash).decode('ascii')


def _recv_json(sock, timeout=5):
    raw = sock.recv(timeout=timeout)
    data = json.loads(raw)
    if not isinstance(data, dict) or 'op' not in data:
        raise ObsProtocolError(tr('backend.obsStream.invalidFrame', 'Trame OBS WebSocket invalide.'))
    return data


def _send_json(sock, payload):
    sock.send(json.dumps(payload))


def handshake(sock, password=''):
    hello = _recv_json(sock, timeout=5)
    if hello.get('op') != 0 or not isinstance(hello.get('d'), dict):
        raise ObsProtocolError(tr('backend.obsStream.missingHello', 'Hello OBS WebSocket manquant.'))
    hello_data = hello['d']
    auth_info = hello_data.get('authentication')
    identify_data = {
        'rpcVersion': RPC_VERSION,
        'eventSubscriptions': 0,
    }
    if isinstance(auth_info, dict):
        challenge = auth_info.get('challenge')
        salt = auth_info.get('salt')
        if not isinstance(challenge, str) or not isinstance(salt, str):
            raise ObsProtocolError(tr('backend.obsStream.invalidChallenge', 'Défi d’authentification OBS invalide.'))
        if not password:
            raise ObsAuthError(tr('backend.obsStream.passwordRequired', 'Mot de passe OBS WebSocket requis.'))
        identify_data['authentication'] = compute_auth(password, salt, challenge)
    _send_json(sock, {'op': 1, 'd': identify_data})
    reply = _recv_json(sock, timeout=5)
    if reply.get('op') != 2:
        raise ObsAuthError(tr('backend.obsStream.authRefused', 'Authentification OBS WebSocket refusée.'))
    return hello_data


def rpc_request(sock, request_type, request_id, request_data=None):
    payload = {'requestType': request_type, 'requestId': request_id}
    if request_data is not None:
        payload['requestData'] = request_data
    _send_json(sock, {'op': 6, 'd': payload})
    deadline = time.monotonic() + 5.0
    while True:
        remaining = max(0.1, deadline - time.monotonic())
        msg = _recv_json(sock, timeout=remaining)
        if msg.get('op') == 7 and isinstance(msg.get('d'), dict):
            d = msg['d']
            if d.get('requestId') == request_id:
                status = d.get('requestStatus') or {}
                if status.get('result') is not True:
                    raise ObsProtocolError(tr('backend.obsStream.requestRefused', f'Requête OBS {request_type} refusée.', requestType=request_type))
                return d.get('responseData') or {}
        if time.monotonic() >= deadline:
            raise ObsProtocolError(tr('backend.obsStream.requestTimeout', f'Délai dépassé sur {request_type}.', requestType=request_type))


def valid_scene_name(name):
    return (isinstance(name, str) and 0 < len(name) <= 256
            and not any(ord(c) < 32 or ord(c) == 127 for c in name))


def extract_scene_items(items_data):
    if not isinstance(items_data, dict):
        return []
    raw_items = items_data.get('sceneItems')
    items = []
    if isinstance(raw_items, list):
        # OBS WebSocket v5 returns scene items bottom-to-top; reverse to match OBS UI order.
        for item in reversed(raw_items):
            if not isinstance(item, dict):
                continue
            item_id = item.get('sceneItemId')
            source_name = item.get('sourceName')
            enabled = item.get('sceneItemEnabled')
            if isinstance(item_id, bool) or not isinstance(item_id, int) or item_id < 0:
                continue
            if not valid_scene_name(source_name):
                continue
            items.append({
                'id': item_id,
                'name': source_name,
                'enabled': bool(enabled),
            })
            if len(items) >= 200:
                break
    return items


def fetch_scene_items(sock, scenes, seq_prefix):
    result = {}
    if not isinstance(scenes, list):
        return result
    for idx, scene_name in enumerate(scenes[:50]):
        if not valid_scene_name(scene_name):
            continue
        try:
            resp = rpc_request(sock, 'GetSceneItemList', f'{seq_prefix}-{idx}', {'sceneName': scene_name})
        except ObsProtocolError:
            continue
        result[scene_name] = extract_scene_items(resp)
    return result


def extract_inputs(inputs_data):
    if not isinstance(inputs_data, dict):
        return []
    raw_inputs = inputs_data.get('inputs')
    names = []
    if isinstance(raw_inputs, list):
        for item in raw_inputs:
            if not isinstance(item, dict):
                continue
            name = item.get('inputName')
            if valid_scene_name(name) and name not in names:
                names.append(name)
                if len(names) >= 200:
                    break
    return names


def extract_source_filters(filters_data):
    if not isinstance(filters_data, dict):
        return []
    raw_filters = filters_data.get('filters')
    filters = []
    if isinstance(raw_filters, list):
        for item in raw_filters:
            if not isinstance(item, dict):
                continue
            name = item.get('filterName')
            enabled = item.get('filterEnabled')
            kind = item.get('filterKind')
            if not valid_scene_name(name):
                continue
            filters.append({
                'name': name,
                'enabled': bool(enabled),
                'kind': kind if isinstance(kind, str) and len(kind) <= 128 else '',
            })
            if len(filters) >= 100:
                break
    return filters


def collect_filterable_sources(scenes, scene_items, inputs=None):
    names = []
    if isinstance(scene_items, dict):
        for items in scene_items.values():
            if not isinstance(items, list):
                continue
            for entry in items:
                if isinstance(entry, dict):
                    name = entry.get('name')
                    if valid_scene_name(name) and name not in names:
                        names.append(name)
                        if len(names) >= 200:
                            return names
    if isinstance(inputs, list):
        for name in inputs:
            if valid_scene_name(name) and name not in names:
                names.append(name)
                if len(names) >= 200:
                    return names
    if isinstance(scenes, list):
        for name in scenes:
            if valid_scene_name(name) and name not in names:
                names.append(name)
                if len(names) >= 200:
                    return names
    return names


def fetch_source_filters(sock, sources, seq_prefix):
    result = {}
    if not isinstance(sources, list):
        return result
    for idx, source_name in enumerate(sources[:200]):
        if not valid_scene_name(source_name):
            continue
        try:
            resp = rpc_request(sock, 'GetSourceFilterList', f'{seq_prefix}-{idx}', {'sourceName': source_name})
        except ObsProtocolError:
            continue
        filters = extract_source_filters(resp)
        if filters:
            result[source_name] = filters
    return result


def extract_scenes(scene_data):
    if not isinstance(scene_data, dict):
        return [], '', ''
    raw_scenes = scene_data.get('scenes')
    names = []
    if isinstance(raw_scenes, list):
        # OBS WebSocket v5 returns scenes bottom-to-top; reverse to match OBS UI order.
        for item in reversed(raw_scenes):
            if isinstance(item, dict) and valid_scene_name(item.get('sceneName')):
                name = item['sceneName']
                if name not in names:
                    names.append(name)
                    if len(names) >= 100:
                        break
    cur = scene_data.get('currentProgramSceneName')
    prev = scene_data.get('currentPreviewSceneName')
    current_scene = cur if valid_scene_name(cur) else ''
    preview_scene = prev if valid_scene_name(prev) else ''
    return names, current_scene, preview_scene


def _finite_number(value, low=0.0):
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        return None
    if not math.isfinite(value) or value < low:
        return None
    return value


def _nonneg_int(value):
    num = _finite_number(value, 0.0)
    return int(num) if num is not None else None


class BitrateTracker:
    """Computes live stream bitrate (kbps) from consecutive OBS outputBytes readings."""

    def __init__(self):
        self.reset()

    def reset(self):
        self.prev_bytes = None
        self.prev_duration_ms = None
        self.prev_monotonic = None

    def update(self, active, output_bytes, duration_ms, now=None):
        if not active:
            self.reset()
            return None
        cur_bytes = _nonneg_int(output_bytes)
        cur_dur = _nonneg_int(duration_ms)
        cur_t = time.monotonic() if now is None else float(now)
        if cur_bytes is None:
            return None
        bitrate = None
        if self.prev_bytes is not None and cur_bytes >= self.prev_bytes:
            dt = None
            if cur_dur is not None and self.prev_duration_ms is not None and cur_dur > self.prev_duration_ms:
                dt = (cur_dur - self.prev_duration_ms) / 1000.0
            elif self.prev_monotonic is not None and cur_t > self.prev_monotonic:
                dt = cur_t - self.prev_monotonic
            if dt is not None and dt > 0:
                bitrate = round(((cur_bytes - self.prev_bytes) * 8.0) / dt / 1000.0)
        elif cur_dur is not None and cur_dur > 0 and cur_bytes > 0:
            bitrate = round((cur_bytes * 8.0) / (cur_dur / 1000.0) / 1000.0)
        self.prev_bytes = cur_bytes
        self.prev_duration_ms = cur_dur
        self.prev_monotonic = cur_t
        return bitrate


def build_snapshot(stream_data, stats_data, tracker, scene_data=None, scene_items=None, source_filters=None, now=None, extra=None):
    active = bool(stream_data.get('outputActive'))
    reconnecting = bool(stream_data.get('outputReconnecting'))
    duration_ms = _nonneg_int(stream_data.get('outputDuration')) if active else None
    bitrate_kbps = tracker.update(
        active,
        stream_data.get('outputBytes'),
        stream_data.get('outputDuration'),
        now=now,
    )
    fps_raw = _finite_number(stats_data.get('activeFps'), 0.0)
    fps = round(fps_raw, 1) if fps_raw is not None else None
    dropped = _nonneg_int(stream_data.get('outputSkippedFrames'))
    total = _nonneg_int(stream_data.get('outputTotalFrames'))
    scenes, current_scene, preview_scene = extract_scenes(scene_data)
    clean_items = scene_items if isinstance(scene_items, dict) else {}
    clean_filters = source_filters if isinstance(source_filters, dict) else {}
    ex = extra if isinstance(extra, dict) else {}
    if active and reconnecting:
        state = 'reconnecting'
        message = tr('backend.obsStream.reconnectingStream', 'Reconnexion du stream…')
    elif active:
        state = 'live'
        message = tr('backend.obsStream.live', 'OBS Studio · En direct')
    else:
        state = 'idle'
        message = tr('backend.obsStream.connectedOffline', 'OBS connecté · Stream hors ligne')
    return {
        'status': state,
        'obs_connected': True,
        'streaming': active,
        'reconnecting': reconnecting,
        'recording': bool(ex.get('recording', False)),
        'recording_paused': bool(ex.get('recording_paused', False)),
        'replay_active': bool(ex.get('replay_active', False)),
        'virtualcam_active': bool(ex.get('virtualcam_active', False)),
        'studio_mode': bool(ex.get('studio_mode', bool(preview_scene))),
        'current_collection': str(ex.get('current_collection') or ''),
        'collections': list(ex.get('collections') or []),
        'current_profile': str(ex.get('current_profile') or ''),
        'profiles': list(ex.get('profiles') or []),
        'inputs': list(ex.get('inputs') or []),
        'bitrate_kbps': bitrate_kbps,
        'fps': fps,
        'dropped_frames': dropped if active else None,
        'total_frames': total if active else None,
        'duration_ms': duration_ms,
        'scenes': scenes,
        'current_scene': current_scene,
        'preview_scene': preview_scene,
        'scene_items': clean_items,
        'source_filters': clean_filters,
        'reconnect_attempt': 0,
        'reconnect_max': 0,
        'reconnect_exhausted': False,
        'message': message,
    }


def disconnected_snapshot(status, message, reconnect_attempt=0, reconnect_max=0, reconnect_exhausted=False):
    return {
        'status': status,
        'obs_connected': False,
        'streaming': False,
        'reconnecting': False,
        'recording': False,
        'recording_paused': False,
        'replay_active': False,
        'virtualcam_active': False,
        'studio_mode': False,
        'current_collection': '',
        'collections': [],
        'current_profile': '',
        'profiles': [],
        'inputs': [],
        'bitrate_kbps': None,
        'fps': None,
        'dropped_frames': None,
        'total_frames': None,
        'duration_ms': None,
        'scenes': [],
        'current_scene': '',
        'preview_scene': '',
        'scene_items': {},
        'source_filters': {},
        'reconnect_attempt': int(reconnect_attempt),
        'reconnect_max': int(reconnect_max),
        'reconnect_exhausted': bool(reconnect_exhausted),
        'message': message,
    }


def _is_auth_close(exc):
    code = getattr(exc, 'code', None)
    if code == 4009:
        return True
    rcvd = getattr(exc, 'rcvd', None)
    return getattr(rcvd, 'code', None) == 4009


def _connection_key(cfg):
    if not isinstance(cfg, dict):
        return None
    return (cfg.get('host'), cfg.get('port'), cfg.get('password'))


def probe_once(cfg, connect=None):
    if connect is None:
        try:
            from websockets.sync.client import connect as ws_connect
        except ImportError:
            return {'type': 'obs_test', 'ok': False, 'message': tr('backend.obsStream.missingWebsockets', 'Dépendance manquante : python-websockets.')}
        connect = ws_connect
    url = obs_ws_url(cfg['host'], cfg['port'])
    sock = None
    try:
        sock = connect(url, open_timeout=4, close_timeout=2, max_size=2**20)
        handshake(sock, cfg.get('password', ''))
        version = rpc_request(sock, 'GetVersion', 'test-ver')
        stream = rpc_request(sock, 'GetStreamStatus', 'test-stream')
        obs_ver = version.get('obsVersion') or ''
        live_txt = (
            tr('backend.obsStream.streamLive', 'stream en direct')
            if stream.get('outputActive')
            else tr('backend.obsStream.streamOffline', 'stream hors ligne')
        )
        detail = (
            tr('backend.obsStream.probeVersion', f'OBS {obs_ver} · {live_txt}', version=obs_ver, status=live_txt)
            if obs_ver
            else tr('backend.obsStream.probeConnected', f'OBS connecté · {live_txt}', status=live_txt)
        )
        return {'type': 'obs_test', 'ok': True, 'message': detail}
    except ObsAuthError as exc:
        return {'type': 'obs_test', 'ok': False, 'message': str(exc)}
    except Exception as exc:
        if _is_auth_close(exc):
            return {'type': 'obs_test', 'ok': False, 'message': tr('backend.obsStream.passwordRefused', 'Mot de passe OBS WebSocket refusé.')}
        return {'type': 'obs_test', 'ok': False, 'message': tr('backend.obsStream.unreachableHost', f"Impossible de joindre OBS sur {cfg['host']}:{cfg['port']}.", host=cfg['host'], port=cfg['port'])}
    finally:
        if sock is not None:
            try:
                sock.close()
            except Exception:
                pass


def _start_stdin_reader(cmd_queue, stream=None):
    src = sys.stdin if stream is None else stream

    def reader():
        try:
            for line in src:
                text = line.strip()
                if not text:
                    continue
                try:
                    req = json.loads(text)
                except ValueError:
                    continue
                if isinstance(req, dict):
                    try:
                        cmd_queue.put_nowait(req)
                    except queue.Full:
                        pass
        except OSError:
            pass

    thread = threading.Thread(target=reader, name='obs-stdin', daemon=True)
    thread.start()
    return thread


def _resolve_scene_item(sock, scene, source, seq, scene_items, requested_id=None):
    items = scene_items.get(scene) if isinstance(scene_items, dict) else None
    if isinstance(items, list):
        if isinstance(requested_id, int) and not isinstance(requested_id, bool):
            for entry in items:
                if entry.get('id') == requested_id and entry.get('name') == source:
                    return entry
        for entry in items:
            if entry.get('name') == source:
                return entry
    try:
        resp = rpc_request(sock, 'GetSceneItemList', f'cmd-lookup-{seq}', {'sceneName': scene})
    except ObsProtocolError:
        return None
    for entry in extract_scene_items(resp):
        if entry.get('name') == source:
            return entry
    return None


def _resolve_source_filter(sock, source, filter_name, seq, source_filters):
    filters = source_filters.get(source) if isinstance(source_filters, dict) else None
    if isinstance(filters, list):
        for entry in filters:
            if entry.get('name') == filter_name:
                return entry
    try:
        resp = rpc_request(sock, 'GetSourceFilterList', f'cmd-flookup-{seq}', {'sourceName': source})
    except ObsProtocolError:
        return None
    for entry in extract_source_filters(resp):
        if entry.get('name') == filter_name:
            return entry
    return None


_SIMPLE_OBS_RPCS = {
    'toggle_stream': 'ToggleStream',
    'toggle_record': 'ToggleRecord',
    'toggle_record_pause': 'ToggleRecordPause',
    'toggle_replay_buffer': 'ToggleReplayBuffer',
    'save_replay_buffer': 'SaveReplayBuffer',
    'toggle_virtualcam': 'ToggleVirtualCam',
    'trigger_transition': 'TriggerStudioModeTransition',
}

_MEDIA_ACTION_MAP = {
    'PLAY_PAUSE': 'OBS_WEBSOCKET_MEDIA_INPUT_ACTION_PLAY_PAUSE',
    'RESTART': 'OBS_WEBSOCKET_MEDIA_INPUT_ACTION_RESTART',
    'STOP': 'OBS_WEBSOCKET_MEDIA_INPUT_ACTION_STOP',
}


def _execute_command_on_socket(sock, req, seq, current_scene, scene_items=None, source_filters=None):
    action = req.get('action')
    if action == 'reconnect':
        # Already connected on the persistent socket: keep it open.
        return False
    if action in _SIMPLE_OBS_RPCS:
        try:
            rpc_request(sock, _SIMPLE_OBS_RPCS[action], f'cmd-{seq}')
            emit({'type': 'obs_command', 'ok': True, 'action': action, 'message': ''})
            return True
        except ObsProtocolError as exc:
            emit({'type': 'obs_command', 'ok': False, 'action': action, 'message': str(exc)})
            return False
    if action == 'toggle_studio_mode':
        try:
            st = rpc_request(sock, 'GetStudioModeEnabled', f'cmd-sm-{seq}')
            target = not bool(st.get('studioModeEnabled'))
            rpc_request(sock, 'SetStudioModeEnabled', f'cmd-{seq}', {'studioModeEnabled': target})
            emit({'type': 'obs_command', 'ok': True, 'action': action, 'studio_mode': target, 'message': ''})
            return True
        except ObsProtocolError as exc:
            emit({'type': 'obs_command', 'ok': False, 'action': action, 'message': str(exc)})
            return False
    if action == 'set_preview_scene':
        scene = req.get('sceneName') or req.get('scene')
        if not valid_scene_name(scene):
            emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.invalidSceneName', 'Nom de scène OBS invalide.')})
            return False
        try:
            rpc_request(sock, 'SetCurrentPreviewScene', f'cmd-{seq}', {'sceneName': scene})
            emit({'type': 'obs_command', 'ok': True, 'preview_scene': scene, 'message': ''})
            return True
        except ObsProtocolError as exc:
            emit({'type': 'obs_command', 'ok': False, 'message': str(exc)})
            return False
    if action == 'set_scene_collection':
        col = req.get('collectionName')
        if not valid_scene_name(col):
            emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.invalidSceneName', 'Nom de scène OBS invalide.')})
            return False
        try:
            rpc_request(sock, 'SetCurrentSceneCollection', f'cmd-{seq}', {'sceneCollectionName': col})
            emit({'type': 'obs_command', 'ok': True, 'current_collection': col, 'message': ''})
            return True
        except ObsProtocolError as exc:
            emit({'type': 'obs_command', 'ok': False, 'message': str(exc)})
            return False
    if action == 'set_profile':
        prof = req.get('profileName')
        if not valid_scene_name(prof):
            emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.invalidSourceName', 'Nom d’objet OBS invalide.')})
            return False
        try:
            rpc_request(sock, 'SetCurrentProfile', f'cmd-{seq}', {'profileName': prof})
            emit({'type': 'obs_command', 'ok': True, 'current_profile': prof, 'message': ''})
            return True
        except ObsProtocolError as exc:
            emit({'type': 'obs_command', 'ok': False, 'message': str(exc)})
            return False
    if action == 'toggle_input_mute':
        inp = req.get('inputName')
        if not valid_scene_name(inp):
            emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.invalidSourceName', 'Nom d’objet OBS invalide.')})
            return False
        try:
            res = rpc_request(sock, 'ToggleInputMute', f'cmd-{seq}', {'inputName': inp})
            emit({'type': 'obs_command', 'ok': True, 'input': inp, 'muted': bool(res.get('inputMuted')), 'message': ''})
            return True
        except ObsProtocolError as exc:
            emit({'type': 'obs_command', 'ok': False, 'message': str(exc)})
            return False
    if action == 'set_input_volume':
        inp = req.get('inputName')
        if not valid_scene_name(inp):
            emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.invalidSourceName', 'Nom d’objet OBS invalide.')})
            return False
        try:
            val_db = float(req.get('volumeDb', 0))
        except (TypeError, ValueError):
            val_db = 0.0
        mode = str(req.get('mode') or 'set').strip().lower()
        try:
            if mode == 'delta':
                cur = rpc_request(sock, 'GetInputVolume', f'cmd-vol-{seq}', {'inputName': inp})
                cur_db = float(cur.get('inputVolumeDb', 0.0))
                target_db = max(-100.0, min(26.0, cur_db + val_db))
            else:
                target_db = max(-100.0, min(26.0, val_db))
            rpc_request(sock, 'SetInputVolume', f'cmd-{seq}', {'inputName': inp, 'inputVolumeDb': target_db})
            emit({'type': 'obs_command', 'ok': True, 'input': inp, 'volumeDb': target_db, 'message': ''})
            return True
        except ObsProtocolError as exc:
            emit({'type': 'obs_command', 'ok': False, 'message': str(exc)})
            return False
    if action == 'media_action':
        inp = req.get('inputName')
        m_act = _MEDIA_ACTION_MAP.get(str(req.get('mediaAction') or 'PLAY_PAUSE').strip().upper())
        if not valid_scene_name(inp) or not m_act:
            emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.invalidSourceName', 'Nom d’objet OBS invalide.')})
            return False
        try:
            rpc_request(sock, 'TriggerMediaInputAction', f'cmd-{seq}', {'inputName': inp, 'mediaAction': m_act})
            emit({'type': 'obs_command', 'ok': True, 'input': inp, 'mediaAction': m_act, 'message': ''})
            return True
        except ObsProtocolError as exc:
            emit({'type': 'obs_command', 'ok': False, 'message': str(exc)})
            return False
    if action == 'get_source_screenshot':
        src = str(req.get('sourceName') or '').strip()
        if not valid_scene_name(src):
            emit({'type': 'obs_screenshot', 'ok': False, 'source': src, 'message': 'invalid_source'})
            return False
        try:
            width = max(160, min(960, int(req.get('imageWidth') or 480)))
        except (TypeError, ValueError):
            width = 480
        try:
            res = rpc_request(sock, 'GetSourceScreenshot', f'cmd-{seq}', {
                'sourceName': src,
                'imageFormat': 'jpg',
                'imageWidth': width,
                'imageCompressionQuality': 70,
            })
            img_data = str((res or {}).get('imageData') or '')
            emit({'type': 'obs_screenshot', 'ok': bool(img_data), 'source': src, 'imageData': img_data})
            return bool(img_data)
        except ObsProtocolError as exc:
            emit({'type': 'obs_screenshot', 'ok': False, 'source': src, 'message': str(exc)})
            return False
    if action == 'save_screenshot':
        src = str(req.get('sourceName') or '').strip() or current_scene
        if not valid_scene_name(src):
            emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.invalidSourceName', 'Nom d’objet OBS invalide.')})
            return False
        raw_path = str(req.get('filePath') or '').strip()
        if raw_path:
            dest = str(Path(raw_path).expanduser())
        else:
            pics = Path.home() / 'Pictures'
            pics.mkdir(parents=True, exist_ok=True)
            dest = str(pics / f'obs-{time.strftime("%Y%m%d-%H%M%S")}.png')
        try:
            rpc_request(sock, 'SaveSourceScreenshot', f'cmd-{seq}', {
                'sourceName': src,
                'imageFormat': 'png',
                'imageFilePath': dest,
            })
            emit({'type': 'obs_command', 'ok': True, 'source': src, 'filePath': dest, 'message': ''})
            return True
        except ObsProtocolError as exc:
            emit({'type': 'obs_command', 'ok': False, 'message': str(exc)})
            return False
    if action == 'create_record_chapter':
        name = str(req.get('chapterName') or '').strip()
        payload = {'chapterName': name} if name else {}
        try:
            rpc_request(sock, 'CreateRecordChapter', f'cmd-{seq}', payload)
            emit({'type': 'obs_command', 'ok': True, 'chapterName': name, 'message': ''})
            return True
        except ObsProtocolError as exc:
            emit({'type': 'obs_command', 'ok': False, 'message': str(exc)})
            return False
    if action == 'set_scene':
        scene = req.get('scene')
        if not valid_scene_name(scene):
            emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.invalidSceneName', 'Nom de scène OBS invalide.')})
            return False
        if current_scene and scene == current_scene:
            emit({'type': 'obs_command', 'ok': True, 'current_scene': scene, 'message': ''})
            return False
        try:
            rpc_request(sock, 'SetCurrentProgramScene', f'cmd-{seq}', {'sceneName': scene})
            emit({'type': 'obs_command', 'ok': True, 'current_scene': scene, 'message': ''})
            return True
        except ObsProtocolError:
            emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.sceneChangeRefused', 'Changement de scène refusé par OBS.')})
            return False
    if action in ('set_scene_item', 'toggle_scene_item'):
        scene = req.get('scene')
        source = req.get('source')
        if not valid_scene_name(scene):
            emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.invalidSceneName', 'Nom de scène OBS invalide.')})
            return False
        if not valid_scene_name(source):
            emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.invalidSourceName', 'Nom d’objet OBS invalide.')})
            return False
        if action == 'set_scene_item':
            enabled = req.get('enabled')
            if not isinstance(enabled, bool):
                emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.invalidVisibility', 'État de visibilité OBS invalide.')})
                return False
        entry = _resolve_scene_item(sock, scene, source, seq, scene_items, req.get('item_id'))
        if entry is None:
            emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.sourceNotFound', 'Objet introuvable dans cette scène OBS.')})
            return False
        item_id = entry['id']
        target_enabled = (not bool(entry.get('enabled'))) if action == 'toggle_scene_item' else enabled
        try:
            rpc_request(sock, 'SetSceneItemEnabled', f'cmd-{seq}', {
                'sceneName': scene,
                'sceneItemId': item_id,
                'sceneItemEnabled': target_enabled,
            })
            emit({
                'type': 'obs_command',
                'ok': True,
                'scene': scene,
                'source': source,
                'item_id': item_id,
                'enabled': target_enabled,
                'message': '',
            })
            return True
        except ObsProtocolError:
            emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.visibilityRefused', 'Changement de visibilité refusé par OBS.')})
            return False
    if action in ('set_source_filter', 'toggle_source_filter'):
        source = req.get('source')
        filter_name = req.get('filter')
        if not valid_scene_name(source):
            emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.invalidSourceName', 'Nom d’objet OBS invalide.')})
            return False
        if not valid_scene_name(filter_name):
            emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.invalidFilterName', 'Nom de filtre OBS invalide.')})
            return False
        if action == 'set_source_filter':
            enabled = req.get('enabled')
            if not isinstance(enabled, bool):
                emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.invalidFilterState', 'État du filtre OBS invalide.')})
                return False
        entry = _resolve_source_filter(sock, source, filter_name, seq, source_filters)
        if entry is None:
            emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.filterNotFound', 'Filtre introuvable sur cet objet OBS.')})
            return False
        target_enabled = (not bool(entry.get('enabled'))) if action == 'toggle_source_filter' else enabled
        try:
            rpc_request(sock, 'SetSourceFilterEnabled', f'cmd-{seq}', {
                'sourceName': source,
                'filterName': filter_name,
                'filterEnabled': target_enabled,
            })
            emit({
                'type': 'obs_command',
                'ok': True,
                'source': source,
                'filter': filter_name,
                'enabled': target_enabled,
                'message': '',
            })
            return True
        except ObsProtocolError:
            emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.filterRefused', 'Changement de filtre refusé par OBS.')})
            return False
    emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.unknownAction', 'Action OBS inconnue.')})
    return False


def _drain_disconnected_commands(cmd_queue):
    reconnect_requested = False
    while True:
        try:
            req = cmd_queue.get_nowait()
        except queue.Empty:
            return reconnect_requested
        action = req.get('action')
        if action == 'reconnect':
            reconnect_requested = True
        elif action:
            emit({'type': 'obs_command', 'ok': False, 'message': tr('backend.obsStream.disconnected', 'OBS Studio déconnecté.')})


def _wait_interruptible(duration, cmd_queue, config_loader, expected_cfg, sleep=time.sleep):
    remaining = max(0.0, float(duration))
    while True:
        if _drain_disconnected_commands(cmd_queue):
            return 'reconnect'
        if config_loader is not None:
            try:
                latest = config_loader()
            except (PermissionError, ValueError, OSError):
                latest = None
            if latest != expected_cfg:
                return 'config_changed'
        if remaining <= 0:
            return 'timeout'
        step = min(COMMAND_SLICE, remaining)
        sleep(step)
        remaining -= step


def _optional_rpc(sock, request_type, request_id):
    try:
        return rpc_request(sock, request_type, request_id)
    except (ObsProtocolError, EOFError):
        return {}


def _poll_snapshot(sock, tracker, seq):
    stream_data = rpc_request(sock, 'GetStreamStatus', f's-{seq}')
    stats_data = rpc_request(sock, 'GetStats', f't-{seq}')
    scene_data = rpc_request(sock, 'GetSceneList', f'c-{seq}')
    scenes, _, preview_scene = extract_scenes(scene_data)
    scene_items = fetch_scene_items(sock, scenes, f'i-{seq}')
    try:
        inputs_resp = rpc_request(sock, 'GetInputList', f'in-{seq}')
        inputs = extract_inputs(inputs_resp)
    except ObsProtocolError:
        inputs = []
    sources = collect_filterable_sources(scenes, scene_items, inputs)
    source_filters = fetch_source_filters(sock, sources, f'f-{seq}')
    rec_data = _optional_rpc(sock, 'GetRecordStatus', f'rec-{seq}')
    rep_data = _optional_rpc(sock, 'GetReplayBufferStatus', f'rep-{seq}')
    vcam_data = _optional_rpc(sock, 'GetVirtualCamStatus', f'vcam-{seq}')
    sm_data = _optional_rpc(sock, 'GetStudioModeEnabled', f'sm-{seq}')
    col_data = _optional_rpc(sock, 'GetSceneCollectionList', f'col-{seq}')
    prof_data = _optional_rpc(sock, 'GetProfileList', f'prof-{seq}')
    extra = {
        'recording': bool(rec_data.get('outputActive', False)),
        'recording_paused': bool(rec_data.get('outputPaused', False)),
        'replay_active': bool(rep_data.get('outputActive', False)),
        'virtualcam_active': bool(vcam_data.get('outputActive', False)),
        'studio_mode': bool(sm_data.get('studioModeEnabled', bool(preview_scene))),
        'current_collection': str(col_data.get('currentSceneCollectionName') or ''),
        'collections': [str(c) for c in (col_data.get('sceneCollections') or []) if isinstance(c, str) and c],
        'current_profile': str(prof_data.get('currentProfileName') or ''),
        'profiles': [str(p) for p in (prof_data.get('profiles') or []) if isinstance(p, str) and p],
        'inputs': list(inputs),
    }
    return build_snapshot(
        stream_data,
        stats_data,
        tracker,
        scene_data=scene_data,
        scene_items=scene_items,
        source_filters=source_filters,
        extra=extra,
    )


def session(cfg, connect, sleep=time.sleep, max_polls=None, config_loader=None, cmd_queue=None,
            poll_interval=POLL_INTERVAL, on_connected=None):
    url = obs_ws_url(cfg['host'], cfg['port'])
    sock = connect(url, open_timeout=4, close_timeout=2, ping_interval=20, ping_timeout=10, max_size=2**20)
    tracker = BitrateTracker()
    q = queue.Queue() if cmd_queue is None else cmd_queue
    conn_key = _connection_key(cfg)
    seq = 0
    current_scene = ''
    scene_items = {}
    source_filters = {}
    try:
        handshake(sock, cfg.get('password', ''))
        if on_connected is not None:
            on_connected()
        polls = 0
        while max_polls is None or polls < max_polls:
            if config_loader is not None and polls > 0:
                latest = config_loader()
                # Keep the active socket open if only reconnect preferences changed.
                if _connection_key(latest) != conn_key:
                    break
            seq += 1
            snap = _poll_snapshot(sock, tracker, seq)
            current_scene = snap['current_scene']
            scene_items = snap['scene_items']
            source_filters = snap['source_filters']
            emit(snap)
            polls += 1
            if max_polls is not None and polls >= max_polls:
                break
            next_poll = time.monotonic() + poll_interval
            while True:
                remaining = next_poll - time.monotonic()
                if remaining <= 0:
                    break
                try:
                    req = q.get(timeout=min(COMMAND_SLICE, remaining))
                except queue.Empty:
                    continue
                seq += 1
                changed = _execute_command_on_socket(
                    sock,
                    req,
                    seq,
                    current_scene,
                    scene_items=scene_items,
                    source_filters=source_filters,
                )
                if changed:
                    # Immediately refresh scenes, scene items and filters on the same persistent socket.
                    seq += 1
                    snap = _poll_snapshot(sock, tracker, seq)
                    current_scene = snap['current_scene']
                    scene_items = snap['scene_items']
                    source_filters = snap['source_filters']
                    emit(snap)
                    next_poll = time.monotonic() + poll_interval
    finally:
        try:
            sock.close()
        except Exception:
            pass


def run(connect=None, sleep=time.sleep, config_path=None, cmd_queue=None, max_cycles=None, start_reader=True):
    if connect is None:
        try:
            from websockets.sync.client import connect as ws_connect
        except ImportError:
            emit(disconnected_snapshot('missing_dependency', tr('backend.obsStream.missingWebsockets', 'Dépendance manquante : python-websockets.')))
            return
        connect = ws_connect

    q = queue.Queue(maxsize=32) if cmd_queue is None else cmd_queue
    if start_reader and cmd_queue is None:
        _start_stdin_reader(q)

    def _load():
        return load_config(config_path)

    delay = 2.0
    attempts = 0
    was_connected = False
    cycles = 0

    def _mark_connected():
        nonlocal delay, attempts, was_connected
        delay = 2.0
        attempts = 0
        was_connected = True

    while max_cycles is None or cycles < max_cycles:
        cycles += 1
        cfg = None
        try:
            cfg = _load()
            if cfg is None:
                attempts = 0
                was_connected = False
                emit(disconnected_snapshot('unconfigured', tr('backend.obsStream.configureHint', 'Configurer dans Studio → Comptes → OBS Studio.')))
                _wait_interruptible(5.0, q, _load, None, sleep=sleep)
                delay = 2.0
                continue
            session(cfg, connect, sleep=sleep, config_loader=_load, cmd_queue=q, on_connected=_mark_connected)
            # Clean break (e.g. host/port/password changed in obs.json): reconnect immediately.
            attempts = 0
            delay = 2.0
            continue
        except PermissionError:
            attempts = 0
            emit(disconnected_snapshot('error', tr('backend.obsConfig.mustBePrivate', 'obs.json doit être privé (chmod 600).')))
            _wait_interruptible(10.0, q, _load, None, sleep=sleep)
            delay = 2.0
            continue
        except ObsAuthError as exc:
            attempts = 0
            emit(disconnected_snapshot('auth_error', str(exc)))
            _wait_interruptible(10.0, q, _load, cfg, sleep=sleep)
            delay = 2.0
            continue
        except ValueError:
            attempts = 0
            emit(disconnected_snapshot('error', tr('backend.obsConfig.invalidConfig', 'Configuration OBS invalide.')))
            _wait_interruptible(10.0, q, _load, None, sleep=sleep)
            delay = 2.0
            continue
        except Exception as exc:
            if _is_auth_close(exc):
                attempts = 0
                emit(disconnected_snapshot('auth_error', tr('backend.obsStream.passwordRefused', 'Mot de passe OBS WebSocket refusé.')))
                _wait_interruptible(10.0, q, _load, cfg, sleep=sleep)
                delay = 2.0
                continue

        # Connection lost or OBS unreachable: apply configured reconnect policy.
        auto_reconnect = cfg.get('auto_reconnect', DEFAULT_AUTO_RECONNECT) if isinstance(cfg, dict) else DEFAULT_AUTO_RECONNECT
        max_attempts = cfg.get('reconnect_attempts', DEFAULT_RECONNECT_ATTEMPTS) if isinstance(cfg, dict) else DEFAULT_RECONNECT_ATTEMPTS

        if not auto_reconnect:
            msg = (
                tr('backend.obsStream.lostAutoDisabled', 'Connexion OBS perdue (reconnexion automatique désactivée).')
                if was_connected
                else tr('backend.obsStream.offlineAutoDisabled', 'OBS Studio hors ligne (reconnexion automatique désactivée).')
            )
            emit(disconnected_snapshot('disconnected', msg, reconnect_attempt=0, reconnect_max=0, reconnect_exhausted=True))
            # Idle until user clicks Reconnect or edits obs.json.
            while max_cycles is None or cycles < max_cycles:
                reason = _wait_interruptible(1.0, q, _load, cfg, sleep=sleep)
                if reason in ('reconnect', 'config_changed'):
                    attempts = 0
                    delay = 2.0
                    break
                if max_cycles is not None:
                    cycles += 1
            continue

        if max_attempts > 0 and attempts >= max_attempts:
            emit(disconnected_snapshot(
                'disconnected',
                tr('backend.obsStream.unreachableAfterAttempts', f'OBS injoignable après {attempts}/{max_attempts} tentative(s).', attempts=attempts, max=max_attempts),
                reconnect_attempt=attempts,
                reconnect_max=max_attempts,
                reconnect_exhausted=True,
            ))
            while max_cycles is None or cycles < max_cycles:
                reason = _wait_interruptible(1.0, q, _load, cfg, sleep=sleep)
                if reason in ('reconnect', 'config_changed'):
                    attempts = 0
                    delay = 2.0
                    break
                if max_cycles is not None:
                    cycles += 1
            continue

        attempts += 1
        retry_label = (
            tr('backend.obsStream.reconnectingCount', f'Reconnexion à OBS… ({attempts}/{max_attempts})', attempts=attempts, max=max_attempts)
            if max_attempts > 0
            else tr('backend.obsStream.reconnectingAttempt', f'Reconnexion à OBS… (tentative {attempts})', attempts=attempts)
        )
        emit(disconnected_snapshot(
            'reconnecting',
            retry_label,
            reconnect_attempt=attempts,
            reconnect_max=max_attempts,
            reconnect_exhausted=False,
        ))
        reason = _wait_interruptible(delay, q, _load, cfg, sleep=sleep)
        if reason in ('reconnect', 'config_changed'):
            attempts = 0
            delay = 2.0
        else:
            delay = min(10.0, delay * 2.0)


if __name__ == '__main__':
    if len(sys.argv) != 1:
        sys.exit('Usage: obs_stream.py')
    try:
        run()
    except (BrokenPipeError, KeyboardInterrupt):
        pass
