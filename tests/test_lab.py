"""Offline Lab launcher checks. Never start a shell or open a session."""
import contextlib
import io
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from scripts import lab


class LabTests(unittest.TestCase):
    def test_selection(self):
        for mode, key, owner, width in [('widget','demo_meter','demo',120),
                                        ('preview','demo_meter','demo',120),
                                        ('tab','sample','panel',900)]:
            config = lab.select(lab.ROOT / 'tests/fixtures', mode, key)
            self.assertEqual(config['width'], width)
            plugin, = config['registry']['plugins']
            self.assertEqual(plugin['id'], owner)
            self.assertEqual(plugin['services'], [] if mode == 'tab' else ['metrics'])
            self.assertEqual(len(plugin['widgets']) + len(plugin['studioTabs']), 1)

    def test_rejections_before_launch(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            folder = root / 'plugins/demo'
            folder.mkdir(parents=True)
            data = json.loads((lab.ROOT / 'tests/fixtures/plugins/demo/plugin.json').read_text())
            (folder / 'View.qml').write_text('never execute')
            for services, view, mode in [(['audio'],'View.qml','widget'),
                                         ([], '../View.qml','widget'), ([], 'View.qml','preview')]:
                data['services'] = services
                data['widgets'][0]['view'] = view
                data['widgets'][0].pop('preview', None)
                (folder / 'plugin.json').write_text(json.dumps(data))
                with self.assertRaises(ValueError):
                    lab.select(root, mode, 'demo_meter')
            data['services'] = ['metrics']
            data['studioTabs'] = [dict(id='sample', title='Sample', order=1, view='View.qml')]
            (folder / 'plugin.json').write_text(json.dumps(data))
            with self.assertRaises(ValueError):
                lab.select(root, 'tab', 'sample')

    def test_isolation_and_exit(self):
        args = ['widget','demo_meter','--fixtures','--theme','7']
        with patch.object(os, 'geteuid', return_value=1000), patch.dict(
                os.environ, {'EDGE_OUTPUT':'private','TWITCH_TOKEN':'private','WAYLAND_DISPLAY':'private'}), \
                patch.dict(lab.qa, missing=lambda *a: False, tool=lambda name:name), \
                patch.object(subprocess, 'run') as run, contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(lab.main(['widget','../View.qml','--fixtures']), 1)
            run.assert_not_called()
            for code, log, expected in [(0,'EDGE_LAB_READY',0), (1,'EDGE_LAB_READY',1),
                                        (0,'',1), (0,'EDGE_LAB_READY TypeError:',1),
                                        (0,'EDGE_LAB_READY EDGE_LAB_LOAD_FAILED',1)]:
                run.return_value = subprocess.CompletedProcess([],code,log)
                self.assertEqual(lab.main(args), expected)
            self.assertEqual(run.call_args.args[0], ['quickshell','-p',str(lab.ROOT / 'lab.qml')])
            env = run.call_args.kwargs['env']
            self.assertEqual(env['QT_QPA_PLATFORM'], 'offscreen')
            self.assertEqual(json.loads(env['EDGE_LAB'])['theme'], 7)
            self.assertFalse(Path(env['HOME']).exists())
            for key in ('TWITCH_TOKEN','EDGE_OUTPUT','WAYLAND_DISPLAY'):
                self.assertNotIn(key, env)
            run.side_effect = subprocess.TimeoutExpired('quickshell',15)
            self.assertEqual(lab.main(args),1)

    def test_explicit_window(self):
        args = ['tab', 'sample', '--fixtures', '--show']
        with tempfile.TemporaryDirectory() as tmp, patch.object(Path, "is_socket", autospec=True) as probe, \
                patch.dict(os.environ, {'XDG_RUNTIME_DIR':tmp, 'WAYLAND_DISPLAY':'test'}), \
                patch.object(os, 'geteuid', return_value=1000), \
                patch.dict(lab.qa, missing=lambda *a: False, tool=lambda name:name), \
                patch.object(subprocess, 'run') as run, contextlib.redirect_stdout(io.StringIO()):
            probe.return_value = False
            self.assertEqual(lab.main(args), 77)
            probe.assert_called_once_with(Path(tmp) / 'test')
            run.assert_not_called()
            probe.return_value = True
            run.return_value = subprocess.CompletedProcess([], 0, 'EDGE_LAB_READY')
            self.assertEqual(lab.main(args), 0)
            env = run.call_args.kwargs['env']
            self.assertEqual(env['WAYLAND_DISPLAY'], str(Path(tmp) / 'test'))
            self.assertNotEqual(env['XDG_RUNTIME_DIR'], tmp)
            self.assertEqual(env['QT_QPA_PLATFORM'], 'wayland')

    def test_root_and_missing_tool(self):
        args = ['tab','sample','--fixtures']
        with patch.object(subprocess,'run') as run, contextlib.redirect_stdout(io.StringIO()):
            for uid in (0,1000):
                with patch.object(os,'geteuid',return_value=uid), patch.dict(lab.qa,missing=lambda *a: True):
                    self.assertEqual(lab.main(args),77)
            run.assert_not_called()
