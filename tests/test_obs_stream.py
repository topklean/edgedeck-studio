"""Offline unit tests for OBS WebSocket v5 config, collector and widget wiring."""
import base64
import contextlib
import hashlib
import io
import json
import os
from pathlib import Path
import queue
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
BACKEND = ROOT / 'backend'
sys.path.insert(0, str(BACKEND))

import obs_config
import obs_stream
import pick_image


class FakeWebSocket:
    def __init__(self, responses):
        self.responses = list(responses)
        self.sent = []
        self.closed = False

    def recv(self, timeout=None):
        if self.sent and isinstance(self.sent[-1], dict) and self.sent[-1].get('op') == 6:
            req_id = str(self.sent[-1].get('d', {}).get('requestId', ''))
            if req_id.startswith(('rec-', 'rep-', 'vcam-', 'sm-', 'col-', 'prof-')):
                head_id = (
                    self.responses[0].get('d', {}).get('requestId')
                    if self.responses and isinstance(self.responses[0], dict)
                    else None
                )
                if head_id != req_id:
                    return json.dumps({'op': 7, 'd': {'requestId': req_id, 'requestStatus': {'result': False}, 'responseData': {}}})
        if not self.responses:
            raise EOFError('No more responses')
        item = self.responses.pop(0)
        if isinstance(item, Exception):
            raise item
        return json.dumps(item)

    def send(self, data):
        self.sent.append(json.loads(data))

    def close(self):
        self.closed = True


class Close4009(Exception):
    code = 4009


class ObsConfigTests(unittest.TestCase):
    def test_normalization_and_validation(self):
        self.assertEqual(obs_config.normalize_host(''), '127.0.0.1')
        self.assertEqual(obs_config.normalize_host(' localhost '), 'localhost')
        self.assertEqual(obs_config.normalize_host('192.168.1.42'), '192.168.1.42')
        self.assertEqual(obs_config.normalize_host('::1'), '::1')
        for bad_host in ('http://127.0.0.1', '127.0.0.1:4455', 'bad host', 'a..b', 'x/y', 123):
            with self.assertRaises(ValueError):
                obs_config.normalize_host(bad_host)

        self.assertEqual(obs_config.normalize_port(''), 4455)
        self.assertEqual(obs_config.normalize_port('4455'), 4455)
        self.assertEqual(obs_config.normalize_port(4456), 4456)
        for bad_port in (0, 65536, -1, 'abc', True, None):
            with self.assertRaises(ValueError):
                obs_config.normalize_port(bad_port)

        self.assertEqual(obs_config.normalize_password(None), '')
        self.assertEqual(obs_config.normalize_password('s3cr3t'), 's3cr3t')
        for bad_pw in ('line1\nline2', 'null\x00byte', 'a' * 513, 123):
            with self.assertRaises(ValueError):
                obs_config.normalize_password(bad_pw)

        self.assertIs(obs_config.normalize_auto_reconnect(None), True)
        self.assertIs(obs_config.normalize_auto_reconnect(False), False)
        with self.assertRaises(ValueError):
            obs_config.normalize_auto_reconnect('yes')

        self.assertEqual(obs_config.normalize_reconnect_attempts(None), 5)
        self.assertEqual(obs_config.normalize_reconnect_attempts('0'), 0)
        self.assertEqual(obs_config.normalize_reconnect_attempts(99), 99)
        for bad_att in (-1, 100, 'abc', True):
            with self.assertRaises(ValueError):
                obs_config.normalize_reconnect_attempts(bad_att)

    def test_private_save_keep_password_and_clear(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'edge-deck' / 'obs.json'
            self.assertIsNone(obs_config.load_config(path))
            status0 = obs_config.public_status(path)
            self.assertFalse(status0['configured'])
            self.assertNotIn('password', status0)

            obs_config.save_config('127.0.0.1', 4455, 'my-secret', auto_reconnect=False, reconnect_attempts=3, path=path)
            self.assertEqual(path.stat().st_mode & 0o777, 0o600)
            loaded = obs_config.load_config(path)
            self.assertEqual(loaded, {
                'host': '127.0.0.1',
                'port': 4455,
                'password': 'my-secret',
                'auto_reconnect': False,
                'reconnect_attempts': 3,
            })

            status1 = obs_config.public_status(path)
            self.assertTrue(status1['configured'])
            self.assertTrue(status1['has_password'])
            self.assertIs(status1['auto_reconnect'], False)
            self.assertEqual(status1['reconnect_attempts'], 3)
            self.assertNotIn('my-secret', json.dumps(status1))

            # Updating host/port with keep_password=True preserves stored password.
            obs_config.save_config('192.168.1.20', 4460, '', keep_password=True, auto_reconnect=True, reconnect_attempts=0, path=path)
            loaded2 = obs_config.load_config(path)
            self.assertEqual(loaded2, {
                'host': '192.168.1.20',
                'port': 4460,
                'password': 'my-secret',
                'auto_reconnect': True,
                'reconnect_attempts': 0,
            })

            # Loose permissions must be rejected.
            path.chmod(0o644)
            with self.assertRaises(PermissionError):
                obs_config.load_config(path)
            status_err = obs_config.public_status(path)
            self.assertFalse(status_err['configured'])
            self.assertIn('600', status_err['message'])

            path.chmod(0o600)
            self.assertTrue(obs_config.clear_config(path))
            self.assertFalse(path.exists())
            self.assertFalse(obs_config.clear_config(path))

    def test_cli_save_status_clear_isolated(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, XDG_CONFIG_HOME=tmp, PYTHONDONTWRITEBYTECODE='1')
            save = subprocess.run(
                [sys.executable, '-B', str(BACKEND / 'obs_config.py'), 'save'],
                input=json.dumps({'host': '127.0.0.1', 'port': '4455', 'password': 'pw', 'keep_password': False}) + '\n',
                cwd=tmp, env=env, capture_output=True, text=True, timeout=10,
            )
            self.assertEqual(save.returncode, 0, save.stderr)
            out = json.loads(save.stdout)
            self.assertTrue(out['configured'])
            self.assertTrue(out['has_password'])
            self.assertNotIn('pw', save.stdout)
            cfg_file = Path(tmp) / 'edge-deck' / 'obs.json'
            self.assertEqual(cfg_file.stat().st_mode & 0o777, 0o600)

            clear = subprocess.run(
                [sys.executable, '-B', str(BACKEND / 'obs_config.py'), 'clear'],
                cwd=tmp, env=env, capture_output=True, text=True, timeout=10,
            )
            self.assertEqual(clear.returncode, 0, clear.stderr)
            self.assertFalse(json.loads(clear.stdout)['configured'])
            self.assertFalse(cfg_file.exists())


class ObsStreamTests(unittest.TestCase):
    def test_ws_url_and_v5_auth_hash(self):
        self.assertEqual(obs_stream.obs_ws_url('127.0.0.1', 4455), 'ws://127.0.0.1:4455')
        self.assertEqual(obs_stream.obs_ws_url('::1', 4455), 'ws://[::1]:4455')
        pw, salt, challenge = 'supersecretpassword', 'lM1G23456', 'cH4ll3ng3'
        secret = base64.b64encode(hashlib.sha256((pw + salt).encode()).digest()).decode('ascii')
        expected = base64.b64encode(hashlib.sha256((secret + challenge).encode()).digest()).decode('ascii')
        self.assertEqual(obs_stream.compute_auth(pw, salt, challenge), expected)

    def test_handshake_auth_and_errors(self):
        sock = FakeWebSocket([
            {'op': 0, 'd': {'obsWebSocketVersion': '5.5.0', 'rpcVersion': 1}},
            {'op': 2, 'd': {'negotiatedRpcVersion': 1}},
        ])
        obs_stream.handshake(sock)
        self.assertEqual(sock.sent[0], {'op': 1, 'd': {'rpcVersion': 1, 'eventSubscriptions': 0}})

        sock_auth = FakeWebSocket([
            {'op': 0, 'd': {'rpcVersion': 1, 'authentication': {'challenge': 'ch', 'salt': 'sa'}}},
            {'op': 2, 'd': {'negotiatedRpcVersion': 1}},
        ])
        obs_stream.handshake(sock_auth, 'pw')
        self.assertEqual(sock_auth.sent[0]['d']['authentication'], obs_stream.compute_auth('pw', 'sa', 'ch'))

        sock_missing = FakeWebSocket([
            {'op': 0, 'd': {'rpcVersion': 1, 'authentication': {'challenge': 'ch', 'salt': 'sa'}}},
        ])
        with self.assertRaises(obs_stream.ObsAuthError):
            obs_stream.handshake(sock_missing, '')

    def test_bitrate_tracker_and_snapshots(self):
        tracker = obs_stream.BitrateTracker()
        # First sample of an already-running stream uses average (6000 kbps = 750000 B/s).
        s1 = obs_stream.build_snapshot(
            {'outputActive': True, 'outputReconnecting': False, 'outputBytes': 7_500_000, 'outputDuration': 10_000, 'outputSkippedFrames': 0, 'outputTotalFrames': 600},
            {'activeFps': 59.98},
            tracker,
            now=100.0,
        )
        self.assertEqual(s1['status'], 'live')
        self.assertTrue(s1['obs_connected'])
        self.assertTrue(s1['streaming'])
        self.assertEqual(s1['bitrate_kbps'], 6000)
        self.assertEqual(s1['fps'], 60.0)
        self.assertEqual(s1['dropped_frames'], 0)

        # Next sample 2 s later with 1_500_000 additional bytes -> exact 6000 kbps delta.
        s2 = obs_stream.build_snapshot(
            {'outputActive': True, 'outputReconnecting': False, 'outputBytes': 9_000_000, 'outputDuration': 12_000, 'outputSkippedFrames': 2, 'outputTotalFrames': 720},
            {'activeFps': 60.0},
            tracker,
            now=102.0,
        )
        self.assertEqual(s2['bitrate_kbps'], 6000)
        self.assertEqual(s2['dropped_frames'], 2)

        # Reconnecting state preserves active flag and marks reconnecting.
        s3 = obs_stream.build_snapshot(
            {'outputActive': True, 'outputReconnecting': True, 'outputBytes': 9_000_000, 'outputDuration': 14_000},
            {'activeFps': 59.5},
            tracker,
            now=104.0,
        )
        self.assertEqual(s3['status'], 'reconnecting')
        self.assertEqual(s3['bitrate_kbps'], 0)

        # Stream stopped: idle with OBS connected, bitrate None, FPS preserved, non-finite guarded.
        s4 = obs_stream.build_snapshot(
            {'outputActive': False, 'outputReconnecting': False, 'outputBytes': 0, 'outputDuration': 0},
            {'activeFps': 60.0},
            tracker,
            now=106.0,
        )
        self.assertEqual(s4['status'], 'idle')
        self.assertTrue(s4['obs_connected'])
        self.assertFalse(s4['streaming'])
        self.assertIsNone(s4['bitrate_kbps'])
        self.assertEqual(s4['fps'], 60.0)

        s_nan = obs_stream.build_snapshot(
            {'outputActive': True, 'outputReconnecting': False, 'outputBytes': float('nan'), 'outputDuration': float('inf')},
            {'activeFps': float('nan')},
            tracker,
            now=108.0,
        )
        self.assertIsNone(s_nan['bitrate_kbps'])
        self.assertIsNone(s_nan['fps'])

    def test_probe_once_and_session(self):
        cfg = {'host': '127.0.0.1', 'port': 4455, 'password': 'pw'}
        with mock.patch.dict(os.environ, {'EDGE_LANG': 'fr'}):
            fake = FakeWebSocket([
                {'op': 0, 'd': {'rpcVersion': 1, 'authentication': {'challenge': 'c', 'salt': 's'}}},
                {'op': 2, 'd': {'negotiatedRpcVersion': 1}},
                {'op': 7, 'd': {'requestId': 'test-ver', 'requestStatus': {'result': True}, 'responseData': {'obsVersion': '30.2.3'}}},
                {'op': 7, 'd': {'requestId': 'test-stream', 'requestStatus': {'result': True}, 'responseData': {'outputActive': True}}},
            ])
            res = obs_stream.probe_once(cfg, connect=lambda *a, **k: fake)
            self.assertTrue(res['ok'])
            self.assertIn('30.2.3', res['message'])
            self.assertIn('en direct', res['message'])
            self.assertTrue(fake.closed)

            bad_auth = FakeWebSocket([
                {'op': 0, 'd': {'rpcVersion': 1, 'authentication': {'challenge': 'c', 'salt': 's'}}},
                Close4009('Auth failed'),
            ])
            res_bad = obs_stream.probe_once(cfg, connect=lambda *a, **k: bad_auth)
            self.assertFalse(res_bad['ok'])
            self.assertIn('refusé', res_bad['message'])

        with mock.patch.dict(os.environ, {'EDGE_LANG': 'en'}):
            fake_en = FakeWebSocket([
                {'op': 0, 'd': {'rpcVersion': 1, 'authentication': {'challenge': 'c', 'salt': 's'}}},
                {'op': 2, 'd': {'negotiatedRpcVersion': 1}},
                {'op': 7, 'd': {'requestId': 'test-ver', 'requestStatus': {'result': True}, 'responseData': {'obsVersion': '30.2.3'}}},
                {'op': 7, 'd': {'requestId': 'test-stream', 'requestStatus': {'result': True}, 'responseData': {'outputActive': True}}},
            ])
            res_en = obs_stream.probe_once(cfg, connect=lambda *a, **k: fake_en)
            self.assertTrue(res_en['ok'])
            self.assertIn('stream live', res_en['message'])
            bad_auth_en = FakeWebSocket([
                {'op': 0, 'd': {'rpcVersion': 1, 'authentication': {'challenge': 'c', 'salt': 's'}}},
                Close4009('Auth failed'),
            ])
            res_bad_en = obs_stream.probe_once(cfg, connect=lambda *a, **k: bad_auth_en)
            self.assertFalse(res_bad_en['ok'])
            self.assertIn('refused', res_bad_en['message'].lower())

        sess_sock = FakeWebSocket([
            {'op': 0, 'd': {'rpcVersion': 1}},
            {'op': 2, 'd': {'negotiatedRpcVersion': 1}},
            {'op': 7, 'd': {'requestId': 's-1', 'requestStatus': {'result': True}, 'responseData': {'outputActive': True, 'outputReconnecting': False, 'outputBytes': 1_500_000, 'outputDuration': 2_000}}},
            {'op': 7, 'd': {'requestId': 't-1', 'requestStatus': {'result': True}, 'responseData': {'activeFps': 60.0}}},
            {'op': 7, 'd': {'requestId': 'c-1', 'requestStatus': {'result': True}, 'responseData': {
                'currentProgramSceneName': 'Jeu',
                'currentPreviewSceneName': 'Pause',
                'scenes': [{'sceneName': 'Pause'}, {'sceneName': 'Jeu'}, {'sceneName': 'Intro'}],
            }}},
            {'op': 7, 'd': {'requestId': 'i-1-0', 'requestStatus': {'result': True}, 'responseData': {'sceneItems': []}}},
            {'op': 7, 'd': {'requestId': 'i-1-1', 'requestStatus': {'result': True}, 'responseData': {'sceneItems': [
                {'sceneItemId': 1, 'sourceName': 'Fond', 'sceneItemEnabled': True},
                {'sceneItemId': 2, 'sourceName': 'Webcam', 'sceneItemEnabled': False},
            ]}}},
            {'op': 7, 'd': {'requestId': 'i-1-2', 'requestStatus': {'result': True}, 'responseData': {'sceneItems': []}}},
            {'op': 7, 'd': {'requestId': 'in-1', 'requestStatus': {'result': True}, 'responseData': {'inputs': [{'inputName': 'Micro'}]}}},
            {'op': 7, 'd': {'requestId': 'f-1-0', 'requestStatus': {'result': True}, 'responseData': {'filters': [{'filterName': 'Flou', 'filterEnabled': True, 'filterKind': 'blur_filter'}]}}},
            {'op': 7, 'd': {'requestId': 'f-1-1', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
            {'op': 7, 'd': {'requestId': 'f-1-2', 'requestStatus': {'result': True}, 'responseData': {'filters': [{'filterName': 'Suppression bruit', 'filterEnabled': False, 'filterKind': 'noise_suppress_filter_v2'}]}}},
            {'op': 7, 'd': {'requestId': 'f-1-3', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
            {'op': 7, 'd': {'requestId': 'f-1-4', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
            {'op': 7, 'd': {'requestId': 'f-1-5', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
        ])
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            obs_stream.session({'host': '127.0.0.1', 'port': 4455, 'password': ''}, connect=lambda *a, **k: sess_sock, sleep=lambda _: None, max_polls=1)
        emitted = json.loads(out.getvalue())
        self.assertEqual(emitted['status'], 'live')
        self.assertEqual(emitted['bitrate_kbps'], 6000)
        self.assertEqual(emitted['fps'], 60.0)
        self.assertEqual(emitted['scenes'], ['Intro', 'Jeu', 'Pause'])
        self.assertEqual(emitted['current_scene'], 'Jeu')
        self.assertEqual(emitted['preview_scene'], 'Pause')
        self.assertEqual(emitted['scene_items']['Jeu'], [
            {'id': 2, 'name': 'Webcam', 'enabled': False},
            {'id': 1, 'name': 'Fond', 'enabled': True},
        ])
        self.assertEqual(emitted['source_filters'], {
            'Webcam': [{'name': 'Flou', 'enabled': True, 'kind': 'blur_filter'}],
            'Micro': [{'name': 'Suppression bruit', 'enabled': False, 'kind': 'noise_suppress_filter_v2'}],
        })
        self.assertTrue(sess_sock.closed)

    def test_persistent_socket_commands_and_no_reactivation(self):
        names, cur, prev = obs_stream.extract_scenes({
            'currentProgramSceneName': 'Main',
            'currentPreviewSceneName': 'BRB',
            'scenes': [
                {'sceneName': 'BRB'},
                {'sceneName': 'bad\nname'},
                {'sceneName': ''},
                {'sceneName': 'Main'},
                {'sceneName': 'Main'},
                {'sceneName': 'Intro'},
            ],
        })
        self.assertEqual(names, ['Intro', 'Main', 'BRB'])
        self.assertEqual(cur, 'Main')
        self.assertEqual(prev, 'BRB')

        # Single persistent socket serves both polling and scene switching without reconnecting.
        connect_calls = []
        persistent_sock = FakeWebSocket([
            {'op': 0, 'd': {'rpcVersion': 1}},
            {'op': 2, 'd': {'negotiatedRpcVersion': 1}},
            # Poll 1
            {'op': 7, 'd': {'requestId': 's-1', 'requestStatus': {'result': True}, 'responseData': {'outputActive': False}}},
            {'op': 7, 'd': {'requestId': 't-1', 'requestStatus': {'result': True}, 'responseData': {'activeFps': 60.0}}},
            {'op': 7, 'd': {'requestId': 'c-1', 'requestStatus': {'result': True}, 'responseData': {
                'currentProgramSceneName': 'Jeu',
                'scenes': [{'sceneName': 'Jeu'}, {'sceneName': 'Intro'}],
            }}},
            {'op': 7, 'd': {'requestId': 'i-1-0', 'requestStatus': {'result': True}, 'responseData': {'sceneItems': []}}},
            {'op': 7, 'd': {'requestId': 'i-1-1', 'requestStatus': {'result': True}, 'responseData': {'sceneItems': []}}},
            {'op': 7, 'd': {'requestId': 'in-1', 'requestStatus': {'result': True}, 'responseData': {'inputs': []}}},
            {'op': 7, 'd': {'requestId': 'f-1-0', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
            {'op': 7, 'd': {'requestId': 'f-1-1', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
            # Scene switch to Intro (seq 3 -> cmd-3; immediate refresh seq 4)
            {'op': 7, 'd': {'requestId': 'cmd-3', 'requestStatus': {'result': True}, 'responseData': {}}},
            {'op': 7, 'd': {'requestId': 's-4', 'requestStatus': {'result': True}, 'responseData': {'outputActive': False}}},
            {'op': 7, 'd': {'requestId': 't-4', 'requestStatus': {'result': True}, 'responseData': {'activeFps': 60.0}}},
            {'op': 7, 'd': {'requestId': 'c-4', 'requestStatus': {'result': True}, 'responseData': {
                'currentProgramSceneName': 'Intro',
                'scenes': [{'sceneName': 'Jeu'}, {'sceneName': 'Intro'}],
            }}},
            {'op': 7, 'd': {'requestId': 'i-4-0', 'requestStatus': {'result': True}, 'responseData': {'sceneItems': []}}},
            {'op': 7, 'd': {'requestId': 'i-4-1', 'requestStatus': {'result': True}, 'responseData': {'sceneItems': []}}},
            {'op': 7, 'd': {'requestId': 'in-4', 'requestStatus': {'result': True}, 'responseData': {'inputs': []}}},
            {'op': 7, 'd': {'requestId': 'f-4-0', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
            {'op': 7, 'd': {'requestId': 'f-4-1', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
            # Poll 2
            {'op': 7, 'd': {'requestId': 's-5', 'requestStatus': {'result': True}, 'responseData': {'outputActive': False}}},
            {'op': 7, 'd': {'requestId': 't-5', 'requestStatus': {'result': True}, 'responseData': {'activeFps': 60.0}}},
            {'op': 7, 'd': {'requestId': 'c-5', 'requestStatus': {'result': True}, 'responseData': {
                'currentProgramSceneName': 'Intro',
                'scenes': [{'sceneName': 'Jeu'}, {'sceneName': 'Intro'}],
            }}},
            {'op': 7, 'd': {'requestId': 'i-5-0', 'requestStatus': {'result': True}, 'responseData': {'sceneItems': []}}},
            {'op': 7, 'd': {'requestId': 'i-5-1', 'requestStatus': {'result': True}, 'responseData': {'sceneItems': []}}},
            {'op': 7, 'd': {'requestId': 'in-5', 'requestStatus': {'result': True}, 'responseData': {'inputs': []}}},
            {'op': 7, 'd': {'requestId': 'f-5-0', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
            {'op': 7, 'd': {'requestId': 'f-5-1', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
        ])

        def fake_connect(*a, **k):
            connect_calls.append(a[0])
            return persistent_sock

        q = queue.Queue()
        # First command requests the already-active scene (must NOT send SetCurrentProgramScene).
        q.put({'action': 'set_scene', 'scene': 'Jeu'})
        # Second command switches to Intro on the same persistent socket.
        q.put({'action': 'set_scene', 'scene': 'Intro'})

        cfg = {'host': '127.0.0.1', 'port': 4455, 'password': '', 'auto_reconnect': True, 'reconnect_attempts': 5}
        # Changing only reconnect options must NOT break the active socket.
        cfg_updated = dict(cfg, auto_reconnect=False, reconnect_attempts=2)
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            obs_stream.session(
                cfg,
                connect=fake_connect,
                sleep=lambda _: None,
                max_polls=2,
                config_loader=lambda: cfg_updated,
                cmd_queue=q,
                poll_interval=0.08,
            )
        self.assertEqual(len(connect_calls), 1)
        set_reqs = [m['d'] for m in persistent_sock.sent if m.get('op') == 6 and m['d']['requestType'] == 'SetCurrentProgramScene']
        self.assertEqual(len(set_reqs), 1)
        self.assertEqual(set_reqs[0]['requestData'], {'sceneName': 'Intro'})
        lines = [json.loads(line) for line in out.getvalue().splitlines()]
        cmd_replies = [x for x in lines if x.get('type') == 'obs_command']
        self.assertEqual(len(cmd_replies), 2)
        self.assertTrue(all(r['ok'] for r in cmd_replies))
        self.assertEqual(cmd_replies[1]['current_scene'], 'Intro')

    def test_scene_items_and_toggle_on_persistent_socket(self):
        extracted = obs_stream.extract_scene_items({
            'sceneItems': [
                {'sceneItemId': 1, 'sourceName': 'Fond', 'sceneItemEnabled': True},
                {'sceneItemId': True, 'sourceName': 'BoolId', 'sceneItemEnabled': True},
                {'sceneItemId': -1, 'sourceName': 'NegId', 'sceneItemEnabled': True},
                {'sceneItemId': 2, 'sourceName': 'Bad\nName', 'sceneItemEnabled': True},
                {'sceneItemId': 3, 'sourceName': 'Webcam', 'sceneItemEnabled': False},
            ],
        })
        self.assertEqual(extracted, [
            {'id': 3, 'name': 'Webcam', 'enabled': False},
            {'id': 1, 'name': 'Fond', 'enabled': True},
        ])

        # Persistent socket handles SetSceneItemEnabled without opening a second connection.
        connect_calls = []
        sock = FakeWebSocket([
            {'op': 0, 'd': {'rpcVersion': 1}},
            {'op': 2, 'd': {'negotiatedRpcVersion': 1}},
            # Poll 1 (seq 1)
            {'op': 7, 'd': {'requestId': 's-1', 'requestStatus': {'result': True}, 'responseData': {'outputActive': False}}},
            {'op': 7, 'd': {'requestId': 't-1', 'requestStatus': {'result': True}, 'responseData': {'activeFps': 60.0}}},
            {'op': 7, 'd': {'requestId': 'c-1', 'requestStatus': {'result': True}, 'responseData': {
                'currentProgramSceneName': 'Jeu',
                'scenes': [{'sceneName': 'Jeu'}],
            }}},
            {'op': 7, 'd': {'requestId': 'i-1-0', 'requestStatus': {'result': True}, 'responseData': {'sceneItems': [
                {'sceneItemId': 12, 'sourceName': 'Webcam', 'sceneItemEnabled': True},
            ]}}},
            {'op': 7, 'd': {'requestId': 'in-1', 'requestStatus': {'result': True}, 'responseData': {'inputs': []}}},
            {'op': 7, 'd': {'requestId': 'f-1-0', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
            {'op': 7, 'd': {'requestId': 'f-1-1', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
            # Command 1: hide Webcam (seq 2 -> cmd-2; immediate refresh seq 3)
            {'op': 7, 'd': {'requestId': 'cmd-2', 'requestStatus': {'result': True}, 'responseData': {}}},
            {'op': 7, 'd': {'requestId': 's-3', 'requestStatus': {'result': True}, 'responseData': {'outputActive': False}}},
            {'op': 7, 'd': {'requestId': 't-3', 'requestStatus': {'result': True}, 'responseData': {'activeFps': 60.0}}},
            {'op': 7, 'd': {'requestId': 'c-3', 'requestStatus': {'result': True}, 'responseData': {
                'currentProgramSceneName': 'Jeu',
                'scenes': [{'sceneName': 'Jeu'}],
            }}},
            {'op': 7, 'd': {'requestId': 'i-3-0', 'requestStatus': {'result': True}, 'responseData': {'sceneItems': [
                {'sceneItemId': 12, 'sourceName': 'Webcam', 'sceneItemEnabled': False},
            ]}}},
            {'op': 7, 'd': {'requestId': 'in-3', 'requestStatus': {'result': True}, 'responseData': {'inputs': []}}},
            {'op': 7, 'd': {'requestId': 'f-3-0', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
            {'op': 7, 'd': {'requestId': 'f-3-1', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
            # Command 2: toggle Webcam back to True (seq 4 -> cmd-4; immediate refresh seq 5)
            {'op': 7, 'd': {'requestId': 'cmd-4', 'requestStatus': {'result': True}, 'responseData': {}}},
            {'op': 7, 'd': {'requestId': 's-5', 'requestStatus': {'result': True}, 'responseData': {'outputActive': False}}},
            {'op': 7, 'd': {'requestId': 't-5', 'requestStatus': {'result': True}, 'responseData': {'activeFps': 60.0}}},
            {'op': 7, 'd': {'requestId': 'c-5', 'requestStatus': {'result': True}, 'responseData': {
                'currentProgramSceneName': 'Jeu',
                'scenes': [{'sceneName': 'Jeu'}],
            }}},
            {'op': 7, 'd': {'requestId': 'i-5-0', 'requestStatus': {'result': True}, 'responseData': {'sceneItems': [
                {'sceneItemId': 12, 'sourceName': 'Webcam', 'sceneItemEnabled': True},
            ]}}},
            {'op': 7, 'd': {'requestId': 'in-5', 'requestStatus': {'result': True}, 'responseData': {'inputs': []}}},
            {'op': 7, 'd': {'requestId': 'f-5-0', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
            {'op': 7, 'd': {'requestId': 'f-5-1', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
            # Command 3: missing item triggers lookup (seq 6 -> cmd-lookup-6) and fails cleanly
            {'op': 7, 'd': {'requestId': 'cmd-lookup-6', 'requestStatus': {'result': True}, 'responseData': {'sceneItems': [
                {'sceneItemId': 12, 'sourceName': 'Webcam', 'sceneItemEnabled': True},
            ]}}},
            # Poll 2 (seq 7)
            {'op': 7, 'd': {'requestId': 's-7', 'requestStatus': {'result': True}, 'responseData': {'outputActive': False}}},
            {'op': 7, 'd': {'requestId': 't-7', 'requestStatus': {'result': True}, 'responseData': {'activeFps': 60.0}}},
            {'op': 7, 'd': {'requestId': 'c-7', 'requestStatus': {'result': True}, 'responseData': {
                'currentProgramSceneName': 'Jeu',
                'scenes': [{'sceneName': 'Jeu'}],
            }}},
            {'op': 7, 'd': {'requestId': 'i-7-0', 'requestStatus': {'result': True}, 'responseData': {'sceneItems': [
                {'sceneItemId': 12, 'sourceName': 'Webcam', 'sceneItemEnabled': True},
            ]}}},
            {'op': 7, 'd': {'requestId': 'in-7', 'requestStatus': {'result': True}, 'responseData': {'inputs': []}}},
            {'op': 7, 'd': {'requestId': 'f-7-0', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
            {'op': 7, 'd': {'requestId': 'f-7-1', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
        ])

        def fake_connect(*a, **k):
            connect_calls.append(a[0])
            return sock

        q = queue.Queue()
        q.put({'action': 'set_scene_item', 'scene': 'Jeu', 'source': 'Webcam', 'enabled': False})
        q.put({'action': 'toggle_scene_item', 'scene': 'Jeu', 'source': 'Webcam'})
        q.put({'action': 'set_scene_item', 'scene': 'Jeu', 'source': 'Inexistant', 'enabled': True})

        out = io.StringIO()
        with mock.patch.dict(os.environ, {'EDGE_LANG': 'fr'}), contextlib.redirect_stdout(out):
            obs_stream.session(
                {'host': '127.0.0.1', 'port': 4455, 'password': ''},
                connect=fake_connect,
                sleep=lambda _: None,
                max_polls=2,
                cmd_queue=q,
                poll_interval=0.08,
            )
        self.assertEqual(len(connect_calls), 1)
        toggle_reqs = [m['d'] for m in sock.sent if m.get('op') == 6 and m['d']['requestType'] == 'SetSceneItemEnabled']
        self.assertEqual(len(toggle_reqs), 2)
        self.assertEqual(toggle_reqs[0]['requestData'], {
            'sceneName': 'Jeu',
            'sceneItemId': 12,
            'sceneItemEnabled': False,
        })
        self.assertEqual(toggle_reqs[1]['requestData'], {
            'sceneName': 'Jeu',
            'sceneItemId': 12,
            'sceneItemEnabled': True,
        })
        lines = [json.loads(line) for line in out.getvalue().splitlines()]
        replies = [x for x in lines if x.get('type') == 'obs_command']
        self.assertEqual(len(replies), 3)
        self.assertTrue(replies[0]['ok'])
        self.assertEqual(replies[0]['scene'], 'Jeu')
        self.assertEqual(replies[0]['source'], 'Webcam')
        self.assertIs(replies[0]['enabled'], False)
        self.assertTrue(replies[1]['ok'])
        self.assertIs(replies[1]['enabled'], True)
        self.assertFalse(replies[2]['ok'])
        self.assertIn('introuvable', replies[2]['message'].lower())

    def test_source_filters_and_commands_on_persistent_socket(self):
        self.assertEqual(obs_stream.extract_inputs({
            'inputs': [
                {'inputName': 'Micro'},
                {'inputName': 'Bad\nInput'},
                {'inputName': 'Micro'},
                {'inputName': 'Bureau'},
            ],
        }), ['Micro', 'Bureau'])
        self.assertEqual(obs_stream.extract_source_filters({
            'filters': [
                {'filterName': 'Flou', 'filterEnabled': True, 'filterKind': 'blur'},
                {'filterName': 'Bad\nFilter', 'filterEnabled': True, 'filterKind': 'x'},
                {'filterName': 'Chroma', 'filterEnabled': False, 'filterKind': 'chroma_key_filter_v2'},
            ],
        }), [
            {'name': 'Flou', 'enabled': True, 'kind': 'blur'},
            {'name': 'Chroma', 'enabled': False, 'kind': 'chroma_key_filter_v2'},
        ])
        self.assertEqual(
            obs_stream.collect_filterable_sources(['Jeu'], {'Jeu': [{'name': 'Webcam'}]}, ['Micro', 'Webcam']),
            ['Webcam', 'Micro', 'Jeu'],
        )

        connect_calls = []
        sock = FakeWebSocket([
            {'op': 0, 'd': {'rpcVersion': 1}},
            {'op': 2, 'd': {'negotiatedRpcVersion': 1}},
            # Poll 1 (seq 1)
            {'op': 7, 'd': {'requestId': 's-1', 'requestStatus': {'result': True}, 'responseData': {'outputActive': False}}},
            {'op': 7, 'd': {'requestId': 't-1', 'requestStatus': {'result': True}, 'responseData': {'activeFps': 60.0}}},
            {'op': 7, 'd': {'requestId': 'c-1', 'requestStatus': {'result': True}, 'responseData': {
                'currentProgramSceneName': 'Jeu',
                'scenes': [{'sceneName': 'Jeu'}],
            }}},
            {'op': 7, 'd': {'requestId': 'i-1-0', 'requestStatus': {'result': True}, 'responseData': {'sceneItems': [
                {'sceneItemId': 12, 'sourceName': 'Webcam', 'sceneItemEnabled': True},
            ]}}},
            {'op': 7, 'd': {'requestId': 'in-1', 'requestStatus': {'result': True}, 'responseData': {'inputs': []}}},
            {'op': 7, 'd': {'requestId': 'f-1-0', 'requestStatus': {'result': True}, 'responseData': {'filters': [
                {'filterName': 'Flou', 'filterEnabled': True, 'filterKind': 'blur'},
            ]}}},
            {'op': 7, 'd': {'requestId': 'f-1-1', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
            # Command 1: hide Flou (seq 2 -> cmd-2; immediate refresh seq 3)
            {'op': 7, 'd': {'requestId': 'cmd-2', 'requestStatus': {'result': True}, 'responseData': {}}},
            {'op': 7, 'd': {'requestId': 's-3', 'requestStatus': {'result': True}, 'responseData': {'outputActive': False}}},
            {'op': 7, 'd': {'requestId': 't-3', 'requestStatus': {'result': True}, 'responseData': {'activeFps': 60.0}}},
            {'op': 7, 'd': {'requestId': 'c-3', 'requestStatus': {'result': True}, 'responseData': {
                'currentProgramSceneName': 'Jeu',
                'scenes': [{'sceneName': 'Jeu'}],
            }}},
            {'op': 7, 'd': {'requestId': 'i-3-0', 'requestStatus': {'result': True}, 'responseData': {'sceneItems': [
                {'sceneItemId': 12, 'sourceName': 'Webcam', 'sceneItemEnabled': True},
            ]}}},
            {'op': 7, 'd': {'requestId': 'in-3', 'requestStatus': {'result': True}, 'responseData': {'inputs': []}}},
            {'op': 7, 'd': {'requestId': 'f-3-0', 'requestStatus': {'result': True}, 'responseData': {'filters': [
                {'filterName': 'Flou', 'filterEnabled': False, 'filterKind': 'blur'},
            ]}}},
            {'op': 7, 'd': {'requestId': 'f-3-1', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
            # Command 2: toggle Flou back to True (seq 4 -> cmd-4; immediate refresh seq 5)
            {'op': 7, 'd': {'requestId': 'cmd-4', 'requestStatus': {'result': True}, 'responseData': {}}},
            {'op': 7, 'd': {'requestId': 's-5', 'requestStatus': {'result': True}, 'responseData': {'outputActive': False}}},
            {'op': 7, 'd': {'requestId': 't-5', 'requestStatus': {'result': True}, 'responseData': {'activeFps': 60.0}}},
            {'op': 7, 'd': {'requestId': 'c-5', 'requestStatus': {'result': True}, 'responseData': {
                'currentProgramSceneName': 'Jeu',
                'scenes': [{'sceneName': 'Jeu'}],
            }}},
            {'op': 7, 'd': {'requestId': 'i-5-0', 'requestStatus': {'result': True}, 'responseData': {'sceneItems': [
                {'sceneItemId': 12, 'sourceName': 'Webcam', 'sceneItemEnabled': True},
            ]}}},
            {'op': 7, 'd': {'requestId': 'in-5', 'requestStatus': {'result': True}, 'responseData': {'inputs': []}}},
            {'op': 7, 'd': {'requestId': 'f-5-0', 'requestStatus': {'result': True}, 'responseData': {'filters': [
                {'filterName': 'Flou', 'filterEnabled': True, 'filterKind': 'blur'},
            ]}}},
            {'op': 7, 'd': {'requestId': 'f-5-1', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
            # Command 3: missing filter triggers lookup (seq 6 -> cmd-flookup-6) and fails cleanly
            {'op': 7, 'd': {'requestId': 'cmd-flookup-6', 'requestStatus': {'result': True}, 'responseData': {'filters': [
                {'filterName': 'Flou', 'filterEnabled': True, 'filterKind': 'blur'},
            ]}}},
            # Poll 2 (seq 7)
            {'op': 7, 'd': {'requestId': 's-7', 'requestStatus': {'result': True}, 'responseData': {'outputActive': False}}},
            {'op': 7, 'd': {'requestId': 't-7', 'requestStatus': {'result': True}, 'responseData': {'activeFps': 60.0}}},
            {'op': 7, 'd': {'requestId': 'c-7', 'requestStatus': {'result': True}, 'responseData': {
                'currentProgramSceneName': 'Jeu',
                'scenes': [{'sceneName': 'Jeu'}],
            }}},
            {'op': 7, 'd': {'requestId': 'i-7-0', 'requestStatus': {'result': True}, 'responseData': {'sceneItems': [
                {'sceneItemId': 12, 'sourceName': 'Webcam', 'sceneItemEnabled': True},
            ]}}},
            {'op': 7, 'd': {'requestId': 'in-7', 'requestStatus': {'result': True}, 'responseData': {'inputs': []}}},
            {'op': 7, 'd': {'requestId': 'f-7-0', 'requestStatus': {'result': True}, 'responseData': {'filters': [
                {'filterName': 'Flou', 'filterEnabled': True, 'filterKind': 'blur'},
            ]}}},
            {'op': 7, 'd': {'requestId': 'f-7-1', 'requestStatus': {'result': True}, 'responseData': {'filters': []}}},
        ])

        def fake_connect(*a, **k):
            connect_calls.append(a[0])
            return sock

        q = queue.Queue()
        q.put({'action': 'set_source_filter', 'source': 'Webcam', 'filter': 'Flou', 'enabled': False})
        q.put({'action': 'toggle_source_filter', 'source': 'Webcam', 'filter': 'Flou'})
        q.put({'action': 'set_source_filter', 'source': 'Webcam', 'filter': 'Inexistant', 'enabled': True})

        out = io.StringIO()
        with mock.patch.dict(os.environ, {'EDGE_LANG': 'fr'}), contextlib.redirect_stdout(out):
            obs_stream.session(
                {'host': '127.0.0.1', 'port': 4455, 'password': ''},
                connect=fake_connect,
                sleep=lambda _: None,
                max_polls=2,
                cmd_queue=q,
                poll_interval=0.08,
            )
        self.assertEqual(len(connect_calls), 1)
        filter_reqs = [m['d'] for m in sock.sent if m.get('op') == 6 and m['d']['requestType'] == 'SetSourceFilterEnabled']
        self.assertEqual(len(filter_reqs), 2)
        self.assertEqual(filter_reqs[0]['requestData'], {
            'sourceName': 'Webcam',
            'filterName': 'Flou',
            'filterEnabled': False,
        })
        self.assertEqual(filter_reqs[1]['requestData'], {
            'sourceName': 'Webcam',
            'filterName': 'Flou',
            'filterEnabled': True,
        })
        lines = [json.loads(line) for line in out.getvalue().splitlines()]
        replies = [x for x in lines if x.get('type') == 'obs_command']
        self.assertEqual(len(replies), 3)
        self.assertTrue(replies[0]['ok'])
        self.assertEqual(replies[0]['source'], 'Webcam')
        self.assertEqual(replies[0]['filter'], 'Flou')
        self.assertIs(replies[0]['enabled'], False)
        self.assertTrue(replies[1]['ok'])
        self.assertIs(replies[1]['enabled'], True)
        self.assertFalse(replies[2]['ok'])
        self.assertIn('introuvable', replies[2]['message'].lower())

        # Disconnected queue rejects filter commands cleanly (FR & EN).
        dq = queue.Queue()
        dq.put({'action': 'set_source_filter', 'source': 'Webcam', 'filter': 'Flou', 'enabled': True})
        dq.put({'action': 'toggle_source_filter', 'source': 'Webcam', 'filter': 'Flou'})
        out_disc = io.StringIO()
        with mock.patch.dict(os.environ, {'EDGE_LANG': 'fr'}), contextlib.redirect_stdout(out_disc):
            obs_stream._drain_disconnected_commands(dq)
        disc_replies = [json.loads(line) for line in out_disc.getvalue().splitlines()]
        self.assertEqual(len(disc_replies), 2)
        self.assertTrue(all(r['ok'] is False and 'déconnecté' in r['message'].lower() for r in disc_replies))

        dq_en = queue.Queue()
        dq_en.put({'action': 'toggle_source_filter', 'source': 'Webcam', 'filter': 'Flou'})
        out_disc_en = io.StringIO()
        with mock.patch.dict(os.environ, {'EDGE_LANG': 'en'}), contextlib.redirect_stdout(out_disc_en):
            obs_stream._drain_disconnected_commands(dq_en)
        disc_replies_en = [json.loads(line) for line in out_disc_en.getvalue().splitlines()]
        self.assertEqual(len(disc_replies_en), 1)
        self.assertFalse(disc_replies_en[0]['ok'])
        self.assertIn('disconnected', disc_replies_en[0]['message'].lower())

    def test_auto_reconnect_and_attempt_limit(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'obs.json'
            # 1) auto_reconnect = False -> stops immediately after first failure.
            obs_config.save_config('127.0.0.1', 4455, '', auto_reconnect=False, reconnect_attempts=5, path=path)
            attempts = []

            def fail_connect(*a, **k):
                attempts.append(1)
                raise OSError('Connection refused')

            out = io.StringIO()
            with contextlib.redirect_stdout(out):
                obs_stream.run(connect=fail_connect, sleep=lambda _: None, config_path=path, cmd_queue=queue.Queue(), max_cycles=3, start_reader=False)
            self.assertEqual(len(attempts), 1)
            snaps = [json.loads(line) for line in out.getvalue().splitlines()]
            self.assertEqual(snaps[0]['status'], 'disconnected')
            self.assertTrue(snaps[0]['reconnect_exhausted'])

            # 2) auto_reconnect = True, reconnect_attempts = 2 -> initial + 2 retries, then exhausted.
            obs_config.save_config('127.0.0.1', 4455, '', auto_reconnect=True, reconnect_attempts=2, path=path)
            attempts.clear()
            out2 = io.StringIO()
            with contextlib.redirect_stdout(out2):
                obs_stream.run(connect=fail_connect, sleep=lambda _: None, config_path=path, cmd_queue=queue.Queue(), max_cycles=5, start_reader=False)
            self.assertEqual(len(attempts), 3)
            snaps2 = [json.loads(line) for line in out2.getvalue().splitlines()]
            self.assertEqual([s['status'] for s in snaps2], ['reconnecting', 'reconnecting', 'disconnected'])
            self.assertEqual(snaps2[0]['reconnect_attempt'], 1)
            self.assertEqual(snaps2[1]['reconnect_attempt'], 2)
            self.assertTrue(snaps2[2]['reconnect_exhausted'])
            self.assertIn('2/2', snaps2[2]['message'])

    def test_widget_and_studio_wiring_static_guards(self):
        widget = (ROOT / 'widgets/StreamStatusWidget.qml').read_text(encoding='utf-8')
        self.assertNotIn('Process {', widget)
        self.assertNotIn('DashboardStore', widget)
        self.assertIn('Tokens.liveColor', widget)
        self.assertIn('Tokens.widgetFill', widget)
        self.assertIn('property bool preview: false', widget)
        self.assertIn('"Connecté"', widget)
        self.assertIn('"Déconnecté"', widget)
        self.assertIn('"DÉBIT"', widget)
        self.assertIn('"FPS"', widget)

        scene_widget = (ROOT / 'widgets/ObsSceneWidget.qml').read_text(encoding='utf-8')
        self.assertFalse((ROOT / 'widgets/ObsScenesWidget.qml').exists())
        self.assertNotIn('Process {', scene_widget)
        self.assertNotIn('DashboardStore', scene_widget)
        self.assertIn('Design.EdgeButtonFace', scene_widget)
        self.assertIn('readonly property bool isCurrent:', scene_widget)
        self.assertIn('!isCurrent && !obsBusy', scene_widget)
        self.assertIn('if (tile.canActivate && !tile.isCurrent) tile.sceneRequested(tile.targetScene)', scene_widget)
        self.assertIn('property bool preview: false', scene_widget)
        self.assertIn('signal sceneRequested(string sceneName)', scene_widget)

        obs_scene_js = (ROOT / 'widgets/ObsScene.js').read_text(encoding='utf-8')
        self.assertIn('kind: "obs_scene"', obs_scene_js)
        for icon_id in ('live', 'game', 'chat', 'camera', 'screen', 'intro', 'pause', 'outro', 'intermission', 'music', 'mic', 'alert'):
            self.assertIn(f'id:"{icon_id}"', obs_scene_js)
            svg_path = ROOT / 'widgets/icons/obs' / f'{icon_id}.svg'
            self.assertTrue(svg_path.is_file(), svg_path)
            self.assertIn('<svg', svg_path.read_text(encoding='utf-8'))

        inspector = (ROOT / 'studio/StudioObsSceneProperties.qml').read_text(encoding='utf-8')
        self.assertIn('store.setPluginSetting(win.selected.wid, ObsScene.contract', inspector)
        self.assertNotIn('ComboBox {', inspector)

        source_widget = (ROOT / 'widgets/ObsSourceWidget.qml').read_text(encoding='utf-8')
        self.assertNotIn('Process {', source_widget)
        self.assertNotIn('DashboardStore', source_widget)
        self.assertIn('Design.EdgeButtonFace', source_widget)
        self.assertIn('signal visibilityRequested(string sceneName, string sourceName, bool visible)', source_widget)
        self.assertIn('property bool preview: false', source_widget)
        self.assertIn('if (tile.canToggle) tile.visibilityRequested(tile.targetScene, tile.targetSource, !tile.itemVisible)', source_widget)

        obs_source_js = (ROOT / 'widgets/ObsSource.js').read_text(encoding='utf-8')
        self.assertIn('kind: "obs_source"', obs_source_js)
        self.assertIn('kind: "obs_source_show"', obs_source_js)
        self.assertIn('kind: "obs_source_hide"', obs_source_js)
        self.assertIn('function contractFor(kind)', obs_source_js)
        self.assertIn('function actionModeFor(kind)', obs_source_js)
        for icon_id in ('eye', 'eye-off'):
            svg_path = ROOT / 'widgets/icons/obs' / f'{icon_id}.svg'
            self.assertTrue(svg_path.is_file(), svg_path)
            self.assertIn('<svg', svg_path.read_text(encoding='utf-8'))

        source_inspector = (ROOT / 'studio/StudioObsSourceProperties.qml').read_text(encoding='utf-8')
        self.assertIn('ObsSource.isSourceKind(win.selected.kind)', source_inspector)
        self.assertIn('ObsSource.contractFor(win.selected.kind)', source_inspector)
        self.assertIn('store.setPluginSetting(win.selected.wid, activeContract', source_inspector)
        self.assertIn('StudioComboBox {', source_inspector)
        self.assertNotRegex(source_inspector, r'\bComboBox\s*\{')
        self.assertNotIn('obsSourceItemInput', source_inspector)

        filter_widget = (ROOT / 'widgets/ObsFilterWidget.qml').read_text(encoding='utf-8')
        self.assertNotIn('Process {', filter_widget)
        self.assertNotIn('DashboardStore', filter_widget)
        self.assertIn('Design.EdgeButtonFace', filter_widget)
        self.assertIn('signal filterVisibilityRequested(string sourceName, string filterName, bool visible)', filter_widget)
        self.assertIn('signal filterToggleRequested(string sourceName, string filterName)', filter_widget)
        self.assertIn('property bool preview: false', filter_widget)
        self.assertIn('property string actionMode: "toggle"', filter_widget)

        obs_filter_js = (ROOT / 'widgets/ObsFilter.js').read_text(encoding='utf-8')
        for fkind in ('obs_filter_show', 'obs_filter_hide', 'obs_filter_toggle'):
            self.assertIn(f'kind: "{fkind}"', obs_filter_js)
        self.assertIn('function findFilter(sourceFilters, source, filterName)', obs_filter_js)
        self.assertIn('function listSources(obsData)', obs_filter_js)
        for icon_id in ('filter', 'filter-off'):
            svg_path = ROOT / 'widgets/icons/obs' / f'{icon_id}.svg'
            self.assertTrue(svg_path.is_file(), svg_path)
            self.assertIn('<svg', svg_path.read_text(encoding='utf-8'))

        filter_inspector = (ROOT / 'studio/StudioObsFilterProperties.qml').read_text(encoding='utf-8')
        self.assertIn('ObsFilter.isFilterKind(win.selected.kind)', filter_inspector)
        self.assertIn('ObsFilter.contractFor(win.selected.kind)', filter_inspector)
        self.assertIn('store.setPluginSetting(win.selected.wid, activeContract', filter_inspector)
        self.assertIn('StudioComboBox {', filter_inspector)
        self.assertNotRegex(filter_inspector, r'\bComboBox\s*\{')
        self.assertIn('StudioObsAppearance {', filter_inspector)

        macro_widget = (ROOT / 'widgets/ObsMacroWidget.qml').read_text(encoding='utf-8')
        self.assertNotIn('Process {', macro_widget)
        self.assertNotIn('DashboardStore', macro_widget)
        self.assertIn('Design.EdgeButtonFace', macro_widget)
        self.assertIn('signal runRequested(string widgetId, var steps)', macro_widget)
        self.assertIn('signal cancelRequested()', macro_widget)
        self.assertIn('property bool preview: false', macro_widget)
        self.assertIn('obsMacroProgressFill', macro_widget)

        obs_macro_js = (ROOT / 'widgets/ObsMacro.js').read_text(encoding='utf-8')
        self.assertIn('kind: "obs_macro"', obs_macro_js)
        for stype in ('scene', 'source_show', 'source_hide', 'source_toggle', 'source_pulse', 'delay'):
            self.assertIn(f'id:"{stype}"', obs_macro_js)
        self.assertIn('function expandSteps(list)', obs_macro_js)
        for icon_id in ('macro', 'timer'):
            svg_path = ROOT / 'widgets/icons/obs' / f'{icon_id}.svg'
            self.assertTrue(svg_path.is_file(), svg_path)
            self.assertIn('<svg', svg_path.read_text(encoding='utf-8'))

        macro_inspector = (ROOT / 'studio/StudioObsMacroProperties.qml').read_text(encoding='utf-8')
        self.assertIn('store.setPluginSetting(win.selected.wid, ObsMacro.contract', macro_inspector)
        self.assertIn('StudioComboBox {', macro_inspector)
        self.assertNotRegex(macro_inspector, r'\bComboBox\s*\{')
        self.assertNotIn('stepSourceInput', macro_inspector)
        self.assertIn('obsMacroAddAction', macro_inspector)
        self.assertIn('obsMacroAddDelay', macro_inspector)
        self.assertIn('obsMacroDelayMinus-', macro_inspector)
        self.assertIn('obsMacroDelayPlus-', macro_inspector)

        macro_runner = (ROOT / 'core/ObsMacroRunner.qml').read_text(encoding='utf-8')
        self.assertIn('ObsMacro.expandSteps(steps)', macro_runner)
        self.assertIn('onObsCommandFinished', macro_runner)
        self.assertIn('step.type === "delay"', macro_runner)
        self.assertIn('obsCollectors.toggleObsSceneItem(', macro_runner)

        appearance = (ROOT / 'studio/StudioObsAppearance.qml').read_text(encoding='utf-8')
        self.assertNotIn('obsShowTitleSwitch', appearance)
        self.assertIn('obsImagePathInput', appearance)
        self.assertIn('obsImageBrowseButton', appearance)
        self.assertIn('obsImageClearButton', appearance)
        self.assertIn('/\\.(?:jpe?g|png)$/i', appearance)

        for js_path in ('widgets/ObsScene.js', 'widgets/ObsSource.js', 'widgets/ObsFilter.js', 'widgets/ObsMacro.js'):
            js_src = (ROOT / js_path).read_text(encoding='utf-8')
            self.assertIn('imagePath: v => normalizeImagePath(v)', js_src, js_path)
            self.assertIn('showTitle: v => typeof v === "boolean" ? v : undefined', js_src, js_path)
        for qml_path in ('widgets/ObsSceneWidget.qml', 'widgets/ObsSourceWidget.qml', 'widgets/ObsFilterWidget.qml', 'widgets/ObsMacroWidget.qml'):
            qml_src = (ROOT / qml_path).read_text(encoding='utf-8')
            self.assertIn('hasCustomImage', qml_src, qml_path)
            self.assertIn('visible: tile.showTitle', qml_src, qml_path)
            self.assertIn('readonly property bool obsDisconnected:', qml_src, qml_path)
            self.assertIn('Tokens.obsDisconnectedOpacity', qml_src, qml_path)
            self.assertIn('layer.enabled: tile.obsDisconnected', qml_src, qml_path)
            self.assertIn('saturation: -1.0', qml_src, qml_path)
            self.assertIn('ObsDisconnectedBadge {', qml_src, qml_path)

        self.assertIn('readonly property bool obsDisconnected: !preview && !obsConnected', widget)
        self.assertIn('Tokens.obsDisconnectedStatusOpacity', widget)
        self.assertIn('layer.enabled: obsDisconnected', widget)
        self.assertIn('saturation: -1.0', widget)
        self.assertIn('icons/obs/disconnected.svg', widget)

        disconnected_svg = ROOT / 'widgets/icons/obs/disconnected.svg'
        self.assertTrue(disconnected_svg.is_file())
        self.assertIn('<svg', disconnected_svg.read_text(encoding='utf-8'))

        disconnected_badge = (ROOT / 'widgets/ObsDisconnectedBadge.qml').read_text(encoding='utf-8')
        self.assertIn('objectName: "obsDisconnectedBadge"', disconnected_badge)
        self.assertIn('icons/obs/disconnected.svg', disconnected_badge)
        self.assertIn('saturation: -1.0', disconnected_badge)
        self.assertIn('enabled: false', disconnected_badge)
        self.assertNotIn('MouseArea', disconnected_badge)

        tokens_js = (ROOT / 'design/Tokens.js').read_text(encoding='utf-8')
        self.assertIn('var obsDisconnectedOpacity =', tokens_js)
        self.assertIn('var obsDisconnectedStatusOpacity =', tokens_js)
        for insp_path in ('studio/StudioObsSceneProperties.qml', 'studio/StudioObsSourceProperties.qml', 'studio/StudioObsMacroProperties.qml'):
            insp_src = (ROOT / insp_path).read_text(encoding='utf-8')
            self.assertIn('StudioObsAppearance {', insp_src, insp_path)

        store_src = (ROOT / 'core/DashboardStore.qml').read_text(encoding='utf-8')
        self.assertIn('function copyWidget(id)', store_src)
        self.assertIn('function copyWidgets(ids)', store_src)
        self.assertIn('function pasteWidget()', store_src)
        self.assertIn('function pasteWidgets()', store_src)
        self.assertIn('function toggleWidgetSelection(id)', store_src)
        self.assertIn('function selectWidgetRange(targetId)', store_src)
        self.assertIn('function setWidgetSelection(ids)', store_src)
        self.assertIn('function moveWidgetsGroup(origins, dx, dy, write)', store_src)
        self.assertIn('function alignWidgets(ids, edge)', store_src)
        self.assertIn('function removeWidgets(ids)', store_src)
        self.assertIn('L.extractWidgetData(preservedJson', store_src)
        self.assertIn('L.cloneWidgetData(preservedJson', store_src)

        props_src = (ROOT / 'studio/StudioWidgetProperties.qml').read_text(encoding='utf-8')
        self.assertIn('objectName: "multiSelectionInspector"', props_src)
        self.assertIn('objectName: "deleteWidgetButton"', props_src)
        self.assertIn('objectName: "widgetShowTitleSwitch"', props_src)

        catalog_src = (ROOT / 'studio/StudioCanvasCatalog.qml').read_text(encoding='utf-8')
        self.assertIn('objectName: "copyWidgetButton"', catalog_src)
        self.assertIn('objectName: "pasteWidgetButton"', catalog_src)
        self.assertIn('objectName: "studioCanvasMouse"', catalog_src)
        self.assertIn('objectName: "studioMarqueeRect"', catalog_src)
        self.assertIn('Qt.lighter(accentTint, 1.38)', catalog_src)
        self.assertIn('win.store.toggleWidgetSelection(hit.wid)', catalog_src)
        self.assertIn('win.store.selectWidgetRange(hit.wid)', catalog_src)
        for preset in ('{ms:500, label:"0,5 s"}', '{ms:2000, label:"2 s"}', '{ms:5000, label:"5 s"}', '{ms:7000, label:"7 s"}', '{ms:10000, label:"10 s"}'):
            self.assertIn(preset, obs_macro_js)

        win_src = (ROOT / 'studio/StudioWindow.qml').read_text(encoding='utf-8')
        self.assertIn('function copySelectedWidget()', win_src)
        self.assertIn('function pasteWidget()', win_src)
        self.assertIn('function clipboardKey(event)', win_src)
        self.assertIn('function nudgeKey(event)', win_src)
        self.assertIn('function requestSelectionDeletion()', win_src)

    def test_jpg_picker_validation(self):
        self.assertTrue(pick_image.valid_image_path('/home/user/icon.jpg'))
        self.assertTrue(pick_image.valid_image_path('/home/user/ICON.JPEG'))
        self.assertTrue(pick_image.valid_image_path('/home/user/badge.png'))
        self.assertTrue(pick_image.valid_image_path('/home/user/BADGE.PNG'))
        self.assertEqual(pick_image.normalize_image_path('file:///home/user/photo.png'), '/home/user/photo.png')
        for bad in ('', 'relative/a.jpg', '/home/user/a.gif', '/home/user/a.svg', '/home/user/a.webp', '/home/user/bad\n.png', 123):
            self.assertFalse(pick_image.valid_image_path(bad), bad)
        with tempfile.TemporaryDirectory() as tmp:
            state_path = Path(tmp) / 'image-picker.json'
            dir_a = Path(tmp) / 'icons-a'
            dir_b = Path(tmp) / 'icons-b'
            dir_a.mkdir()
            dir_b.mkdir()
            img_a = dir_a / 'cam.png'
            img_a.write_bytes(b'\x89PNG\r\n\x1a\n')
            bad_gif = dir_b / 'other.gif'
            bad_gif.write_bytes(b'GIF89a')

            self.assertEqual(pick_image.resolve_start_dir(str(dir_b), state_path=state_path), str(dir_b))
            seen_cmds = []

            def fake_runner(cmd):
                seen_cmds.append(cmd)
                return str(img_a)

            res = pick_image.pick_jpg(
                start_dir=str(dir_b),
                state_path=state_path,
                runner=fake_runner,
                which=lambda b: '/usr/bin/zenity' if b == 'zenity' else None,
            )
            self.assertTrue(res['ok'])
            self.assertEqual(res['path'], str(img_a))
            self.assertIn(f'--filename={dir_b}/', seen_cmds[0])
            # Last directory is remembered and prioritized on the next picker call.
            self.assertEqual(pick_image.load_last_dir(state_path=state_path), str(dir_a))
            self.assertEqual(pick_image.resolve_start_dir(str(dir_b), state_path=state_path), str(dir_a))

            seen_cmds.clear()
            res2 = pick_image.pick_jpg(
                start_dir=None,
                state_path=state_path,
                runner=lambda cmd: (seen_cmds.append(cmd) or ''),
                which=lambda b: '/usr/bin/kdialog' if b == 'kdialog' else None,
            )
            self.assertTrue(res2['cancelled'])
            self.assertIn(str(dir_a), seen_cmds[0])

            # Invalid extension still rejects file while keeping state safe.
            self.assertFalse(pick_image._finish(str(bad_gif), state_path=state_path)['ok'])
            self.assertEqual(pick_image.load_last_dir(state_path=state_path), str(dir_b))

        collectors = (ROOT / 'core/DashboardCollectors.qml').read_text(encoding='utf-8')
        self.assertFalse((BACKEND / 'obs_command.py').exists())
        self.assertIn('stdinEnabled: true', collectors)
        self.assertIn('obsProc.write(', collectors)
        self.assertIn('obs.current_scene === sceneName', collectors)
        self.assertIn('function setObsSceneItem(sceneName, sourceName, enabled)', collectors)
        self.assertIn('function toggleObsSceneItem(sceneName, sourceName)', collectors)
        self.assertIn('function setObsSourceFilter(sourceName, filterName, enabled)', collectors)
        self.assertIn('function toggleObsSourceFilter(sourceName, filterName)', collectors)
        self.assertIn('action: "set_scene_item"', collectors)
        self.assertIn('action: "toggle_scene_item"', collectors)
        self.assertIn('action: "set_source_filter"', collectors)
        self.assertIn('action: "toggle_source_filter"', collectors)

        host = (ROOT / 'widgets/WidgetHost.qml').read_text(encoding='utf-8')
        self.assertIn('host.kind==="stream_status"?streamStatusComp:', host)
        self.assertIn('host.kind==="obs_scene"?obsSceneComp:', host)
        self.assertIn('host.kind==="obs_scene_grid"?obsSceneGridComp:', host)
        self.assertIn('host.kind==="obs_source"?obsSourceComp:', host)
        self.assertIn('host.kind==="obs_source_show"', host)
        self.assertIn('host.kind==="obs_source_hide"', host)
        self.assertIn('host.kind==="obs_filter_toggle"?obsFilterComp:', host)
        self.assertIn('host.kind==="obs_macro"?obsMacroComp:', host)
        self.assertIn('obs:host.service.obs', host)
        self.assertIn('preferencesJson:host.obsScenePrefs', host)
        self.assertIn('preferencesJson:host.obsSceneGridPrefs', host)
        self.assertIn('preferencesJson:host.obsSourcePrefs', host)
        self.assertIn('preferencesJson:host.obsFilterPrefs', host)
        self.assertIn('preferencesJson:host.obsMacroPrefs', host)
        self.assertIn('host.service.switchObsScene(name)', host)
        self.assertIn('host.service.setObsSceneItem(scene, source, visible)', host)
        self.assertIn('host.service.setObsSourceFilter(source, filter, visible)', host)
        self.assertIn('host.service.toggleObsSourceFilter(source, filter)', host)
        self.assertIn('host.service.runObsMacro(wid, steps)', host)

        studio_catalog = (ROOT / 'studio/StudioCanvasCatalog.qml').read_text(encoding='utf-8')
        self.assertIn('block.kind === "stream_status"', studio_catalog)
        self.assertIn('block.kind === "obs_scene"', studio_catalog)
        self.assertIn('block.kind === "obs_scene_grid"', studio_catalog)
        self.assertIn('ObsSource.isSourceKind(block.kind)', studio_catalog)
        self.assertIn('ObsFilter.isFilterKind(block.kind)', studio_catalog)
        self.assertIn('block.kind === "obs_macro"', studio_catalog)
        self.assertIn('obs:win.service.obs', studio_catalog)
        self.assertIn('StreamStatusWidget {', studio_catalog)
        self.assertIn('ObsSceneWidget {', studio_catalog)
        self.assertIn('ObsSceneGridWidget {', studio_catalog)
        self.assertIn('ObsSourceWidget {', studio_catalog)
        self.assertIn('ObsFilterWidget {', studio_catalog)
        self.assertIn('ObsMacroWidget {', studio_catalog)
        self.assertIn('ObsSource.actionModeFor(block.kind)', studio_catalog)
        self.assertIn('"obs_macro"', studio_catalog)
        self.assertIn('preview:true', studio_catalog)
        self.assertIn('objectName: "catalogCategoryFilter"', studio_catalog)
        self.assertIn('objectName: "canvasCatalogSplit"', studio_catalog)
        self.assertIn('objectName: "catalogCollapseButton"', studio_catalog)
        self.assertIn('import "StudioCatalog.js" as CatalogLogic', studio_catalog)
        self.assertIn('canvasPanel.editorColors.selected', studio_catalog)
        self.assertIn('function brandIcon(kind)', studio_catalog)
        self.assertIn('function categoryIconInfo(group)', studio_catalog)
        self.assertIn('readonly property var railModel:', studio_catalog)
        studio_catalog_js = (ROOT / 'studio/StudioCatalog.js').read_text(encoding='utf-8')
        for brand in ('twitch', 'obs', 'archlinux', 'systemd'):
            svg = ROOT / 'studio/icons/brands' / f'{brand}.svg'
            self.assertTrue(svg.is_file(), svg)
            self.assertIn(f'icons/brands/{brand}.svg', studio_catalog_js)
        for cat in ('all', 'cpu', 'ram', 'gpu', 'storage', 'network', 'hardware', 'linux', 'monitoring', 'system', 'audio', 'streaming', 'media', 'utilities'):
            svg = ROOT / 'studio/icons/categories' / f'{cat}.svg'
            self.assertTrue(svg.is_file(), svg)
            self.assertIn(f'icons/categories/{cat}.svg', studio_catalog_js)

        combo = (ROOT / 'studio/StudioComboBox.qml').read_text(encoding='utf-8')
        self.assertIn('popupType: Popup.Item', combo)
        self.assertIn('StudioControlBackground', combo)
        self.assertIn('control.editorColors.selected', combo)
        for path in ('studio/MonitorProperties.qml', 'studio/StudioWidgetProperties.qml', 'studio/StudioFavoriteProperties.qml'):
            src = (ROOT / path).read_text(encoding='utf-8')
            self.assertIn('StudioComboBox', src, path)
            self.assertNotRegex(src, r'\bComboBox\s*\{', path)

        accounts = (ROOT / 'studio/AccountSettings.qml').read_text(encoding='utf-8')
        self.assertIn('property var obsAccount: null', accounts)
        self.assertIn('echoMode: TextInput.Password', accounts)
        self.assertIn('obsAutoReconnectSwitch', accounts)
        self.assertIn('obsReconnectAttemptsField', accounts)
        self.assertIn('obsReconnectButton', accounts)
        self.assertIn('panel.obsAccount.save(', accounts)
        self.assertIn('panel.obsAccount.testConnection()', accounts)

    def test_extended_obs_commands_ws_v5(self):
        def ok_resp(req_id, data=None):
            return {'op': 7, 'd': {'requestId': req_id, 'requestStatus': {'result': True}, 'responseData': data or {}}}

        commands = [
            ({'action': 'toggle_stream'}, [ok_resp('cmd-1')], 'ToggleStream'),
            ({'action': 'toggle_record'}, [ok_resp('cmd-2')], 'ToggleRecord'),
            ({'action': 'toggle_record_pause'}, [ok_resp('cmd-3')], 'ToggleRecordPause'),
            ({'action': 'toggle_replay_buffer'}, [ok_resp('cmd-4')], 'ToggleReplayBuffer'),
            ({'action': 'save_replay_buffer'}, [ok_resp('cmd-5')], 'SaveReplayBuffer'),
            ({'action': 'toggle_virtualcam'}, [ok_resp('cmd-6')], 'ToggleVirtualCam'),
            ({'action': 'trigger_transition'}, [ok_resp('cmd-7')], 'TriggerStudioModeTransition'),
            ({'action': 'toggle_studio_mode'}, [ok_resp('cmd-sm-8', {'studioModeEnabled': False}), ok_resp('cmd-8')], 'SetStudioModeEnabled'),
            ({'action': 'set_preview_scene', 'sceneName': 'Pause'}, [ok_resp('cmd-9')], 'SetCurrentPreviewScene'),
            ({'action': 'set_scene_collection', 'collectionName': 'Live'}, [ok_resp('cmd-10')], 'SetCurrentSceneCollection'),
            ({'action': 'set_profile', 'profileName': '1080p60'}, [ok_resp('cmd-11')], 'SetCurrentProfile'),
            ({'action': 'toggle_input_mute', 'inputName': 'Micro'}, [ok_resp('cmd-12', {'inputMuted': True})], 'ToggleInputMute'),
            ({'action': 'set_input_volume', 'inputName': 'Micro', 'mode': 'delta', 'volumeDb': -3}, [ok_resp('cmd-vol-13', {'inputVolumeDb': -6.0}), ok_resp('cmd-13')], 'SetInputVolume'),
            ({'action': 'media_action', 'inputName': 'Intro.mp4', 'mediaAction': 'RESTART'}, [ok_resp('cmd-14')], 'TriggerMediaInputAction'),
            ({'action': 'save_screenshot', 'sourceName': 'Main', 'filePath': '/tmp/obs-test.png'}, [ok_resp('cmd-15')], 'SaveSourceScreenshot'),
            ({'action': 'create_record_chapter', 'chapterName': 'Highlight'}, [ok_resp('cmd-16')], 'CreateRecordChapter'),
        ]
        for idx, (req, responses, expected_rpc) in enumerate(commands, start=1):
            sock = FakeWebSocket(responses)
            out = io.StringIO()
            with contextlib.redirect_stdout(out):
                changed = obs_stream._execute_command_on_socket(sock, req, idx, 'Main')
            self.assertTrue(changed, req['action'])
            emitted = json.loads(out.getvalue().strip())
            self.assertTrue(emitted['ok'], req['action'])
            self.assertEqual(sock.sent[-1]['d']['requestType'], expected_rpc)


if __name__ == '__main__':
    unittest.main()
