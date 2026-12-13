"""Offline is derived only from a successful complete Helix streams lookup."""
import io
import json
import sys
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.parse import parse_qs, urlsplit

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'backend'))
import favorite_profiles as p

CFG = {'client_id': 'example-id', 'client_secret': 'example-secret'}
AVATAR = 'https://static-cdn.jtvnw.net/jtv_user_pictures/avatar.png'


def user(login):
    return {'login': login, 'display_name': login.upper(), 'profile_image_url': AVATAR}


def stream(login):
    return {'user_login': login, 'type': 'live'}


@patch.object(p, 'load_config', return_value=CFG)
@patch.object(p, 'request')
class FavoriteStatusTests(unittest.TestCase):
    def test_batch_and_unknown(self, req, config):
        req.side_effect = [{'access_token': 'example-token'}, {'data': [user('alice'), user('bob')]},
                           {'data': [stream('alice')], 'pagination': {}}]
        got = p.get_profiles(['ALICE', 'bob', 'alice', 'missing'], include_live=True)
        self.assertEqual(got, {'alice': {'name': 'ALICE', 'avatar': AVATAR, 'live': True},
                               'bob': {'name': 'BOB', 'avatar': AVATAR, 'live': False}})
        self.assertEqual(req.call_count, 3)
        query = urlsplit(req.call_args.args[0])
        self.assertEqual(query.path, '/helix/streams')
        self.assertEqual(parse_qs(query.query), {'user_login': ['alice', 'bob'], 'first': ['100']})
        self.assertEqual(req.call_args.kwargs['headers'], req.call_args_list[1].kwargs['headers'])
        self.assertNotIn('example-token', str(got))

    def test_live_metadata_from_existing_request(self, req, config):
        req.side_effect = [{'access_token': 'x'}, {'data': [user('alice'), user('bob')]},
                           {'data': [dict(stream('alice'), game_name='Game', viewer_count=0),
                                     dict(stream('bob'), game_name=[], viewer_count=True)]}]
        got = p.get_profiles(['alice', 'bob'], include_live=True)
        self.assertEqual(got['alice']['category'], 'Game')
        self.assertEqual(got['alice']['viewers'], 0)
        self.assertNotIn('category', got['bob'])
        self.assertNotIn('viewers', got['bob'])
        self.assertEqual(req.call_count, 3)

    def test_all_offline_then_live(self, req, config):
        for data, expected in [([], False), ([stream('alice')], True), ([], False)]:
            req.side_effect = [{'access_token': 'x'}, {'data': [user('alice')]}, {'data': data}]
            self.assertIs(p.get_profiles(['alice'], include_live=True)['alice']['live'], expected)

    def test_filtered_mixed_status_with_cursor(self, req, config):
        # Helix promises all matches for user_login filters, regardless of first.
        req.side_effect = [{'access_token': 'x'}, {'data': [user('alice'), user('bob')]},
                           {'data': [stream('alice')], 'pagination': {'cursor': 'opaque'}}]
        got = p.get_profiles(['alice', 'bob'], include_live=True)
        self.assertIs(got['alice']['live'], True)
        self.assertIs(got['bob']['live'], False)
        self.assertEqual(req.call_count, 3)

    def test_filtered_all_offline_with_cursor(self, req, config):
        req.side_effect = [{'access_token': 'x'}, {'data': [user('alice')]},
                           {'data': [], 'pagination': {'cursor': 'opaque'}}]
        self.assertIs(p.get_profiles(['alice'], include_live=True)['alice']['live'], False)

    def test_cli_reports_sanitized_status_error(self, req, config):
        error = HTTPError('https://api.twitch.tv/?private=secret', 429, 'secret', {}, None)
        self.addCleanup(error.close)
        req.side_effect = [{'access_token': 'x'}, {'data': [user('alice')]}, error]
        out = io.StringIO()
        with redirect_stdout(out):
            self.assertEqual(p.main(['alice']), 0)
        got = json.loads(out.getvalue())
        self.assertEqual(got['status_error'], 'HTTP 429')
        self.assertNotIn('live', got['profiles']['alice'])
        self.assertNotIn('secret', out.getvalue())
        self.assertTrue(error.fp.closed)

    def test_limit_100_all_live(self, req, config):
        channels = [f'channel{i}' for i in range(100)]
        req.side_effect = [{'access_token': 'x'}, {'data': [user(c) for c in channels]},
                           {'data': [stream(c) for c in channels], 'pagination': {'cursor': 'full'}}]
        got = p.get_profiles(channels, include_live=True)
        self.assertEqual(len(got), 100)
        self.assertTrue(all(info['live'] is True for info in got.values()))
        self.assertEqual(req.call_count, 3)

    def test_failed_or_invalid_status_preserves_profiles(self, req, config):
        failures = [HTTPError('https://api.twitch.tv', code, '', {}, None) for code in (401, 403, 429, 500)]
        failures += [TimeoutError(), {}, {'data': None}, {'data': [{}]}, {'data': [stream('other')]},
                     {'data': [{'user_login': 'alice', 'type': ''}]},
                     {'data': 'invalid', 'pagination': {'cursor': 'partial'}}]
        for failure in failures:
            if isinstance(failure, HTTPError):
                self.addCleanup(failure.close)
            with self.subTest(failure=failure):
                req.side_effect = [{'access_token': 'x'}, {'data': [user('alice')]}, failure]
                self.assertEqual(p.get_profiles(['alice'], include_live=True),
                                 {'alice': {'name': 'ALICE', 'avatar': AVATAR}})
                if isinstance(failure, HTTPError):
                    self.assertTrue(failure.fp.closed)

    def test_no_profiles_no_stream_request(self, req, config):
        req.side_effect = [{'access_token': 'x'}, {'data': []}]
        self.assertEqual(p.get_profiles(['missing'], include_live=True), {})
        self.assertEqual(req.call_count, 2)

    def test_cli_enables_status(self, req, config):
        req.side_effect = [{'access_token': 'x'}, {'data': [user('alice')]}, {'data': []}]
        out = io.StringIO()
        with redirect_stdout(out):
            self.assertEqual(p.main(['alice']), 0)
        self.assertIs(json.loads(out.getvalue())['profiles']['alice']['live'], False)
        self.assertNotIn('access_token', out.getvalue())
