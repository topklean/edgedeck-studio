import sys
import unittest
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'backend'))
import chat
import chat_auth

class ChatTests(unittest.TestCase):
    def packet(self, color):
        return {'metadata': {'message_timestamp': '2026-01-01T10:00:00Z'}, 'payload': {'event': {'chatter_user_name': 'Viewer', 'message': {'text': '<b>Salut</b>'}, 'color': color}}}
    def test_extract(self):
        message = chat.chat_message(self.packet('#123ABC'))
        self.assertEqual(message['sender'], 'Viewer')
        self.assertEqual(message['body'], '<b>Salut</b>')
        self.assertEqual(message['color'], '#123ABC')
        self.assertRegex(message['stamp'], r'^\d\d:\d\d$')
    def test_bad_color(self):
        self.assertEqual(chat.chat_message(self.packet('invalid'))['color'], '#b7a0ff')
    def test_no_secret(self):
        self.assertEqual(set(chat.chat_message(self.packet(''))), {'type','sender','body','stamp','color','fragments','badges','message_id','reply_sender'})

    def test_subscription_and_dedup(self):
        import collections
        from unittest.mock import patch, Mock
        p = self.packet('#123ABC')
        p['metadata'].update(message_type='notification', subscription_type='channel.chat.message', message_id='one')
        welcome = {'metadata':{'message_type':'session_welcome'}, 'payload':{'session':{'id':'ws1','keepalive_timeout_seconds':30}}}
        import json
        sock = Mock()
        sock.recv.side_effect = [json.dumps(welcome),json.dumps(p),json.dumps(p),TimeoutError()]
        cfg = {'channel':'example','client_id':'client','client_secret':'hidden'}
        with patch.object(chat,'BADGES',chat.BadgeCache()), patch.object(chat,'token_info',return_value=({'access_token':'hidden'},{'user_id':'user'})), patch.object(chat,'http',side_effect=[{'data':[{'id':'broadcaster'}]},{'data':[]},{'data':[]},{'data':[{'id':'sub'}]}]) as http, patch.object(chat,'emit') as emit:
            with self.assertRaises(TimeoutError): chat.session(cfg,collections.OrderedDict(),Mock(return_value=sock))
            subscription = http.call_args.kwargs['body']
            self.assertEqual(subscription['type'],'channel.chat.message')
            self.assertEqual(subscription['condition'],{'broadcaster_user_id':'broadcaster','user_id':'user'})
            self.assertEqual(subscription['transport']['session_id'],'ws1')
            self.assertEqual(sum(call.args[0]['type']=='message' for call in emit.call_args_list),1)
            sock.close.assert_called_once()

    def test_token_file_permissions(self):
        import tempfile, stat
        from unittest.mock import patch
        with tempfile.TemporaryDirectory() as d:
            path = Path(d)/'chat-token.json'
            with patch.object(chat_auth,'TOKEN_FILE',path):
                chat_auth.save_token({'access_token':'a','refresh_token':'r'}, {'client_id':'c'})
                self.assertEqual(stat.S_IMODE(path.stat().st_mode),0o600)
