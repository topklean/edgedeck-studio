"""Offline regression tests for multi-account Twitch and account-affiliated favorites."""
import io
import json
import re
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'backend'))

import chat
import chat_auth as auth
import chat_send
import collector
import favorite_profiles as profiles
import favorites as fav
import followed_channels as followed
import native_favorites as native
import twitch_account as account
import twitch_transport as transport


class MultiAccountBackendTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = Path(tmp.name)
        self.token_path = self.dir / 'chat-token.json'
        self.fav_path = self.dir / 'favorites.json'
        self.cfg = {'client_id': 'client', 'client_secret': 'secret-private', 'channel': 'alice'}
        cfg_file = self.dir / 'twitch.json'
        cfg_file.write_text(json.dumps(self.cfg), encoding='utf-8')
        cfg_file.chmod(0o600)
        for mod, attr, val in [
            (auth, 'TOKEN_FILE', self.token_path),
            (auth, 'config', lambda: self.cfg),
            (fav, 'CONFIG', self.fav_path),
            (native, 'CONFIG', self.fav_path),
            (profiles, 'CONFIG', self.fav_path),
            (transport, 'CONFIG', cfg_file),
            (transport, 'ACCOUNTS_FILE', self.dir / 'twitch-accounts.json'),
            (collector, 'CONFIG', cfg_file),
        ]:
            p = patch.object(mod, attr, val)
            p.start()
            self.addCleanup(p.stop)

    def _info(self, uid, login, scopes=None):
        return {
            'user_id': uid,
            'login': login,
            'client_id': self.cfg['client_id'],
            'expires_in': 3600,
            'scopes': scopes if scopes is not None else [auth.SCOPE, auth.WRITE_SCOPE, auth.FOLLOWS_SCOPE],
        }

    def test_add_second_account_preserves_legacy_and_isolates_favorites(self):
        # Existing legacy install: 1 token + 1 favorites.json
        tok1 = {'access_token': 'tok-alice', 'refresh_token': 'ref-alice'}
        tok2 = {'access_token': 'tok-bob', 'refresh_token': 'ref-bob'}
        auth.save_token(tok1, self.cfg)
        fav.transact(self.fav_path, 'add', 'legacy_streamer')
        legacy_bytes = self.fav_path.read_bytes()

        device = {'user_code': 'WXYZ1234', 'device_code': 'dev-secret', 'interval': 5, 'expires_in': 600}

        def fake_validate(tok, cfg):
            if tok['access_token'] == 'tok-alice':
                return self._info('111', 'alice')
            if tok['access_token'] == 'tok-bob':
                return self._info('222', 'bob')
            raise auth.AuthRequired('bad')

        with patch.object(auth, 'http', side_effect=[device, tok2]), \
                patch.object(auth, 'validate', side_effect=fake_validate), \
                patch.object(auth.time, 'sleep'), \
                patch.object(account, 'emit'):
            res = account.change('add')

        self.assertEqual([a['user_id'] for a in res['accounts']], ['111', '222'])
        self.assertEqual([a['login'] for a in res['accounts']], ['alice', 'bob'])
        self.assertEqual((self.dir / 'twitch-accounts.json').stat().st_mode & 0o777, 0o600)
        self.assertNotIn('secret-private', json.dumps(res))
        self.assertNotIn('tok-alice', json.dumps(res))
        self.assertNotIn('tok-bob', json.dumps(res))

        # Account 111 (legacy owner) inherits favorites.json non-destructively.
        state1 = native.state('load', account_id='111')
        self.assertEqual(state1['channels'], ['legacy_streamer'])
        self.assertEqual(self.fav_path.read_bytes(), legacy_bytes)

        # Account 222 starts with an empty favorites list.
        state2 = native.state('load', account_id='222')
        self.assertEqual(state2['channels'], [])

        # Mutations on account 222 never affect account 111.
        native.state('add', 'bob_fav', account_id='222')
        self.assertEqual(native.state('load', account_id='222')['channels'], ['bob_fav'])
        self.assertEqual(native.state('load', account_id='111')['channels'], ['legacy_streamer'])

        # Disconnect account 111 leaves account 222 intact and keeps favorites-111.json on disk.
        with patch.object(auth, 'validate', side_effect=fake_validate):
            after = account.change('disconnect', '111')
        self.assertEqual([a['user_id'] for a in after['accounts']], ['222'])
        self.assertTrue((self.dir / 'favorites-111.json').exists())

        # Disconnect last account removes legacy token too.
        with patch.object(auth, 'validate', side_effect=fake_validate):
            empty = account.change('disconnect', '222')
        self.assertEqual(empty['accounts'], [])
        self.assertFalse(self.token_path.exists())

    def test_favorites_path_rejects_traversal(self):
        for bad in ('../etc', 'abc', '12/34', '12 34', '-1'):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                fav.favorites_path(bad, self.fav_path)

    def test_followed_import_and_chat_send_use_selected_account_token(self):
        auth.save_account_token('111', 'alice', {'access_token': 'tok-a', 'refresh_token': 'ref-a'}, self.cfg)
        auth.save_account_token('222', 'bob', {'access_token': 'tok-b', 'refresh_token': 'ref-b'}, self.cfg)

        def fake_validate(tok, cfg):
            if tok['access_token'] == 'tok-a':
                return self._info('111', 'alice')
            if tok['access_token'] == 'tok-b':
                return self._info('222', 'bob')
            raise auth.AuthRequired('unknown')

        with patch.object(auth, 'validate', side_effect=fake_validate):
            # Import follows for account 222 via native_favorites CLI
            followed_page = {'data': [{'broadcaster_id': '999', 'broadcaster_login': 'streamer_b'}], 'pagination': {}}
            out = io.StringIO()
            with patch.object(auth, 'http', return_value=followed_page), redirect_stdout(out):
                rc = native.main(['--account', '222', 'import', '222'])
            self.assertEqual(rc, 0)
            payload = json.loads(out.getvalue())
            self.assertTrue(payload['ok'])
            self.assertEqual(payload['channels'], ['streamer_b'])
            self.assertEqual(native.state('load', account_id='111')['channels'], [])

            # chat_send uses account 222's token when expected_user_id is 222
            with patch.object(chat_send, 'http', side_effect=[
                {'data': [{'id': '777'}]},
                {'data': [{'is_sent': True}]},
            ]) as http_mock:
                res = chat_send.send({'channel': 'streamer_b', 'message': 'salut', 'expected_user_id': '222'})
            self.assertTrue(res['ok'])
            self.assertEqual(http_mock.call_args_list[0].kwargs['headers']['Authorization'], 'Bearer tok-b')
            self.assertEqual(http_mock.call_args_list[1].kwargs['body']['sender_id'], '222')

    def test_favorite_profiles_resolves_ids_in_account_file_only(self):
        native.state('add', 'alpha', account_id='111')
        native.state('add', 'alpha', account_id='222')
        out = io.StringIO()
        with patch.object(profiles, 'load_config', return_value=self.cfg), \
                patch.object(profiles, 'request', side_effect=[
                    {'access_token': 'app-tok'},
                    {'data': [{'login': 'alpha', 'id': '555', 'display_name': 'Alpha', 'profile_image_url': ''}]},
                    {'data': []},
                ]), redirect_stdout(out):
            rc = profiles.main(['--account', '222', 'alpha'])
        self.assertEqual(rc, 0)
        rows_222 = fav.read_model(fav.favorites_path('222', self.fav_path))['favorites']
        rows_111 = fav.read_model(fav.favorites_path('111', self.fav_path))['favorites']
        self.assertEqual(rows_222[0]['id'], '555')
        self.assertIsNone(rows_111[0]['id'])

    def test_collector_batches_multi_account_channels(self):
        auth.save_account_token('111', 'alice', {'access_token': 'tok-a', 'refresh_token': 'ref-a'}, self.cfg)
        auth.save_account_token('222', 'bob', {'access_token': 'tok-b', 'refresh_token': 'ref-b'}, self.cfg)
        responses = [
            {'access_token': 'app-tok', 'expires_in': 1000},
            {'client_id': 'client'},
            {'data': [
                {'id': 's1', 'user_login': 'bob', 'user_name': 'Bob', 'title': 'Live Bob', 'game_name': 'Code', 'started_at': '2026-01-01T00:00:00Z', 'viewer_count': 77}
            ]},
        ]
        with patch.object(collector, 'load_config', return_value=self.cfg), \
                patch.object(collector, 'request', side_effect=responses), \
                patch.object(collector, 'emit') as emit, \
                patch.object(collector.time, 'sleep', side_effect=KeyboardInterrupt):
            with self.assertRaises(KeyboardInterrupt):
                collector.twitch_loop()
        emitted = emit.call_args.args[0]
        self.assertEqual(emitted['status'], 'offline')
        self.assertIn('by_channel', emitted)
        self.assertEqual(emitted['by_channel']['alice']['status'], 'offline')
        self.assertEqual(emitted['by_channel']['bob']['status'], 'live')
        self.assertEqual(emitted['by_channel']['bob']['viewers'], 77)

    def test_chat_cli_rejects_invalid_account_id(self):
        out = io.StringIO()
        with patch.dict('os.environ', {'EDGE_LANG': 'fr'}), patch.object(sys, 'argv', ['chat.py', '--account', '../bad']), redirect_stdout(out):
            rc = chat.main()
        self.assertEqual(rc, 1)
        self.assertIn('invalide', out.getvalue().lower())


class MultiAccountQmlWiringTests(unittest.TestCase):
    def test_studio_and_core_multi_account_contracts(self):
        options = (ROOT / 'core/LayoutOptions.js').read_text(encoding='utf-8')
        self.assertIn('function isTwitchWidget(kind)', options)
        for kind in ('favorites', 'twitch_favorites', 'twitch', 'chat', 'viewers', 'peak', 'average', 'duration', 'streamtitle'):
            self.assertIn(f"'{kind}'", options)
        self.assertIn('function twitchAccountId(value)', options)

        props = (ROOT / 'studio/StudioWidgetProperties.qml').read_text(encoding='utf-8')
        self.assertIn('StudioTwitchAccountProperties { win: propertiesPanel.win; visible: !!win.selected && LayoutLogic.isTwitchWidget(win.selected.kind) }', props)

        selector = (ROOT / 'studio/StudioTwitchAccountProperties.qml').read_text(encoding='utf-8')
        self.assertIn('StudioFold {', selector)
        self.assertIn('objectName: "twitchAccountSelector"', selector)
        self.assertIn('accounts.length === 1', selector)
        self.assertIn('win.store.setOption(panel.win.selected.wid, "twitchAccountId", chosen.id)', selector)

        pages = (ROOT / 'studio/StudioPages.qml').read_text(encoding='utf-8')
        fav_props = (ROOT / 'studio/StudioFavoriteProperties.qml').read_text(encoding='utf-8')
        accounts = (ROOT / 'studio/AccountSettings.qml').read_text(encoding='utf-8')
        win = (ROOT / 'studio/StudioWindow.qml').read_text(encoding='utf-8')
        canvas = (ROOT / 'studio/StudioCanvasCatalog.qml').read_text(encoding='utf-8')

        self.assertNotIn('openFavoriteManager', pages)
        self.assertNotIn('openFavoriteManager', fav_props)
        self.assertIn('signal manageFavoritesRequested(string accountId)', accounts)
        self.assertIn('objectName: "manageFavoritesButton-" + accountCard.modelData.user_id', accounts)
        self.assertIn('objectName: "twitchAddAccountButton"', accounts)
        self.assertIn('onManageFavoritesRequested: accountId => win.openFavoriteManager(accountId)', win)
        self.assertIn('win.service.twitchFavorites.forAccount(accountId)', win)
        self.assertIn('win.store.setOption(win.store.selectedWidget, "twitchAccountId"', canvas)

        # Qt 6.12.1 regression guard: never assign read-only implicitWidth/implicitHeight on Text.
        for qml_path in (ROOT / 'studio/StudioTwitchAccountProperties.qml', ROOT / 'studio/AccountSettings.qml'):
            src = qml_path.read_text(encoding='utf-8')
            for match in re.finditer(r'\bText\s*\{([^}]*)\}', src):
                self.assertNotRegex(match.group(1), r'\bimplicit(?:Width|Height)\s*:', qml_path.name)
            for match in re.finditer(r'font\.pixelSize:\s*([0-9]+\.[0-9]+)', src):
                self.fail(f'Non-integer font.pixelSize {match.group(1)} in {qml_path.name}')


if __name__ == '__main__':
    unittest.main()
