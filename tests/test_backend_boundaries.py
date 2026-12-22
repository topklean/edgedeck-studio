"""Offline regression tests for backend extraction and unchanged CLI contracts."""
import contextlib
import fcntl
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
from urllib.error import HTTPError

BACKEND = Path(__file__).resolve().parents[1] / 'backend'
sys.path.insert(0, str(BACKEND))
import backend_protocol
import chat_auth
import twitch_transport as transport


class BackendBoundaryTests(unittest.TestCase):
    def test_imports_do_not_load_unrelated_workers(self):
        for module, forbidden in {
            'chat_auth': ('chat', 'collector', 'chat_icons', 'twitch_account'),
            'chat': ('collector', 'twitch_account'),
            'twitch_account': ('chat', 'collector', 'chat_icons'),
            'chat_send': ('chat', 'collector', 'chat_icons', 'twitch_account'),
            'followed_channels': ('chat', 'collector', 'chat_icons', 'twitch_account'),
            'favorite_profiles': ('collector', 'chat', 'chat_auth'),
            'configure_twitch': ('collector', 'chat', 'chat_auth'),
            'obs_config': ('collector', 'chat', 'chat_auth', 'twitch_account'),
            'obs_stream': ('collector', 'chat', 'chat_auth', 'twitch_account'),
            'obs_command': ('collector', 'chat', 'chat_auth', 'twitch_account'),
        }.items():
            with self.subTest(module=module), tempfile.TemporaryDirectory() as tmp:
                code = ('import sys, importlib; sys.path.insert(0, sys.argv[1]); '
                        'importlib.import_module(sys.argv[2]); '
                        'assert not set(sys.argv[3:]).intersection(sys.modules)')
                env = dict(os.environ, XDG_CONFIG_HOME=tmp, PYTHONDONTWRITEBYTECODE='1')
                proc = subprocess.run([sys.executable, '-B', '-c', code, str(BACKEND), module, *forbidden],
                                      cwd=tmp, env=env, capture_output=True, text=True, timeout=10)
                self.assertEqual(proc.returncode, 0, proc.stderr)
                self.assertEqual(proc.stdout, '')
                self.assertEqual(list(Path(tmp).iterdir()), [])

    def test_public_json_lines(self):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            backend_protocol.emit({'body': 'Salut 👍', 'value': 1})
            with self.assertRaises(ValueError):
                backend_protocol.emit({'value': float('nan')})
        self.assertEqual(out.getvalue(), '{"body": "Salut 👍", "value": 1}\n')

    def test_protocol_rejects_nonfinite_without_partial_line(self):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            for value in (float('inf'), float('-inf'), float('nan')):
                with self.assertRaises(ValueError):
                    backend_protocol.emit({'nested': [value]})
            self.assertEqual(out.getvalue(), '')
            backend_protocol.emit({'status': 'error', 'message': 'Indisponible'})
        self.assertEqual(json.loads(out.getvalue())['status'], 'error')
        self.assertEqual(len(out.getvalue().splitlines()), 1)

    def test_transport_preserves_request_conventions(self):
        url = 'https://example.invalid/'
        cases = [
            (transport.request, {'headers': {'Client-Id': 'fixture'}, 'form': {'a': 'x y'}}, b'a=x+y', None, 10),
            (transport.request, {}, None, None, 10),
            (transport.http, {'headers': {'Client-Id': 'fixture'}, 'form': {'a': 'x y'}}, b'a=x+y', 'application/x-www-form-urlencoded', 8),
            (transport.http, {'body': {'message': 'Salut 👍'}, 'timeout': 3}, json.dumps({'message': 'Salut 👍'}).encode(), 'application/json', 3),
            (transport.http, {}, None, None, 8),
        ]
        for fn, kwargs, data, content_type, timeout in cases:
            with self.subTest(fn=fn.__name__, kwargs=kwargs):
                response = io.BytesIO(b'{"data": []}')
                with patch.object(transport.urllib.request, 'urlopen', return_value=response) as open_url:
                    self.assertEqual(fn(url, **kwargs), {'data': []})
                req = open_url.call_args.args[0]
                self.assertEqual(req.full_url, url)
                self.assertEqual(req.data, data)
                self.assertEqual(req.get_method(), 'POST' if data is not None else 'GET')
                self.assertEqual(req.get_header('Content-type'), content_type)
                self.assertEqual(req.get_header('Client-id'), kwargs.get('headers', {}).get('Client-Id'))
                self.assertEqual(open_url.call_args.kwargs['timeout'], timeout)
                self.assertTrue(response.closed)

    def test_http_error_is_owned_by_caller(self):
        for fn in (transport.http, transport.request):
            error = HTTPError('https://example.invalid/', 429, 'fixture', {}, io.BytesIO(b'{}'))
            with patch.object(transport.urllib.request, 'urlopen', side_effect=error):
                with self.assertRaises(HTTPError) as raised:
                    fn('https://example.invalid/')
                self.assertIs(raised.exception, error)
                self.assertFalse(error.fp.closed)
            error.close()
            self.assertTrue(error.fp.closed)

    def test_shared_auth_identity_and_config(self):
        import chat
        import chat_send
        import collector
        import twitch_account
        import favorite_profiles
        self.assertIs(chat.AuthRequired, chat_auth.AuthRequired)
        self.assertIs(chat_send.AuthRequired, chat_auth.AuthRequired)
        self.assertIs(chat.token_info, chat_auth.token_info)
        self.assertIs(chat_send.token_info, chat_auth.token_info)
        self.assertIs(twitch_account.auth, chat_auth)
        self.assertIs(twitch_account.account_lock, chat_auth.account_lock)
        self.assertIs(chat_send.account_lock, chat_auth.account_lock)
        self.assertIs(collector.request, transport.request)
        self.assertIs(favorite_profiles.request, transport.request)
        self.assertIs(chat.http, transport.http)
        self.assertIs(chat_send.http, transport.http)
        self.assertIs(chat.emit, backend_protocol.emit)
        self.assertEqual(chat_auth.TOKEN_FILE, transport.CONFIG.with_name('chat-token.json'))
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'twitch.json'
            self.assertIsNone(transport.load_config(path))
            cfg = {'channel': 'fixture', 'client_id': 'fixture', 'client_secret': 'fixture'}
            path.write_text(json.dumps(cfg)); path.chmod(0o644)
            with self.assertRaises(PermissionError): transport.load_config(path)
            path.chmod(0o600)
            self.assertEqual(transport.load_config(path), cfg)

    def test_refresh_lock_is_held_and_released(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'chat-token.json'
            lock_path = path.with_suffix('.refresh.lock')
            def check(cfg, force):
                with lock_path.open('r+') as other:
                    with self.assertRaises(BlockingIOError):
                        fcntl.flock(other, fcntl.LOCK_EX | fcntl.LOCK_NB)
                return 'fixture-token', 'fixture-info'
            with patch.object(chat_auth, 'TOKEN_FILE', path), patch.object(chat_auth, '_token_info', side_effect=check):
                self.assertEqual(chat_auth.token_info({}, True), ('fixture-token', 'fixture-info'))
                self.assertEqual(lock_path.stat().st_mode & 0o777, 0o600)
            with lock_path.open('r+') as other:
                fcntl.flock(other, fcntl.LOCK_EX | fcntl.LOCK_NB)

    def test_refresh_rotates_existing_private_token(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'chat-token.json'
            cfg = {'client_id': 'fixture-client', 'client_secret': 'fixture-secret'}
            previous = {'access_token': 'fixture-old', 'refresh_token': 'fixture-refresh'}
            new = {'access_token': 'fixture-new', 'refresh_token': 'fixture-rotated'}
            info = {'client_id': cfg['client_id'], 'expires_in': 1000, 'user_id': '1', 'scopes': [chat_auth.SCOPE]}
            with patch.object(chat_auth, 'TOKEN_FILE', path):
                chat_auth.save_token(previous, cfg)
                with patch.object(chat_auth, 'http', side_effect=[dict(info, expires_in=30), new, info]) as http:
                    token, result = chat_auth.token_info(cfg)
                self.assertEqual(result, info)
                self.assertEqual(token, dict(new, client_id=cfg['client_id']))
                self.assertEqual(json.loads(path.read_text()), token)
                self.assertEqual(path.stat().st_mode & 0o777, 0o600)
                self.assertEqual(http.call_args_list[1].kwargs['form']['refresh_token'], previous['refresh_token'])
                with patch.object(chat_auth, 'http', return_value=info) as http:
                    self.assertEqual(chat_auth.token_info(cfg), (token, info))
                    http.assert_called_once()

    def test_cli_contracts_from_another_working_directory(self):
        cases = [
            ('collector.py', ['invalid'], '', 1, None),
            ('chat.py', ['invalid'], '', 2, None),
            ('twitch_account.py', ['invalid'], '', 2, {'type': 'error', 'message': 'Commande compte invalide.'}),
            ('twitch_account.py', ['status'], '', 0, {'type': 'account', 'configured': False, 'connected': False, 'has_token': False, 'login': '', 'user_id': '', 'read': False, 'write': False, 'follows': False, 'message': 'Application Twitch à configurer : python3 backend/configure_twitch.py'}),
            ('chat_send.py', [], '{}\n', 0, {'ok': False, 'message': 'Requête invalide.'}),
            ('favorite_profiles.py', [], '', 0, {'ok': True, 'profiles': {}}),
            ('obs_config.py', ['invalid'], '', 2, {'type': 'error', 'message': 'Commande OBS invalide.'}),
            ('obs_config.py', ['status'], '', 0, {'type': 'obs_config', 'configured': False, 'host': '127.0.0.1', 'port': 4455, 'has_password': False, 'message': 'OBS WebSocket non configuré (par défaut 127.0.0.1:4455).'}),
            ('obs_stream.py', ['invalid'], '', 1, None),
            ('obs_command.py', ['invalid'], '', 1, None),
            ('obs_command.py', [], '{}\n', 0, {'ok': False, 'message': 'Action OBS inconnue.'}),
        ]
        for script, args, stdin, rc, expected in cases:
            with self.subTest(script=script, args=args), tempfile.TemporaryDirectory() as tmp:
                env = dict(os.environ, XDG_CONFIG_HOME=tmp, PYTHONDONTWRITEBYTECODE='1')
                proc = subprocess.run([sys.executable, '-B', str(BACKEND / script), *args], input=stdin,
                                      cwd=tmp, env=env, capture_output=True, text=True, timeout=10)
                self.assertEqual(proc.returncode, rc, proc.stderr)
                if expected is not None:
                    self.assertEqual(json.loads(proc.stdout), expected)
                    self.assertEqual(proc.stderr, '')
                else:
                    self.assertEqual(proc.stdout, '')
                    self.assertIn('Usage:', proc.stderr)
                self.assertEqual(list(Path(tmp).iterdir()), [])


if __name__ == '__main__':
    unittest.main()
