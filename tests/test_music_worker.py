import json
import os
import subprocess
import sys
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BACKEND_DIR = os.path.join(ROOT, 'backend')
if BACKEND_DIR not in sys.path:
    sys.path.insert(0, BACKEND_DIR)

import music_index  # noqa: E402
import music_thumbs  # noqa: E402
import music_worker  # noqa: E402


class TestMusicWorker(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.cfg_home = os.path.join(self.tmp.name, 'config')
        self.music_dir = os.path.join(self.tmp.name, 'music')
        os.makedirs(self.cfg_home, exist_ok=True)
        os.makedirs(self.music_dir, exist_ok=True)
        self.env = os.environ.copy()
        self.env['XDG_CONFIG_HOME'] = self.cfg_home
        self.env['XDG_CACHE_HOME'] = os.path.join(self.tmp.name, 'cache')

    def tearDown(self):
        self.tmp.cleanup()

    def test_persistent_session_roundtrip(self):
        with subprocess.Popen(
            [sys.executable, os.path.join(BACKEND_DIR, 'music_worker.py')],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            env=self.env,
        ) as proc:
            try:
                ready = json.loads(proc.stdout.readline())
                self.assertEqual(ready.get('event'), 'ready')
                self.assertEqual(ready.get('version'), 1)

                def rpc(req_id, cmd, args=None, payload=None):
                    msg = {'id': req_id, 'cmd': cmd}
                    if args is not None:
                        msg['args'] = args
                    if payload is not None:
                        msg['payload'] = payload
                    proc.stdin.write(json.dumps(msg) + '\n')
                    proc.stdin.flush()
                    return json.loads(proc.stdout.readline())

                # 1. Ping
                r1 = rpc(1, 'ping')
                self.assertTrue(r1['ok'])
                self.assertEqual(r1['id'], 1)
                self.assertTrue(r1['result']['pong'])

                # 2. List playlists (fast)
                r2 = rpc(2, 'list', [self.music_dir, '--fast'])
                self.assertTrue(r2['ok'])
                self.assertEqual(r2['id'], 2)
                self.assertIn('playlists', r2['result'])

                # 3. Create & delete playlist in same persistent worker
                r3 = rpc(3, 'create', ['Worker Test'])
                self.assertTrue(r3['ok'])
                pl_id = r3['result'].get('playlistId')
                self.assertTrue(pl_id)

                r4 = rpc(4, 'delete', [pl_id])
                self.assertTrue(r4['ok'])

                # 4. Save & load session state via payload
                r5 = rpc(5, 'save-state', payload={
                    'playlistId': '__folder__',
                    'trackPath': '',
                    'positionMs': 1234,
                    'viewMode': 'albums',
                    'sortMode': 'title',
                })
                self.assertTrue(r5['ok'])

                r6 = rpc(6, 'load-state')
                self.assertTrue(r6['ok'])
                self.assertEqual(r6['result']['state']['viewMode'], 'albums')
                self.assertEqual(r6['result']['state']['sortMode'], 'title')

                # 5. Enrich status
                r7 = rpc(7, 'enrich-status')
                self.assertTrue(r7['ok'])
                self.assertIn('config', r7['result'])

                # 6. Unknown command does not crash worker
                r8 = rpc(8, 'does-not-exist')
                self.assertFalse(r8['ok'])
                self.assertEqual(r8['result']['error'], 'unknown-command')

                # 7. Worker still alive after error -> shutdown cleanly
                r9 = rpc(9, 'shutdown')
                self.assertTrue(r9['ok'])
                proc.wait(timeout=5)
                self.assertEqual(proc.returncode, 0)
            finally:
                if proc.poll() is None:
                    proc.kill()
                    proc.wait(timeout=3)

    def test_invalid_json_line_handled_safely(self):
        resp = music_worker.handle_request_line('{not valid json')
        self.assertFalse(resp['ok'])
        self.assertEqual(resp['result']['error'], 'invalid-json')

    def test_persistent_sqlite_connection_reuse(self):
        cache_root = os.path.join(self.tmp.name, 'cache-sql')
        db_path = music_index.default_index_path(cache_root=cache_root)
        conn0 = music_index.open_db(db_path)
        conn0.close()
        music_index.enable_persistent_connections(True)
        try:
            c1 = music_index.get_read_db(db_path)
            music_index.release_read_db(c1)
            c2 = music_index.get_read_db(db_path)
            self.assertIs(c1, c2, 'Persistent SQLite mode must reuse warm read connection')
            music_index.release_read_db(c2)
        finally:
            music_index.enable_persistent_connections(False)

    def test_thumbnail_cache_resizes_large_cover(self):
        try:
            from PIL import Image
        except Exception:
            self.skipTest('Pillow not installed')
        cover_path = os.path.join(self.tmp.name, 'big_cover.png')
        img = Image.new('RGB', (1200, 1200), color=(40, 120, 200))
        # Add noise-like stripes so PNG exceeds SMALL_FILE_THRESHOLD_BYTES
        px = img.load()
        for y in range(0, 1200, 2):
            for x in range(0, 1200, 2):
                px[x, y] = ((x * 7) % 256, (y * 11) % 256, ((x + y) * 5) % 256)
        img.save(cover_path, format='PNG', compress_level=0)
        self.assertGreater(os.path.getsize(cover_path), music_thumbs.SMALL_FILE_THRESHOLD_BYTES)

        cache_root = os.path.join(self.tmp.name, 'cache-thumbs')
        music_thumbs.clear_memory_cache()
        uri1 = music_thumbs.thumbnail_url(cover_path, max_size=256, cache_root=cache_root)
        self.assertTrue(uri1.startswith('file://'))
        self.assertIn('/thumbs/', uri1)
        self.assertTrue(uri1.endswith('.jpg') or uri1.endswith('.png'), f'Thumbnail must be Qt6-native jpg/png, got {uri1}')
        thumb_file = uri1[len('file://'):]
        self.assertTrue(os.path.isfile(thumb_file))
        with Image.open(thumb_file) as t_img:
            self.assertLessEqual(max(t_img.size), 256)
        # Second call hits cache and returns identical URI
        uri2 = music_thumbs.thumbnail_url(cover_path, max_size=256, cache_root=cache_root)
        self.assertEqual(uri1, uri2)

    def test_thumbnail_url_passthrough_for_small_or_missing_files(self):
        self.assertEqual(music_thumbs.thumbnail_url(''), '')
        self.assertEqual(music_thumbs.thumbnail_url(os.path.join(self.tmp.name, 'nope.jpg')), '')
        small_path = os.path.join(self.tmp.name, 'tiny.jpg')
        with open(small_path, 'wb') as f:
            f.write(b'\xff\xd8\xff\xd9')
        uri = music_thumbs.thumbnail_url(small_path, cache_root=os.path.join(self.tmp.name, 'cache-t'))
        self.assertTrue(uri.startswith('file://'))
        self.assertTrue(uri.endswith('/tiny.jpg'))

    def test_artists_view_and_hd_genre_filters(self):
        cache_root = os.path.join(self.tmp.name, 'cache-artists')
        db_path = music_index.default_index_path(cache_root=cache_root)
        conn = music_index.open_db(db_path)
        rows = [
            ('/m/dp/ram/01.flac', '/m', '/m/dp/ram', 'ram', '01.flac', 'Give Life Back to Music', 'Daft Punk', 'Daft Punk', 'Random Access Memories', 'daft punk::random access memories', 1, 1, '2013', 'Electronic', 274.0, 'FLAC', 'FLAC', 1, 96000, 24, 0, 2, 'give life back to music daft punk random access memories electronic'),
            ('/m/dp/disc/01.mp3', '/m', '/m/dp/disc', 'disc', '01.mp3', 'One More Time', 'Daft Punk', 'Daft Punk', 'Discovery', 'daft punk::discovery', 1, 1, '2001', 'Electronic', 320.0, 'MP3', 'MP3', 0, 44100, 16, 320, 2, 'one more time daft punk discovery electronic'),
            ('/m/md/kob/01.flac', '/m', '/m/md/kob', 'kob', '01.flac', 'So What', 'Miles Davis', 'Miles Davis', 'Kind of Blue', 'miles davis::kind of blue', 1, 1, '1959', 'Jazz', 562.0, 'FLAC', 'FLAC', 1, 44100, 16, 0, 2, 'so what miles davis kind of blue jazz'),
        ]
        conn.executemany(
            '''INSERT INTO tracks(
                path, source_root, folder_path, album_folder, file_name,
                title, artist, album_artist, album, album_key,
                disc_number, track_number, year, genre, duration,
                format, codec, lossless, sample_rate, bit_depth, bitrate_kbps, channels, search_blob
            ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)''',
            rows,
        )
        conn.commit()
        conn.close()

        # 1. Artists grouping
        groups = music_index.query_groups(mode='artists', cache_root=cache_root)
        self.assertTrue(groups['ok'])
        self.assertEqual(groups['totalCount'], 2)
        by_title = {g['title']: g for g in groups['groups']}
        self.assertIn('Daft Punk', by_title)
        self.assertIn('Miles Davis', by_title)
        self.assertEqual(by_title['Daft Punk']['count'], 2)
        self.assertTrue(by_title['Daft Punk']['key'].startswith('art:'))
        self.assertIn('2', by_title['Daft Punk']['subtitle'])

        # 2. Artist detail tracks
        dp_tracks = music_index.query_group_tracks(
            mode='artists',
            group_key=by_title['Daft Punk']['key'],
            cache_root=cache_root,
        )
        self.assertTrue(dp_tracks['ok'])
        self.assertEqual(dp_tracks['count'], 2)

        # 3. HD (lossless) filter
        hd_tracks = music_index.query_tracks(lossless_only=True, cache_root=cache_root)
        self.assertEqual(hd_tracks['totalCount'], 2)
        self.assertTrue(all(t.get('lossless') for t in hd_tracks['tracks']))

        # 4. Genre filter + combined HD & Genre
        jazz_tracks = music_index.query_tracks(genre='Jazz', cache_root=cache_root)
        self.assertEqual(jazz_tracks['totalCount'], 1)
        self.assertEqual(jazz_tracks['tracks'][0]['title'], 'So What')

        elec_hd = music_index.query_tracks(lossless_only=True, genre='Electronic', cache_root=cache_root)
        self.assertEqual(elec_hd['totalCount'], 1)
        self.assertEqual(elec_hd['tracks'][0]['title'], 'Give Life Back to Music')

        # 5. Genre catalog
        genres_res = music_index.list_genres(cache_root=cache_root)
        self.assertTrue(genres_res['ok'])
        genre_map = {g['name']: g['count'] for g in genres_res['genres']}
        self.assertEqual(genre_map.get('Electronic'), 2)
        self.assertEqual(genre_map.get('Jazz'), 1)


if __name__ == '__main__':
    unittest.main()
