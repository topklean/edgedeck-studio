"""Extended audio metadata parser, embedded cover art extractor and disk cache.

Pure Python implementation supporting WAV, AIFF, FLAC, MP3 (ID3v2.2/2.3/2.4 + ID3v1
+ MPEG/Xing/VBRI), OGG Vorbis, OPUS and M4A/MP4/ALAC/AAC, with optional ffprobe
fallback for exotic formats. No third-party Python dependencies required.
"""

from __future__ import annotations

import base64
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import tempfile
import wave

CACHE_SCHEMA_VERSION = 1
MAX_CACHE_ENTRIES = 20000
MAX_EMBEDDED_ART_BYTES = 10 * 1024 * 1024
MIN_EMBEDDED_ART_BYTES = 32
MAX_ID3_READ_BYTES = 12 * 1024 * 1024

_MPEG_SAMPLERATES = {
    3: (44100, 48000, 32000),  # MPEG1
    2: (22050, 24000, 16000),  # MPEG2
    0: (11025, 12000, 8000),   # MPEG2.5
}
_MPEG1_L3_BITRATES = (0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 0)
_MPEG2_L3_BITRATES = (0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160, 0)


def music_cache_root(override=None) -> Path:
    if override is not None:
        return Path(override)
    env = os.environ.get('EDGE_MUSIC_CACHE_DIR', '').strip()
    if env:
        return Path(env).expanduser()
    xdg = os.environ.get('XDG_CACHE_HOME', '').strip()
    base = Path(xdg).expanduser() if xdg else (Path.home() / '.cache')
    return base / 'edge-deck-studio'


def cover_cache_dir(cache_root=None) -> Path:
    return music_cache_root(cache_root) / 'covers'


def meta_cache_path(cache_root=None) -> Path:
    return music_cache_root(cache_root) / 'music-meta-cache.json'


def detect_image_ext(data: bytes) -> str:
    if not data or len(data) < MIN_EMBEDDED_ART_BYTES or len(data) > MAX_EMBEDDED_ART_BYTES:
        return ''
    if data[:3] == b'\xff\xd8\xff':
        return '.jpg'
    if data[:8] == b'\x89PNG\r\n\x1a\n':
        return '.png'
    if len(data) >= 12 and data[:4] == b'RIFF' and data[8:12] == b'WEBP':
        return '.webp'
    if data[:6] in (b'GIF87a', b'GIF89a'):
        return '.gif'
    return ''


def _atomic_write_bytes(dest: Path, data: bytes) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(prefix='.tmp-', dir=str(dest.parent))
    try:
        with os.fdopen(fd, 'wb') as handle:
            handle.write(data)
            handle.flush()
        os.replace(tmp, dest)
    except Exception:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


def save_embedded_cover(image_bytes: bytes, cache_root=None) -> str:
    """Validate and deduplicate embedded cover bytes in the disk cover cache."""
    ext = detect_image_ext(image_bytes)
    if not ext:
        return ''
    digest = hashlib.sha1(image_bytes).hexdigest()[:24]
    dest = cover_cache_dir(cache_root) / f'{digest}{ext}'
    if dest.is_file() and dest.stat().st_size > 0:
        return str(dest)
    try:
        _atomic_write_bytes(dest, image_bytes)
        return str(dest)
    except OSError:
        return ''


def _parse_track_number(raw) -> int:
    if isinstance(raw, int):
        return raw if raw > 0 else 0
    s = str(raw or '').strip()
    if not s:
        return 0
    m = re.match(r'^(\d{1,4})', s)
    return int(m.group(1)) if m else 0


def _parse_year(raw) -> str:
    s = str(raw or '').strip()
    m = re.search(r'(\d{4})', s)
    return m.group(1) if m else ''


def _clean_tag(val) -> str:
    if val is None:
        return ''
    return str(val).replace('\x00', '').strip()


def _pick_best_picture(candidates: list[tuple[int, bytes]]) -> bytes:
    """Pick Front Cover (type 3) first, otherwise first valid image."""
    for ptype, payload in candidates:
        if ptype == 3 and detect_image_ext(payload):
            return payload
    for _ptype, payload in candidates:
        if detect_image_ext(payload):
            return payload
    return b''


# ---------------------------------------------------------------------------
# FLAC picture block helper (shared by FLAC block type 6 and OGG/OPUS base64)
# ---------------------------------------------------------------------------
def _parse_flac_picture_block(data: bytes) -> tuple[int, bytes] | None:
    if len(data) < 32:
        return None
    try:
        pos = 0
        pic_type, mime_len = struct.unpack_from('>II', data, pos)
        pos += 8
        if mime_len > 256 or pos + mime_len + 4 > len(data):
            return None
        pos += mime_len
        desc_len = struct.unpack_from('>I', data, pos)[0]
        pos += 4
        if desc_len > 65536 or pos + desc_len + 20 > len(data):
            return None
        pos += desc_len + 16  # skip width, height, depth, indexed colors
        img_len = struct.unpack_from('>I', data, pos)[0]
        pos += 4
        if img_len < MIN_EMBEDDED_ART_BYTES or img_len > MAX_EMBEDDED_ART_BYTES or pos + img_len > len(data):
            return None
        return pic_type, data[pos:pos + img_len]
    except struct.error:
        return None


def _parse_vorbis_comments(data: bytes, meta: dict, pictures: list[tuple[int, bytes]]) -> None:
    if len(data) < 8:
        return
    try:
        pos = 0
        vendor_len = struct.unpack_from('<I', data, pos)[0]
        pos += 4 + vendor_len
        if pos + 4 > len(data):
            return
        count = struct.unpack_from('<I', data, pos)[0]
        pos += 4
        for _ in range(min(count, 512)):
            if pos + 4 > len(data):
                break
            clen = struct.unpack_from('<I', data, pos)[0]
            pos += 4
            if clen <= 0 or pos + clen > len(data):
                break
            raw = data[pos:pos + clen]
            pos += clen
            eq = raw.find(b'=')
            if eq <= 0:
                continue
            key = raw[:eq].decode('ascii', errors='replace').strip().upper()
            if key == 'METADATA_BLOCK_PICTURE':
                if clen <= MAX_EMBEDDED_ART_BYTES * 2:
                    try:
                        decoded = base64.b64decode(raw[eq + 1:], validate=False)
                        pic = _parse_flac_picture_block(decoded)
                        if pic:
                            pictures.append(pic)
                    except Exception:
                        pass
                continue
            val = raw[eq + 1:].decode('utf-8', errors='replace').strip()
            if not val:
                continue
            if key == 'TITLE' and 'title' not in meta:
                meta['title'] = val
            elif key == 'ARTIST' and 'artist' not in meta:
                meta['artist'] = val
            elif key in ('ALBUMARTIST', 'ALBUM ARTIST') and 'albumArtist' not in meta:
                meta['albumArtist'] = val
            elif key == 'ALBUM' and 'album' not in meta:
                meta['album'] = val
            elif key in ('TRACKNUMBER', 'TRACK') and 'trackNumber' not in meta:
                tn = _parse_track_number(val)
                if tn:
                    meta['trackNumber'] = tn
            elif key in ('DATE', 'YEAR') and 'year' not in meta:
                yr = _parse_year(val)
                if yr:
                    meta['year'] = yr
            elif key == 'GENRE' and 'genre' not in meta:
                meta['genre'] = val
    except struct.error:
        pass


# ---------------------------------------------------------------------------
# ID3v2 / ID3v1 / MPEG frame parser (MP3, WAV/AIFF embedded ID3)
# ---------------------------------------------------------------------------
def _unsync_remove(data: bytes) -> bytes:
    return data.replace(b'\xff\x00', b'\xff')


def _decode_id3_text(payload: bytes) -> str:
    if not payload:
        return ''
    enc = payload[0]
    body = payload[1:]
    try:
        if enc == 0:
            text = body.decode('latin-1', errors='replace')
        elif enc == 1:
            text = body.decode('utf-16', errors='replace')
        elif enc == 2:
            text = body.decode('utf-16-be', errors='replace')
        else:
            text = body.decode('utf-8', errors='replace')
    except Exception:
        return ''
    return text.replace('\x00', '').strip()


def _parse_id3_apic(payload: bytes, ver_major: int) -> tuple[int, bytes] | None:
    if len(payload) < 16:
        return None
    enc = payload[0]
    pos = 1
    if ver_major == 2:
        # ID3v2.2 PIC: enc(1) + img_format(3) + pic_type(1) + desc(null-terminated) + data
        if len(payload) < 6:
            return None
        pos += 3
        pic_type = payload[pos]
        pos += 1
    else:
        # ID3v2.3/v2.4 APIC: enc(1) + mime(null-terminated) + pic_type(1) + desc(null-terminated) + data
        nul = payload.find(b'\x00', pos)
        if nul < 0 or nul + 2 >= len(payload):
            return None
        pos = nul + 1
        pic_type = payload[pos]
        pos += 1

    # Skip null-terminated description according to encoding
    if enc in (1, 2):
        # UTF-16: look for double-null on 2-byte boundary
        while pos + 1 < len(payload):
            if payload[pos] == 0 and payload[pos + 1] == 0:
                pos += 2
                break
            pos += 2
    else:
        nul = payload.find(b'\x00', pos)
        if nul < 0:
            return None
        pos = nul + 1

    img = payload[pos:]
    if not detect_image_ext(img):
        # Some encoders leave stray leading bytes before JPEG/PNG signature
        for sig in (b'\xff\xd8\xff', b'\x89PNG\r\n\x1a\n'):
            idx = img.find(sig, 0, 32)
            if idx >= 0:
                img = img[idx:]
                break
    return (pic_type, img) if detect_image_ext(img) else None


def _parse_id3v2_bytes(raw: bytes, meta: dict, pictures: list[tuple[int, bytes]]) -> int:
    """Parse ID3v2 header + frames from raw bytes. Returns total ID3v2 tag byte length."""
    if len(raw) < 10 or raw[:3] != b'ID3':
        return 0
    ver_major = raw[3]
    flags = raw[5]
    tag_unsync = (flags & 0x80) != 0
    has_ext = (flags & 0x40) != 0
    size = ((raw[6] & 0x7F) << 21) | ((raw[7] & 0x7F) << 14) | ((raw[8] & 0x7F) << 7) | (raw[9] & 0x7F)
    total_size = 10 + size
    body = raw[10:min(len(raw), total_size)]
    if tag_unsync and ver_major <= 3:
        body = _unsync_remove(body)

    pos = 0
    if has_ext and len(body) >= 4:
        if ver_major == 4:
            ext_size = ((body[0] & 0x7F) << 21) | ((body[1] & 0x7F) << 14) | ((body[2] & 0x7F) << 7) | (body[3] & 0x7F)
            pos = min(len(body), ext_size)
        elif ver_major == 3:
            ext_size = struct.unpack_from('>I', body, 0)[0]
            pos = min(len(body), 4 + ext_size)

    if ver_major == 2:
        while pos + 6 <= len(body):
            fid = body[pos:pos + 3]
            if fid == b'\x00\x00\x00':
                break
            fsize = (body[pos + 3] << 16) | (body[pos + 4] << 8) | body[pos + 5]
            pos += 6
            if fsize <= 0 or pos + fsize > len(body):
                break
            payload = body[pos:pos + fsize]
            pos += fsize
            if fid == b'TT2' and 'title' not in meta:
                val = _decode_id3_text(payload)
                if val:
                    meta['title'] = val
            elif fid == b'TP1' and 'artist' not in meta:
                val = _decode_id3_text(payload)
                if val:
                    meta['artist'] = val
            elif fid == b'TP2' and 'albumArtist' not in meta:
                val = _decode_id3_text(payload)
                if val:
                    meta['albumArtist'] = val
            elif fid == b'TAL' and 'album' not in meta:
                val = _decode_id3_text(payload)
                if val:
                    meta['album'] = val
            elif fid == b'TRK' and 'trackNumber' not in meta:
                tn = _parse_track_number(_decode_id3_text(payload))
                if tn:
                    meta['trackNumber'] = tn
            elif fid == b'TYE' and 'year' not in meta:
                yr = _parse_year(_decode_id3_text(payload))
                if yr:
                    meta['year'] = yr
            elif fid == b'TCO' and 'genre' not in meta:
                val = _decode_id3_text(payload)
                if val:
                    meta['genre'] = val
            elif fid == b'PIC':
                pic = _parse_id3_apic(payload, 2)
                if pic:
                    pictures.append(pic)
    elif ver_major in (3, 4):
        while pos + 10 <= len(body):
            fid = body[pos:pos + 4]
            if fid == b'\x00\x00\x00\x00':
                break
            if ver_major == 4:
                fsize = ((body[pos + 4] & 0x7F) << 21) | ((body[pos + 5] & 0x7F) << 14) | ((body[pos + 6] & 0x7F) << 7) | (body[pos + 7] & 0x7F)
            else:
                fsize = struct.unpack_from('>I', body, pos + 4)[0]
            fflags = struct.unpack_from('>H', body, pos + 8)[0]
            pos += 10
            if fsize <= 0 or pos + fsize > len(body):
                break
            payload = body[pos:pos + fsize]
            pos += fsize
            if ver_major == 4:
                frame_unsync = tag_unsync or ((fflags & 0x0002) != 0)
                has_dli = (fflags & 0x0001) != 0
                if has_dli and len(payload) >= 4:
                    payload = payload[4:]
                if frame_unsync:
                    payload = _unsync_remove(payload)
            if fid == b'TIT2' and 'title' not in meta:
                val = _decode_id3_text(payload)
                if val:
                    meta['title'] = val
            elif fid == b'TPE1' and 'artist' not in meta:
                val = _decode_id3_text(payload)
                if val:
                    meta['artist'] = val
            elif fid == b'TPE2' and 'albumArtist' not in meta:
                val = _decode_id3_text(payload)
                if val:
                    meta['albumArtist'] = val
            elif fid == b'TALB' and 'album' not in meta:
                val = _decode_id3_text(payload)
                if val:
                    meta['album'] = val
            elif fid == b'TRCK' and 'trackNumber' not in meta:
                tn = _parse_track_number(_decode_id3_text(payload))
                if tn:
                    meta['trackNumber'] = tn
            elif fid in (b'TDRC', b'TYER') and 'year' not in meta:
                yr = _parse_year(_decode_id3_text(payload))
                if yr:
                    meta['year'] = yr
            elif fid == b'TCON' and 'genre' not in meta:
                val = _decode_id3_text(payload)
                if val:
                    meta['genre'] = val
            elif fid == b'APIC':
                pic = _parse_id3_apic(payload, ver_major)
                if pic:
                    pictures.append(pic)
    return total_size


def _parse_mpeg_audio_header(fh, audio_offset: int, file_size: int, meta: dict) -> None:
    try:
        fh.seek(audio_offset)
        buf = fh.read(16384)
        for i in range(0, len(buf) - 4):
            b0, b1, b2, b3 = buf[i], buf[i + 1], buf[i + 2], buf[i + 3]
            if b0 != 0xFF or (b1 & 0xE0) != 0xE0:
                continue
            ver_bits = (b1 >> 3) & 0x03
            layer_bits = (b1 >> 1) & 0x03
            if ver_bits == 1 or layer_bits == 0:
                continue
            br_idx = (b2 >> 4) & 0x0F
            sr_idx = (b2 >> 2) & 0x03
            if br_idx in (0, 15) or sr_idx == 3:
                continue
            sr_table = _MPEG_SAMPLERATES.get(ver_bits)
            if not sr_table:
                continue
            sample_rate = sr_table[sr_idx]
            bitrate = (_MPEG1_L3_BITRATES[br_idx] if ver_bits == 3 else _MPEG2_L3_BITRATES[br_idx])
            if bitrate <= 0:
                continue
            channel_mode = (b3 >> 6) & 0x03
            channels = 1 if channel_mode == 3 else 2
            samples_per_frame = 1152 if ver_bits == 3 else 576
            meta['sampleRate'] = sample_rate
            meta['channels'] = channels
            meta['bitrateKbps'] = bitrate

            # Check Xing / Info VBR header inside first frame
            side_info = (17 if channels == 1 else 32) if ver_bits == 3 else (9 if channels == 1 else 17)
            xing_off = i + 4 + side_info
            duration = 0.0
            if xing_off + 12 <= len(buf) and buf[xing_off:xing_off + 4] in (b'Xing', b'Info'):
                xflags = struct.unpack_from('>I', buf, xing_off + 4)[0]
                if xflags & 0x01:
                    frames = struct.unpack_from('>I', buf, xing_off + 8)[0]
                    if frames > 0:
                        duration = (frames * samples_per_frame) / sample_rate
            elif i + 36 + 18 <= len(buf) and buf[i + 36:i + 40] == b'VBRI':
                frames = struct.unpack_from('>I', buf, i + 50)[0]
                if frames > 0:
                    duration = (frames * samples_per_frame) / sample_rate

            if duration <= 0 and file_size > audio_offset + i:
                audio_bytes = file_size - (audio_offset + i)
                duration = (audio_bytes * 8.0) / (bitrate * 1000.0)
            if duration > 0:
                meta['duration'] = round(duration, 2)
                if file_size > audio_offset + i:
                    meta['bitrateKbps'] = int(round(((file_size - (audio_offset + i)) * 8.0) / (duration * 1000.0)))
            return
    except Exception:
        pass


def _read_mp3_meta(path_str: str) -> tuple[dict, bytes]:
    meta: dict = {}
    pictures: list[tuple[int, bytes]] = []
    try:
        file_size = os.path.getsize(path_str)
        with open(path_str, 'rb') as fh:
            head = fh.read(10)
            audio_offset = 0
            if len(head) == 10 and head[:3] == b'ID3':
                tag_size = ((head[6] & 0x7F) << 21) | ((head[7] & 0x7F) << 14) | ((head[8] & 0x7F) << 7) | (head[9] & 0x7F)
                read_len = min(10 + tag_size, MAX_ID3_READ_BYTES)
                fh.seek(0)
                raw_tag = fh.read(read_len)
                audio_offset = _parse_id3v2_bytes(raw_tag, meta, pictures)

            _parse_mpeg_audio_header(fh, audio_offset, file_size, meta)

            if ('title' not in meta or 'artist' not in meta or 'album' not in meta) and file_size >= 128:
                fh.seek(-128, os.SEEK_END)
                tail = fh.read(128)
                if tail[:3] == b'TAG':
                    t = tail[3:33].decode('latin-1', errors='replace').rstrip('\x00 ').strip()
                    a = tail[33:63].decode('latin-1', errors='replace').rstrip('\x00 ').strip()
                    al = tail[63:93].decode('latin-1', errors='replace').rstrip('\x00 ').strip()
                    yr = tail[93:97].decode('latin-1', errors='replace').rstrip('\x00 ').strip()
                    if t and 'title' not in meta:
                        meta['title'] = t
                    if a and 'artist' not in meta:
                        meta['artist'] = a
                    if al and 'album' not in meta:
                        meta['album'] = al
                    if yr and 'year' not in meta:
                        y = _parse_year(yr)
                        if y:
                            meta['year'] = y
    except Exception:
        pass
    return meta, _pick_best_picture(pictures)


# ---------------------------------------------------------------------------
# WAV & AIFF parsers
# ---------------------------------------------------------------------------
def _read_wav_meta(path_str: str) -> tuple[dict, bytes]:
    meta: dict = {}
    pictures: list[tuple[int, bytes]] = []
    try:
        with wave.open(path_str, 'rb') as wf:
            frames = wf.getnframes()
            rate = wf.getframerate()
            bits = wf.getsampwidth() * 8
            channels = wf.getnchannels()
            if rate > 0:
                duration = frames / rate
                meta['duration'] = round(duration, 2)
                meta['sampleRate'] = rate
                meta['bitDepth'] = bits
                meta['channels'] = channels
                meta['bitrateKbps'] = int(round((rate * bits * channels) / 1000.0))
    except Exception:
        pass

    # Scan RIFF subchunks for LIST/INFO and embedded ID3 chunk
    try:
        with open(path_str, 'rb') as fh:
            hdr = fh.read(12)
            if len(hdr) == 12 and hdr[:4] == b'RIFF' and hdr[8:12] == b'WAVE':
                file_size = os.path.getsize(path_str)
                while fh.tell() + 8 <= file_size:
                    ch = fh.read(8)
                    if len(ch) < 8:
                        break
                    cid = ch[:4]
                    csize = struct.unpack('<I', ch[4:8])[0]
                    if cid == b'LIST' and 4 <= csize <= 512 * 1024:
                        body = fh.read(csize)
                        if body[:4] == b'INFO':
                            pos = 4
                            while pos + 8 <= len(body):
                                sub_id = body[pos:pos + 4]
                                sub_sz = struct.unpack_from('<I', body, pos + 4)[0]
                                pos += 8
                                val = body[pos:pos + sub_sz].decode('utf-8', errors='replace').rstrip('\x00 ').strip()
                                pos += sub_sz + (sub_sz & 1)
                                if not val:
                                    continue
                                if sub_id == b'INAM' and 'title' not in meta:
                                    meta['title'] = val
                                elif sub_id == b'IART' and 'artist' not in meta:
                                    meta['artist'] = val
                                elif sub_id == b'IPRD' and 'album' not in meta:
                                    meta['album'] = val
                                elif sub_id == b'ITRK' and 'trackNumber' not in meta:
                                    tn = _parse_track_number(val)
                                    if tn:
                                        meta['trackNumber'] = tn
                                elif sub_id == b'ICRD' and 'year' not in meta:
                                    yr = _parse_year(val)
                                    if yr:
                                        meta['year'] = yr
                                elif sub_id == b'IGNR' and 'genre' not in meta:
                                    meta['genre'] = val
                    elif cid in (b'id3 ', b'ID3 ') and csize <= MAX_ID3_READ_BYTES:
                        raw_id3 = fh.read(csize)
                        _parse_id3v2_bytes(raw_id3, meta, pictures)
                    else:
                        fh.seek(csize, os.SEEK_CUR)
                    if csize & 1:
                        fh.seek(1, os.SEEK_CUR)
    except Exception:
        pass
    return meta, _pick_best_picture(pictures)


def _decode_ieee80(raw10: bytes) -> float:
    expon = ((raw10[0] & 0x7F) << 8) | raw10[1]
    himant = struct.unpack_from('>I', raw10, 2)[0]
    lomant = struct.unpack_from('>I', raw10, 6)[0]
    if expon == 0 and himant == 0 and lomant == 0:
        return 0.0
    expon -= 16383
    val = math.ldexp(float(himant), expon - 31) + math.ldexp(float(lomant), expon - 63)
    return -val if (raw10[0] & 0x80) else val


def _read_aiff_meta(path_str: str) -> tuple[dict, bytes]:
    meta: dict = {}
    pictures: list[tuple[int, bytes]] = []
    try:
        file_size = os.path.getsize(path_str)
        with open(path_str, 'rb') as fh:
            hdr = fh.read(12)
            if len(hdr) != 12 or hdr[:4] != b'FORM' or hdr[8:12] not in (b'AIFF', b'AIFC'):
                return meta, b''
            while fh.tell() + 8 <= file_size:
                ch = fh.read(8)
                if len(ch) < 8:
                    break
                cid = ch[:4]
                csize = struct.unpack('>I', ch[4:8])[0]
                if cid == b'COMM' and csize >= 18:
                    body = fh.read(csize)
                    channels = struct.unpack_from('>H', body, 0)[0]
                    frames = struct.unpack_from('>I', body, 2)[0]
                    bits = struct.unpack_from('>H', body, 6)[0]
                    rate = int(round(_decode_ieee80(body[8:18])))
                    if rate > 0:
                        meta['sampleRate'] = rate
                        meta['channels'] = channels
                        meta['bitDepth'] = bits
                        if frames > 0:
                            meta['duration'] = round(frames / rate, 2)
                        meta['bitrateKbps'] = int(round((rate * bits * channels) / 1000.0))
                elif cid in (b'ID3 ', b'id3 ') and csize <= MAX_ID3_READ_BYTES:
                    raw_id3 = fh.read(csize)
                    _parse_id3v2_bytes(raw_id3, meta, pictures)
                else:
                    fh.seek(csize, os.SEEK_CUR)
                if csize & 1:
                    fh.seek(1, os.SEEK_CUR)
    except Exception:
        pass
    return meta, _pick_best_picture(pictures)


# ---------------------------------------------------------------------------
# FLAC parser (STREAMINFO + VORBIS_COMMENT + METADATA_BLOCK_PICTURE)
# ---------------------------------------------------------------------------
def _read_flac_meta(path_str: str) -> tuple[dict, bytes]:
    meta: dict = {}
    pictures: list[tuple[int, bytes]] = []
    try:
        file_size = os.path.getsize(path_str)
        with open(path_str, 'rb') as fh:
            if fh.read(4) != b'fLaC':
                return meta, b''
            while True:
                header = fh.read(4)
                if len(header) < 4:
                    break
                is_last = (header[0] & 0x80) != 0
                block_type = header[0] & 0x7F
                length = (header[1] << 16) | (header[2] << 8) | header[3]
                if block_type == 0 and length >= 18:
                    data = fh.read(length)
                    if len(data) >= 18:
                        val = int.from_bytes(data[10:18], 'big')
                        sample_rate = (val >> 44) & 0xFFFFF
                        channels = ((val >> 41) & 0x07) + 1
                        bit_depth = ((val >> 36) & 0x1F) + 1
                        total_samples = val & 0xFFFFFFFFF
                        if sample_rate > 0:
                            meta['sampleRate'] = sample_rate
                            meta['channels'] = channels
                            meta['bitDepth'] = bit_depth
                            if total_samples > 0:
                                dur = total_samples / sample_rate
                                meta['duration'] = round(dur, 2)
                                if dur > 0 and file_size > 0:
                                    meta['bitrateKbps'] = int(round((file_size * 8.0) / (dur * 1000.0)))
                elif block_type == 4 and length <= 2 * 1024 * 1024:
                    data = fh.read(length)
                    _parse_vorbis_comments(data, meta, pictures)
                elif block_type == 6 and length <= MAX_EMBEDDED_ART_BYTES + 1024:
                    data = fh.read(length)
                    pic = _parse_flac_picture_block(data)
                    if pic:
                        pictures.append(pic)
                else:
                    fh.seek(length, os.SEEK_CUR)
                if is_last:
                    break
    except Exception:
        pass
    return meta, _pick_best_picture(pictures)


# ---------------------------------------------------------------------------
# OGG Vorbis & OPUS parser (multi-page packet reassembly + exact duration)
# ---------------------------------------------------------------------------
def _iter_ogg_packets(fh, max_packets: int = 3, max_bytes: int = 12 * 1024 * 1024):
    """Yield logical packets from the beginning of an Ogg stream."""
    buf = bytearray()
    yielded = 0
    total_read = 0
    while yielded < max_packets and total_read < max_bytes:
        hdr = fh.read(27)
        if len(hdr) < 27 or hdr[:4] != b'OggS':
            break
        n_segs = hdr[26]
        seg_table = fh.read(n_segs)
        if len(seg_table) < n_segs:
            break
        page_len = sum(seg_table)
        total_read += 27 + n_segs + page_len
        if total_read > max_bytes:
            break
        page_data = fh.read(page_len)
        if len(page_data) < page_len:
            break
        pos = 0
        for seg_len in seg_table:
            buf.extend(page_data[pos:pos + seg_len])
            pos += seg_len
            if seg_len < 255:
                yield bytes(buf)
                buf.clear()
                yielded += 1
                if yielded >= max_packets:
                    return


def _last_ogg_granule(fh, file_size: int) -> int:
    try:
        window = min(file_size, 65536)
        fh.seek(file_size - window)
        tail = fh.read(window)
        idx = tail.rfind(b'OggS')
        while idx >= 0:
            if idx + 14 <= len(tail):
                granule = struct.unpack_from('<Q', tail, idx + 6)[0]
                if granule != 0xFFFFFFFFFFFFFFFF and granule > 0:
                    return granule
            idx = tail.rfind(b'OggS', 0, idx)
    except Exception:
        pass
    return 0


def _read_ogg_meta(path_str: str) -> tuple[dict, bytes]:
    meta: dict = {}
    pictures: list[tuple[int, bytes]] = []
    try:
        file_size = os.path.getsize(path_str)
        with open(path_str, 'rb') as fh:
            packets = list(_iter_ogg_packets(fh, max_packets=2))
            if not packets:
                return meta, b''
            p0 = packets[0]
            pre_skip = 0
            rate = 0
            if p0.startswith(b'\x01vorbis') and len(p0) >= 30:
                meta['codec'] = 'VORBIS'
                channels = p0[11]
                rate = struct.unpack_from('<I', p0, 12)[0]
                bitrate_nom = struct.unpack_from('<i', p0, 20)[0]
                meta['channels'] = channels
                if rate > 0:
                    meta['sampleRate'] = rate
                if bitrate_nom > 0:
                    meta['bitrateKbps'] = int(round(bitrate_nom / 1000.0))
                if len(packets) >= 2 and packets[1].startswith(b'\x03vorbis'):
                    _parse_vorbis_comments(packets[1][7:], meta, pictures)
            elif p0.startswith(b'OpusHead') and len(p0) >= 19:
                meta['codec'] = 'OPUS'
                meta['format'] = 'OPUS'
                meta['lossless'] = False
                meta['channels'] = p0[9]
                pre_skip = struct.unpack_from('<H', p0, 10)[0]
                rate = 48000
                meta['sampleRate'] = 48000
                if len(packets) >= 2 and packets[1].startswith(b'OpusTags'):
                    _parse_vorbis_comments(packets[1][8:], meta, pictures)

            if rate > 0:
                granule = _last_ogg_granule(fh, file_size)
                if granule > pre_skip:
                    dur = (granule - pre_skip) / float(rate)
                    meta['duration'] = round(dur, 2)
                    if dur > 0 and 'bitrateKbps' not in meta and file_size > 0:
                        meta['bitrateKbps'] = int(round((file_size * 8.0) / (dur * 1000.0)))
    except Exception:
        pass
    return meta, _pick_best_picture(pictures)


# ---------------------------------------------------------------------------
# MP4 / M4A / ALAC / AAC ISO BMFF atom parser
# ---------------------------------------------------------------------------
def _iter_mp4_atoms(data: bytes, start: int, end: int):
    pos = start
    while pos + 8 <= end:
        size, atype = struct.unpack_from('>I4s', data, pos)
        hdr_len = 8
        if size == 1:
            if pos + 16 > end:
                break
            size = struct.unpack_from('>Q', data, pos + 8)[0]
            hdr_len = 16
        elif size == 0:
            size = end - pos
        if size < hdr_len or pos + size > end:
            break
        yield atype, pos + hdr_len, pos + size
        pos += size


def _parse_mp4_ilst(data: bytes, start: int, end: int, meta: dict, pictures: list[tuple[int, bytes]]) -> None:
    for atype, cstart, cend in _iter_mp4_atoms(data, start, end):
        for dtype, dstart, dend in _iter_mp4_atoms(data, cstart, cend):
            if dtype != b'data' or dend - dstart < 8:
                continue
            type_ind = struct.unpack_from('>I', data, dstart)[0]
            payload = data[dstart + 8:dend]
            if atype == b'covr':
                if detect_image_ext(payload):
                    pictures.append((3, payload))
            elif atype == b'trkn' and len(payload) >= 4:
                tn = struct.unpack_from('>H', payload, 2)[0]
                if tn > 0:
                    meta['trackNumber'] = tn
            elif type_ind in (1, 2):
                val = payload.decode('utf-8' if type_ind == 1 else 'utf-16-be', errors='replace').strip()
                if not val:
                    continue
                if atype == b'\xa9nam':
                    meta['title'] = val
                elif atype == b'\xa9ART':
                    meta['artist'] = val
                elif atype == b'aART':
                    meta['albumArtist'] = val
                elif atype == b'\xa9alb':
                    meta['album'] = val
                elif atype == b'\xa9day':
                    yr = _parse_year(val)
                    if yr:
                        meta['year'] = yr
                elif atype == b'\xa9gen':
                    meta['genre'] = val


def _parse_mp4_moov(data: bytes, start: int, end: int, meta: dict, pictures: list[tuple[int, bytes]]) -> None:
    for atype, cstart, cend in _iter_mp4_atoms(data, start, end):
        if atype == b'mvhd' and cend - cstart >= 20:
            version = data[cstart]
            if version == 0 and cend - cstart >= 20:
                timescale, dur = struct.unpack_from('>II', data, cstart + 12)
            elif version == 1 and cend - cstart >= 32:
                timescale, dur = struct.unpack_from('>IQ', data, cstart + 20)
            else:
                timescale, dur = 0, 0
            if timescale > 0 and dur > 0:
                meta['duration'] = round(dur / float(timescale), 2)
        elif atype in (b'trak', b'mdia', b'minf', b'stbl', b'udta'):
            _parse_mp4_moov(data, cstart, cend, meta, pictures)
        elif atype == b'meta' and cend - cstart > 4:
            # meta is a FullBox (4-byte version/flags before child atoms)
            _parse_mp4_moov(data, cstart + 4, cend, meta, pictures)
        elif atype == b'ilst':
            _parse_mp4_ilst(data, cstart, cend, meta, pictures)
        elif atype == b'stsd' and cend - cstart >= 16:
            # FullBox(4) + entry_count(4) + SampleEntry atoms
            for etype, estart, eend in _iter_mp4_atoms(data, cstart + 8, cend):
                if etype == b'alac':
                    meta['codec'] = 'ALAC'
                    meta['format'] = 'ALAC'
                    meta['lossless'] = True
                elif etype == b'mp4a' and 'codec' not in meta:
                    meta['codec'] = 'AAC'
                    meta['format'] = 'M4A'
                    meta['lossless'] = False
                if etype in (b'alac', b'mp4a') and eend - estart >= 28:
                    # AudioSampleEntry: reserved(6)+dref(2)+reserved(8)+channels(2)+samplesize(2)+predef(2)+res(2)+sr(4 fixed16.16)
                    channels, sample_size = struct.unpack_from('>HH', data, estart + 16)
                    sr_fixed = struct.unpack_from('>I', data, estart + 24)[0]
                    sr = sr_fixed >> 16
                    if channels > 0 and 'channels' not in meta:
                        meta['channels'] = channels
                    if sample_size > 0 and etype == b'alac':
                        meta['bitDepth'] = sample_size
                    if sr > 0 and 'sampleRate' not in meta:
                        meta['sampleRate'] = sr
                    # Check inner 'alac' specific config atom for 24-bit ALAC depth & exact sample rate
                    if etype == b'alac' and eend - estart >= 28 + 36:
                        for sub_t, sub_s, sub_e in _iter_mp4_atoms(data, estart + 28, eend):
                            if sub_t == b'alac' and sub_e - sub_s >= 28:
                                # FullBox(4) + frameLength(4) + compat(1) + bitDepth(1) + pb(1)+mb(1)+kb(1)+channels(1)+maxRun(2)+maxFrame(4)+avgBitRate(4)+sampleRate(4)
                                depth = data[sub_s + 9]
                                ch_inner = data[sub_s + 13]
                                sr_inner = struct.unpack_from('>I', data, sub_s + 24)[0]
                                if depth in (16, 20, 24, 32):
                                    meta['bitDepth'] = depth
                                if ch_inner > 0:
                                    meta['channels'] = ch_inner
                                if sr_inner > 0:
                                    meta['sampleRate'] = sr_inner


def _read_mp4_meta(path_str: str) -> tuple[dict, bytes]:
    meta: dict = {}
    pictures: list[tuple[int, bytes]] = []
    try:
        file_size = os.path.getsize(path_str)
        with open(path_str, 'rb') as fh:
            pos = 0
            while pos + 8 <= file_size:
                fh.seek(pos)
                hdr = fh.read(16)
                if len(hdr) < 8:
                    break
                size, atype = struct.unpack_from('>I4s', hdr, 0)
                hdr_len = 8
                if size == 1 and len(hdr) == 16:
                    size = struct.unpack_from('>Q', hdr, 8)[0]
                    hdr_len = 16
                elif size == 0:
                    size = file_size - pos
                if size < hdr_len or pos + size > file_size:
                    break
                if atype == b'moov' and size <= 16 * 1024 * 1024:
                    fh.seek(pos + hdr_len)
                    moov_data = fh.read(size - hdr_len)
                    _parse_mp4_moov(moov_data, 0, len(moov_data), meta, pictures)
                    break
                pos += size
        if meta.get('duration', 0) > 0 and 'bitrateKbps' not in meta and file_size > 0:
            meta['bitrateKbps'] = int(round((file_size * 8.0) / (meta['duration'] * 1000.0)))
    except Exception:
        pass
    return meta, _pick_best_picture(pictures)


# ---------------------------------------------------------------------------
# Optional ffprobe fallback for exotic formats (WMA, WV, APE, MKA, DSD, CAF)
# ---------------------------------------------------------------------------
def _probe_with_ffprobe(path_str: str) -> dict:
    ffprobe = shutil.which('ffprobe')
    if not ffprobe:
        return {}
    try:
        proc = subprocess.run(
            [ffprobe, '-v', 'quiet', '-print_format', 'json', '-show_format', '-show_streams', path_str],
            capture_output=True,
            text=True,
            timeout=2.5,
        )
        if proc.returncode != 0 or not proc.stdout.strip():
            return {}
        data = json.loads(proc.stdout)
    except Exception:
        return {}

    meta: dict = {}
    fmt = data.get('format') if isinstance(data.get('format'), dict) else {}
    tags = fmt.get('tags') if isinstance(fmt.get('tags'), dict) else {}
    tags_u = {str(k).upper(): str(v).strip() for k, v in tags.items() if v}

    if tags_u.get('TITLE'):
        meta['title'] = tags_u['TITLE']
    if tags_u.get('ARTIST'):
        meta['artist'] = tags_u['ARTIST']
    if tags_u.get('ALBUM_ARTIST') or tags_u.get('ALBUMARTIST'):
        meta['albumArtist'] = tags_u.get('ALBUM_ARTIST') or tags_u.get('ALBUMARTIST')
    if tags_u.get('ALBUM'):
        meta['album'] = tags_u['ALBUM']
    if tags_u.get('TRACK'):
        tn = _parse_track_number(tags_u['TRACK'])
        if tn:
            meta['trackNumber'] = tn
    if tags_u.get('DATE') or tags_u.get('YEAR'):
        yr = _parse_year(tags_u.get('DATE') or tags_u.get('YEAR'))
        if yr:
            meta['year'] = yr
    if tags_u.get('GENRE'):
        meta['genre'] = tags_u['GENRE']

    try:
        dur = float(fmt.get('duration', 0))
        if dur > 0:
            meta['duration'] = round(dur, 2)
    except (TypeError, ValueError):
        pass
    try:
        br = int(fmt.get('bit_rate', 0))
        if br > 0:
            meta['bitrateKbps'] = int(round(br / 1000.0))
    except (TypeError, ValueError):
        pass

    for st in (data.get('streams') or []):
        if isinstance(st, dict) and st.get('codec_type') == 'audio':
            if st.get('codec_name'):
                meta['codec'] = str(st['codec_name']).upper()
            try:
                sr = int(st.get('sample_rate', 0))
                if sr > 0:
                    meta['sampleRate'] = sr
            except (TypeError, ValueError):
                pass
            try:
                ch = int(st.get('channels', 0))
                if ch > 0:
                    meta['channels'] = ch
            except (TypeError, ValueError):
                pass
            try:
                bits = int(st.get('bits_per_raw_sample') or st.get('bits_per_sample') or 0)
                if bits > 0:
                    meta['bitDepth'] = bits
            except (TypeError, ValueError):
                pass
            break
    return meta


# ---------------------------------------------------------------------------
# Unified extractor + disk metadata cache
# ---------------------------------------------------------------------------
def extract_file_metadata(path_str: str, cache_root=None, allow_ffprobe: bool = True) -> dict:
    """Parse extended audio tags and extract/cache any embedded cover art."""
    ext = os.path.splitext(path_str)[1].lower()
    meta: dict = {}
    cover_bytes = b''

    if ext == '.wav':
        meta, cover_bytes = _read_wav_meta(path_str)
    elif ext in ('.aiff', '.aif'):
        meta, cover_bytes = _read_aiff_meta(path_str)
    elif ext == '.flac':
        meta, cover_bytes = _read_flac_meta(path_str)
    elif ext == '.mp3':
        meta, cover_bytes = _read_mp3_meta(path_str)
    elif ext in ('.ogg', '.oga', '.opus'):
        meta, cover_bytes = _read_ogg_meta(path_str)
    elif ext in ('.m4a', '.mp4', '.alac', '.aac'):
        meta, cover_bytes = _read_mp4_meta(path_str)
    elif allow_ffprobe:
        meta = _probe_with_ffprobe(path_str)

    # Fallback ffprobe if native parser missed duration on an exotic/container variant
    if allow_ffprobe and ext in ('.aac', '.m4a', '.mp4', '.alac') and not meta.get('duration'):
        extra = _probe_with_ffprobe(path_str)
        for k, v in extra.items():
            if k not in meta or not meta[k]:
                meta[k] = v

    embedded_cover = save_embedded_cover(cover_bytes, cache_root=cache_root) if cover_bytes else ''
    if embedded_cover:
        meta['embeddedCoverPath'] = embedded_cover
    return meta


class MetadataCache:
    """Disk-backed audio metadata cache keyed by (abs_path, mtime_ns, size)."""

    def __init__(self, cache_root=None):
        self.cache_root = music_cache_root(cache_root)
        self.path = meta_cache_path(self.cache_root)
        self.entries: dict[str, dict] = {}
        self.dirty = False
        self._load()

    def _load(self) -> None:
        if not self.path.is_file():
            return
        try:
            raw = json.loads(self.path.read_text(encoding='utf-8'))
            if isinstance(raw, dict) and raw.get('version') == CACHE_SCHEMA_VERSION and isinstance(raw.get('entries'), dict):
                self.entries = raw['entries']
        except (OSError, ValueError):
            self.entries = {}

    def get_or_extract(self, abs_path: str, st: os.stat_result | None = None, allow_ffprobe: bool = True) -> dict:
        if st is None:
            try:
                st = os.stat(abs_path)
            except OSError:
                return {}
        mtime_ns = getattr(st, 'st_mtime_ns', int(st.st_mtime * 1e9))
        size = st.st_size
        cached = self.entries.get(abs_path)
        if (
            isinstance(cached, dict)
            and cached.get('mtime_ns') == mtime_ns
            and cached.get('size') == size
            and isinstance(cached.get('meta'), dict)
        ):
            meta = dict(cached['meta'])
            emb = meta.get('embeddedCoverPath', '')
            if not emb or os.path.isfile(emb):
                return meta

        meta = extract_file_metadata(abs_path, cache_root=self.cache_root, allow_ffprobe=allow_ffprobe)
        self.entries[abs_path] = {
            'mtime_ns': mtime_ns,
            'size': size,
            'meta': meta,
        }
        self.dirty = True
        return dict(meta)

    def save(self) -> None:
        if not self.dirty:
            return
        if len(self.entries) > MAX_CACHE_ENTRIES:
            keys = list(self.entries.keys())[-MAX_CACHE_ENTRIES:]
            self.entries = {k: self.entries[k] for k in keys}
        payload = json.dumps(
            {'version': CACHE_SCHEMA_VERSION, 'entries': self.entries},
            ensure_ascii=False,
        ).encode('utf-8')
        try:
            _atomic_write_bytes(self.path, payload)
            self.dirty = False
        except OSError:
            pass
