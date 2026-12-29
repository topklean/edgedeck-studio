#!/usr/bin/env python3
"""Standard playlist parsers & formatters (M3U / M3U8 / PLS / XSPF)."""

import os
from pathlib import Path
import re
import urllib.parse
import xml.etree.ElementTree as ET


def resolve_entry_path(raw_entry, base_dir):
    entry = (raw_entry or '').strip()
    if not entry:
        return ''
    if re.match(r'^https?://', entry, re.IGNORECASE):
        return ''
    if entry.lower().startswith('file://'):
        parsed = urllib.parse.urlparse(entry)
        entry = urllib.parse.unquote(parsed.path)
    entry = entry.replace('\\', os.sep) if not os.path.isabs(entry) else entry
    if os.path.isabs(entry):
        return os.path.normpath(entry)
    return os.path.normpath(os.path.join(base_dir, entry))


def read_text_auto(path_str):
    raw = Path(path_str).read_bytes()
    for enc in ('utf-8-sig', 'utf-8', 'latin-1'):
        try:
            return raw.decode(enc)
        except UnicodeDecodeError:
            continue
    return raw.decode('utf-8', errors='replace')


def parse_m3u(path_str, max_tracks=100000):
    base_dir = os.path.dirname(os.path.abspath(path_str))
    text = read_text_auto(path_str)
    entries = []
    pending_title = ''
    pending_artist = ''
    pending_dur = -1
    for raw_line in text.splitlines():
        line = raw_line.strip()
        if not line:
            continue
        if line.startswith('#'):
            if line.upper().startswith('#EXTINF:'):
                body = line[8:]
                dur_part, _, label_part = body.partition(',')
                try:
                    pending_dur = float(dur_part.strip().split()[0])
                except Exception:
                    pending_dur = -1
                label = label_part.strip()
                if ' - ' in label:
                    a, t = label.split(' - ', 1)
                    pending_artist = a.strip()
                    pending_title = t.strip()
                else:
                    pending_title = label
                    pending_artist = ''
            continue
        resolved = resolve_entry_path(line, base_dir)
        if resolved:
            entries.append((resolved, pending_title, pending_artist, pending_dur))
        pending_title = ''
        pending_artist = ''
        pending_dur = -1
        if len(entries) >= max_tracks:
            break
    return entries


def parse_pls(path_str, max_tracks=100000):
    base_dir = os.path.dirname(os.path.abspath(path_str))
    text = read_text_auto(path_str)
    files = {}
    titles = {}
    lengths = {}
    for raw_line in text.splitlines():
        line = raw_line.strip()
        if not line or line.startswith(';') or line.startswith('#') or line.startswith('['):
            continue
        if '=' not in line:
            continue
        key, value = line.split('=', 1)
        k = key.strip().lower()
        v = value.strip()
        m_file = re.match(r'^file(\d+)$', k)
        if m_file:
            files[int(m_file.group(1))] = v
            continue
        m_title = re.match(r'^title(\d+)$', k)
        if m_title:
            titles[int(m_title.group(1))] = v
            continue
        m_len = re.match(r'^length(\d+)$', k)
        if m_len:
            try:
                lengths[int(m_len.group(1))] = float(v)
            except ValueError:
                pass
    entries = []
    for idx in sorted(files.keys()):
        resolved = resolve_entry_path(files[idx], base_dir)
        if not resolved:
            continue
        label = titles.get(idx, '')
        artist, title = '', label
        if ' - ' in label:
            a, t = label.split(' - ', 1)
            artist, title = a.strip(), t.strip()
        entries.append((resolved, title, artist, lengths.get(idx, -1)))
        if len(entries) >= max_tracks:
            break
    return entries


def parse_xspf(path_str, max_tracks=100000):
    base_dir = os.path.dirname(os.path.abspath(path_str))
    text = read_text_auto(path_str)
    entries = []
    try:
        root = ET.fromstring(text)
    except ET.ParseError:
        return entries

    def _local(tag):
        return tag.rsplit('}', 1)[-1].lower() if '}' in tag else tag.lower()

    for elem in root.iter():
        if _local(elem.tag) != 'track':
            continue
        location = ''
        title = ''
        creator = ''
        duration_sec = -1
        for child in elem:
            name = _local(child.tag)
            val = (child.text or '').strip()
            if name == 'location' and val and not location:
                location = val
            elif name == 'title' and val:
                title = val
            elif name == 'creator' and val:
                creator = val
            elif name == 'duration' and val:
                try:
                    duration_sec = float(val) / 1000.0
                except ValueError:
                    pass
        if location:
            resolved = resolve_entry_path(location, base_dir)
            if resolved:
                entries.append((resolved, title, creator, duration_sec))
        if len(entries) >= max_tracks:
            break
    return entries


def parse_playlist_file(path_str, max_tracks=100000):
    ext = os.path.splitext(path_str)[1].lower()
    if ext in ('.m3u', '.m3u8'):
        return parse_m3u(path_str, max_tracks=max_tracks)
    if ext == '.pls':
        return parse_pls(path_str, max_tracks=max_tracks)
    if ext == '.xspf':
        return parse_xspf(path_str, max_tracks=max_tracks)
    return []


def format_m3u8(tracks):
    lines = ['#EXTM3U']
    for tr in tracks:
        path = tr.get('path', '')
        if not path:
            continue
        dur = int(round(tr.get('duration') or 0))
        dur_val = dur if dur > 0 else -1
        artist = (tr.get('artist') or '').strip()
        title = (tr.get('title') or Path(path).stem).strip()
        display = f'{artist} - {title}' if artist else title
        lines.append(f'#EXTINF:{dur_val},{display}')
        lines.append(path)
    return '\n'.join(lines) + '\n'


def format_pls(tracks):
    lines = ['[playlist]']
    valid = [t for t in tracks if t.get('path')]
    for idx, tr in enumerate(valid, start=1):
        path = tr['path']
        artist = (tr.get('artist') or '').strip()
        title = (tr.get('title') or Path(path).stem).strip()
        display = f'{artist} - {title}' if artist else title
        dur = int(round(tr.get('duration') or 0))
        lines.append(f'File{idx}={path}')
        lines.append(f'Title{idx}={display}')
        lines.append(f'Length{idx}={dur if dur > 0 else -1}')
    lines.append(f'NumberOfEntries={len(valid)}')
    lines.append('Version=2')
    return '\n'.join(lines) + '\n'


def format_xspf(tracks, title=''):
    root = ET.Element('playlist', {'version': '1', 'xmlns': 'http://xspf.org/ns/0/'})
    if title:
        t_el = ET.SubElement(root, 'title')
        t_el.text = title
    tl = ET.SubElement(root, 'trackList')
    for tr in tracks:
        path = tr.get('path', '')
        if not path:
            continue
        t_node = ET.SubElement(tl, 'track')
        ET.SubElement(t_node, 'location').text = Path(path).as_uri()
        if tr.get('title'):
            ET.SubElement(t_node, 'title').text = str(tr['title'])
        if tr.get('artist'):
            ET.SubElement(t_node, 'creator').text = str(tr['artist'])
        if tr.get('album'):
            ET.SubElement(t_node, 'album').text = str(tr['album'])
        dur = tr.get('duration') or 0
        if dur > 0:
            ET.SubElement(t_node, 'duration').text = str(int(round(dur * 1000)))
    return '<?xml version="1.0" encoding="UTF-8"?>\n' + ET.tostring(root, encoding='unicode') + '\n'
