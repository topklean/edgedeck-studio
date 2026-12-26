import base64
import json
import os
from pathlib import Path
import struct
import sys
import tempfile
import unittest
from unittest import mock
import wave

REPO_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(REPO_ROOT / 'backend'))
import music_library  # noqa: E402
import music_metadata  # noqa: E402

FAKE_JPG = b'\xff\xd8\xff\xe0' + (b'\x00' * 120) + b'\xff\xd9'
FAKE_PNG = b'\x89PNG\r\n\x1a\n' + (b'\x00' * 120) + b'IEND\xaeB`\x82'


def _build_id3v23_mp3(path: Path, title: str, artist: str, album: str, track: str, year: str, genre: str, cover: bytes = b''):
    frames = bytearray()

    def add_text(fid: bytes, val: str):
        payload = b'\x03' + val.encode('utf-8')
        frames.extend(fid + struct.pack('>IH', len(payload), 0) + payload)

    add_text(b'TIT2', title)
    add_text(b'TPE1', artist)
    add_text(b'TALB', album)
    add_text(b'TRCK', track)
    add_text(b'TYER', year)
    add_text(b'TCON', genre)
    if cover:
        apic = b'\x00image/jpeg\x00\x03Front\x00' + cover
        frames.extend(b'APIC' + struct.pack('>IH', len(apic), 0) + apic)

    sz = len(frames)
    syncsafe = bytes([(sz >> 21) & 0x7F, (sz >> 14) & 0x7F, (sz >> 7) & 0x7F, sz & 0x7F])
    id3 = b'ID3\x03\x00\x00' + syncsafe + bytes(frames)

    # Valid MPEG1 Layer 3 128kbps 44100Hz Stereo frame header + Xing header (1000 frames ~ 26.12s)
    mpeg_hdr = bytes([0xFF, 0xFB, 0x90, 0x00])
    xing_frame = mpeg_hdr + (b'\x00' * 32) + b'Xing' + struct.pack('>II', 1, 1000) + (b'\x00' * 300)
    path.write_bytes(id3 + xing_frame)


def _build_flac_picture_payload(pic_type: int, mime: str, img: bytes) -> bytes:
    m = mime.encode('ascii')
    return (
        struct.pack('>II', pic_type, len(m))
        + m
        + struct.pack('>I', 0)
        + struct.pack('>IIII', 64, 64, 24, 0)
        + struct.pack('>I', len(img))
        + img
    )


def _build_vorbis_comment_block(tags: list[str]) -> bytes:
    vendor = b'EdgeDeckTest'
    out = bytearray(struct.pack('<I', len(vendor)) + vendor + struct.pack('<I', len(tags)))
    for t in tags:
        b = t.encode('utf-8')
        out.extend(struct.pack('<I', len(b)) + b)
    return bytes(out)


def _build_flac(path: Path, sample_rate: int, channels: int, bit_depth: int, total_samples: int, tags: list[str], cover: bytes = b''):
    out = bytearray(b'fLaC')
    packed = (sample_rate << 44) | ((channels - 1) << 41) | ((bit_depth - 1) << 36) | total_samples
    streaminfo = (b'\x00' * 10) + packed.to_bytes(8, 'big') + (b'\x00' * 16)
    blocks = [(0, streaminfo), (4, _build_vorbis_comment_block(tags))]
    if cover:
        blocks.append((6, _build_flac_picture_payload(3, 'image/png', cover)))
    for idx, (btype, payload) in enumerate(blocks):
        is_last = 0x80 if idx == len(blocks) - 1 else 0
        out.extend(bytes([is_last | btype, (len(payload) >> 16) & 0xFF, (len(payload) >> 8) & 0xFF, len(payload) & 0xFF]))
        out.extend(payload)
    path.write_bytes(bytes(out))


def _ogg_page(packet: bytes, granule: int = 0, seq: int = 0) -> bytes:
    segs = []
    rem = len(packet)
    while rem >= 255:
        segs.append(255)
        rem -= 255
    segs.append(rem)
    hdr = b'OggS' + bytes([0, 0]) + struct.pack('<QIIIB', granule, 1, seq, 0, len(segs)) + bytes(segs)
    return hdr + packet


def _build_ogg_vorbis(path: Path, sample_rate: int, channels: int, duration_s: float, tags: list[str], cover: bytes = b''):
    id_pkt = b'\x01vorbis' + struct.pack('<IBIiiiBB', 0, channels, sample_rate, 0, 192000, 0, 0, 1)
    all_tags = list(tags)
    if cover:
        pic_b64 = base64.b64encode(_build_flac_picture_payload(3, 'image/png', cover)).decode('ascii')
        all_tags.append('METADATA_BLOCK_PICTURE=' + pic_b64)
    comm_pkt = b'\x03vorbis' + _build_vorbis_comment_block(all_tags) + b'\x01'
    granule = int(round(sample_rate * duration_s))
    path.write_bytes(_ogg_page(id_pkt, 0, 0) + _ogg_page(comm_pkt, 0, 1) + _ogg_page(b'\x00' * 32, granule, 2))


def _build_opus(path: Path, channels: int, pre_skip: int, duration_s: float, tags: list[str]):
    head_pkt = b'OpusHead' + struct.pack('<BBHIhB', 1, channels, pre_skip, 48000, 0, 0)
    tags_pkt = b'OpusTags' + _build_vorbis_comment_block(tags)
    granule = pre_skip + int(round(48000 * duration_s))
    path.write_bytes(_ogg_page(head_pkt, 0, 0) + _ogg_page(tags_pkt, 0, 1) + _ogg_page(b'\x00' * 32, granule, 2))


def _mp4_atom(atype: bytes, body: bytes) -> bytes:
    return struct.pack('>I4s', 8 + len(body), atype) + body


def _build_m4a(path: Path, codec: bytes, sample_rate: int, bit_depth: int, duration_s: float, title: str, artist: str, album: str, track_no: int, year: str, cover: bytes = b''):
    timescale = 1000
    mvhd = struct.pack('>4sIIII', b'\x00\x00\x00\x00', 0, 0, timescale, int(round(duration_s * timescale))) + (b'\x00' * 80)

    # AudioSampleEntry (16.16 fixed rate capped at 65535; exact rate stored in inner alac atom for Hi-Res)
    outer_sr = min(sample_rate, 48000)
    entry_body = (b'\x00' * 6) + struct.pack('>H', 1) + (b'\x00' * 8) + struct.pack('>HHHH', 2, bit_depth, 0, 0) + struct.pack('>I', outer_sr << 16)
    if codec == b'alac':
        inner_alac = struct.pack('>4sIBBBBBBHIII', b'\x00\x00\x00\x00', 4096, 0, bit_depth, 40, 10, 14, 2, 255, 0, 0, sample_rate)
        entry_body += _mp4_atom(b'alac', inner_alac)
    stsd = struct.pack('>II', 0, 1) + _mp4_atom(codec, entry_body)
    trak = _mp4_atom(b'trak', _mp4_atom(b'mdia', _mp4_atom(b'minf', _mp4_atom(b'stbl', _mp4_atom(b'stsd', stsd)))))

    def ilst_text(tag: bytes, val: str) -> bytes:
        data_body = struct.pack('>II', 1, 0) + val.encode('utf-8')
        return _mp4_atom(tag, _mp4_atom(b'data', data_body))

    ilst_parts = [
        ilst_text(b'\xa9nam', title),
        ilst_text(b'\xa9ART', artist),
        ilst_text(b'\xa9alb', album),
        ilst_text(b'\xa9day', year),
        _mp4_atom(b'trkn', _mp4_atom(b'data', struct.pack('>IIHHH', 0, 0, 0, track_no, 10))),
    ]
    if cover:
        ilst_parts.append(_mp4_atom(b'covr', _mp4_atom(b'data', struct.pack('>II', 13, 0) + cover)))
    meta_box = _mp4_atom(b'meta', b'\x00\x00\x00\x00' + _mp4_atom(b'ilst', b''.join(ilst_parts)))
    moov = _mp4_atom(b'moov', _mp4_atom(b'mvhd', mvhd) + trak + _mp4_atom(b'udta', meta_box))
    ftyp = _mp4_atom(b'ftyp', b'M4A \x00\x00\x00\x00M4A isom')
    path.write_bytes(ftyp + moov)


def _build_wav_with_info(path: Path, title: str, artist: str, album: str):
    with wave.open(str(path), 'wb') as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(48000)
        wf.writeframes(b'\x00\x00' * 48000 * 2)  # 1.0s
    # Append LIST/INFO chunk and update RIFF size
    raw = bytearray(path.read_bytes())
    sub = bytearray(b'INFO')
    for cid, val in ((b'INAM', title), (b'IART', artist), (b'IPRD', album), (b'ITRK', '7')):
        enc = val.encode('utf-8') + b'\x00'
        sub.extend(cid + struct.pack('<I', len(enc)) + enc + (b'\x00' if len(enc) & 1 else b''))
    list_chunk = b'LIST' + struct.pack('<I', len(sub)) + bytes(sub)
    raw.extend(list_chunk)
    struct.pack_into('<I', raw, 4, len(raw) - 8)
    path.write_bytes(bytes(raw))


class MusicMetadataTests(unittest.TestCase):
    def test_extended_tags_and_embedded_art_across_all_formats(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            cache = root / 'cache'
            music = root / 'music'
            music.mkdir()

            # 1. MP3 with ID3v2.3 + APIC JPEG + Xing duration
            mp3 = music / '01 - track.mp3'
            _build_id3v23_mp3(mp3, 'Neon Pulse', 'Synth Artist', 'Night Album', '3/12', '2025', 'Synthwave', cover=FAKE_JPG)
            t_mp3 = music_library.probe_track(str(mp3), cache_root=cache)
            self.assertEqual(t_mp3['title'], 'Neon Pulse')
            self.assertEqual(t_mp3['artist'], 'Synth Artist')
            self.assertEqual(t_mp3['album'], 'Night Album')
            self.assertEqual(t_mp3['trackNumber'], 3)
            self.assertEqual(t_mp3['year'], '2025')
            self.assertEqual(t_mp3['genre'], 'Synthwave')
            self.assertEqual(t_mp3['sampleRate'], 44100)
            self.assertAlmostEqual(t_mp3['duration'], 26.12, delta=0.1)
            self.assertEqual(t_mp3['coverSource'], 'embedded')
            self.assertTrue(t_mp3['coverPath'].endswith('.jpg'))
            self.assertTrue(os.path.isfile(t_mp3['coverPath']))

            # 2. FLAC 24-bit / 96kHz + METADATA_BLOCK_PICTURE PNG
            flac = music / '02 - master.flac'
            _build_flac(flac, 96000, 2, 24, 96000 * 120, ['TITLE=Studio Master', 'ARTIST=HiRes Band', 'ALBUM=Sessions', 'TRACKNUMBER=2', 'DATE=2024-05-01'], cover=FAKE_PNG)
            t_flac = music_library.probe_track(str(flac), cache_root=cache)
            self.assertEqual(t_flac['title'], 'Studio Master')
            self.assertEqual(t_flac['artist'], 'HiRes Band')
            self.assertEqual(t_flac['album'], 'Sessions')
            self.assertEqual(t_flac['trackNumber'], 2)
            self.assertEqual(t_flac['year'], '2024')
            self.assertEqual(t_flac['sampleRate'], 96000)
            self.assertEqual(t_flac['bitDepth'], 24)
            self.assertAlmostEqual(t_flac['duration'], 120.0, delta=0.05)
            self.assertTrue(t_flac['lossless'])
            self.assertEqual(t_flac['coverSource'], 'embedded')
            self.assertTrue(t_flac['coverPath'].endswith('.png'))

            # 3. OGG Vorbis + base64 METADATA_BLOCK_PICTURE PNG (same PNG -> deduplicated cover!)
            ogg = music / '03 - chill.ogg'
            _build_ogg_vorbis(ogg, 44100, 2, 85.5, ['TITLE=Chill Wave', 'ARTIST=Ogg Duo', 'ALBUM=Vorbis Tales', 'TRACKNUMBER=5'], cover=FAKE_PNG)
            t_ogg = music_library.probe_track(str(ogg), cache_root=cache)
            self.assertEqual(t_ogg['title'], 'Chill Wave')
            self.assertEqual(t_ogg['artist'], 'Ogg Duo')
            self.assertEqual(t_ogg['album'], 'Vorbis Tales')
            self.assertEqual(t_ogg['trackNumber'], 5)
            self.assertEqual(t_ogg['sampleRate'], 44100)
            self.assertAlmostEqual(t_ogg['duration'], 85.5, delta=0.1)
            self.assertEqual(t_ogg['coverSource'], 'embedded')
            self.assertEqual(t_ogg['coverPath'], t_flac['coverPath'])  # deduplicated by SHA-1!

            # 4. OPUS with pre_skip and exact 48kHz duration
            opus = music / '04 - focus.opus'
            _build_opus(opus, 2, 312, 42.25, ['TITLE=Deep Focus', 'ARTIST=Opus Lab', 'ALBUM=Ambient'])
            t_opus = music_library.probe_track(str(opus), cache_root=cache)
            self.assertEqual(t_opus['title'], 'Deep Focus')
            self.assertEqual(t_opus['artist'], 'Opus Lab')
            self.assertEqual(t_opus['album'], 'Ambient')
            self.assertEqual(t_opus['sampleRate'], 48000)
            self.assertAlmostEqual(t_opus['duration'], 42.25, delta=0.05)
            self.assertEqual(t_opus['format'], 'OPUS')
            self.assertFalse(t_opus['lossless'])

            # 5. M4A ALAC lossless + embedded JPEG cover
            alac = music / '05 - lossless.m4a'
            _build_m4a(alac, b'alac', 96000, 24, 180.0, 'Pure ALAC', 'Apple Studio', 'Lossless Vol 1', 4, '2026', cover=FAKE_JPG)
            t_alac = music_library.probe_track(str(alac), cache_root=cache)
            self.assertEqual(t_alac['title'], 'Pure ALAC')
            self.assertEqual(t_alac['artist'], 'Apple Studio')
            self.assertEqual(t_alac['album'], 'Lossless Vol 1')
            self.assertEqual(t_alac['trackNumber'], 4)
            self.assertEqual(t_alac['year'], '2026')
            self.assertEqual(t_alac['format'], 'ALAC')
            self.assertTrue(t_alac['lossless'])
            self.assertEqual(t_alac['bitDepth'], 24)
            self.assertEqual(t_alac['sampleRate'], 96000)
            self.assertAlmostEqual(t_alac['duration'], 180.0, delta=0.05)
            self.assertEqual(t_alac['coverSource'], 'embedded')
            self.assertEqual(t_alac['coverPath'], t_mp3['coverPath'])

            # 6. M4A AAC lossy without embedded cover -> falls back to folder cover.jpg
            (music / 'cover.jpg').write_bytes(FAKE_JPG)
            aac = music / '06 - radio.m4a'
            _build_m4a(aac, b'mp4a', 44100, 16, 95.0, 'Radio Edit', 'FM Pop', 'Singles', 1, '2023')
            t_aac = music_library.probe_track(str(aac), cache_root=cache)
            self.assertEqual(t_aac['format'], 'M4A')
            self.assertFalse(t_aac['lossless'])
            self.assertEqual(t_aac['coverSource'], 'folder')
            self.assertEqual(t_aac['coverPath'], str(music / 'cover.jpg'))

            # 7. WAV with RIFF LIST/INFO tags
            wav = music / '07 - tape.wav'
            _build_wav_with_info(wav, 'Warm Tape', 'Analog', 'Tape Loops')
            t_wav = music_library.probe_track(str(wav), cache_root=cache)
            self.assertEqual(t_wav['title'], 'Warm Tape')
            self.assertEqual(t_wav['artist'], 'Analog')
            self.assertEqual(t_wav['album'], 'Tape Loops')
            self.assertEqual(t_wav['trackNumber'], 7)
            self.assertEqual(t_wav['sampleRate'], 48000)
            self.assertEqual(t_wav['bitDepth'], 16)
            self.assertAlmostEqual(t_wav['duration'], 1.0, delta=0.05)

    def test_metadata_disk_cache_hit_invalidation_and_playlist_total_duration(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            cache = root / 'cache'
            music = root / 'music'
            music.mkdir()
            pl_dir = root / 'playlists'
            pl_dir.mkdir()

            f1 = music / 'a.flac'
            f2 = music / 'b.opus'
            _build_flac(f1, 48000, 2, 16, 48000 * 60, ['TITLE=One', 'ARTIST=Art'])
            _build_opus(f2, 2, 0, 30.0, ['TITLE=Two', 'ARTIST=Art'])

            # First load populates disk cache and computes totalDuration
            res1 = music_library.load_playlist('__folder__', str(music), pl_dir=pl_dir, cache_root=cache)
            self.assertTrue(res1['ok'])
            self.assertEqual(res1['count'], 2)
            self.assertAlmostEqual(res1['totalDuration'], 90.0, delta=0.1)
            self.assertTrue((cache / 'music-meta-cache.json').is_file())

            # Second load MUST serve 100% from cache without calling extract_file_metadata
            with mock.patch.object(music_metadata, 'extract_file_metadata', side_effect=AssertionError('Cache miss!')):
                res2 = music_library.load_playlist('__folder__', str(music), pl_dir=pl_dir, cache_root=cache)
                self.assertEqual(res2['count'], 2)
                self.assertAlmostEqual(res2['totalDuration'], 90.0, delta=0.1)

            # Mutating file invalidates cache entry cleanly
            _build_opus(f2, 2, 0, 45.0, ['TITLE=Two Updated', 'ARTIST=Art'])
            res3 = music_library.load_playlist('__folder__', str(music), pl_dir=pl_dir, cache_root=cache)
            t2 = next(t for t in res3['tracks'] if t['path'] == str(f2))
            self.assertEqual(t2['title'], 'Two Updated')
            self.assertAlmostEqual(t2['duration'], 45.0, delta=0.1)


if __name__ == '__main__':
    unittest.main()
