"""Import uses the existing user identity, all pages, and a single local commit."""
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import parse_qs, urlsplit
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'backend'))
import chat_auth as auth
import followed_channels as follows
import favorites as f
import native_favorites as native
import favorite_profiles as profiles

CFG = {'client_id': 'fixture', 'client_secret': 'private', 'channel': 'example'}
TOKEN = {'access_token': 'fixture-token'}
INFO = {'user_id': '42', 'scopes': [auth.SCOPE, auth.WRITE_SCOPE, auth.FOLLOWS_SCOPE]}


def row(uid, login):
    return {'broadcaster_id': str(uid), 'broadcaster_login': login}


def page(rows, cursor=None):
    return {'data': rows, 'pagination': {'cursor': cursor} if cursor else {}}


class ImportTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.path = Path(temp.name) / 'favorites.json'
        for name, value in [('TOKEN_FILE', self.path.with_name('chat-token.json')), ('config', CFG), ('token_info', (TOKEN, INFO))]:
            mock = patch.object(auth, name, value) if name == 'TOKEN_FILE' else patch.object(auth, name, return_value=value)
            mock.start(); self.addCleanup(mock.stop)

    def run_import(self, pages):
        with patch.object(auth, 'http', side_effect=pages) as http:
            result = follows.import_followed(self.path, '42')
        return result, http

    def test_pagination_dedup_more_than_100(self):
        first = [row(i, 'user'+str(i)) for i in range(1, 101)]
        result, http = self.run_import([page(first, 'a+/='), page([first[-1], row(101, 'user101')])])
        self.assertEqual(len(result['channels']), 101)
        self.assertEqual(result['selected'], '')
        self.assertEqual(http.call_count, 2)
        self.assertEqual(parse_qs(urlsplit(http.call_args.args[0]).query), {'user_id':['42'], 'first':['100'], 'after':['a+/=']})
        self.assertEqual(http.call_args.kwargs['headers']['Authorization'], 'Bearer fixture-token')
        before = self.path.read_bytes()
        self.run_import([page(first, 'again'), page([row(101, 'user101')])])
        self.assertEqual(self.path.read_bytes(), before)
        self.assertEqual(f.transact(self.path, 'add', 'manual')['selected'], 'manual')

    def test_preserve_groups_order_and_unfollowed(self):
        for login in ('local', 'old', 'unresolved'):
            f.transact(self.path, 'add', login)
        f.transact(self.path, 'resolve_ids', {'old':'1'})
        original = f.read_model(self.path)
        original['groups'].append({'id':'custom', 'name':'Custom'})
        original['favorites'][1]['groupId'] = 'custom'
        original['selected'] = 'old'
        f.save(self.path, original)
        result, _ = self.run_import([page([row(1, 'renamed'), row(2, 'unresolved'), row(3, 'new')])])
        self.assertEqual(result, {'channels':['local','renamed','unresolved','new'], 'selected':'renamed'})
        model = f.read_model(self.path)
        self.assertEqual(model['groups'], original['groups'])
        self.assertEqual(model['favorites'][1]['groupId'], 'custom')
        self.assertEqual(model['favorites'][2]['id'], '2')

    def test_exclusion_by_id_rename_and_readd(self):
        self.run_import([page([row(1, 'old')])])
        f.transact(self.path, 'remove', 'old')
        self.assertEqual(f.read_model(self.path)['excludedIds'], ['1'])
        self.assertEqual(self.run_import([page([row(1, 'renamed')])])[0]['channels'], [])
        f.transact(self.path, 'add', 'renamed')
        f.transact(self.path, 'resolve_ids', {'renamed':'1'})
        self.assertEqual(f.read_model(self.path)['excludedIds'], [])
        self.assertEqual(self.run_import([page([row(1, 'renamed')])])[0]['channels'], ['renamed'])

    def test_pending_exclusion_then_readd(self):
        f.transact(self.path, 'add', 'unresolved')
        f.transact(self.path, 'remove', 'unresolved')
        self.assertEqual(self.run_import([page([row(8, 'unresolved')])])[0]['channels'], [])
        self.assertEqual(f.read_model(self.path)['excludedIds'], ['8'])
        f.transact(self.path, 'add', 'unresolved')
        self.assertEqual(f.read_model(self.path)['excludedIds'], [])
        self.assertEqual(self.run_import([page([row(8, 'unresolved')])])[0]['channels'], ['unresolved'])
        f.transact(self.path, 'remove', 'unresolved')
        self.assertEqual(self.run_import([page([row(9, 'unresolved')])])[0]['channels'], ['unresolved'])

    def test_pending_exclusion_resolved_by_inflight_profile(self):
        f.transact(self.path, 'add', 'old')
        f.transact(self.path, 'remove', 'old')
        f.transact(self.path, 'resolve_ids', {'old':'3'})
        self.assertEqual(f.read_model(self.path)['excludedIds'], ['3'])
        self.assertEqual(self.run_import([page([row(3, 'renamed')])])[0]['channels'], [])

    def test_error_on_later_page_keeps_exact_disk_bytes(self):
        f.transact(self.path, 'add', 'local')
        before = self.path.read_bytes()
        for code in (401, 403, 429, 503):
            error = HTTPError('https://api.twitch.tv', code, 'private', {}, io.BytesIO(b'{}'))
            with self.subTest(code=code), patch.object(native, 'CONFIG', self.path), patch.object(auth, 'http', side_effect=[page([row(1,'new')], 'next'), error]), patch.object(native, 'emit') as emit:
                self.assertEqual(native.main(['import','42']), 1)
                self.assertFalse(emit.call_args.args[0]['ok'])
                self.assertNotIn('private', str(emit.call_args.args[0]))
                self.assertTrue(error.fp.closed)
                self.assertEqual(self.path.read_bytes(), before)

    def test_malformed_pagination_or_identity_never_commits(self):
        f.transact(self.path, 'add', 'local')
        before = self.path.read_bytes()
        cases = [page([row(2,'other')], 'next'), page([row(1,'conflict')]), page([row(2,'new')]), {'data':[]}, page([row('bad','other')]), TimeoutError()]
        for invalid in cases:
            with self.subTest(invalid=invalid), self.assertRaises((ValueError, KeyError, TimeoutError)):
                self.run_import([page([row(1,'new')], 'next'), invalid])
            self.assertEqual(self.path.read_bytes(), before)

    def test_missing_scope_or_wrong_account_no_network(self):
        for info in (dict(INFO, scopes=[auth.SCOPE]), dict(INFO, user_id='99')):
            with patch.object(auth, 'token_info', return_value=(TOKEN, info)), patch.object(auth, 'http') as http:
                with self.assertRaises(auth.AuthRequired):
                    follows.import_followed(self.path, '42')
                http.assert_not_called()
                self.assertFalse(self.path.exists())

    def test_merge_reads_latest_local_changes_and_blocks_account_switch(self):
        f.transact(self.path, 'add', 'local')
        def fetch(*args, **kwargs):
            with self.assertRaises(auth.AuthRequired):
                with auth.account_lock('.account.lock', timeout=0): pass
            f.transact(self.path, 'add', 'concurrent')
            return page([row(1, 'new')])
        with patch.object(auth, 'http', side_effect=fetch):
            result = follows.import_followed(self.path, '42')
        self.assertEqual(result, {'channels':['local','concurrent','new'], 'selected':'concurrent'})

    def test_conflicting_existing_identity_atomic(self):
        f.transact(self.path, 'add', 'local')
        f.transact(self.path, 'resolve_ids', {'local':'1'})
        before = self.path.read_bytes()
        with self.assertRaises(ValueError):
            self.run_import([page([row(3, 'new'), row(2, 'local')])])
        self.assertEqual(self.path.read_bytes(), before)

    def test_empty_import_preserves_favorites(self):
        f.transact(self.path, 'add', 'local')
        result, _ = self.run_import([page([])])
        self.assertEqual(result, {'channels':['local'], 'selected':'local'})

    def test_cli_success_and_atomic_replace_error(self):
        f.transact(self.path, 'add', 'local')
        before = self.path.read_bytes()
        with patch.object(f.os, 'replace', side_effect=OSError('private')):
            with self.assertRaises(OSError):
                self.run_import([page([row(1, 'new')])])
        self.assertEqual(self.path.read_bytes(), before)
        self.assertEqual(list(self.path.parent.glob('.favorites-*')), [])
        with patch.object(native, 'CONFIG', self.path), patch.object(auth, 'http', return_value=page([row(1, 'new')])), patch.object(native, 'emit') as emit:
            self.assertEqual(native.main(['import','42']), 0)
            self.assertEqual({k:emit.call_args.args[0][k] for k in ('ok','channels','selected')}, {'ok':True, 'channels':['local','new'], 'selected':'local'})
            self.assertEqual(len(emit.call_args.args[0]['favorites']), 2)

    def test_profile_batches_with_one_token(self):
        names = ['user'+str(i) for i in range(101)]
        users = [{'login': n} for n in names]
        responses = [{'access_token':'fixture'}, {'data':users[:100]}, {'data':users[100:]}, {'data':[]}, {'data':[{'user_login':names[-1], 'type':'live'}]}]
        with patch.object(profiles, 'load_config', return_value=CFG), patch.object(profiles, 'request', side_effect=responses) as req:
            result = profiles.get_profiles(names, include_live=True)
        self.assertEqual(len(result), 101)
        self.assertTrue(result[names[-1]]['live'])
        self.assertFalse(result[names[0]]['live'])
        self.assertEqual(req.call_count, 5)
        responses[-1] = OSError('fixture')
        with patch.object(profiles, 'load_config', return_value=CFG), patch.object(profiles, 'request', side_effect=responses):
            result = profiles.get_profiles(names, include_live=True)
        self.assertTrue(all('live' not in info for info in result.values()))
