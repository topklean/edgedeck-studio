import sys
import unittest
from pathlib import Path
from unittest.mock import patch
import urllib.error
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'backend'))
import chat
import chat_send


class SendTests(unittest.TestCase):
    def setUp(self):
        self.req = {'channel': 'example', 'message': 'Salut 👍', 'reply': 'abc-def'}
        self.cfg = {'client_id': 'client'}
        self.token = {'access_token': 'not-real'}
        self.info = {'user_id': 'sender', 'scopes': [chat.SCOPE, chat.WRITE_SCOPE]}

    def invoke(self, response, request=None, info=None):
        with patch.object(chat_send, 'config', return_value=self.cfg), patch.object(chat_send, 'token_info', return_value=(self.token, info or self.info)), patch.object(chat_send, 'http', side_effect=[{'data': [{'id': 'target'}]}, response]) as http:
            outcome = chat_send.send(self.req if request is None else request)
            return outcome, http.call_args_list

    def test_native_reply(self):
        result, calls = self.invoke({'data': [{'is_sent': True}]})
        self.assertTrue(result['ok'])
        self.assertEqual(len(calls), 2)
        self.assertEqual(calls[0].args[0], chat.HELIX + 'users?login=example')
        self.assertEqual(calls[1].args[0], chat.HELIX + 'chat/messages')
        self.assertEqual(calls[1].kwargs['body'], {'broadcaster_id': 'target', 'sender_id': 'sender', 'message': 'Salut 👍', 'reply_parent_message_id': 'abc-def'})

    def test_plain_send(self):
        result, calls = self.invoke({'data': [{'is_sent': True}]}, dict(self.req, reply=''))
        self.assertTrue(result['ok'])
        self.assertNotIn('reply_parent_message_id', calls[1].kwargs['body'])

    def test_scope_read_only(self):
        result, calls = self.invoke({}, info={'user_id': 'sender', 'scopes': [chat.SCOPE]})
        self.assertFalse(result['ok'])
        self.assertIn('--write', result['message'])
        self.assertEqual(calls, [])

    def test_invalid_requests_never_call_api(self):
        with patch.object(chat_send, 'config') as config:
            for req in [None, [], dict(self.req, channel='a&login=b'), dict(self.req, message=' '), dict(self.req, message='x'*501), dict(self.req, message='x\ny'), dict(self.req, reply='a/b'), dict(self.req, reply=None)]:
                self.assertFalse(chat_send.send(req)['ok'])
            config.assert_not_called()

    def test_drop_and_unknown(self):
        for response in [{'data': [{'is_sent': False, 'drop_reason': {'code': 'slow_mode'}}]}, {'data': []}, {'data': [{}]}]:
            result, calls = self.invoke(response)
            self.assertFalse(result['ok'])
            self.assertEqual(len(calls), 2)

    def test_http_and_timeout_no_retry(self):
        for error in [urllib.error.HTTPError('https://api.twitch.tv', 429, 'SECRET', {}, None), TimeoutError('SECRET')]:
            if isinstance(error, urllib.error.HTTPError):
                self.addCleanup(error.close)
            result, calls = self.invoke(error)
            self.assertFalse(result['ok']); self.assertNotIn('SECRET', result['message']); self.assertEqual(len(calls), 2)
            if isinstance(error, urllib.error.HTTPError):
                self.assertTrue(error.fp.closed)

    def test_event_id_not_transport_id(self):
        packet = {'metadata': {'message_id': 'transport'}, 'payload': {'event': {'message_id': 'chat-id', 'chatter_user_name': 'Viewer', 'message': {'text': 'hi'}, 'reply': {'parent_user_name': 'Other'}}}}
        data = chat.chat_message(packet)
        self.assertEqual(data['message_id'], 'chat-id')
        self.assertEqual(data['reply_sender'], 'Other')

    def test_boundary(self):
        result, calls = self.invoke({'data': [{'is_sent': True}]}, dict(self.req, message='👍'*500))
        self.assertTrue(result['ok']); self.assertEqual(len(calls), 2)
