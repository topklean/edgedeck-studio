import sys
import unittest
from pathlib import Path
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.parse import urlsplit, parse_qs
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'backend'))
import favorite_profiles as p

CFG = {'client_id': 'example-id', 'client_secret': 'example-secret'}
AVATAR = 'https://static-cdn.jtvnw.net/jtv_user_pictures/avatar.png'

class ProfilesTests(unittest.TestCase):
    @patch.object(p, 'request')
    @patch.object(p, 'load_config', return_value=CFG)
    def test_identity_lookup(self, config, req):
        req.side_effect = [{'access_token': 'x'}, {'data': [{'login': 'alice', 'id': '123'}]}]
        identities = {}
        self.assertEqual(p.get_profiles(['alice', 'missing'], identities=identities),
                         {'alice': {'name': 'alice', 'avatar': ''}})
        self.assertEqual(identities, {'alice': '123'})

    @patch.object(p, 'request')
    @patch.object(p, 'load_config', return_value=CFG)
    def test_batch(self, config, req):
        req.side_effect = [{'access_token': 'example-token'}, {'data': [
            {'login': 's17n', 'display_name': 'S17N', 'profile_image_url': AVATAR},
            {'login': 'other', 'display_name': 'Other', 'profile_image_url': AVATAR},
            {'login': 'unexpected', 'profile_image_url': AVATAR}]}]
        got = p.get_profiles(['S17N', 'other', 's17n'])
        self.assertEqual(got, {'s17n': {'name':'S17N','avatar':AVATAR},'other':{'name':'Other','avatar':AVATAR}})
        self.assertEqual(req.call_count, 2)
        self.assertEqual(parse_qs(urlsplit(req.call_args.args[0]).query), {'login':['s17n','other']})
        self.assertEqual(req.call_args.kwargs['headers']['Authorization'], 'Bearer example-token')
        self.assertNotIn('example-token', str(got))

    @patch.object(p, 'request')
    def test_empty(self, req):
        self.assertEqual(p.get_profiles([]), {})
        req.assert_not_called()

    @patch.object(p, 'load_config', return_value=None)
    def test_missing_config(self, config):
        with self.assertRaises(ValueError): p.get_profiles(['s17n'])

    @patch.object(p, 'request')
    @patch.object(p, 'load_config', return_value=CFG)
    def test_missing_profiles(self, config, req):
        req.side_effect = [{'access_token':'x'}, {'data':[]}]
        self.assertEqual(p.get_profiles(['s17n']), {})

    @patch.object(p, 'request')
    @patch.object(p, 'load_config', return_value=CFG)
    def test_retry_401(self, config, req):
        error = HTTPError('https://api.twitch.tv',401,'unauthorized',{},None)
        self.addCleanup(error.close)
        req.side_effect = [{'access_token':'x'}, error, {'access_token':'y'}, {'data':[]}]
        self.assertEqual(p.get_profiles(['s17n']), {})
        self.assertEqual(req.call_count, 4)
        self.assertTrue(error.fp.closed)

    @patch.object(p, 'request')
    @patch.object(p, 'load_config', return_value=CFG)
    def test_no_retry_429(self, config, req):
        error = HTTPError('https://api.twitch.tv',429,'limited',{},None)
        self.addCleanup(error.close)
        req.side_effect = [{'access_token':'x'}, error]
        with self.assertRaises(HTTPError) as caught: p.get_profiles(['s17n'])
        self.assertIs(caught.exception, error)
        self.assertFalse(error.fp.closed)  # The receiving caller owns propagated errors.
        error.close()
        self.assertEqual(req.call_count, 2)

    def test_avatar_allowlist(self):
        self.assertEqual(p.avatar_url(AVATAR), AVATAR)
        for url in ['http://static-cdn.jtvnw.net/a','https://jtvnw.net.evil.example/a','https://u:p@static-cdn.jtvnw.net/a','https://static-cdn.jtvnw.net:8080/a','file:///etc/passwd',None]:
            self.assertEqual(p.avatar_url(url), '')

    def test_invalid_login(self):
        with self.assertRaises(ValueError): p.get_profiles(['../invalid'])

if __name__ == '__main__': unittest.main()
