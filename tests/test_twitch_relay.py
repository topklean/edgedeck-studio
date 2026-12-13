"""Loopback only. No account, external network or Streamlink installation."""
import io
import queue
import sys
import threading
import unittest
from http.client import HTTPConnection
from pathlib import Path
from unittest.mock import Mock, patch
from urllib.parse import urlsplit

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'backend'))
import native_favorites as native
from twitch_relay import serve


class RelayTests(unittest.TestCase):
    def test_selection(self):
        session = Mock()
        class HLS:
            url = 'https://example.invalid/stream'
        stream = HLS()
        session.streams.return_value = {'720p60': stream}
        deps = {'streamlink': Mock(Streamlink=Mock(return_value=session)),
                'streamlink.options': Mock(Options=dict),
                'streamlink.stream': Mock(), 'streamlink.stream.hls': Mock(HLSStream=HLS)}
        with patch.dict(sys.modules, deps):
            result = native.resolve('test', '720p', relay=True)
            self.assertIs(result['stream'], stream)
            self.assertEqual(result['quality'], '720p60')
            self.assertNotIn('url', result)
            session.set_option.assert_any_call('hls-live-edge', 2)
            session.set_option.assert_any_call('hls-segment-stream-data', True)
            session.streams.assert_called_with('https://www.twitch.tv/test', options={'low-latency': True})
            self.assertFalse(native.resolve('test','480p',relay=True)['ok'])
            stream.url = 'http://example.invalid/'
            self.assertFalse(native.resolve('test','720p',relay=True)['ok'])

    def test_stream_and_close(self):
        data = bytes(range(256))*257
        reader = io.BytesIO(data)
        stream = Mock()
        stream.open.return_value = reader
        messages = queue.Queue()
        thread = threading.Thread(target=serve, args=(stream, 'best', messages.put), daemon=True)
        thread.start()
        first = messages.get(timeout=3)
        self.assertTrue(first['relay'])
        url = urlsplit(first['url'])
        self.assertEqual(url.hostname, '127.0.0.1')
        self.assertRegex(url.path, r'^/[a-f0-9]{48}\.ts$')
        for path, headers in [('/unknown', {}), (url.path, {'Host':'example.invalid'})]:
            client = HTTPConnection(url.hostname, url.port, timeout=2)
            client.request('GET', path, headers=headers)
            self.assertEqual(client.getresponse().status, 404)
            client.close()
            stream.open.assert_not_called()
        client = HTTPConnection(url.hostname, url.port, timeout=2)
        client.request('GET', url.path)
        response = client.getresponse()
        self.assertEqual(response.getheader('Content-Type'), 'video/mp2t')
        self.assertEqual(response.read(), data)
        client.close()
        thread.join(2)
        self.assertFalse(thread.is_alive())
        self.assertTrue(reader.closed)
        stream.open.assert_called_once()
