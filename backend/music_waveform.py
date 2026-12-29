#!/usr/bin/env python3
"""Waveform peak extraction & disk cache (WAV native + FFmpeg streaming + deterministic fallback)."""

import hashlib
import json
import math
import os
import shutil
import struct
import subprocess
import wave


def normalize_bars(raw_bars, target_count):
    if not raw_bars:
        return [0.08] * target_count
    n = len(raw_bars)
    if n == target_count:
        bars = list(raw_bars)
    else:
        bars = []
        for i in range(target_count):
            lo = int(i * n / target_count)
            hi = max(lo + 1, int((i + 1) * n / target_count))
            bars.append(max(raw_bars[lo:hi]))
    peak = max(bars) if bars else 0.0
    if peak <= 1e-9:
        return [0.04] * target_count
    out = []
    for v in bars:
        norm = math.pow(max(0.0, min(1.0, v / peak)), 0.78)
        out.append(round(max(0.04, min(1.0, norm)), 3))
    return out


def extract_wav_waveform(path_str, bar_count):
    try:
        with wave.open(path_str, 'rb') as wf:
            channels = wf.getnchannels()
            sampwidth = wf.getsampwidth()
            framerate = wf.getframerate()
            total_frames = wf.getnframes()
            if channels <= 0 or sampwidth not in (1, 2, 3, 4) or total_frames <= 0:
                return None, 0.0
            duration = total_frames / framerate if framerate > 0 else 0.0
            frames_per_bar = max(1, total_frames // bar_count)
            scale = float((1 << (sampwidth * 8 - 1)) if sampwidth > 1 else 128)
            raw_bars = []
            for _ in range(bar_count):
                raw = wf.readframes(frames_per_bar)
                if not raw:
                    break
                n_frames = len(raw) // (channels * sampwidth)
                if n_frames <= 0:
                    raw_bars.append(0.0)
                    continue
                step_frames = max(1, n_frames // 512)
                stride = channels * sampwidth
                acc_sq = 0.0
                peak_val = 0.0
                count = 0
                for fi in range(0, n_frames, step_frames):
                    offset = fi * stride
                    sample = 0.0
                    if sampwidth == 1:
                        sample = abs(raw[offset] - 128) / scale
                    elif sampwidth == 2:
                        val = struct.unpack_from('<h', raw, offset)[0]
                        sample = abs(val) / scale
                    elif sampwidth == 3:
                        b0, b1, b2 = raw[offset], raw[offset + 1], raw[offset + 2]
                        val = b0 | (b1 << 8) | (b2 << 16)
                        if val & 0x800000:
                            val -= 0x1000000
                        sample = abs(val) / scale
                    elif sampwidth == 4:
                        val = struct.unpack_from('<i', raw, offset)[0]
                        sample = abs(val) / scale
                    acc_sq += sample * sample
                    if sample > peak_val:
                        peak_val = sample
                    count += 1
                rms = math.sqrt(acc_sq / count) if count else 0.0
                raw_bars.append(0.65 * rms + 0.35 * peak_val)
            return normalize_bars(raw_bars, bar_count), round(duration, 2)
    except Exception:
        return None, 0.0


def extract_ffmpeg_waveform(path_str, bar_count, ffmpeg_bin=None):
    ffmpeg = ffmpeg_bin or shutil.which('ffmpeg')
    if not ffmpeg:
        return None, 0.0
    sample_rate = 4000
    cmd = [
        ffmpeg, '-v', 'error', '-i', path_str,
        '-vn', '-ac', '1', '-ar', str(sample_rate), '-f', 's16le', '-',
    ]
    try:
        proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        chunk_energies = []
        total_samples = 0
        remainder = b''
        bucket_size = 256
        while True:
            chunk = proc.stdout.read(32768)
            if not chunk:
                break
            data = remainder + chunk
            even_len = len(data) - (len(data) % 2)
            remainder = data[even_len:]
            n_samples = even_len // 2
            if n_samples <= 0:
                continue
            total_samples += n_samples
            samples = struct.unpack(f'<{n_samples}h', data[:even_len])
            for start in range(0, n_samples, bucket_size):
                seg = samples[start:start + bucket_size]
                if not seg:
                    continue
                sq = 0.0
                pk = 0.0
                for s in seg:
                    v = abs(s) / 32768.0
                    sq += v * v
                    if v > pk:
                        pk = v
                rms = math.sqrt(sq / len(seg))
                chunk_energies.append(0.65 * rms + 0.35 * pk)
        proc.wait(timeout=25)
        if proc.returncode != 0 or not chunk_energies:
            return None, 0.0
        duration = round(total_samples / sample_rate, 2)
        return normalize_bars(chunk_energies, bar_count), duration
    except Exception:
        try:
            proc.kill()
        except Exception:
            pass
        return None, 0.0


def fallback_waveform(path_str, bar_count):
    digest = hashlib.sha256(os.path.basename(path_str).encode('utf-8')).digest()
    seed = int.from_bytes(digest[:4], 'big')
    bars = []
    for i in range(bar_count):
        u = i / max(1, bar_count - 1)
        envelope = math.sin(math.pi * u) ** 0.45
        wave_a = 0.5 + 0.5 * math.sin(u * 23.0 + (seed % 97) * 0.1)
        wave_b = 0.5 + 0.5 * math.cos(u * 53.0 + ((seed >> 8) % 89) * 0.1)
        val = 0.14 + 0.78 * envelope * (0.62 * wave_a + 0.38 * wave_b)
        bars.append(round(max(0.06, min(0.95, val)), 3))
    return bars


def extract_waveform(
    path_str,
    *,
    bar_count=120,
    cache_dir_fn,
    clean_path_fn,
    format_info_fn,
    atomic_write_fn,
    cache_dir=None,
    ffmpeg_bin=None,
):
    abs_path = clean_path_fn(path_str)
    if not abs_path or not os.path.isfile(abs_path):
        return {'ok': False, 'error': 'file-not-found', 'bars': []}
    bars_n = max(24, min(256, int(bar_count)))
    st = os.stat(abs_path)
    cache_key_raw = f'{abs_path}|{st.st_size}|{st.st_mtime_ns}|{bars_n}'
    cache_key = hashlib.sha256(cache_key_raw.encode('utf-8')).hexdigest()
    cdir = cache_dir_fn(cache_dir)
    cache_file = cdir / f'{cache_key}.json'

    if cache_file.is_file():
        try:
            cached = json.loads(cache_file.read_text(encoding='utf-8'))
            if isinstance(cached, dict) and isinstance(cached.get('bars'), list) and len(cached['bars']) == bars_n:
                cached['cached'] = True
                return cached
        except Exception:
            pass

    ext = os.path.splitext(abs_path)[1].lower()
    fmt, lossless = format_info_fn(abs_path)
    bars = None
    duration = 0.0
    source = 'fallback'

    if ext == '.wav':
        bars, duration = extract_wav_waveform(abs_path, bars_n)
        if bars is not None:
            source = 'wav'

    if bars is None:
        bars, duration = extract_ffmpeg_waveform(abs_path, bars_n, ffmpeg_bin=ffmpeg_bin)
        if bars is not None:
            source = 'ffmpeg'

    if bars is None:
        bars = fallback_waveform(abs_path, bars_n)
        source = 'fallback'

    result = {
        'ok': True,
        'path': abs_path,
        'bars': bars,
        'duration': duration,
        'source': source,
        'format': fmt,
        'lossless': lossless,
        'cached': False,
    }
    if source in ('wav', 'ffmpeg'):
        try:
            atomic_write_fn(cache_file, json.dumps(result, ensure_ascii=False))
        except OSError:
            pass
    return result
