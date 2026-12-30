import os
from pathlib import Path
import stat
import struct
import sys
import tempfile
import unittest
import wave

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'backend'))

import music_enrich
import music_index
import music_library

# Minimal valid 1x1 PNG (67 bytes)
TINY_PNG = (
    b'\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01'
    b'\x08\x02\x00\x00\x00\x90wS\xde\x00\x00\x00\x0cIDATx\x9cc\xf8\xcf\xc0'
    b'\x00\x00\x03\x01\x01\x00\x18\xdd\x8d\xb0\x00\x00\x00\x00IEND\xaeB`\x82'
)


def _write_wav(path: Path, seconds: float = 0.2):
    path.parent.mkdir(parents=True, exist_ok=True)
    nframes = max(16, int(8000 * seconds))
    with wave.open(str(path), 'wb') as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(8000)
        wf.writeframes(struct.pack('<' + 'h' * nframes, *([0] * nframes)))


class FakeHttp:
    def __init__(self, json_map=None, bytes_map=None):
        self.json_map = json_map or {}
        self.bytes_map = bytes_map or {}
        self.calls = []

    def get_json(self, url, headers=None, data=None):
        self.calls.append(('json', url, headers or {}, data))
        for pattern, response in self.json_map.items():
            if pattern in url:
                return response
        return None

    def get_bytes(self, url, headers=None, max_bytes=8 * 1024 * 1024):
        self.calls.append(('bytes', url, headers or {}, None))
        for pattern, payload in self.bytes_map.items():
            if pattern in url:
                return payload
        return None


class MusicEnrichTests(unittest.TestCase):
    def _index_dir(self, music_dir: Path, cache_root: Path):
        return music_index.sync_index(
            [str(music_dir)],
            is_audio_fn=music_library.is_audio_file,
            format_info_fn=music_library.format_info,
            is_cover_fn=music_library.is_cover_image_file,
            cover_priority_stems=music_library.COVER_PRIORITY_STEMS,
            cover_keywords=music_library.COVER_KEYWORDS,
            cache_root=cache_root,
        )

    def test_opt_in_default_and_secrets_0600(self):
        with tempfile.TemporaryDirectory() as tmp:
            pl_dir = Path(tmp) / 'pl'
            cache_root = Path(tmp) / 'cache'
            pl_dir.mkdir()

            cfg = music_enrich.load_config(pl_dir=pl_dir)
            self.assertFalse(cfg['enabled'])
            self.assertFalse(cfg['hasAcoustidKey'])
            self.assertFalse(cfg['hasDiscogsToken'])

            # Batch must refuse when disabled unless force=True
            res = music_enrich.enrich_batch(pl_dir=pl_dir, cache_root=cache_root)
            self.assertFalse(res['ok'])
            self.assertEqual(res['error'], 'enrichment-disabled')

            # Save secrets and verify chmod 0600 + never leaked in public config
            saved = music_enrich.save_config(
                {
                    'enabled': True,
                    'useDiscogs': True,
                    'useAcoustid': True,
                    'acoustidApiKey': 'secret-acoustid-123',
                    'discogsToken': 'secret-discogs-456',
                },
                pl_dir=pl_dir,
            )
            self.assertTrue(saved['ok'])
            self.assertTrue(saved['config']['enabled'])
            self.assertTrue(saved['config']['hasAcoustidKey'])
            self.assertTrue(saved['config']['hasDiscogsToken'])
            self.assertNotIn('acoustidApiKey', saved['config'])
            self.assertNotIn('discogsToken', saved['config'])

            sec_path = music_enrich.enrich_secrets_file(pl_dir)
            mode = stat.S_IMODE(os.stat(sec_path).st_mode)
            self.assertEqual(mode, 0o600)

            sec = music_enrich.load_secrets(pl_dir=pl_dir)
            self.assertEqual(sec['acoustidApiKey'], 'secret-acoustid-123')
            self.assertEqual(sec['discogsToken'], 'secret-discogs-456')

            # Clear one secret without losing the other
            cleared = music_enrich.save_config({'clearDiscogsToken': True}, pl_dir=pl_dir)
            self.assertTrue(cleared['config']['hasAcoustidKey'])
            self.assertFalse(cleared['config']['hasDiscogsToken'])

    def test_batch_musicbrainz_caa_single_lookup_per_album_and_survives_rescan(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            music_dir = root / 'Music'
            cache_root = root / 'cache'
            pl_dir = root / 'pl'
            pl_dir.mkdir()

            alb_dir = music_dir / 'Daft Punk' / 'Discovery'
            t1 = alb_dir / '01 - One More Time.wav'
            t2 = alb_dir / '02 - Aerodynamic.wav'
            t3 = alb_dir / '03 - Digital Love.wav'
            for t in (t1, t2, t3):
                _write_wav(t)
            orig_bytes = t1.read_bytes()
            orig_mtime = os.stat(t1).st_mtime_ns

            self._index_dir(music_dir, cache_root)
            music_enrich.save_config({'enabled': True}, pl_dir=pl_dir)

            fake_http = FakeHttp(
                json_map={
                    'musicbrainz.org/ws/2/release/': {
                        'releases': [{
                            'id': 'mb-rel-111',
                            'score': 98,
                            'title': 'Discovery',
                            'date': '2001-03-12',
                            'artist-credit': [{'name': 'Daft Punk'}],
                            'release-group': {'id': 'mb-rg-222'},
                            'tags': [{'name': 'french house', 'count': 12}, {'name': 'electronic', 'count': 9}],
                        }],
                    },
                },
                bytes_map={
                    'coverartarchive.org/release/mb-rel-111/front-500': TINY_PNG,
                },
            )

            events = []
            res = music_enrich.enrich_batch(
                pl_dir=pl_dir,
                cache_root=cache_root,
                http_client=fake_http,
                progress_cb=events.append,
            )
            self.assertTrue(res['ok'])
            self.assertEqual(res['total'], 1)
            self.assertEqual(res['enrichedAlbums'], 1)
            self.assertEqual(res['enrichedTracks'], 3)
            self.assertEqual(res['coversAdded'], 1)
            self.assertGreaterEqual(len(events), 2)
            self.assertEqual(events[-1]['percent'], 100)

            # Audio file on disk was NEVER mutated
            self.assertEqual(t1.read_bytes(), orig_bytes)
            self.assertEqual(os.stat(t1).st_mtime_ns, orig_mtime)

            # All 3 tracks now share online cover, genre, year & search finds them by genre
            q = music_index.query_tracks(search='french house', cache_root=cache_root)
            self.assertEqual(q['totalCount'], 3)
            for tr in q['tracks']:
                self.assertEqual(tr['coverSource'], 'online')
                self.assertTrue(os.path.isfile(tr['coverPath']))
                self.assertEqual(tr['year'], '2001')
                self.assertIn('French House', tr['genre'])

            # Re-scanning with sync_index preserves online cover & genre from enrich_overrides!
            t1.touch()  # simulate file mtime update
            self._index_dir(music_dir, cache_root)
            q2 = music_index.query_tracks(search='french house', cache_root=cache_root)
            self.assertEqual(q2['totalCount'], 3)
            self.assertEqual(q2['tracks'][0]['coverSource'], 'online')

            # Status reports 0 missing cover albums & 3 enriched tracks
            st = music_enrich.enrich_status(pl_dir=pl_dir, cache_root=cache_root)
            self.assertEqual(st['stats']['missingCoverAlbums'], 0)
            self.assertEqual(st['stats']['missingGenreAlbums'], 0)
            self.assertEqual(st['stats']['enrichedTracks'], 3)

    def test_deezer_itunes_discogs_fallbacks_and_negative_cache(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            music_dir = root / 'Music'
            cache_root = root / 'cache'
            pl_dir = root / 'pl'
            pl_dir.mkdir()

            _write_wav(music_dir / 'Boards of Canada' / 'Geogaddi' / '01 - Ready Lets Go.wav')
            _write_wav(music_dir / 'Unknown Artist' / 'Ghost Tape' / '01 - Mystery.wav')
            self._index_dir(music_dir, cache_root)

            music_enrich.save_config(
                {
                    'enabled': True,
                    'useMusicBrainz': False,
                    'useDeezer': True,
                    'useDiscogs': True,
                    'useItunes': True,
                    'discogsToken': 'tok-xyz',
                },
                pl_dir=pl_dir,
            )

            fake_http = FakeHttp(
                json_map={
                    'api.deezer.com/search/album': {
                        'data': [{
                            'id': 777,
                            'title': 'Geogaddi',
                            'artist': {'name': 'Boards of Canada'},
                            'cover_xl': 'https://cdn.example/geogaddi.png',
                        }],
                    },
                    'api.deezer.com/album/777': {
                        'release_date': '2002-02-18',
                        'genres': {'data': []},  # force fallback to Discogs for genre!
                    },
                    'api.discogs.com/database/search': {
                        'results': [{
                            'title': 'Boards of Canada - Geogaddi',
                            'style': ['IDM', 'Ambient'],
                            'genre': ['Electronic'],
                            'year': '2002',
                        }],
                    },
                },
                bytes_map={
                    'cdn.example/geogaddi.png': TINY_PNG,
                },
            )

            res = music_enrich.enrich_batch(pl_dir=pl_dir, cache_root=cache_root, http_client=fake_http)
            self.assertTrue(res['ok'])
            self.assertEqual(res['enrichedAlbums'], 1)
            q = music_index.query_tracks(search='IDM', cache_root=cache_root)
            self.assertEqual(q['totalCount'], 1)
            self.assertEqual(q['tracks'][0]['coverSource'], 'online')

            # Verify Discogs Authorization header was sent on both album lookups (Geogaddi + Ghost Tape)
            discogs_calls = [c for c in fake_http.calls if 'api.discogs.com' in c[1]]
            self.assertEqual(len(discogs_calls), 2)
            self.assertTrue(all(c[2].get('Authorization') == 'Discogs token=tok-xyz' for c in discogs_calls))

            # Second pass skips "Ghost Tape" thanks to negative cache
            calls_before = len(fake_http.calls)
            res2 = music_enrich.enrich_batch(pl_dir=pl_dir, cache_root=cache_root, http_client=fake_http)
            self.assertEqual(res2['total'], 0)
            self.assertEqual(len(fake_http.calls), calls_before)

            # Reset negative cache allows retrying
            rst = music_enrich.reset_enrich_cache(cache_root=cache_root)
            self.assertGreaterEqual(rst['clearedCache'], 1)

    def test_acoustid_fingerprint_single_track_and_errors(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            music_dir = root / 'Music'
            cache_root = root / 'cache'
            pl_dir = root / 'pl'
            pl_dir.mkdir()

            mystery = music_dir / 'Track 01.wav'
            _write_wav(mystery)
            self._index_dir(music_dir, cache_root)

            # Without AcoustID API key -> clear error
            r_no_key = music_enrich.enrich_single_track(
                str(mystery), use_fingerprint=True, pl_dir=pl_dir, cache_root=cache_root,
                http_client=FakeHttp(), fpcalc_runner=lambda _p: (185, 'AQADtM...'),
            )
            self.assertFalse(r_no_key['ok'])
            self.assertEqual(r_no_key['error'], 'missing-acoustid-key')

            # With key but missing fpcalc -> clear error
            music_enrich.save_config({'acoustidApiKey': 'ac-key-99'}, pl_dir=pl_dir)
            r_no_fp = music_enrich.enrich_single_track(
                str(mystery), use_fingerprint=True, pl_dir=pl_dir, cache_root=cache_root,
                http_client=FakeHttp(), fpcalc_runner=lambda _p: None,
            )
            self.assertFalse(r_no_fp['ok'])
            self.assertEqual(r_no_fp['error'], 'fpcalc-unavailable')

            # Full mocked AcoustID + Cover Art Archive + iTunes genre lookup
            fake_http = FakeHttp(
                json_map={
                    'api.acoustid.org/v2/lookup': {
                        'status': 'ok',
                        'results': [{
                            'score': 0.94,
                            'recordings': [{
                                'id': 'rec-999',
                                'title': 'Midnight City',
                                'artists': [{'name': 'M83'}],
                                'releasegroups': [{
                                    'id': 'rg-888',
                                    'title': 'Hurry Up, Were Dreaming',
                                    'releases': [{'id': 'rel-777', 'date': {'year': 2011}}],
                                }],
                            }],
                        }],
                    },
                    'itunes.apple.com/search': {
                        'results': [{
                            'artistName': 'M83',
                            'collectionName': 'Hurry Up, Were Dreaming',
                            'primaryGenreName': 'Synthpop',
                            'releaseDate': '2011-10-18T07:00:00Z',
                            'artworkUrl100': 'https://is1.mzstatic.com/image/100x100bb.jpg',
                        }],
                    },
                },
                bytes_map={
                    'coverartarchive.org/release/rel-777/front-500': TINY_PNG,
                },
            )
            music_enrich.save_config({'useMusicBrainz': False, 'useDeezer': False, 'useItunes': True}, pl_dir=pl_dir)

            r_ok = music_enrich.enrich_single_track(
                str(mystery), use_fingerprint=True, pl_dir=pl_dir, cache_root=cache_root,
                http_client=fake_http, fpcalc_runner=lambda _p: (243, 'AQAD-FAKE-FP'),
            )
            self.assertTrue(r_ok['ok'])
            self.assertTrue(r_ok['matched'])
            self.assertEqual(r_ok['title'], 'Midnight City')
            self.assertEqual(r_ok['artist'], 'M83')
            self.assertEqual(r_ok['album'], 'Hurry Up, Were Dreaming')
            self.assertEqual(r_ok['genre'], 'Synthpop')
            self.assertTrue(r_ok['coverAdded'])
            self.assertTrue(r_ok['coverUrl'].startswith('file://'))

    def test_clean_album_and_generic_artist_helpers(self):
        self.assertEqual(music_enrich._clean_album_term('Random Access Memories - Deluxe Edition CD1'), 'Random Access Memories')
        self.assertEqual(music_enrich._clean_album_term('Blade Runner (1982) - Original Motion Picture Soundtrack'), 'Blade Runner')
        self.assertEqual(music_enrich._clean_album_term('Discovery [FLAC 24bit]'), 'Discovery')
        self.assertEqual(music_enrich._clean_artist_term('Daft Punk feat. Pharrell Williams'), 'Daft Punk')
        self.assertTrue(music_enrich._is_generic_artist('Various Artists'))
        self.assertTrue(music_enrich._is_generic_artist('Multi-Artistes'))
        self.assertFalse(music_enrich._is_generic_artist('Daft Punk'))
        self.assertTrue(music_enrich._artist_matches('Various Artists', 'Kavinsky'))
        self.assertTrue(music_enrich._artist_matches('Daft Punk & Pharrell Williams', 'Daft Punk'))

    def test_track_title_fallback_when_album_lookup_misses(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            music_dir = root / 'Music'
            cache_root = root / 'cache'
            pl_dir = root / 'pl'
            pl_dir.mkdir()

            _write_wav(music_dir / 'Kavinsky' / 'My Custom Rip Folder' / '01 - Nightcall.wav')
            self._index_dir(music_dir, cache_root)
            music_enrich.save_config(
                {'enabled': True, 'useMusicBrainz': False, 'useDeezer': True, 'useItunes': False, 'useWikimedia': False},
                pl_dir=pl_dir,
            )

            # Album search returns empty, track search returns the album cover!
            fake_http = FakeHttp(
                json_map={
                    'api.deezer.com/search/album': {'data': []},
                    'api.deezer.com/search?': {
                        'data': [{
                            'title': 'Nightcall',
                            'artist': {'name': 'Kavinsky'},
                            'album': {
                                'title': 'OutRun',
                                'cover_xl': 'https://cdn.example/outrun.png',
                            },
                        }],
                    },
                },
                bytes_map={'cdn.example/outrun.png': TINY_PNG},
            )

            res = music_enrich.enrich_batch(pl_dir=pl_dir, cache_root=cache_root, http_client=fake_http)
            self.assertTrue(res['ok'])
            self.assertEqual(res['enrichedAlbums'], 1)
            self.assertEqual(res['coversAdded'], 1)
            q = music_index.query_tracks(cache_root=cache_root)
            self.assertEqual(q['tracks'][0]['coverSource'], 'online')
            self.assertTrue(os.path.isfile(q['tracks'][0]['coverPath']))

    def test_wikimedia_fallback_and_config_toggle(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            music_dir = root / 'Music'
            cache_root = root / 'cache'
            pl_dir = root / 'pl'
            pl_dir.mkdir()

            # Default config enables Wikimedia
            cfg = music_enrich.load_config(pl_dir=pl_dir)
            self.assertTrue(cfg['useWikimedia'])

            _write_wav(music_dir / 'Various Artists' / 'Drive (Original Motion Picture Soundtrack)' / '01 - Nightcall.wav')
            self._index_dir(music_dir, cache_root)
            music_enrich.save_config(
                {'enabled': True, 'useMusicBrainz': False, 'useDeezer': False, 'useItunes': False, 'useWikimedia': True},
                pl_dir=pl_dir,
            )

            fake_http = FakeHttp(
                json_map={
                    'list=search': {
                        'query': {
                            'search': [{
                                'title': 'Drive (soundtrack)',
                                'snippet': 'Drive is the soundtrack album to the 2011 film.',
                            }],
                        },
                    },
                    'prop=pageimages': {
                        'query': {
                            'pages': {
                                '12345': {
                                    'title': 'Drive (soundtrack)',
                                    'thumbnail': {
                                        'source': 'https://upload.wikimedia.org/wikipedia/en/drive_ost.png',
                                        'width': 500,
                                        'height': 500,
                                    },
                                },
                            },
                        },
                    },
                },
                bytes_map={'upload.wikimedia.org/wikipedia/en/drive_ost.png': TINY_PNG},
            )

            res = music_enrich.enrich_batch(pl_dir=pl_dir, cache_root=cache_root, http_client=fake_http)
            self.assertTrue(res['ok'])
            self.assertEqual(res['enrichedAlbums'], 1)
            self.assertEqual(res['coversAdded'], 1)
            q = music_index.query_tracks(cache_root=cache_root)
            self.assertEqual(q['tracks'][0]['coverSource'], 'online')

            # Reject non-square banner images from Wikimedia
            banner_http = FakeHttp(
                json_map={
                    'list=search': {'query': {'search': [{'title': 'Banner Album', 'snippet': 'studio album'}]}},
                    'prop=pageimages': {
                        'query': {
                            'pages': {
                                '1': {
                                    'thumbnail': {
                                        'source': 'https://upload.wikimedia.org/wikipedia/en/wide_banner.png',
                                        'width': 1000,
                                        'height': 300,
                                    },
                                },
                            },
                        },
                    },
                },
                bytes_map={'wide_banner.png': TINY_PNG},
            )
            self.assertEqual(
                music_enrich.lookup_wikimedia(banner_http, artist='Test', album='Banner Album', cache_root=cache_root),
                {},
            )

    def test_cover_candidates_and_manual_local_or_online_override_and_reset(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            music_dir = root / 'Music'
            cache_root = root / 'cache'
            pl_dir = root / 'pl'
            pl_dir.mkdir()

            alb = music_dir / 'Daft Punk' / 'Alive 2007'
            t1 = alb / '01 - Robot Rock.wav'
            t2 = alb / '02 - Touch It.wav'
            _write_wav(t1)
            _write_wav(t2)
            default_cov = alb / 'cover.jpg'
            default_cov.write_bytes(TINY_PNG)
            scans = alb / 'Scans'
            scans.mkdir()
            alt_cov = scans / 'vinyl_front.png'
            alt_cov.write_bytes(TINY_PNG)

            self._index_dir(music_dir, cache_root)
            music_enrich.save_config({'enabled': True, 'useMusicBrainz': False, 'useItunes': False, 'useWikimedia': False}, pl_dir=pl_dir)

            fake_http = FakeHttp(
                json_map={
                    'api.deezer.com/search/album': {
                        'data': [{
                            'title': 'Alive 2007',
                            'cover_xl': 'https://cdn.example/alive2007.png',
                        }],
                    },
                },
                bytes_map={'cdn.example/alive2007.png': TINY_PNG},
            )

            # 1) List candidates returns both local images (cover.jpg + Scans/vinyl_front.png) and online candidate
            cands = music_enrich.list_cover_candidates(str(t1), pl_dir=pl_dir, cache_root=cache_root, http_client=fake_http)
            self.assertTrue(cands['ok'])
            local_paths = [c['localPath'] for c in cands['localCandidates']]
            self.assertIn(str(default_cov), local_paths)
            self.assertIn(str(alt_cov), local_paths)
            self.assertEqual(len(cands['onlineCandidates']), 1)
            self.assertEqual(cands['onlineCandidates'][0]['source'], 'deezer')

            # 2) Force the local alternate image from Scans/ across all tracks of the album
            ap_loc = music_enrich.apply_album_cover(str(t1), local_path=str(alt_cov), pl_dir=pl_dir, cache_root=cache_root)
            self.assertTrue(ap_loc['ok'])
            self.assertEqual(ap_loc['updated'], 2)
            self.assertEqual(ap_loc['coverSource'], 'manual')
            tracks = music_index.query_tracks(cache_root=cache_root)['tracks']
            self.assertTrue(all(tr['coverPath'] == str(alt_cov) and tr['coverSource'] == 'manual' for tr in tracks))

            # Survives a Re-index (sync_index) even though cover.jpg exists in the folder!
            self._index_dir(music_dir, cache_root)
            tracks_after = music_index.query_tracks(cache_root=cache_root)['tracks']
            self.assertTrue(all(tr['coverPath'] == str(alt_cov) and tr['coverSource'] == 'manual' for tr in tracks_after))

            # 3) Force an online candidate URL
            ap_url = music_enrich.apply_album_cover(
                str(t1), image_url='https://cdn.example/alive2007.png',
                pl_dir=pl_dir, cache_root=cache_root, http_client=fake_http,
            )
            self.assertTrue(ap_url['ok'])
            self.assertEqual(ap_url['updated'], 2)
            self.assertTrue(os.path.isfile(ap_url['coverPath']))

            # 4) Reset restores automatic detection (cover.jpg)
            rst = music_enrich.apply_album_cover(str(t1), reset=True, pl_dir=pl_dir, cache_root=cache_root)
            self.assertTrue(rst['ok'])
            self.assertTrue(rst['reset'])
            self.assertEqual(rst['coverPath'], str(default_cov))
            tracks_rst = music_index.query_tracks(cache_root=cache_root)['tracks']
            self.assertTrue(all(tr['coverPath'] == str(default_cov) and tr['coverSource'] == 'folder' for tr in tracks_rst))


if __name__ == '__main__':
    unittest.main()
