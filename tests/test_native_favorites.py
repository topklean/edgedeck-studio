import sys
import tempfile
import unittest
from pathlib import Path
from types import ModuleType
from unittest.mock import patch, Mock
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'backend'))
import native_favorites as n

class HLS:
    def __init__(self, url): self.url = url

class NativeTests(unittest.TestCase):
    def mock_streams(self, streams):
        root = ModuleType('streamlink')
        session = Mock()
        session.streams.return_value = streams
        root.Streamlink = Mock(return_value=session)
        hls = ModuleType('streamlink.stream.hls'); hls.HLSStream = HLS
        return patch.dict(sys.modules, {'streamlink':root, 'streamlink.stream':ModuleType('streamlink.stream'), 'streamlink.stream.hls':hls})

    def test_quality(self):
        with self.mock_streams({'720p60':HLS('https://video.example/live.m3u8')}):
            self.assertEqual(n.resolve('test','720p')['quality'],'720p60')
            self.assertFalse(n.resolve('test','480p')['ok'])
    def test_auto(self):
        with self.mock_streams({'best':HLS('https://video.example/live.m3u8')}):
            self.assertTrue(n.resolve('test','best')['ok'])
    def test_offline(self):
        with self.mock_streams({}): self.assertFalse(n.resolve('test','best')['ok'])
    def test_invalid_url(self):
        for url in ['http://video.example/a','https://user:pass@video.example/a','file:///etc/passwd']:
            with self.mock_streams({'best':HLS(url)}): self.assertFalse(n.resolve('test','best')['ok'])
    def test_non_hls(self):
        with self.mock_streams({'best':object()}): self.assertFalse(n.resolve('test','best')['ok'])
    def test_input(self):
        for channel, quality in [('https://example.com/a','best'), ('test','invalid')]:
            with self.assertRaises(ValueError): n.resolve(channel,quality)
    def test_existing_favorites(self):
        with tempfile.TemporaryDirectory() as d, patch.object(n,'CONFIG',Path(d)/'favorites.json'):
            n.state('add','one'); n.state('add','https://twitch.tv/two')
            self.assertEqual(n.state('load')['channels'],['one','two'])
            self.assertEqual(n.state('select','one')['selected'],'one')
            self.assertEqual(n.state('remove','one')['selected'],'two')
            self.assertEqual(n.CONFIG.stat().st_mode & 0o777, 0o600)

if __name__ == '__main__': unittest.main()
