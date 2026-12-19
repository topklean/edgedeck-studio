"""Fixtures only; these tests never touch Niri, DDC, or real sysfs."""
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

SPEC = importlib.util.spec_from_file_location('device_probe', Path(__file__).resolve().parents[1] / 'plugins/devices/device_probe.py')
P = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(P)
SERIAL = 'FIXTURE-EDGE'


def native(name='DP-3', serial=SERIAL, model='XENEON EDGE'):
    return {'name': name, 'make': 'Fixture manufacturer', 'model': model, 'serial': serial,
            'physical_size': [360, 110], 'modes': [
                {'width': 2560, 'height': 720, 'refresh_rate': 60266, 'is_preferred': True},
                {'width': 1920, 'height': 1080, 'refresh_rate': 59939, 'is_preferred': False}],
            'current_mode': 0, 'vrr_supported': False, 'vrr_enabled': False,
            'logical': {'x': 0, 'y': 1800, 'width': 2560, 'height': 720, 'scale': 1.0, 'transform': 'Normal'}}


def edid(model='XENEON EDGE', serial=SERIAL):
    b = bytearray(128)
    b[:8] = b'\x00\xff\xff\xff\xff\xff\xff\x00'
    b[8:10] = ((3 << 10) | (18 << 5) | 24).to_bytes(2, 'big')
    b[10:12] = (12345).to_bytes(2, 'little')
    b[12:16] = (123).to_bytes(4, 'little')
    b[16:22] = bytes([12, 35, 1, 4, 0x80, 36])
    b[22] = 11
    for pos, tag, content in ((54, 0xfc, model), (72, 0xff, serial)):
        b[pos:pos+18] = bytes([0, 0, 0, tag, 0]) + content.encode('ascii')[:13].ljust(13, b' ')
    b[127] = (-sum(b)) % 256
    return bytes(b)


def attach(root, connector='card1-DP-3', raw=None):
    path = root / connector
    path.mkdir()
    (path/'status').write_text('connected\n')
    (path/'edid').write_bytes(raw if raw is not None else edid())


def detected(name='DP-3', bus=8, serial=SERIAL, model='XENEON EDGE'):
    return f'''Display 3
   I2C bus: /dev/i2c-{bus}
   DRM_connector: card1-{name}
   EDID synopsis:
      Mfg id: CRX - Fixture manufacturer
      Model: {model}
      Serial number: {serial}
   VCP version: 2.2
'''


class ProbeTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.calls = []
        self.niri = ('ok', json.dumps({'DP-3': native(), 'DP-1': native('DP-1', 'OTHER', 'Other')}))
        self.detect = ('ok', detected('DP-1', 5, 'OTHER', 'Other').replace('Display 3', 'Display 1') + '\n' + detected())
        self.caps = ('ok', '(prot(monitor)vcp(10 12 14(01 04 05) 16 6B 60(0f 11) DF)mccs_ver(2.2))')
        self.values = ('ok', 'VCP 10 C 50 100\nVCP 16 C 151 255\nVCP 14 SNC x05\nVCP 6B C 95 100\n')

    def run_command(self, args, timeout):
        self.calls.append(args)
        self.assertIn(args[0], ('niri', 'ddcutil'))
        self.assertNotIn('setvcp', args)
        self.assertNotIn('output', args)
        self.assertGreater(timeout, 0)
        if args[0] == 'niri':
            self.assertEqual(args, ['niri', 'msg', '--json', 'outputs'])
            return self.niri
        if args == ['ddcutil', 'detect']:
            return self.detect
        self.assertEqual(args[:3], ['ddcutil', '--model=XENEON EDGE', '--sn=' + SERIAL])
        self.assertEqual(args[3], '--terse')
        if args[4] == 'capabilities':
            return self.caps
        self.assertEqual(args[4], 'getvcp')
        self.assertEqual(args[5:], list(P.FEATURES))
        return self.values

    def test_exact_three_source_merge_and_settings(self):
        attach(self.root)
        result = P.probe(self.run_command, self.root, env={"NIRI_SOCKET": "fixture"})
        self.assertEqual(result['status'], 'resolved')
        t = result['target']
        self.assertEqual(t['name'], 'DP-3')
        self.assertEqual(t['serial'], SERIAL)
        self.assertEqual(t['niri']['physicalMm'], [360, 110])
        self.assertEqual(t['niri']['modes'][0]['refreshMilliHz'], 60266)
        self.assertEqual(t['niri']['currentMode'], '2560x720@60266')
        self.assertFalse(t['niri']['vrrSupported'])
        self.assertEqual(t['edid']['manufacturerId'], 'CRX')
        self.assertEqual(t['edid']['productCode'], 12345)
        self.assertEqual(t['edid']['binarySerial'], 123)
        self.assertEqual(t['ddc']['bus'], 8)
        features = {f['code']: f for f in t['ddc']['features']}
        self.assertEqual(features['10']['maximum'], 100)
        self.assertEqual(features['16']['current'], 151)
        self.assertEqual(features['14']['choices'], ['01', '04', '05'])
        self.assertEqual(features['14']['current'], '05')
        self.assertNotIn('current', features['DF'])
        self.assertNotIn('current', features['12'])
        self.assertEqual(len(self.calls), 4)
        self.assertNotIn('OTHER', json.dumps(result))

    def test_conflict_blocks_ddc_reads(self):
        attach(self.root, raw=edid(serial='CONFLICT'))
        result = P.probe(self.run_command, self.root, env={"NIRI_SOCKET": "fixture"})
        self.assertEqual(result['status'], 'ambiguous')
        self.assertIsNone(result['target'])
        self.assertEqual(len(self.calls), 2)

    def test_two_distinct_edges_and_duplicate_drm(self):
        self.niri = ('ok', json.dumps({'DP-3': native(), 'DP-7': native('DP-7')}))
        self.assertEqual(P.probe(self.run_command, self.root, env={"NIRI_SOCKET": "fixture"})['status'], 'ambiguous')
        self.niri = ('ok', json.dumps({'DP-3': native()}))
        attach(self.root)
        attach(self.root, 'card2-DP-3')
        self.assertEqual(P.probe(self.run_command, self.root, env={"NIRI_SOCKET": "fixture"})['status'], 'ambiguous')

    def test_partial_and_fallbacks(self):
        self.detect = ('unavailable', '')
        result = P.probe(self.run_command, self.root, env={"NIRI_SOCKET": "fixture"})
        self.assertEqual(result['status'], 'resolved')
        self.assertIsNone(result['target']['ddc'])
        self.assertEqual(result['sources']['ddc'], 'unavailable')
        self.niri = ('timeout', '')
        attach(self.root)
        result = P.probe(self.run_command, self.root, env={"NIRI_SOCKET": "fixture"})
        self.assertEqual(result['target']['serial'], SERIAL)
        self.assertIsNone(result['target']['niri'])
        self.assertEqual(result['sources']['niri'], 'timeout')
        self.detect = ('ok', detected())
        self.caps = ('error', '')
        result = P.probe(self.run_command, self.root, env={"NIRI_SOCKET": "fixture"})
        self.assertEqual(result['sources']['ddc'], 'partial')
        self.assertEqual(next(f for f in result['target']['ddc']['features'] if f['code']=='10')['current'], 50)

    def test_malformed_and_unsupported(self):
        self.niri = ('ok', 'bad json')
        self.detect = ('ok', detected('DP-1', 5, 'OTHER', 'Other'))
        attach(self.root, raw=b'not an EDID')
        self.assertEqual(P.probe(self.run_command, self.root, env={"NIRI_SOCKET": "fixture"})['status'], 'missing')
        self.assertIsNone(P.parse_edid(edid()[:-1]+b'\x00'))
        self.assertEqual(P.parse_vcp('VCP 10 C 999 100\nVCP 12 C 0 0\nVCP FF C 4 5'), {})
        self.assertEqual(P.parse_capabilities('vcp(10 14(01 05) 60(0f 11))')['14'], ['01','05'])
        malformed = native()
        malformed['modes'].insert(0, {'width': 0})
        malformed['current_mode'] = 1
        self.assertEqual(P.parse_niri({'DP-3': malformed})[0]['currentMode'], '2560x720@60266')

    def test_portable_display_adapters(self):
        attach(self.root)
        wlr = """DP-3 "Fixture"
  Make: Fixture manufacturer
  Model: XENEON EDGE
  Serial: FIXTURE-EDGE
  Physical size: 360x110 mm
  Enabled: yes
  Modes:
    2560x720 px, 60.266000 Hz (preferred, current)
    1920x1080 px, 59.939000 Hz
  Position: 0,1800
  Transform: normal
  Scale: 1.000000
  Adaptive Sync: disabled
"""
        hypr = json.dumps([{"name":"DP-3","model":"XENEON EDGE","serial":SERIAL,
                            "make":"Fixture","physicalWidth":360,"physicalHeight":110,
                            "width":2560,"height":720,"refreshRate":60.266,"x":0,"y":1800,
                            "scale":1,"transform":0,"vrr":False,
                            "availableModes":["2560x720@60.27Hz","1920x1080@59.94Hz"]}])
        kde = json.dumps({"outputs":[{"name":"DP-3","connected":True,"enabled":True,
                             "currentModeId":"1","preferredModes":["1"],"scale":1,
                             "rotation":1,"pos":{"x":0,"y":1800},"sizeMM":{"width":360,"height":110},
                             "modes":[{"id":"1","size":{"width":2560,"height":720},"refreshRate":60.266}]}]})
        xrandr = """Screen 0: minimum 8 x 8, current 2560 x 2520, maximum 32767 x 32767
DP-3 connected 2560x720+0+1800 (normal left inverted right x axis y axis) 360mm x 110mm
   2560x720     60.27*+
   1920x1080    59.94
DP-1 disconnected (normal left inverted right x axis y axis)
"""
        for env, cmd, raw, backend, rate in [
            ({"WAYLAND_DISPLAY":"fixture","XDG_CURRENT_DESKTOP":"sway"}, ["wlr-randr"], wlr, "wlr-randr", 60266),
            ({"HYPRLAND_INSTANCE_SIGNATURE":"fixture"}, ["hyprctl","-j","monitors"], hypr, "Hyprland", 60266),
            ({"XDG_SESSION_TYPE":"wayland","XDG_CURRENT_DESKTOP":"KDE"}, ["kscreen-doctor","-j"], kde, "KScreen", 60266),
            ({"XDG_SESSION_TYPE":"x11","DISPLAY":":0"}, ["xrandr","--query"], xrandr, "XRandR", 60270),
        ]:
            with self.subTest(backend=backend):
                self.calls.clear()
                def run(args, timeout):
                    if args == cmd:
                        self.calls.append(args)
                        self.assertEqual(timeout, 6)
                        return 'ok', raw
                    return self.run_command(args, timeout)
                result = P.probe(run, self.root, env=env)
                self.assertEqual(result['status'], 'resolved')
                self.assertEqual(result['displayBackend'], backend)
                self.assertEqual(result['sources']['display'], 'ok')
                self.assertIsNone(result['target']['niri'])
                display = result['target']['display']
                self.assertEqual(display['backend'], backend)
                self.assertEqual(display['currentMode'], f'2560x720@{rate}')
                self.assertEqual(display['position'], [0,1800])
                self.assertEqual(result['target']['serial'], SERIAL)
                self.assertEqual(len(self.calls), 4)
                self.assertFalse(any(c[0] == 'niri' for c in self.calls))

    def test_no_compositor_and_qt_hint(self):
        attach(self.root)
        (self.root/'card1-DP-3'/'modes').write_text('2560x720\n1920x1080\n2560x720\n')
        result = P.probe(self.run_command, self.root, env={"XDG_CURRENT_DESKTOP":"GNOME","WAYLAND_DISPLAY":"fixture"})
        self.assertEqual(result['status'], 'resolved')
        self.assertEqual(result['sources']['display'], 'unsupported')
        self.assertIsNone(result['target']['display'])
        self.assertEqual(result['target']['edid']['drmModes'], ['2560x720','1920x1080'])
        self.assertFalse(any(c[0] == 'niri' for c in self.calls))
        self.calls.clear()
        # Qt can identify an output when neither DRM EDID nor DDC is available.
        def run(args, timeout):
            if args == ['xrandr','--query']:
                return 'ok', 'DP-7 connected 2560x720+0+0\n   2560x720  60.27*+\n'
            self.assertEqual(args, ['ddcutil','detect'])
            return 'unavailable',''
        with tempfile.TemporaryDirectory() as empty:
            result = P.probe(run, Path(empty), env={"XDG_SESSION_TYPE":"x11"}, qt_edge='DP-7')
            self.assertEqual(result['target']['display']['currentMode'], '2560x720@60270')
            self.assertEqual(result['target']['model'], 'XENEON EDGE')
            self.assertEqual(P.probe(run, Path(empty), env={"XDG_SESSION_TYPE":"x11"})['status'], 'missing')

    def test_optional_tool_failure_still_reads_edid_and_ddc(self):
        attach(self.root)
        def run(args, timeout):
            if args == ['wlr-randr']:
                return 'unavailable',''
            return self.run_command(args, timeout)
        result = P.probe(run, self.root, env={"WAYLAND_DISPLAY":"fixture"})
        self.assertEqual(result['status'], 'resolved')
        self.assertEqual(result['sources']['display'], 'unavailable')
        self.assertEqual(result['target']['ddc']['bus'], 8)
        self.assertIsNone(result['target']['display'])

    def test_ddc_detect_fallback_without_native_or_edid(self):
        self.niri = ('unavailable', '')
        result = P.probe(self.run_command, self.root, env={"NIRI_SOCKET": "fixture"})
        self.assertEqual(result['status'], 'resolved')
        self.assertEqual(result['target']['serial'], SERIAL)
        self.assertIsNone(result['target']['edid'])
        self.assertEqual(result['target']['ddc']['vcpVersion'], '2.2')


if __name__ == '__main__':
    unittest.main()
