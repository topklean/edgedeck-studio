import sys
import tempfile
import unittest
import json
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'backend'))
import chat_auth as chat
import chat_send
import twitch_account as account


class AccountTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.path = Path(tmp.name) / 'chat-token.json'
        self.cfg = {'client_id': 'client', 'client_secret': 'private-secret', 'channel': 'broadcaster'}
        self.info = {'login': 'viewer', 'user_id': '123', 'scopes': [chat.SCOPE, chat.WRITE_SCOPE], 'expires_in': 1000, 'client_id': 'client', 'ignored': 'private'}
        self.token = {'access_token': 'private-access', 'refresh_token': 'private-refresh'}
        for name, value in [('TOKEN_FILE', self.path), ('config', lambda: self.cfg)]:
            mock = patch.object(chat, name, value)
            mock.start(); self.addCleanup(mock.stop)

    def test_existing_token_without_migration(self):
        chat.save_token(self.token, self.cfg)
        before = self.path.read_bytes()
        with patch.dict('os.environ', {'EDGE_LANG': 'fr'}), patch.object(chat, 'validate', return_value=self.info):
            info = account.inspect()
        expected_entry = {'connected':True,'has_token':True,'login':'viewer','user_id':'123','read':True,'write':True,'follows':False,'message':'Compte Twitch vérifié.'}
        self.assertEqual(info, {'type':'account','configured':True,'accounts':[expected_entry],**expected_entry})
        self.assertEqual(self.path.read_bytes(), before)
        self.assertNotIn('private', json.dumps(info))

    def test_read_only(self):
        chat.save_token(self.token, self.cfg)
        with patch.object(chat, 'validate', return_value=dict(self.info, scopes=[chat.SCOPE])):
            info = account.inspect()
        self.assertTrue(info['read']); self.assertFalse(info['write'])

    def test_no_token(self):
        self.assertFalse(account.inspect()['connected'])
        self.assertTrue(account.inspect()['configured'])
        self.assertFalse(account.inspect()['has_token'])

    def test_invalid_token_and_config(self):
        chat.save_token(self.token, self.cfg)
        with patch.object(chat, 'token_info', side_effect=chat.AuthRequired('private')):
            info = account.inspect()
        self.assertFalse(info['connected']); self.assertTrue(info['has_token']); self.assertNotIn('private', str(info))
        with patch.object(chat, 'config', side_effect=chat.AuthRequired('private')):
            self.assertFalse(account.inspect()['configured'])

    def test_device_authorization_replaces_only_after_validation(self):
        chat.save_token(self.token, self.cfg)
        new = {'access_token':'new-private-access', 'refresh_token':'new-private-refresh'}
        device = {'user_code':'ABCD1234', 'device_code':'private-device-code', 'interval':5, 'expires_in':600}
        with patch.object(chat, 'http', side_effect=[device, new]) as http, patch.object(chat, 'validate', return_value=dict(self.info, login='newviewer', user_id='456', scopes=self.info['scopes'] + [chat.FOLLOWS_SCOPE])), patch.object(chat.time, 'sleep'), patch.object(account, 'emit') as emit:
            result = account.change('authorize')
        self.assertEqual(set(http.call_args_list[0].kwargs['form']['scopes'].split()), {chat.SCOPE, chat.WRITE_SCOPE, chat.FOLLOWS_SCOPE})
        self.assertTrue(result['follows'])
        self.assertEqual(result['login'], 'newviewer')
        self.assertEqual(result['user_id'], '456')
        self.assertEqual(json.loads(self.path.read_text())['access_token'], new['access_token'])
        self.assertEqual(self.path.stat().st_mode & 0o777, 0o600)
        emit.assert_called_once_with({'type':'device','code':'ABCD1234','expires_in':600})
        self.assertNotIn('private', json.dumps(result))

    def test_pending_device_response_closed_before_retry(self):
        import io
        from urllib.error import HTTPError
        pending = HTTPError('https://id.twitch.tv', 400, 'pending', {}, io.BytesIO(b'{"message":"authorization_pending"}'))
        self.addCleanup(pending.close)
        device = {'user_code':'ABCD1234', 'device_code':'fixture', 'interval':5, 'expires_in':600}
        with patch.object(chat, 'http', side_effect=[device, pending, self.token]), patch.object(chat, 'validate', return_value=dict(self.info, scopes=self.info['scopes'] + [chat.FOLLOWS_SCOPE])), patch.object(chat.time, 'sleep'), patch.object(account, 'emit'):
            self.assertTrue(account.change('authorize')['connected'])
        self.assertTrue(pending.fp.closed)

    def test_http_status_error_closes_response(self):
        from urllib.error import HTTPError
        error = HTTPError('https://api.twitch.tv', 429, 'private', {}, None)
        self.addCleanup(error.close)
        chat.save_token(self.token, self.cfg)
        with patch.object(chat, 'token_info', side_effect=error):
            info = account.inspect()
        self.assertFalse(info['connected'])
        self.assertTrue(error.fp.closed)
        self.assertNotIn('private', str(info))

    def test_failed_auth_keeps_old_token(self):
        chat.save_token(self.token, self.cfg)
        before = self.path.read_bytes()
        device = {'user_code':'ABCD1234', 'device_code':'private-device', 'interval':5, 'expires_in':600}
        for info in (dict(self.info, scopes=[chat.SCOPE]), self.info, dict(self.info, login='invalid!', scopes=self.info['scopes'] + [chat.FOLLOWS_SCOPE])):
            with patch.object(chat, 'http', side_effect=[device, self.token]), patch.object(chat, 'validate', return_value=info), patch.object(chat.time, 'sleep'), patch.object(account, 'emit'):
                with self.assertRaises(chat.AuthRequired): account.change('authorize')
            self.assertEqual(self.path.read_bytes(), before)

    def test_disconnect_local_only(self):
        chat.save_token(self.token, self.cfg)
        other = self.path.with_name('twitch.json'); other.write_text('unchanged')
        with patch.object(chat, 'http') as http:
            info = account.change('disconnect')
        http.assert_not_called()
        self.assertFalse(info['connected']); self.assertFalse(self.path.exists()); self.assertEqual(other.read_text(), 'unchanged')

    def test_lock_excludes_change_and_send(self):
        with account.account_lock('.account.lock', exclusive=False):
            with self.assertRaises(chat.AuthRequired):
                with account.account_lock('.account.lock', timeout=0): pass
        with account.account_lock('.account.lock'):
            with self.assertRaises(chat.AuthRequired):
                with account.account_lock('.account.lock', exclusive=False, timeout=0): pass
        with account.account_lock('.account.lock'): pass

    def test_expected_identity_mismatch_no_send(self):
        req = {'channel':'example','message':'hello','expected_user_id':'456'}
        with patch.object(chat_send, 'config', return_value=self.cfg), patch.object(chat_send, 'token_info', return_value=(self.token,self.info)), patch.object(chat_send,'http') as http:
            self.assertFalse(chat_send.send(req)['ok']); http.assert_not_called()

    def test_expected_identity_match(self):
        req = {'channel':'example','message':'hello','expected_user_id':'123'}
        with patch.object(chat_send,'config',return_value=self.cfg), patch.object(chat_send,'token_info',return_value=(self.token,self.info)), patch.object(chat_send,'http',side_effect=[{'data':[{'id':'target'}]}, {'data':[{'is_sent':True}]}]) as http:
            self.assertTrue(chat_send.send(req)['ok']); self.assertEqual(http.call_args.kwargs['body']['sender_id'],'123')
