import sys
import tempfile
import threading
import unittest
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'backend'))
import favorites as f

class FavoriteTests(unittest.TestCase):
    def test_normalize(self):
        for name in ('@TwitchDev', ' TwitchDev ', 'https://www.twitch.tv/TwitchDev'):
            self.assertEqual(f.normalize(name), 'twitchdev')
    def test_reject(self):
        for name in ('<script>', 'https://example.com/twitchdev', 'https://twitch.tv/a/b', 'a?b', '', None):
            with self.assertRaises(ValueError): f.normalize(name)
    def test_add_remove_select(self):
        state = {'channels': [], 'selected': ''}
        state = f.change(state, 'add', 'One')
        state = f.change(state, 'add', 'Two')
        state = f.change(state, 'add', 'TWO')
        self.assertEqual(state, {'channels': ['one', 'two'], 'selected': 'two'})
        state = f.change(state, 'select', 'one')
        self.assertEqual(state['selected'], 'one')
        state = f.change(state, 'remove', 'one')
        self.assertEqual(state['selected'], 'two')
    def test_persistence(self):
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / 'favorites.json'
            self.assertEqual(f.load(path)['channels'], [])
            state = f.change(f.load(path), 'add', 'twitchdev')
            f.save(path, state)
            self.assertEqual(f.load(path), state)
            self.assertEqual(path.stat().st_mode & 0o777, 0o600)
    def test_concurrent_transactions(self):
        from concurrent.futures import ThreadPoolExecutor
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / 'favorites.json'
            with ThreadPoolExecutor(max_workers=8) as pool:
                list(pool.map(lambda i: f.transact(path, 'add', 'user' + str(i)), range(40)))
            self.assertEqual(set(f.load(path)['channels']), {'user' + str(i) for i in range(40)})

    def test_migration(self):
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / 'favorites.json'
            legacy = {'channels': ['one', 'two'], 'selected': 'two'}
            f.save(path, legacy)
            self.assertEqual(f.transact(path, 'load'), legacy)
            migrated = f.read_model(path)
            self.assertEqual(migrated['schemaVersion'], 1)
            self.assertEqual(migrated['favorites'][0], {'id': None, 'login': 'one', 'groupId': 'ungrouped'})
            f.transact(path, 'load')
            self.assertEqual(f.read_model(path), migrated)
            f.transact(path, 'add', 'three')
            self.assertEqual(f.load(path)['channels'], ['one', 'two', 'three'])

    def test_resolve_ids(self):
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / 'favorites.json'
            for login in ('one', 'two', 'three'):
                f.transact(path, 'add', login)
            f.transact(path, 'remove', 'three')
            f.transact(path, 'resolve_ids', {'one': '123', 'two': '123', 'three': '456'})
            f.transact(path, 'resolve_ids', {'one': '999', 'two': '456'})
            rows = f.read_model(path)['favorites']
            self.assertEqual([(r['login'], r['id']) for r in rows], [('one', '123'), ('two', '456')])

    def test_render(self):
        page = f.render({'channels':['twitchdev'], 'selected':'twitchdev'})
        self.assertIn('https://player.twitch.tv/?channel=twitchdev&amp;parent=127.0.0.1', page)
        self.assertIn('https://www.twitch.tv/embed/twitchdev/chat?parent=127.0.0.1', page)
        self.assertIn('grid-template-columns:repeat(2,minmax(0,1fr))', page)
        self.assertEqual(page.count('<iframe '), 2)
        self.assertNotIn('<iframe ', f.render({'channels':[], 'selected':''}))
    def test_http(self):
        with tempfile.TemporaryDirectory() as d:
            with f.make_server(Path(d)/'favorites.json') as server:
                t=threading.Thread(target=server.serve_forever, daemon=True); t.start()
                try:
                    origin='http://'+server.host; url=origin+server.route
                    with urllib.request.urlopen(url,timeout=3) as r:
                        self.assertEqual(r.status, 200)
                        self.assertIn('frame-ancestors', r.headers['Content-Security-Policy'])
                    body=urllib.parse.urlencode({'action':'add','channel':'TwitchDev'}).encode()
                    req=urllib.request.Request(url,data=body,headers={'Origin':origin})
                    with urllib.request.urlopen(req,timeout=3) as r:
                        self.assertIn(b'player.twitch.tv', r.read())
                    self.assertEqual(f.load(server.config)['selected'],'twitchdev')
                    with self.assertRaises(urllib.error.HTTPError) as err:
                        urllib.request.urlopen(urllib.request.Request(url,data=body,headers={'Origin':'https://example.com'}),timeout=3)
                    with err.exception:
                        self.assertEqual(err.exception.code,403)
                    with self.assertRaises(urllib.error.HTTPError) as err:
                        urllib.request.urlopen(origin+'/',timeout=3)
                    with err.exception:
                        self.assertEqual(err.exception.code,404)
                finally: server.shutdown(); t.join()

if __name__ == '__main__': unittest.main()
