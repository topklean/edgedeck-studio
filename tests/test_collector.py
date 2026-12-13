import sys, unittest, tempfile, json
from pathlib import Path
from unittest.mock import patch
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'backend'))
import collector as c

class CollectorTests(unittest.TestCase):
    def test_samples(self):
        s=c.Samples(); s.add('a',12); r=s.add('a',20)
        self.assertEqual((r['average'],r['peak'],r['samples']),(16,20,2))
        r=s.add('b',3); self.assertEqual((r['average'],r['peak'],r['samples']),(3,3,1))
    def test_history_bound(self):
        s=c.Samples()
        for i in range(100): r=s.add('a',i)
        self.assertEqual(len(r['history']),60); self.assertEqual(r['history'][0],40)
        self.assertEqual(r['samples'],100)
    def test_net_rates(self):
        self.assertEqual(c.rates({'eth0':(0,0)},{'eth0':(2000000,4000000),'new':(9999999,9999999)},2),[1,2])
        self.assertEqual(c.rates({'eth0':(10,10)},{'eth0':(0,0)},2),[0,0])
    def test_config_mode(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'twitch.json'
            with patch.object(c,'CONFIG',p):
                self.assertIsNone(c.load_config())
                p.write_text(json.dumps({'channel':'test','client_id':'fake','client_secret':'fake'})); p.chmod(0o644)
                with self.assertRaises(PermissionError): c.load_config()
                p.chmod(0o600); self.assertEqual(c.load_config()['channel'],'test')
    def test_twitch_mock_live(self):
        cfg={'channel':'test','client_id':'fake','client_secret':'fake'}
        responses=[{'access_token':'fake','expires_in':1000},{'client_id':'fake'},{'data':[{'id':'1','user_name':'Test','title':'Stream','game_name':'Game','started_at':'2026-01-01T00:00:00Z','viewer_count':42}]}]
        with patch.object(c,'load_config',return_value=cfg), patch.object(c,'request',side_effect=responses), patch.object(c,'emit') as emit, patch.object(c.time,'sleep',side_effect=KeyboardInterrupt):
            with self.assertRaises(KeyboardInterrupt): c.twitch_loop()
            self.assertEqual(emit.call_args.args[0]['viewers'],42)
            self.assertEqual(emit.call_args.args[0]['status'],'live')
            self.assertNotIn('fake',json.dumps(emit.call_args.args[0]))
    def test_twitch_mock_offline(self):
        cfg={'channel':'test','client_id':'fake','client_secret':'fake'}
        with patch.object(c,'load_config',return_value=cfg), patch.object(c,'request',side_effect=[{'access_token':'fake','expires_in':1000},{'client_id':'fake'},{'data':[]}]), patch.object(c,'emit') as emit, patch.object(c.time,'sleep',side_effect=KeyboardInterrupt):
            with self.assertRaises(KeyboardInterrupt): c.twitch_loop()
            self.assertEqual(emit.call_args.args[0]['status'],'offline')
    def test_http_error_closes_response_before_sleep(self):
        from urllib.error import HTTPError
        error=HTTPError('https://api.twitch.tv',429,'private',{'Retry-After':'45'},None)
        self.addCleanup(error.close)
        cfg={'channel':'test','client_id':'fake','client_secret':'fake'}
        def stop(wait):
            self.assertTrue(error.fp.closed)
            self.assertGreaterEqual(wait,45)
            raise KeyboardInterrupt
        with patch.object(c,'load_config',return_value=cfg), patch.object(c,'request',side_effect=error), patch.object(c,'emit') as emit, patch.object(c.time,'sleep',side_effect=stop):
            with self.assertRaises(KeyboardInterrupt): c.twitch_loop()
        self.assertEqual(emit.call_args.args[0]['status'],'error')
        self.assertNotIn('private',str(emit.call_args))
if __name__=='__main__': unittest.main()
