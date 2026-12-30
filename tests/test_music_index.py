import os
from pathlib import Path
import struct
import tempfile
import time
import unittest
import wave

from backend import music_index as mi
from backend import music_library as ml


def _write_wav(path, duration_sec=0.3, sample_rate=8000):
    path.parent.mkdir(parents=True, exist_ok=True)
    n_frames = int(duration_sec * sample_rate)
    with wave.open(str(path), 'wb') as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        wf.writeframes(b'\x00\x00' * n_frames)


def _write_mp3_no_tags(path):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(b'\xff\xfb\x90\x00' + b'\x00' * 128)


class TestMusicIndex(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.root = Path(self._tmp.name)
        self.music = self.root / 'library'
        self.pl_dir = self.root / 'playlists'
        self.cache = self.root / 'cache'
        self.music.mkdir()
        self.pl_dir.mkdir()
        self.cache.mkdir()

    def tearDown(self):
        self._tmp.cleanup()

    def test_deep_folders_12_levels_and_symlink_cycle_guard(self):
        # 12 nested subdirectories deep (exceeds historical limit of 6)
        deep = self.music
        for i in range(1, 13):
            deep = deep / f'lvl_{i:02d}'
        deep.mkdir(parents=True)
        t_deep = deep / '01 - Deep Track.wav'
        _write_wav(t_deep)

        # Symlink cycle back to root must not loop infinitely
        loop_link = deep / 'loop_back'
        os.symlink(str(self.music), str(loop_link))

        res = ml.sync_library_index(str(self.music), pl_dir=self.pl_dir, cache_root=self.cache, use_default_dir=False)
        self.assertTrue(res['ok'])
        self.assertEqual(res['total'], 1)
        self.assertEqual(res['added'], 1)

        # Second incremental sync skips unchanged file completely
        res2 = ml.sync_library_index(str(self.music), pl_dir=self.pl_dir, cache_root=self.cache, use_default_dir=False)
        self.assertEqual(res2['added'], 0)
        self.assertEqual(res2['updated'], 0)
        self.assertEqual(res2['unchanged'], 1)

    def test_multidisc_album_grouping_and_parent_or_scans_cover(self):
        # Stray image at library root MUST NOT pollute albums below
        (self.music / 'cover.jpg').write_bytes(b'\xff\xd8\xff\xe0root')

        # Multi-disc album with cover.png in parent Album folder
        album_dir = self.music / 'Daft Artist' / 'Discovery Live (2020)'
        cd1 = album_dir / 'CD1'
        cd2 = album_dir / 'Disc 2'
        _write_wav(cd1 / '02 - Second.wav')
        _write_wav(cd1 / '01 - First.wav')
        _write_wav(cd2 / '01 - Encore.wav')
        parent_cover = album_dir / 'cover.png'
        parent_cover.write_bytes(b'\x89PNG\r\n\x1a\nparent')

        # Second album with cover inside dedicated Scans/ subfolder
        alb2 = self.music / 'Ambient Artist' / 'Quiet Hours'
        _write_mp3_no_tags(alb2 / '01 - Dawn.mp3')
        scans_cover = alb2 / 'Scans' / 'front.webp'
        scans_cover.parent.mkdir(parents=True, exist_ok=True)
        scans_cover.write_bytes(b'RIFF1234WEBP')

        # Track directly in root (no album subfolder) must NOT inherit root cover.jpg
        _write_wav(self.music / 'loose_single.wav')

        sync = ml.sync_library_index(str(self.music), pl_dir=self.pl_dir, cache_root=self.cache, use_default_dir=False)
        self.assertEqual(sync['total'], 5)

        groups = ml.query_library_groups('__folder__', mode='albums', folder_path=str(self.music), pl_dir=self.pl_dir, cache_root=self.cache, use_default_dir=False)
        self.assertTrue(groups['ok'])
        by_title = {g['title']: g for g in groups['groups']}
        self.assertIn('Discovery Live', by_title)
        disc_group = by_title['Discovery Live']
        # CD1 + Disc 2 unified into ONE album of 3 tracks with parent cover & inferred year/artist
        self.assertEqual(disc_group['count'], 3)
        self.assertTrue(disc_group['coverUrl'].endswith('cover.png'))
        self.assertEqual(disc_group['year'], '2020')
        self.assertIn('Daft Artist', disc_group['subtitle'])

        # Album tracks sorted by (discNumber, trackNumber)
        gtr = ml.query_library_group_tracks('__folder__', mode='albums', group_key=disc_group['key'], folder_path=str(self.music), pl_dir=self.pl_dir, cache_root=self.cache, use_default_dir=False)
        self.assertEqual([t['title'] for t in gtr['tracks']], ['First', 'Second', 'Encore'])
        self.assertEqual([t['discNumber'] for t in gtr['tracks']], [1, 1, 2])
        self.assertEqual(gtr['tracks'][0]['coverSource'], 'parent')

        # Scans/ cover discovered for Quiet Hours
        self.assertIn('Quiet Hours', by_title)
        self.assertTrue(by_title['Quiet Hours']['coverUrl'].endswith('front.webp'))

    def test_sql_pagination_search_sort_and_large_scale_50k_query_speed(self):
        # Populate 50,000 synthetic rows directly into SQLite to validate 50K+ query speed & pagination
        db_path = mi.default_index_path(cache_root=self.cache)
        conn = mi.open_db(db_path)
        rows = []
        for i in range(50000):
            alb_id = i // 10
            artist = f'Artist {alb_id % 500:03d}'
            album = f'Album {alb_id:04d}'
            title = f'Track {(i % 10) + 1:02d} Écho {i}'
            lossless = 1 if (i % 4 == 0) else 0
            blob = mi.normalize_search_text(f'{title} {artist} {album} {"flac" if lossless else "mp3"}')
            rows.append((
                f'/mega/a{alb_id:04d}/t{i:05d}.{"flac" if lossless else "mp3"}',
                '/mega',
                f'/mega/a{alb_id:04d}',
                f'/mega/a{alb_id:04d}',
                f't{i:05d}',
                1000, 1024,
                title, artist, artist, album, f'alb:album {alb_id:04d}',
                1, (i % 10) + 1, '2024', 'Synth', 210.0,
                'FLAC' if lossless else 'MP3', 'FLAC' if lossless else 'MP3',
                lossless, 48000, 24 if lossless else 0, 320 if not lossless else 0, 2,
                '', '', blob,
            ))
        with conn:
            conn.executemany('''
                INSERT INTO tracks (
                    path, source_root, folder_path, album_folder, file_name,
                    mtime_ns, size, title, artist, album_artist, album, album_key,
                    disc_number, track_number, year, genre, duration, format, codec,
                    lossless, sample_rate, bit_depth, bitrate_kbps, channels,
                    cover_path, cover_source, search_blob
                ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
            ''', rows)
        conn.close()

        t0 = time.monotonic()
        stats = mi.library_stats(cache_root=self.cache)
        page1 = mi.query_tracks(search='echo 49999', sort_mode='title', offset=0, limit=50, cache_root=self.cache)
        albums_p1 = mi.query_groups(mode='albums', offset=0, limit=100, cache_root=self.cache)
        lossless_p1 = mi.query_tracks(lossless_only=True, sort_mode='lossless', offset=0, limit=100, cache_root=self.cache)
        elapsed_ms = (time.monotonic() - t0) * 1000.0

        self.assertEqual(stats['totalCount'], 50000)
        self.assertEqual(stats['losslessCount'], 12500)
        self.assertEqual(stats['albumCount'], 5000)
        self.assertEqual(page1['totalCount'], 1)
        self.assertEqual(page1['tracks'][0]['title'], 'Track 10 Écho 49999')
        self.assertEqual(albums_p1['totalCount'], 5000)
        self.assertTrue(albums_p1['hasMore'])
        self.assertEqual(len(albums_p1['groups']), 100)
        self.assertEqual(lossless_p1['totalCount'], 12500)
        self.assertTrue(lossless_p1['hasMore'])
        # All 4 SQL queries combined over 50,000 tracks must stay well under 2 seconds
        self.assertLess(elapsed_ms, 2000.0)

    def test_streaming_progress_callback_emits_phases_and_done(self):
        alb = self.music / 'Band' / 'Album'
        _write_wav(alb / '01 - A.wav')
        _write_wav(alb / '02 - B.wav')
        events = []
        res = ml.sync_library_index(
            str(self.music),
            pl_dir=self.pl_dir,
            cache_root=self.cache,
            use_default_dir=False,
            progress_cb=events.append,
        )
        self.assertTrue(res['ok'])
        self.assertEqual(res['event'], 'done')
        phases = [e.get('phase') for e in events]
        self.assertIn('discovering', phases)
        self.assertIn('indexing', phases)

    def test_az_letter_jump_groups_and_tracks(self):
        for folder_name, track_name in (
            ('01_Intro', '01 - Alpha.wav'),
            ('Daft Punk', '01 - Discovery.wav'),
            ('Électro Pulse', '01 - Echo.wav'),
            ('Muse', '01 - Knights.wav'),
            ('Radiohead', '01 - Paranoid.wav'),
            ('Zelda OST', '01 - Zelda.wav'),
        ):
            _write_wav(self.music / folder_name / track_name)

        ml.sync_library_index(str(self.music), pl_dir=self.pl_dir, cache_root=self.cache, use_default_dir=False)

        # Folders sorted by basename with accent folding: 01_Intro(0), Daft Punk(1), Électro Pulse(2), Muse(3), Radiohead(4), Zelda OST(5)
        j_e = mi.query_groups(mode='folders', letter='E', limit=10, cache_root=self.cache)
        self.assertEqual(j_e['letter'], 'E')
        self.assertEqual(j_e['jumpIndex'], 2)
        self.assertEqual(j_e['offset'], 0)  # page-aligned (2 // 10 * 10 = 0), so items before E remain scrollable!
        self.assertEqual(j_e['groups'][j_e['jumpIndex'] - j_e['offset']]['title'], 'Électro Pulse')

        j_m = mi.query_groups(mode='folders', letter='M', limit=2, cache_root=self.cache)
        self.assertEqual(j_m['jumpIndex'], 3)
        self.assertEqual(j_m['offset'], 2)  # page-aligned (3 // 2 * 2 = 2) -> contains Électro Pulse(2) & Muse(3)
        self.assertEqual(j_m['groups'][j_m['jumpIndex'] - j_m['offset']]['title'], 'Muse')
        self.assertTrue(j_m['hasPrev'])
        self.assertTrue(j_m['hasMore'])
        # Next page continues cleanly from aligned offset 4 -> Radiohead(4), Zelda OST(5)
        j_next = mi.query_groups(mode='folders', offset=4, limit=2, cache_root=self.cache)
        self.assertEqual(j_next['groups'][0]['title'], 'Radiohead')
        self.assertEqual(j_next['groups'][1]['title'], 'Zelda OST')
        self.assertFalse(j_next['hasMore'])

        # Tracks A-Z jump automatically sorts alphabetically when sort_mode is custom & returns page-aligned jumpIndex
        t_p = mi.query_tracks(sort_mode='custom', letter='P', limit=2, cache_root=self.cache)
        self.assertEqual(t_p['sortMode'], 'title')
        self.assertEqual(t_p['jumpIndex'], 4)
        self.assertEqual(t_p['offset'], 4)
        self.assertTrue(t_p['hasPrev'])
        self.assertEqual(t_p['tracks'][0]['title'], 'Paranoid')

        # '#' jumps back to index 0
        t_hash = mi.query_tracks(sort_mode='title', letter='#', limit=10, cache_root=self.cache)
        self.assertEqual(t_hash['jumpIndex'], 0)
        self.assertEqual(t_hash['offset'], 0)
        self.assertFalse(t_hash['hasPrev'])

        # query_random_tracks draws across full library, excludes current track, and respects search filter
        all_tr = mi.query_tracks(limit=20, cache_root=self.cache)['tracks']
        excl = all_tr[0]['path']
        rnd = mi.query_random_tracks(limit=5, exclude_path=excl, cache_root=self.cache)
        self.assertTrue(rnd['ok'])
        self.assertEqual(rnd['totalCount'], 6)
        self.assertEqual(len(rnd['tracks']), 5)
        self.assertNotIn(excl, [t['path'] for t in rnd['tracks']])

        rnd_filtered = mi.query_random_tracks(search='zelda', limit=10, cache_root=self.cache)
        self.assertEqual(rnd_filtered['totalCount'], 1)
        self.assertEqual(rnd_filtered['tracks'][0]['title'], 'Zelda')

    def test_manual_cover_refresh_and_back_cover_detection(self):
        alb = self.music / 'Daft Punk' / 'Homework'
        alb.mkdir(parents=True, exist_ok=True)
        _write_wav(alb / '01 - Daftendirekt.wav')

        # Initial scan: no covers yet
        ml.sync_library_index(str(self.music), pl_dir=self.pl_dir, cache_root=self.cache, use_default_dir=False)
        tr = mi.query_tracks(cache_root=self.cache)['tracks'][0]
        self.assertEqual(tr['coverPath'], '')
        self.assertEqual(tr['backCoverPath'], '')

        # User drops back.jpg first -> must NOT be used as front cover, only as backCoverPath!
        back_file = alb / 'back.jpg'
        back_file.write_bytes(b'\xff\xd8\xff\xe0FAKEBACK')
        ml.sync_library_index(str(self.music), pl_dir=self.pl_dir, cache_root=self.cache, use_default_dir=False)
        tr2 = mi.query_tracks(cache_root=self.cache)['tracks'][0]
        self.assertEqual(tr2['coverPath'], '')
        self.assertEqual(tr2['backCoverPath'], str(back_file))
        self.assertTrue(tr2['backCoverUrl'].startswith('file://'))

        # User drops cover.jpg manually (without touching audio file) -> Re-index detects it immediately
        front_file = alb / 'cover.jpg'
        front_file.write_bytes(b'\xff\xd8\xff\xe0FAKEFRONT')
        res = ml.sync_library_index(str(self.music), pl_dir=self.pl_dir, cache_root=self.cache, use_default_dir=False)
        self.assertEqual(res['updated'], 1)
        tr3 = mi.query_tracks(cache_root=self.cache)['tracks'][0]
        self.assertEqual(tr3['coverPath'], str(front_file))
        self.assertEqual(tr3['coverSource'], 'folder')
        self.assertTrue(tr3['coverFullUrl'].startswith('file://'))
        self.assertEqual(tr3['backCoverPath'], str(back_file))

    def test_accented_artist_group_lookup(self):
        alb1 = self.music / 'Céline Dion' / 'D’eux'
        alb2 = self.music / 'Édith Piaf' / 'La Vie en rose'
        alb1.mkdir(parents=True, exist_ok=True)
        alb2.mkdir(parents=True, exist_ok=True)
        _write_wav(alb1 / '01 - Pour que tu m’aimes encore.wav')
        _write_wav(alb2 / '01 - La Vie en rose.wav')

        ml.sync_library_index(str(self.music), pl_dir=self.pl_dir, cache_root=self.cache, use_default_dir=False)

        groups = mi.query_groups(mode='artists', cache_root=self.cache)
        self.assertTrue(groups['ok'])
        keys = {g['key'] for g in groups['groups']}
        self.assertIn('art:celine dion', keys)
        self.assertIn('art:edith piaf', keys)

        # Lookup works both with accent-stripped key (from QML jumpToTrackGroup) and accented key
        for qkey in ('art:celine dion', 'art:céline dion'):
            res = mi.query_group_tracks(mode='artists', group_key=qkey, cache_root=self.cache)
            self.assertTrue(res['ok'])
            self.assertEqual(res['count'], 1, f'Expected 1 track for {qkey}')
            self.assertEqual(res['tracks'][0]['artist'], 'Céline Dion')

        for qkey in ('art:edith piaf', 'art:édith piaf'):
            res = mi.query_group_tracks(mode='artists', group_key=qkey, cache_root=self.cache)
            self.assertTrue(res['ok'])
            self.assertEqual(res['count'], 1, f'Expected 1 track for {qkey}')
            self.assertEqual(res['tracks'][0]['artist'], 'Édith Piaf')

    def test_manual_cover_prioritized_in_artist_groups(self):
        import music_enrich as me
        alb1 = self.music / 'Daft Punk' / 'Album A'
        alb2 = self.music / 'Daft Punk' / 'Album Z'
        alb1.mkdir(parents=True, exist_ok=True)
        alb2.mkdir(parents=True, exist_ok=True)
        t1 = alb1 / '01 - Track A.wav'
        t2 = alb2 / '01 - Track Z.wav'
        _write_wav(t1)
        _write_wav(t2)
        old_cover = alb2 / 'zzz_cover.jpg'
        old_cover.write_bytes(b'\xff\xd8\xff\xe0OLD')
        manual_cover = self.cache / 'aaa_manual.jpg'
        manual_cover.parent.mkdir(parents=True, exist_ok=True)
        manual_cover.write_bytes(b'\xff\xd8\xff\xe0MANUAL')

        ml.sync_library_index(str(self.music), pl_dir=self.pl_dir, cache_root=self.cache, use_default_dir=False)
        res = me.apply_album_cover(str(t1), local_path=str(manual_cover), cache_root=self.cache)
        self.assertTrue(res['ok'])

        groups = mi.query_groups(mode='artists', cache_root=self.cache)
        self.assertEqual(len(groups['groups']), 1)
        self.assertTrue(groups['groups'][0]['coverUrl'].endswith('aaa_manual.jpg'))


if __name__ == '__main__':
    unittest.main()
