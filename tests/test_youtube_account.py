#!/usr/bin/env python3
"""Unit tests for backend/youtube_auth.py and backend/youtube_account.py."""
from __future__ import annotations

import json
import os
import stat
import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'backend'))

import youtube_account  # noqa: E402
import youtube_auth  # noqa: E402


class TestYouTubeAccount(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.base = Path(self._tmp.name)
        self.profile_a = self.base / 'profiles' / 'principal' / 'accounts'
        self.profile_b = self.base / 'profiles' / 'streaming' / 'accounts'
        self.profile_a.mkdir(parents=True, mode=0o700)
        self.profile_b.mkdir(parents=True, mode=0o700)
        youtube_auth.CONFIG_DIR_OVERRIDE = self.profile_a

    def tearDown(self):
        youtube_auth.CONFIG_DIR_OVERRIDE = None
        youtube_auth.GLOBAL_APP_CONFIG_OVERRIDE = None
        self._tmp.cleanup()

    def test_save_config_mode_600_and_never_leaks_secret(self):
        res = youtube_account.save_config_from_payload({
            'client_id': '1234567890-abcdef.apps.googleusercontent.com',
            'client_secret': 'GOCSPX-super-secret-value',
            'keep_secret': False,
        })
        self.assertTrue(res['configured'])
        self.assertTrue(res['has_secret'])
        self.assertFalse(res['connected'])
        dumped = json.dumps(res)
        self.assertNotIn('GOCSPX-super-secret-value', dumped)
        mode = stat.S_IMODE(youtube_auth.app_config_file().stat().st_mode)
        self.assertEqual(mode, 0o600)

        # keep_secret=True preserves existing secret when empty
        youtube_account.save_config_from_payload({
            'client_id': '9876543210-zyxwv.apps.googleusercontent.com',
            'client_secret': '',
            'keep_secret': True,
        })
        cfg = youtube_auth.load_app_config()
        self.assertEqual(cfg['client_id'], '9876543210-zyxwv.apps.googleusercontent.com')
        self.assertEqual(cfg['client_secret'], 'GOCSPX-super-secret-value')

    def test_profile_isolation(self):
        youtube_account.save_config_from_payload({
            'client_id': '11111111-profA.apps.googleusercontent.com',
            'client_secret': 'secretA',
        })
        youtube_auth.CONFIG_DIR_OVERRIDE = self.profile_b
        res_b = youtube_account.inspect()
        self.assertFalse(res_b['configured'])
        self.assertEqual(res_b['accounts'], [])

        youtube_auth.CONFIG_DIR_OVERRIDE = self.profile_a
        res_a = youtube_account.inspect()
        self.assertTrue(res_a['configured'])

    def test_rejects_world_readable_app_config(self):
        youtube_auth.save_app_config('11111111-profA.apps.googleusercontent.com', 'secretA')
        os.chmod(youtube_auth.app_config_file(), 0o644)
        res = youtube_account.inspect()
        self.assertFalse(res['configured'])

    def test_multi_account_inspect_refresh_and_disconnect(self):
        cfg = youtube_auth.save_app_config('11111111-profA.apps.googleusercontent.com', 'secretA')
        youtube_auth.save_account_token(
            'UC_channel_one_1234',
            'Channel One',
            '@channelone',
            {
                'access_token': 'tok-1',
                'refresh_token': 'ref-1',
                'expires_in': 3600,
                'scope': f'{youtube_auth.SCOPE_READ} {youtube_auth.SCOPE_WRITE}',
            },
            cfg,
        )
        youtube_auth.save_account_token(
            'UC_channel_two_5678',
            'Channel Two',
            '@channeltwo',
            {
                'access_token': 'tok-2-expired',
                'refresh_token': 'ref-2',
                'expires_at': time.time() - 10,
                'scopes': [youtube_auth.SCOPE_READ],
            },
            cfg,
        )

        def fake_http(url, data=None, headers=None, timeout=15):
            if url == youtube_auth.TOKEN_ENDPOINT:
                self.assertEqual(data['refresh_token'], 'ref-2')
                return {'access_token': 'tok-2-fresh', 'expires_in': 3600}
            auth_h = (headers or {}).get('Authorization', '')
            if auth_h == 'Bearer tok-1':
                return {'items': [{'id': 'UC_channel_one_1234', 'snippet': {'title': 'Channel One', 'customUrl': '@channelone'}}]}
            if auth_h == 'Bearer tok-2-fresh':
                return {'items': [{'id': 'UC_channel_two_5678', 'snippet': {'title': 'Channel Two', 'customUrl': 'channeltwo'}}]}
            raise AssertionError(f'Unexpected request: {url} {auth_h}')

        with mock.patch.object(youtube_auth, 'http_json', side_effect=fake_http):
            res = youtube_account.inspect()
            self.assertTrue(res['connected'])
            self.assertEqual(len(res['accounts']), 2)
            self.assertTrue(res['accounts'][0]['write'])
            self.assertTrue(res['accounts'][0]['read'])
            self.assertFalse(res['accounts'][1]['write'])
            self.assertTrue(res['accounts'][1]['read'])
            self.assertEqual(res['accounts'][1]['handle'], '@channeltwo')
            dumped = json.dumps(res)
            self.assertNotIn('tok-1', dumped)
            self.assertNotIn('ref-1', dumped)
            self.assertNotIn('tok-2-fresh', dumped)

            # Disconnect first channel only
            after = youtube_account.change('disconnect', 'UC_channel_one_1234')
            self.assertEqual(len(after['accounts']), 1)
            self.assertEqual(after['accounts'][0]['channel_id'], 'UC_channel_two_5678')

            # Disconnect second channel removes accounts file
            empty = youtube_account.change('disconnect', 'UC_channel_two_5678')
            self.assertEqual(empty['accounts'], [])
            self.assertFalse(youtube_auth.accounts_file().exists())

    def test_device_flow_fallback_scope_and_auth_method_persistence(self):
        res = youtube_account.save_config_from_payload({
            'client_id': '1234567890-tvclient.apps.googleusercontent.com',
            'client_secret': 'GOCSPX-tv-secret',
            'auth_method': 'device',
        })
        self.assertEqual(res['auth_method'], 'device')

        # Switching method without re-typing client_id preserves existing client_id & secret
        res2 = youtube_account.save_config_from_payload({
            'client_id': '',
            'client_secret': '',
            'keep_client_id': True,
            'keep_secret': True,
            'auth_method': 'browser',
        })
        self.assertEqual(res2['auth_method'], 'browser')
        self.assertTrue(res2['has_secret'])
        cfg = youtube_auth.load_app_config()
        self.assertEqual(cfg['client_id'], '1234567890-tvclient.apps.googleusercontent.com')
        self.assertEqual(cfg['client_secret'], 'GOCSPX-tv-secret')

        # Test authorize_device with authorization_pending -> success
        events = []
        poll_calls = {'n': 0}

        def fake_device_http(url, data=None, headers=None, timeout=15):
            if url == youtube_auth.DEVICE_CODE_ENDPOINT:
                return {
                    'device_code': 'dev-code-xyz',
                    'user_code': 'ABCD-EFGH',
                    'verification_url': 'https://www.google.com/device',
                    'interval': 1,
                    'expires_in': 120,
                }
            if url == youtube_auth.TOKEN_ENDPOINT:
                poll_calls['n'] += 1
                if poll_calls['n'] == 1:
                    import io
                    import urllib.error
                    raise urllib.error.HTTPError(
                        url, 428, 'Precondition Required', {},
                        io.BytesIO(b'{"error":"authorization_pending"}'),
                    )
                return {
                    'access_token': 'dev-tok-1',
                    'refresh_token': 'dev-ref-1',
                    'expires_in': 3600,
                    'scope': youtube_auth.SCOPE_READ,
                }
            if url == youtube_auth.CHANNELS_ENDPOINT:
                return {'items': [{'id': 'UC_device_chan_99', 'snippet': {'title': 'TV Channel', 'customUrl': '@tvchan'}}]}
            raise AssertionError(f'Unexpected URL: {url}')

        with mock.patch.object(youtube_auth, 'http_json', side_effect=fake_device_http):
            tok, info = youtube_auth.authorize_device(cfg, report=events.append, timeout=30, sleep_fn=lambda _: None)
            self.assertEqual(tok['access_token'], 'dev-tok-1')
            self.assertEqual(info['channel_id'], 'UC_device_chan_99')
            self.assertEqual(info['handle'], '@tvchan')
            self.assertEqual(events, [{'type': 'device', 'code': 'ABCD-EFGH', 'url': 'https://www.google.com/device'}])

    def test_import_google_client_json_shared_globally_with_isolated_accounts(self):
        global_app = self.base / 'youtube-app.json'
        youtube_auth.GLOBAL_APP_CONFIG_OVERRIDE = global_app

        src = self.base / 'client_secret_google.json'
        src.write_text(json.dumps({
            'installed': {
                'client_id': '55555555-imported.apps.googleusercontent.com',
                'client_secret': 'GOCSPX-imported-secret',
                'auth_uri': 'https://accounts.google.com/o/oauth2/auth',
            }
        }), encoding='utf-8')

        res = youtube_account.import_config_from_payload({'path': str(src), 'auth_method': 'browser'})
        self.assertTrue(res['configured'])
        self.assertTrue(res['has_secret'])
        self.assertNotIn('GOCSPX-imported-secret', json.dumps(res))
        self.assertEqual(stat.S_IMODE(global_app.stat().st_mode), 0o600)

        # Save a connected account in profile A
        cfg = youtube_auth.load_app_config()
        youtube_auth.save_account_token(
            'UC_profile_a_only',
            'Profile A Channel',
            '@profa',
            {'access_token': 'tok-a', 'refresh_token': 'ref-a', 'expires_in': 3600},
            cfg,
        )

        # Switch to profile B: app config is shared (configured=True), but accounts are strictly isolated (empty)!
        youtube_auth.CONFIG_DIR_OVERRIDE = self.profile_b
        res_b = youtube_account.inspect()
        self.assertTrue(res_b['configured'])
        self.assertEqual(res_b['accounts'], [])


if __name__ == '__main__':
    unittest.main()
