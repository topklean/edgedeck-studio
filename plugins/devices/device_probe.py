"""One-shot, read-only Edge probe. No device or configuration writes."""
from __future__ import annotations

import argparse
import json
import math
import os
from pathlib import Path
import re
import signal
import subprocess

EDGE_MODEL = re.compile(r'(?:^|[^a-z0-9])xeneon[ _-]*edge(?:$|[^a-z0-9])', re.I)
CONNECTOR = re.compile(r'^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$')
DRM_NAME = re.compile(r'^card\d+-(.+)$')
FEATURES = {'10': 'Luminosité', '12': 'Contraste', '13': 'Rétroéclairage',
            '16': 'Gain rouge', '18': 'Gain vert', '1A': 'Gain bleu',
            '6B': 'Rétroéclairage blanc', '87': 'Netteté', '14': 'Préréglage couleur',
            '60': 'Entrée vidéo'}


def clean(value):
    if not isinstance(value, str):
        return None
    value = value.strip()
    return value[:256] if value and value.lower() not in ("unknown", "none", "n/a", "not available", "(none)") and all(c.isprintable() for c in value) else None


def model_matches(value):
    return bool(EDGE_MODEL.search(clean(value) or ''))


def integer(value, low=0, high=2**32-1):
    return value if type(value) is int and low <= value <= high else None


def number(value, low=0, high=100):
    return value if type(value) in (int, float) and math.isfinite(value) and low <= value <= high else None


def pair(value):
    if isinstance(value, (list, tuple)) and len(value) == 2 and all(integer(v, 1, 100000) is not None for v in value):
        return list(value)
    return None


def read_command(args, timeout):
    # Fixed executable/verbs; no shell, user-config changes, sudo, or writes.
    try:
        result = subprocess.run(args, capture_output=True, text=True, errors='replace',
                                timeout=timeout, check=False, env={**os.environ, 'LC_ALL': 'C'})
    except FileNotFoundError:
        return 'unavailable', ''
    except subprocess.TimeoutExpired as exc:
        partial = exc.stdout or b''
        if isinstance(partial, bytes):
            partial = partial.decode('utf-8', 'replace')
        return 'timeout', partial if len(partial) <= 262144 else ''
    except OSError:
        return 'error', ''
    if len(result.stdout) > 262144:
        return 'error', ''
    return ('ok' if result.returncode == 0 else 'error'), result.stdout


def parse_niri(value):
    if not isinstance(value, dict):
        return []
    rows = []
    for key, screen in value.items():
        if not isinstance(screen, dict) or not isinstance(key, str) or not CONNECTOR.fullmatch(key):
            continue
        if screen.get('name', key) != key:
            continue
        modes = []
        raw_modes = screen.get('modes')
        raw_modes = raw_modes if isinstance(raw_modes, list) else []
        current = integer(screen.get('current_mode'), 0, len(raw_modes)-1)
        current_id = None
        for i, mode in enumerate(raw_modes[:256]):
            if not isinstance(mode, dict):
                continue
            w, h, rate = (integer(mode.get(k), 1) for k in ('width', 'height', 'refresh_rate'))
            if w is None or h is None or rate is None:
                continue
            mid = f'{w}x{h}@{rate}'
            if i == current:
                current_id = mid
            if not any(m['id'] == mid for m in modes):
                modes.append({'id': mid, 'width': w, 'height': h, 'refreshMilliHz': rate,
                              'preferred': mode.get('is_preferred') is True})
            elif mode.get('is_preferred') is True:
                next(m for m in modes if m['id'] == mid)['preferred'] = True
        logical = screen.get('logical')
        logical = logical if isinstance(logical, dict) else {}
        rows.append({'name': key, 'model': clean(screen.get('model')), 'manufacturer': clean(screen.get('make')),
                     'serial': clean(screen.get('serial')), 'physicalMm': pair(screen.get('physical_size')),
                     'modes': modes, 'currentMode': current_id,
                     'vrrSupported': screen.get('vrr_supported') if type(screen.get('vrr_supported')) is bool else None,
                     'vrrEnabled': screen.get('vrr_enabled') if type(screen.get('vrr_enabled')) is bool else None,
                     'customMode': screen.get('is_custom_mode') is True,
                     'maxBpc': integer(screen.get('max_bpc'), 1, 64),
                     'logicalSize': pair([logical.get('width'), logical.get('height')]),
                     'position': [logical['x'], logical['y']] if all(integer(logical.get(k), -2**31, 2**31-1) is not None for k in ('x', 'y')) else None,
                     'scale': number(logical.get('scale'), 0.1, 16), 'transform': clean(logical.get('transform'))})
    return rows


def parse_edid(raw):
    if len(raw) < 128 or raw[:8] != b'\x00\xff\xff\xff\xff\xff\xff\x00' or sum(raw[:128]) % 256:
        return None
    word = int.from_bytes(raw[8:10], 'big')
    letters = [(word >> shift) & 31 for shift in (10, 5, 0)]
    manufacturer = ''.join(chr(64+x) for x in letters) if all(1 <= x <= 26 for x in letters) else None
    binary_serial = int.from_bytes(raw[12:16], 'little')
    result = {'manufacturerId': manufacturer, 'productCode': int.from_bytes(raw[10:12], 'little'),
              'binarySerial': binary_serial if binary_serial not in (0, 0xffffffff) else None,
              'serial': None, 'model': None, 'year': 1990 + raw[17], 'week': raw[16] if 1 <= raw[16] <= 53 else None,
              'version': f'{raw[18]}.{raw[19]}', 'digital': bool(raw[20] & 0x80),
              'gamma': (raw[23]+100)/100 if raw[23] != 255 else None, 'physicalMm': pair([raw[21]*10, raw[22]*10]),
              'extensionCount': raw[126], 'validExtensions': sum(sum(raw[i:i+128]) % 256 == 0
                         for i in range(128, min(len(raw)-127, (raw[126]+1)*128), 128)), 'preferredTiming': None}
    for offset in range(54, 126, 18):
        block = raw[offset:offset+18]
        if block[:3] == b'\x00\x00\x00' and block[3] in (0xfc, 0xff):
            val = clean(block[5:18].split(b'\n')[0].decode('ascii', 'replace').strip(' \x00'))
            if val and '\ufffd' not in val:
                result['model' if block[3] == 0xfc else 'serial'] = val
        elif offset == 54 and raw[24] & 2:
            clock = int.from_bytes(block[:2], 'little') * 10000
            w = block[2] | ((block[4] & 0xf0) << 4)
            h = block[5] | ((block[7] & 0xf0) << 4)
            hb = block[3] | ((block[4] & 0x0f) << 8)
            vb = block[6] | ((block[7] & 0x0f) << 8)
            if clock and w and h and not block[17] & 0x80:
                result['preferredTiming'] = {'width': w, 'height': h,
                    'refreshMilliHz': round(clock * 1000 / ((w+hb)*(h+vb)))}
    return result


def read_edids(root):
    rows = []
    try:
        paths = sorted(root.glob('card*-*'))
    except OSError:
        return rows
    for path in paths[:128]:
        match = DRM_NAME.fullmatch(path.name)
        if not match or not CONNECTOR.fullmatch(match[1]):
            continue
        try:
            if (path/'status').read_text().strip() != 'connected':
                continue
            with (path/'edid').open('rb') as f:
                record = parse_edid(f.read(32768))
        except OSError:
            continue
        if record:
            rows.append({**record, 'name': match[1], 'connector': path.name})
    return rows


def parse_detect(text):
    rows = []
    for block in re.split(r'(?m)^\s*(?=Display \d+\s*$|Invalid display)', text):
        if not re.match(r'^Display \d+\s*$', block.splitlines()[0] if block.splitlines() else ''):
            continue
        fields = {}
        for line in block.splitlines()[1:]:
            if ':' in line:
                key, value = line.split(':', 1)
                fields[key.strip()] = clean(value)
        bus = re.fullmatch(r'/dev/i2c-(\d{1,5})', fields.get('I2C bus') or '')
        connector = DRM_NAME.fullmatch(fields.get('DRM_connector') or '')
        if not bus or not connector or not CONNECTOR.fullmatch(connector[1]):
            continue
        product = re.match(r'^([0-9]{1,5})(?:\s|$)', fields.get('Product code') or '')
        binary = re.match(r'^([0-9]{1,10})(?:\s|$)', fields.get('Binary serial number') or '')
        rows.append({'name': connector[1], 'connector': fields['DRM_connector'], 'bus': int(bus[1]),
                     'productCode': integer(int(product[1]), 0, 65535) if product else None,
                     'binarySerial': integer(int(binary[1]), 1, 2**32-2) if binary else None,
                     'manufactureDate': fields.get('Manufacture year'),
                     'model': fields.get('Model'), 'serial': fields.get('Serial number'),
                     'manufacturer': fields.get('Mfg id'), 'vcpVersion': fields.get('VCP version')})
    return rows


def parse_capabilities(text):
    """Only extract two-hex-digit VCP feature codes and declared choices."""
    found = {}
    start = re.search(r'\bvcp\s*\(', text, re.I)
    if start:
        pos = start.end()
        depth = 1
        while pos < len(text) and depth:
            if text[pos] == ')':
                break
            if text[pos].isspace():
                pos += 1
                continue
            match = re.match(r'[0-9a-fA-F]{2}', text[pos:])
            if not match:
                break
            code = match[0].upper()
            pos += 2
            while pos < len(text) and text[pos].isspace():
                pos += 1
            choices = []
            if pos < len(text) and text[pos] == '(':
                begin = pos + 1
                pos += 1
                nested = 1
                while pos < len(text) and nested:
                    nested += (text[pos] == '(') - (text[pos] == ')')
                    pos += 1
                if nested:
                    break
                raw = text[begin:pos-1]
                if re.fullmatch(r'(?:\s*[0-9a-fA-F]{2}\s*)*', raw):
                    choices = [v.upper() for v in re.findall(r'[0-9a-fA-F]{2}', raw)]
            found[code] = choices
    else:
        for code in re.findall(r'(?im)^\s*Feature:\s*([0-9a-f]{2})\b', text):
            found[code.upper()] = []
    return found


def parse_vcp(text):
    values = {}
    for line in text.splitlines():
        m = re.fullmatch(r'\s*VCP\s+([0-9A-Fa-f]{2})\s+C\s+(\d{1,5})\s+(\d{1,5})\s*', line)
        if m and m[1].upper() in FEATURES and 0 <= int(m[2]) <= int(m[3]) <= 65535 and int(m[3]) > 0:
            values[m[1].upper()] = {'kind': 'continuous', 'current': int(m[2]), 'maximum': int(m[3])}
        m = re.fullmatch(r'\s*VCP\s+([0-9A-Fa-f]{2})\s+SNC\s+x([0-9A-Fa-f]{2})\s*', line)
        if m and m[1].upper() in FEATURES:
            values[m[1].upper()] = {'kind': 'choice', 'current': m[2].upper()}
    return values


def probe(run=read_command, drm=Path('/sys/class/drm')):
    niri_state, raw = run(['niri', 'msg', '--json', 'outputs'], 6)
    niri = []
    if niri_state == 'ok':
        try:
            parsed = json.loads(raw)
            if not isinstance(parsed, dict):
                raise ValueError('schema')
            niri = parse_niri(parsed)
        except (ValueError, TypeError):
            niri_state = 'error'
    edids = read_edids(drm)
    edid_state = 'ok' if edids else 'unavailable'
    ddc_state, raw = run(['ddcutil', 'detect'], 12)
    ddcs = parse_detect(raw) if ddc_state in ('ok', 'error') else []
    if ddcs and ddc_state == 'error':
        ddc_state = 'partial'
    # More than one product, duplicate connectors or conflicting serials: never guess.
    sources = {'niri': niri_state, 'edid': edid_state, 'ddc': ddc_state}
    groups = [niri, edids, ddcs]
    names = {r['name'] for group in groups for r in group if model_matches(r.get('model'))}
    if len(names) != 1:
        if not names:
            sources = {key: 'missing' if status == 'ok' else status for key, status in sources.items()}
        return {'schema': 1, 'status': 'ambiguous' if names else 'missing', 'target': None, 'sources': sources}
    name = next(iter(names))
    matches = [[r for r in group if r['name'] == name] for group in groups]
    if any(len(group) > 1 for group in matches):
        return {'schema': 1, 'status': 'ambiguous', 'target': None, 'sources': sources}
    native, edid, ddc = [group[0] if group else None for group in matches]
    records = [r for r in (native, edid, ddc) if r]
    serials = {r['serial'] for r in records if r.get('serial')}
    if len(serials) > 1 or any(r.get('model') and not model_matches(r['model']) for r in records) or (edid and ddc and edid['connector'] != ddc['connector']):
        return {'schema': 1, 'status': 'ambiguous', 'target': None, 'sources': sources}
    for key, record in zip(('niri', 'edid', 'ddc'), (native, edid, ddc)):
        if not record and sources[key] == 'ok':
            sources[key] = 'missing'
    if ddc and model_matches(ddc.get('model')):
        # The connector and bus have been cross-checked above. ddcutil documents
        # combining model and serial selectors, not mixing them with --bus.
        # Revalidate that unique identity on each command; no guessed display index.
        selector = ['ddcutil', '--model=' + ddc['model']]
        if ddc.get('serial'):
            selector += ['--sn=' + ddc['serial']]
        cap_state, cap_text = run(selector + ['--terse', 'capabilities'], 12)
        caps = parse_capabilities(cap_text) if cap_state == 'ok' else {}
        value_state, values_text = run(selector + ['--terse', 'getvcp', *FEATURES], 18)
        values = parse_vcp(values_text)
        # Unknown capabilities remain visible, never simulated as writable without a verified value.
        features = [{'code': code, 'label': FEATURES.get(code, 'VCP ' + code),
                     'declared': code in caps, 'choices': caps.get(code, []), **values.get(code, {})}
                    for code in sorted(set(caps) | set(FEATURES))]
        ddc = {**ddc, 'capabilityStatus': cap_state, 'valueStatus': value_state, 'features': features}
        if cap_state != 'ok' or value_state != 'ok':
            sources['ddc'] = 'partial'
    elif ddc:
        ddc = None
        sources['ddc'] = 'mismatch'
    return {'schema': 1, 'status': 'resolved', 'sources': sources,
            'target': {'name': name, 'model': next(r['model'] for r in records if model_matches(r.get('model'))),
                       'serial': next(iter(serials), None), 'niri': native, 'edid': edid, 'ddc': ddc}}


def terminate(_signum, _frame):
    # Raising inside subprocess.run lets it terminate/wait for its child.
    raise SystemExit(143)


if __name__ == '__main__':
    signal.signal(signal.SIGTERM, terminate)
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--request', type=int, default=0)
    args = parser.parse_args()
    if not 0 <= args.request <= 2**31-1:
        parser.error('invalid request')
    print(json.dumps({**probe(), 'request': args.request}, ensure_ascii=True, allow_nan=False, separators=(',', ':')))
