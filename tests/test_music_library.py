import json
import math
import os
from pathlib import Path
import struct
import tempfile
import unittest
from unittest import mock
import wave

from backend import music_library as ml


def _write_test_wav(path, duration_sec=0.5, sample_rate=8000, freq=440.0, amp=0.8, sampwidth=2, channels=1):
    n_frames = int(duration_sec * sample_rate)
    with wave.open(str(path), 'wb') as wf:
        wf.setnchannels(channels)
        wf.setsampwidth(sampwidth)
        wf.setframerate(sample_rate)
        frames = bytearray()
        for i in range(n_frames):
            # Vary amplitude envelope across the file to verify waveform shape
            env = 0.2 + 0.8 * (i / max(1, n_frames - 1))
            val = amp * env * math.sin(2.0 * math.pi * freq * i / sample_rate)
            for _ in range(channels):
                if sampwidth == 1:
                    frames.append(max(0, min(255, int(128 + val * 127))))
                elif sampwidth == 2:
                    frames.extend(struct.pack('<h', max(-32768, min(32767, int(val * 32767)))))
                elif sampwidth == 3:
                    iv = max(-8388608, min(8388607, int(val * 8388607)))
                    if iv < 0:
                        iv += 1 << 24
                    frames.extend(bytes((iv & 0xFF, (iv >> 8) & 0xFF, (iv >> 16) & 0xFF)))
        wf.writeframes(bytes(frames))


def _write_minimal_flac(path, title='Lossless Song', artist='Studio Artist', album='Master Tape', sample_rate=48000, total_samples=480000):
    # STREAMINFO block (18 bytes min, standard 34 bytes)
    streaminfo = bytearray(34)
    # Pack sample_rate (20b), channels-1 (3b = 1 for stereo), bps-1 (5b = 23 for 24-bit), total_samples (36b)
    packed = ((sample_rate & 0xFFFFF) << 44) | (1 << 41) | (23 << 36) | (total_samples & 0xFFFFFFFFF)
    streaminfo[10:18] = packed.to_bytes(8, 'big')

    # VORBIS_COMMENT block
    vendor = b'edgedeck-test'
    comments = [f'TITLE={title}'.encode(), f'ARTIST={artist}'.encode(), f'ALBUM={album}'.encode()]
    vc = bytearray()
    vc.extend(struct.pack('<I', len(vendor)))
    vc.extend(vendor)
    vc.extend(struct.pack('<I', len(comments)))
    for c in comments:
        vc.extend(struct.pack('<I', len(c)))
        vc.extend(c)

    with open(path, 'wb') as fh:
        fh.write(b'fLaC')
        # Block 0 (STREAMINFO), not last
        fh.write(bytes((0x00, 0x00, 0x00, len(streaminfo))))
        fh.write(streaminfo)
        # Block 4 (VORBIS_COMMENT), last (0x84)
        fh.write(bytes((0x84, (len(vc) >> 16) & 0xFF, (len(vc) >> 8) & 0xFF, len(vc) & 0xFF)))
        fh.write(vc)


def _write_minimal_mp3_id3v2(path, title='Synth Track', artist='Retro Wave', album='Night'):
    frames = bytearray()
    for fid, text in ((b'TIT2', title), (b'TPE1', artist), (b'TALB', album)):
        payload = b'\x03' + text.encode('utf-8')
        frames.extend(fid)
        frames.extend(struct.pack('>I', len(payload)))
        frames.extend(b'\x00\x00')
        frames.extend(payload)
    size = len(frames)
    synchsafe = bytes((
        (size >> 21) & 0x7F,
        (size >> 14) & 0x7F,
        (size >> 7) & 0x7F,
        size & 0x7F,
    ))
    with open(path, 'wb') as fh:
        fh.write(b'ID3\x03\x00\x00' + synchsafe + frames + b'\xff\xfb\x90\x00' + b'\x00' * 64)


class TestMusicLibrary(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.root = Path(self._tmp.name)
        self.music_dir = self.root / 'music'
        self.pl_dir = self.root / 'playlists'
        self.cache_dir = self.root / 'cache'
        self.music_dir.mkdir()
        self.pl_dir.mkdir()
        self.cache_dir.mkdir()

    def tearDown(self):
        self._tmp.cleanup()

    def test_supported_audio_formats_lossy_and_lossless(self):
        for ext in ('.mp3', '.ogg', '.opus', '.aac', '.m4a', '.wma'):
            self.assertTrue(ml.is_audio_file('track' + ext))
            _, lossless = ml.format_info('track' + ext)
            self.assertFalse(lossless)
        for ext in ('.wav', '.flac', '.alac', '.aiff', '.wv', '.ape', '.dsf', '.caf'):
            self.assertTrue(ml.is_audio_file('track' + ext))
            _, lossless = ml.format_info('track' + ext)
            self.assertTrue(lossless)
        self.assertFalse(ml.is_audio_file('cover.jpg'))
        self.assertFalse(ml.is_audio_file('notes.txt'))

    def test_empty_audio_files_are_skipped_in_scan_and_flagged_in_probe(self):
        empty_mp3 = self.music_dir / '00 - broken.mp3'
        empty_mp3.write_bytes(b'')
        good_wav = self.music_dir / '01 - valid.wav'
        _write_test_wav(good_wav)
        scanned = ml.scan_audio_folder(str(self.music_dir))
        self.assertEqual(scanned, [str(good_wav)])
        probed = ml.probe_track(str(empty_mp3))
        self.assertTrue(probed['empty'])
        self.assertFalse(probed['exists'])
        self.assertEqual(probed['url'], '')

    def test_folder_cover_art_detection_formats_and_priority(self):
        # All common image formats recognized
        for ext in ('.jpg', '.jpeg', '.png', '.webp', '.bmp', '.gif', '.avif', '.tiff', '.tif', '.jfif', '.jxl', '.heic', '.svg'):
            self.assertTrue(ml.is_cover_image_file('art' + ext))
        self.assertFalse(ml.is_cover_image_file('track.flac'))

        album_dir = self.music_dir / 'Best Album'
        album_dir.mkdir()
        track = album_dir / '01 - Intro.wav'
        _write_test_wav(track)

        # Hidden or empty images are ignored
        (album_dir / '.cover.jpg').write_bytes(b'hidden')
        (album_dir / 'cover.png').write_bytes(b'')
        self.assertEqual(ml.find_folder_cover(str(track)), '')

        # Arbitrary image in folder is picked as fallback
        generic = album_dir / 'scan_01.webp'
        generic.write_bytes(b'RIFF1234WEBP')
        self.assertEqual(ml.find_folder_cover(str(track)), str(generic))

        # Standard cover name beats generic image
        front = album_dir / 'front.jpeg'
        front.write_bytes(b'\xff\xd8\xff\xe0')
        self.assertEqual(ml.find_folder_cover(str(track)), str(front))

        # Exact 'cover' beats 'front'
        cover = album_dir / 'Cover.PNG'
        cover.write_bytes(b'\x89PNG\r\n\x1a\n')
        self.assertEqual(ml.find_folder_cover(str(track)), str(cover))

        # Track-named image beats generic cover
        per_track = album_dir / '01 - Intro.avif'
        per_track.write_bytes(b'ftypavif')
        self.assertEqual(ml.find_folder_cover(str(track)), str(per_track))

        # probe_track exposes coverUrl and coverPath
        info = ml.probe_track(str(track), cover_cache={})
        self.assertEqual(info['coverPath'], str(per_track))
        self.assertTrue(info['coverUrl'].startswith('file://'))

    def test_probe_wav_flac_mp3_metadata(self):
        wav_p = self.music_dir / '01 - Acoustic - Intro.wav'
        _write_test_wav(wav_p, duration_sec=0.5, sample_rate=16000, sampwidth=2, channels=2)
        wav_info = ml.probe_track(str(wav_p))
        self.assertEqual(wav_info['format'], 'WAV')
        self.assertTrue(wav_info['lossless'])
        self.assertEqual(wav_info['sampleRate'], 16000)
        self.assertEqual(wav_info['bitDepth'], 16)
        self.assertAlmostEqual(wav_info['duration'], 0.5, places=1)
        self.assertEqual(wav_info['artist'], 'Acoustic')
        self.assertEqual(wav_info['title'], 'Intro')

        flac_p = self.music_dir / 'master.flac'
        _write_minimal_flac(flac_p)
        flac_info = ml.probe_track(str(flac_p))
        self.assertEqual(flac_info['format'], 'FLAC')
        self.assertTrue(flac_info['lossless'])
        self.assertEqual(flac_info['title'], 'Lossless Song')
        self.assertEqual(flac_info['artist'], 'Studio Artist')
        self.assertEqual(flac_info['album'], 'Master Tape')
        self.assertEqual(flac_info['bitDepth'], 24)
        self.assertEqual(flac_info['sampleRate'], 48000)
        self.assertAlmostEqual(flac_info['duration'], 10.0, places=1)

        mp3_p = self.music_dir / 'song.mp3'
        _write_minimal_mp3_id3v2(mp3_p)
        mp3_info = ml.probe_track(str(mp3_p))
        self.assertEqual(mp3_info['format'], 'MP3')
        self.assertFalse(mp3_info['lossless'])
        self.assertEqual(mp3_info['title'], 'Synth Track')
        self.assertEqual(mp3_info['artist'], 'Retro Wave')
        self.assertEqual(mp3_info['album'], 'Night')

    def test_wav_waveform_extraction_and_disk_cache(self):
        wav_p = self.music_dir / 'ramp.wav'
        _write_test_wav(wav_p, duration_sec=0.8, sample_rate=8000, sampwidth=2, channels=1)
        res = ml.extract_waveform(str(wav_p), bar_count=48, cache_dir=self.cache_dir)
        self.assertTrue(res['ok'])
        self.assertEqual(res['source'], 'wav')
        self.assertFalse(res['cached'])
        self.assertEqual(len(res['bars']), 48)
        # Ramp increases from start to end
        self.assertLess(sum(res['bars'][:8]) / 8, sum(res['bars'][-8:]) / 8)

        # Second call hits cache
        res2 = ml.extract_waveform(str(wav_p), bar_count=48, cache_dir=self.cache_dir)
        self.assertTrue(res2['ok'])
        self.assertTrue(res2['cached'])
        self.assertEqual(res2['bars'], res['bars'])

        # 24-bit stereo WAV also supported natively
        wav24 = self.music_dir / 'hi24.wav'
        _write_test_wav(wav24, duration_sec=0.3, sample_rate=8000, sampwidth=3, channels=2)
        res24 = ml.extract_waveform(str(wav24), bar_count=32, cache_dir=self.cache_dir)
        self.assertTrue(res24['ok'])
        self.assertEqual(res24['source'], 'wav')
        self.assertEqual(len(res24['bars']), 32)

    def test_waveform_fallback_when_ffmpeg_absent(self):
        flac_p = self.music_dir / 'demo.flac'
        _write_minimal_flac(flac_p)
        res = ml.extract_waveform(str(flac_p), bar_count=64, cache_dir=self.cache_dir, ffmpeg_bin='/nonexistent/ffmpeg')
        self.assertTrue(res['ok'])
        self.assertEqual(res['source'], 'fallback')
        self.assertEqual(len(res['bars']), 64)
        self.assertTrue(all(0.0 <= b <= 1.0 for b in res['bars']))

    def test_standard_playlist_parsers_m3u_pls_xspf(self):
        t1 = self.music_dir / 'track1.mp3'
        t2 = self.music_dir / 'sub' / 'track2.flac'
        t2.parent.mkdir()
        _write_minimal_mp3_id3v2(t1, title='One', artist='A')
        _write_minimal_flac(t2, title='Two', artist='B')

        # M3U8 with relative path and file:// URI
        m3u_p = self.music_dir / 'mix.m3u8'
        m3u_p.write_text(
            '#EXTM3U\n'
            '#EXTINF:180,A - One\n'
            'track1.mp3\n'
            '#EXTINF:240,B - Two\n'
            f'{t2.as_uri()}\n',
            encoding='utf-8',
        )
        parsed_m3u = ml.parse_playlist_file(str(m3u_p))
        self.assertEqual(len(parsed_m3u), 2)
        self.assertEqual(parsed_m3u[0][0], str(t1))
        self.assertEqual(parsed_m3u[1][0], str(t2))

        # PLS
        pls_p = self.music_dir / 'radio.pls'
        pls_p.write_text(
            '[playlist]\n'
            'File2=sub/track2.flac\n'
            'Title2=B - Two\n'
            'Length2=240\n'
            'File1=track1.mp3\n'
            'Title1=A - One\n'
            'Length1=180\n'
            'NumberOfEntries=2\n'
            'Version=2\n',
            encoding='utf-8',
        )
        parsed_pls = ml.parse_playlist_file(str(pls_p))
        self.assertEqual([e[0] for e in parsed_pls], [str(t1), str(t2)])

        # XSPF
        xspf_p = self.music_dir / 'album.xspf'
        xspf_p.write_text(
            '<?xml version="1.0" encoding="UTF-8"?>\n'
            '<playlist version="1" xmlns="http://xspf.org/ns/0/">\n'
            '  <trackList>\n'
            f'    <track><location>{t1.as_uri()}</location><title>One</title><creator>A</creator><duration>180000</duration></track>\n'
            f'    <track><location>{t2.as_uri()}</location><title>Two</title><creator>B</creator><duration>240000</duration></track>\n'
            '  </trackList>\n'
            '</playlist>\n',
            encoding='utf-8',
        )
        parsed_xspf = ml.parse_playlist_file(str(xspf_p))
        self.assertEqual([e[0] for e in parsed_xspf], [str(t1), str(t2)])
        self.assertEqual(parsed_xspf[0][3], 180.0)

    def test_managed_playlist_crud_and_export_roundtrip(self):
        t1 = self.music_dir / 'a.wav'
        t2 = self.music_dir / 'b.flac'
        _write_test_wav(t1)
        _write_minimal_flac(t2)

        # Create
        created = ml.create_playlist('Mon Mix Lo-Fi', pl_dir=self.pl_dir)
        self.assertTrue(created['ok'])
        pl_id = created['playlistId']
        self.assertTrue(pl_id.startswith('managed:'))

        # Add tracks
        added = ml.add_tracks(pl_id, [str(t1), str(t2)], pl_dir=self.pl_dir)
        self.assertTrue(added['ok'])
        self.assertEqual(added['added'], 2)
        self.assertEqual(added['count'], 2)

        # Move track 1 -> 0
        moved = ml.move_track(pl_id, 1, 0, pl_dir=self.pl_dir)
        self.assertTrue(moved['ok'])
        loaded = ml.load_playlist(pl_id, folder_path=str(self.music_dir), pl_dir=self.pl_dir)
        self.assertEqual([t['path'] for t in loaded['tracks']], [str(t2), str(t1)])

        # Export to PLS & XSPF and re-parse
        exp_pls = self.root / 'out.pls'
        exp_xspf = self.root / 'out.xspf'
        self.assertTrue(ml.export_playlist(pl_id, str(exp_pls), pl_dir=self.pl_dir)['ok'])
        self.assertTrue(ml.export_playlist(pl_id, str(exp_xspf), pl_dir=self.pl_dir)['ok'])
        self.assertEqual(len(ml.parse_pls(str(exp_pls))), 2)
        self.assertEqual(len(ml.parse_xspf(str(exp_xspf))), 2)

        # Remove track 0 (never deletes actual audio file)
        removed = ml.remove_track(pl_id, 0, pl_dir=self.pl_dir)
        self.assertTrue(removed['ok'])
        self.assertEqual(removed['count'], 1)
        self.assertTrue(t2.is_file())

        # Rename
        renamed = ml.rename_playlist(pl_id, 'Mix Chill', pl_dir=self.pl_dir)
        self.assertTrue(renamed['ok'])
        new_id = renamed['playlistId']

        # Security: reject path traversal
        self.assertFalse(ml.delete_playlist('managed:../escape.m3u8', pl_dir=self.pl_dir)['ok'])

        # Delete managed playlist (audio files stay intact)
        deleted = ml.delete_playlist(new_id, pl_dir=self.pl_dir)
        self.assertTrue(deleted['ok'])
        self.assertTrue(t1.is_file())
        self.assertTrue(t2.is_file())

    def test_persistent_order_per_playlist_folder_and_external_file(self):
        t1 = self.music_dir / '01 - alpha.wav'
        t2 = self.music_dir / '02 - beta.wav'
        t3 = self.music_dir / '03 - gamma.wav'
        for p in (t1, t2, t3):
            _write_test_wav(p)

        # Folder playlist starts alphabetically
        loaded0 = ml.load_playlist('__folder__', folder_path=str(self.music_dir), pl_dir=self.pl_dir)
        self.assertEqual([t['path'] for t in loaded0['tracks']], [str(t1), str(t2), str(t3)])

        # Reorder folder: move index 2 -> 0 (gamma first)
        mv = ml.move_track('__folder__', 2, 0, folder_path=str(self.music_dir), pl_dir=self.pl_dir)
        self.assertTrue(mv['ok'])
        loaded1 = ml.load_playlist('__folder__', folder_path=str(self.music_dir), pl_dir=self.pl_dir)
        self.assertEqual([t['path'] for t in loaded1['tracks']], [str(t3), str(t1), str(t2)])

        # External .m3u playlist keeps its own independent saved order without modifying the .m3u file
        ext_m3u = self.music_dir / 'ext.m3u'
        original_content = '#EXTM3U\n01 - alpha.wav\n02 - beta.wav\n03 - gamma.wav\n'
        ext_m3u.write_text(original_content, encoding='utf-8')
        ext_id = 'file:' + str(ext_m3u)
        self.assertTrue(ml.move_track(ext_id, 0, 2, folder_path=str(self.music_dir), pl_dir=self.pl_dir)['ok'])
        loaded_ext = ml.load_playlist(ext_id, folder_path=str(self.music_dir), pl_dir=self.pl_dir)
        self.assertEqual([t['path'] for t in loaded_ext['tracks']], [str(t2), str(t3), str(t1)])
        # External file itself is untouched
        self.assertEqual(ext_m3u.read_text(encoding='utf-8'), original_content)
        # Folder order remains independent
        loaded_folder_again = ml.load_playlist('__folder__', folder_path=str(self.music_dir), pl_dir=self.pl_dir)
        self.assertEqual([t['path'] for t in loaded_folder_again['tracks']], [str(t3), str(t1), str(t2)])

    def test_import_and_list_playlists(self):
        t1 = self.music_dir / 'song.wav'
        _write_test_wav(t1)
        ext_pl = self.music_dir / 'ext.m3u'
        ext_pl.write_text('#EXTM3U\nsong.wav\n', encoding='utf-8')

        imp = ml.import_playlist(str(ext_pl), pl_dir=self.pl_dir)
        self.assertTrue(imp['ok'])
        self.assertEqual(imp['count'], 1)

        listed = ml.list_playlists(str(self.music_dir), pl_dir=self.pl_dir)
        self.assertTrue(listed['ok'])
        kinds = [p['kind'] for p in listed['playlists']]
        self.assertIn('folder', kinds)
        self.assertIn('managed', kinds)
        self.assertIn('file', kinds)

    def test_pickers_with_mocked_runner(self):
        t1 = self.music_dir / 'pick.flac'
        _write_minimal_flac(t1)
        res_dir = ml.pick_folder(
            str(self.music_dir),
            runner=lambda cmd: str(self.music_dir),
            which=lambda b: '/usr/bin/zenity' if b == 'zenity' else None,
        )
        self.assertTrue(res_dir['ok'])
        self.assertEqual(res_dir['path'], str(self.music_dir))

        res_files = ml.pick_audio_files(
            str(self.music_dir),
            runner=lambda cmd: (0, str(t1), ''),
            which=lambda b: '/usr/bin/zenity' if b == 'zenity' else None,
        )
        self.assertTrue(res_files['ok'])
        self.assertEqual(res_files['paths'], [str(t1)])

        # Multi-selection separated by '|' and clean short filter label for zenity
        seen_cmds = []
        with mock.patch.dict(os.environ, {'EDGE_LANG': 'fr'}):
            res_multi = ml.pick_audio_files(
                str(self.music_dir),
                runner=lambda cmd: (seen_cmds.append(cmd) or (0, f'{t1}|{t1}', '')),
                which=lambda b: '/usr/bin/zenity' if b == 'zenity' else None,
            )
        self.assertTrue(res_multi['ok'])
        self.assertEqual(len(res_multi['paths']), 2)
        self.assertIn('--separator=|', seen_cmds[0])
        self.assertTrue(any(arg.startswith('--file-filter=Fichiers audio | ') for arg in seen_cmds[0]))

        # Export picker appends format extension when omitted
        exp_target = self.root / 'exported_mix'
        res_exp = ml.pick_export_path(
            'Mon Mix', fmt='xspf', start_dir=str(self.music_dir),
            runner=lambda cmd: (0, str(exp_target), ''),
            which=lambda b: '/usr/bin/zenity' if b == 'zenity' else None,
        )
        self.assertTrue(res_exp['ok'])
        self.assertEqual(res_exp['path'], str(exp_target) + '.xspf')

    def test_wave2_dedup_add_tracks_and_stdin_batch(self):
        t1 = self.music_dir / 'a.wav'
        t2 = self.music_dir / 'b.flac'
        _write_test_wav(t1, duration_sec=0.5)
        _write_minimal_flac(t2, sample_rate=48000, total_samples=480000)

        created = ml.create_playlist('Batch Mix', pl_dir=self.pl_dir)
        pl_id = created['playlistId']
        # First add: 2 tracks + 1 duplicate inside same batch
        res1 = ml.add_tracks(pl_id, [str(t1), str(t2), str(t1)], pl_dir=self.pl_dir, cache_root=self.cache_dir)
        self.assertTrue(res1['ok'])
        self.assertEqual(res1['added'], 2)
        self.assertEqual(res1['skippedDuplicates'], 1)
        self.assertEqual(res1['count'], 2)
        self.assertGreater(res1['totalDuration'], 10.0)

        # Second add of identical paths: 0 added, 2 duplicates skipped
        res2 = ml.add_tracks(pl_id, [str(t1), str(t2)], pl_dir=self.pl_dir, cache_root=self.cache_dir)
        self.assertTrue(res2['ok'])
        self.assertEqual(res2['added'], 0)
        self.assertEqual(res2['skippedDuplicates'], 2)
        self.assertEqual(res2['count'], 2)

    def test_wave2_favorites_toggle_and_pinning(self):
        t1 = self.music_dir / 'fav1.wav'
        t2 = self.music_dir / 'fav2.flac'
        _write_test_wav(t1, duration_sec=0.6)
        _write_minimal_flac(t2, sample_rate=48000, total_samples=480000)

        # Create another playlist starting with 'A' to verify Favoris is still pinned first
        ml.create_playlist('Alpha Mix', pl_dir=self.pl_dir)

        fav_on = ml.toggle_favorite(str(t1), pl_dir=self.pl_dir, cache_root=self.cache_dir)
        self.assertTrue(fav_on['ok'])
        self.assertTrue(fav_on['favorited'])
        self.assertEqual(fav_on['playlistId'], ml.FAVORITES_ID)
        self.assertEqual(fav_on['favoritesPaths'], [str(t1)])

        ml.toggle_favorite(str(t2), pl_dir=self.pl_dir, cache_root=self.cache_dir)
        listed = ml.list_playlists(str(self.music_dir), pl_dir=self.pl_dir, cache_root=self.cache_dir)
        self.assertTrue(listed['ok'])
        self.assertEqual(set(listed['favoritesPaths']), {str(t1), str(t2)})
        managed = [p for p in listed['playlists'] if p['kind'] == 'managed']
        self.assertEqual(managed[0]['id'], ml.FAVORITES_ID)
        self.assertTrue(managed[0]['isFavorites'])
        self.assertEqual(managed[0]['count'], 2)
        self.assertGreater(managed[0]['totalDuration'], 10.0)

        # Toggle off removes from Favoris without touching audio file
        fav_off = ml.toggle_favorite(str(t1), pl_dir=self.pl_dir, cache_root=self.cache_dir)
        self.assertTrue(fav_off['ok'])
        self.assertFalse(fav_off['favorited'])
        self.assertEqual(fav_off['favoritesPaths'], [str(t2)])
        self.assertTrue(t1.is_file())

    def test_wave2_duplicate_and_rename_playlist(self):
        t1 = self.music_dir / 'x.wav'
        t2 = self.music_dir / 'y.flac'
        _write_test_wav(t1, duration_sec=0.5)
        _write_minimal_flac(t2, sample_rate=48000, total_samples=240000)

        # Duplicate folder into a managed editable playlist
        dup_folder = ml.duplicate_playlist('__folder__', folder_path=str(self.music_dir), pl_dir=self.pl_dir, cache_root=self.cache_dir)
        self.assertTrue(dup_folder['ok'])
        self.assertTrue(dup_folder['playlistId'].startswith('managed:'))
        self.assertEqual(dup_folder['count'], 2)
        self.assertGreater(dup_folder['totalDuration'], 5.0)

        # Rename returns oldPlaylistId and updates file
        ren = ml.rename_playlist(dup_folder['playlistId'], 'Ma Copie Finale', pl_dir=self.pl_dir)
        self.assertTrue(ren['ok'])
        self.assertEqual(ren['oldPlaylistId'], dup_folder['playlistId'])
        self.assertEqual(ren['name'], 'Ma Copie Finale')

        # Duplicate managed playlist
        dup2 = ml.duplicate_playlist(ren['playlistId'], pl_dir=self.pl_dir, cache_root=self.cache_dir)
        self.assertTrue(dup2['ok'])
        self.assertNotEqual(dup2['playlistId'], ren['playlistId'])
        self.assertEqual(dup2['count'], 2)

    def test_wave3_session_state_save_load_and_stale_cleanup(self):
        t1 = self.music_dir / 's1.wav'
        t2 = self.music_dir / 's2.flac'
        _write_test_wav(t1, duration_sec=0.5)
        _write_minimal_flac(t2, sample_rate=48000, total_samples=480000)
        ghost = self.music_dir / 'deleted.mp3'

        saved = ml.save_session_state({
            'playlistId': '__folder__',
            'trackPath': str(t1),
            'positionMs': 42500,
            'viewMode': 'albums',
            'selectedGroupKey': 'alb:master tape',
            'sortMode': 'lossless',
            'volume': 120,
            'muted': True,
            'shuffle': True,
            'repeatMode': 'one',
            'queuePaths': [str(t2), str(ghost), str(t2)],
        }, pl_dir=self.pl_dir)
        self.assertTrue(saved['ok'])
        self.assertEqual(saved['state']['volume'], 100)
        self.assertEqual(saved['state']['viewMode'], 'albums')
        self.assertEqual(saved['state']['selectedGroupKey'], 'alb:master tape')
        self.assertEqual(saved['state']['sortMode'], 'lossless')

        loaded = ml.load_session_state(pl_dir=self.pl_dir, hydrate_queue=True, cache_root=self.cache_dir)
        self.assertTrue(loaded['ok'])
        st = loaded['state']
        self.assertEqual(st['playlistId'], '__folder__')
        self.assertEqual(st['trackPath'], str(t1))
        self.assertEqual(st['positionMs'], 42500)
        self.assertEqual(st['viewMode'], 'albums')
        self.assertEqual(st['selectedGroupKey'], 'alb:master tape')
        self.assertEqual(st['sortMode'], 'lossless')
        self.assertTrue(st['muted'])
        self.assertTrue(st['shuffle'])
        self.assertEqual(st['repeatMode'], 'one')
        # Ghost missing file stripped and duplicate removed; queueTracks hydrated
        self.assertEqual(st['queuePaths'], [str(t2)])
        self.assertEqual(len(st['queueTracks']), 1)
        self.assertEqual(st['queueTracks'][0]['title'], 'Lossless Song')

    def test_wave3_history_and_smart_views(self):
        mp3 = self.music_dir / 'pop.mp3'
        flac = self.music_dir / 'hi.flac'
        wav = self.music_dir / 'raw.wav'
        _write_minimal_mp3_id3v2(mp3, title='Pop Hit', artist='DJ')
        _write_minimal_flac(flac, title='HiRes', artist='Audiophile')
        _write_test_wav(wav, duration_sec=0.4)

        # Record plays: flac x3, mp3 x1 (mp3 most recent)
        self.assertEqual(ml.record_play(str(flac), pl_dir=self.pl_dir, now=100)['playCount'], 1)
        self.assertEqual(ml.record_play(str(flac), pl_dir=self.pl_dir, now=110)['playCount'], 2)
        self.assertEqual(ml.record_play(str(flac), pl_dir=self.pl_dir, now=120)['playCount'], 3)
        self.assertEqual(ml.record_play(str(mp3), pl_dir=self.pl_dir, now=130)['playCount'], 1)

        listed = ml.list_playlists(str(self.music_dir), pl_dir=self.pl_dir, cache_root=self.cache_dir)
        by_id = {p['id']: p for p in listed['playlists']}
        self.assertIn(ml.SMART_RECENT_ID, by_id)
        self.assertIn(ml.SMART_MOST_PLAYED_ID, by_id)
        self.assertIn(ml.SMART_LOSSLESS_ID, by_id)
        self.assertEqual(by_id[ml.SMART_RECENT_ID]['count'], 2)
        self.assertEqual(by_id[ml.SMART_MOST_PLAYED_ID]['count'], 2)
        self.assertEqual(by_id[ml.SMART_LOSSLESS_ID]['count'], 2)  # flac + wav (excludes mp3)

        recent = ml.load_playlist(ml.SMART_RECENT_ID, folder_path=str(self.music_dir), pl_dir=self.pl_dir, cache_root=self.cache_dir)
        self.assertEqual([t['path'] for t in recent['tracks']], [str(mp3), str(flac)])

        most = ml.load_playlist(ml.SMART_MOST_PLAYED_ID, folder_path=str(self.music_dir), pl_dir=self.pl_dir, cache_root=self.cache_dir)
        self.assertEqual([t['path'] for t in most['tracks']], [str(flac), str(mp3)])
        self.assertEqual(most['tracks'][0]['playCount'], 3)
        self.assertEqual(most['tracks'][1]['playCount'], 1)

        lossless = ml.load_playlist(ml.SMART_LOSSLESS_ID, folder_path=str(self.music_dir), pl_dir=self.pl_dir, cache_root=self.cache_dir)
        self.assertEqual(set(t['path'] for t in lossless['tracks']), {str(flac), str(wav)})

        # Smart playlists reject drag-and-drop move_track cleanly
        self.assertFalse(ml.move_track(ml.SMART_RECENT_ID, 0, 1, pl_dir=self.pl_dir)['ok'])

    def test_multi_source_folders_exclusions_and_no_default_dir(self):
        dir_a = self.root / 'src_a'
        dir_b = self.root / 'src_b'
        hidden_sub = dir_a / 'sfx_skip'
        dir_a.mkdir()
        dir_b.mkdir()
        hidden_sub.mkdir()
        t_a = dir_a / 'keep_a.wav'
        t_skip = hidden_sub / 'ignored.wav'
        t_b = dir_b / 'keep_b.flac'
        _write_test_wav(t_a, duration_sec=0.4)
        _write_test_wav(t_skip, duration_sec=0.4)
        _write_minimal_flac(t_b, title='Extra Folder Track')

        # Multi-folder scan merges dir_a + dir_b while excluding hidden_sub (never deletes files on disk)
        with mock.patch.dict(os.environ, {'EDGE_LANG': 'fr'}):
            listed = ml.list_playlists(
                str(dir_a),
                pl_dir=self.pl_dir,
                cache_root=self.cache_dir,
                extra_folders=[str(dir_b), str(dir_a)],
                excluded_folders=[str(hidden_sub)],
                use_default_dir=False,
            )
        self.assertTrue(listed['ok'])
        self.assertEqual(listed['folders'], [str(dir_a), str(dir_b)])
        folder_item = [p for p in listed['playlists'] if p['id'] == '__folder__'][0]
        self.assertEqual(folder_item['count'], 2)
        self.assertIn('2 dossiers', folder_item['name'])

        loaded = ml.load_playlist(
            '__folder__',
            folder_path=str(dir_a),
            pl_dir=self.pl_dir,
            cache_root=self.cache_dir,
            extra_folders=[str(dir_b)],
            excluded_folders=[str(hidden_sub)],
            use_default_dir=False,
        )
        self.assertEqual(set(t['path'] for t in loaded['tracks']), {str(t_a), str(t_b)})
        # Excluded local file remains intact on disk
        self.assertTrue(t_skip.is_file())

        # Explicitly disabling all folders + default music dir yields 0 folder tracks cleanly
        empty_list = ml.list_playlists('', pl_dir=self.pl_dir, cache_root=self.cache_dir, use_default_dir=False)
        self.assertTrue(empty_list['ok'])
        self.assertEqual(empty_list['folders'], [])
        empty_folder = [p for p in empty_list['playlists'] if p['id'] == '__folder__'][0]
        self.assertEqual(empty_folder['count'], 0)

    def test_profile_shared_library_config_survives_widget_deletion(self):
        dir_a = self.root / 'prof_a'
        dir_b = self.root / 'prof_b'
        sub_hide = dir_a / 'hidden_sub'
        dir_a.mkdir()
        dir_b.mkdir()
        sub_hide.mkdir()
        t1 = dir_a / 'one.wav'
        t2 = sub_hide / 'two.wav'
        t3 = dir_b / 'three.flac'
        _write_test_wav(t1, duration_sec=0.4)
        _write_test_wav(t2, duration_sec=0.4)
        _write_minimal_flac(t3, title='Shared Track')

        # Add folders and exclusion to profile-level music-library.json
        r1 = ml.add_source_folder(str(dir_a), pl_dir=self.pl_dir)
        self.assertTrue(r1['ok'])
        r2 = ml.add_source_folder(str(dir_b), pl_dir=self.pl_dir)
        self.assertTrue(r2['ok'])
        r3 = ml.exclude_folder(str(sub_hide), pl_dir=self.pl_dir)
        self.assertTrue(r3['ok'])

        # Brand new widget with empty folder_path='' still gets the full shared profile library
        listed = ml.list_playlists('', pl_dir=self.pl_dir, cache_root=self.cache_dir)
        self.assertTrue(listed['ok'])
        self.assertEqual(listed['libraryConfig']['folders'], [str(dir_a), str(dir_b)])
        self.assertEqual(listed['libraryConfig']['excludedFolders'], [str(sub_hide)])
        self.assertTrue(listed['libraryConfig']['persisted'])

        loaded = ml.load_playlist('__folder__', '', pl_dir=self.pl_dir, cache_root=self.cache_dir)
        self.assertEqual(set(t['path'] for t in loaded['tracks']), {str(t1), str(t3)})

        # Restoring excluded folder immediately brings t2 back; local files were never touched
        ml.restore_excluded_folder(str(sub_hide), pl_dir=self.pl_dir)
        loaded2 = ml.load_playlist('__folder__', '', pl_dir=self.pl_dir, cache_root=self.cache_dir)
        self.assertEqual(set(t['path'] for t in loaded2['tracks']), {str(t1), str(t2), str(t3)})

        # Removing both folders sets useDefaultMusicDir=False so ~/Music does not reappear
        ml.remove_source_folder(str(dir_a), pl_dir=self.pl_dir)
        res_last = ml.remove_source_folder(str(dir_b), pl_dir=self.pl_dir)
        self.assertEqual(res_last['config']['folders'], [])
        self.assertFalse(res_last['config']['useDefaultMusicDir'])
        listed_empty = ml.list_playlists('', pl_dir=self.pl_dir, cache_root=self.cache_dir)
        self.assertEqual(listed_empty['folders'], [])
        self.assertTrue(t1.is_file() and t2.is_file() and t3.is_file())


if __name__ == '__main__':
    unittest.main()
