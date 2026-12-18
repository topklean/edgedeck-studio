"""Exercise the actual commands on private extensions, never the working tree."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from core.plugin_registry import ROOT, discover


class PluginCommands(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.plugins = self.root / 'plugins'
        self.plugins.mkdir()
        for name in ('core/plugin_registry.py', 'core/LayoutCatalog.js', 'scripts/create-plugin',
                     'scripts/dev-plugin', 'scripts/test-plugin', 'scripts/lab.py', 'scripts/test-qml.py'):
            target = self.root / name
            target.parent.mkdir(exist_ok=True)
            shutil.copy(ROOT / name, target)
        shutil.copytree(ROOT / 'scripts/templates', self.root / 'scripts/templates')
        # Keep real Quickshell out of PATH even on a developer workstation.
        self.env = dict(os.environ, PATH=str(self.root))
        for tool in ('python3', 'bash', 'dirname'):
            (self.root / tool).symlink_to(shutil.which(tool))

    def command(self, name, *args, code=0):
        result = subprocess.run([self.root / 'scripts' / name, *args], cwd=self.plugins,
                                env=self.env, capture_output=True, text=True, timeout=10)
        self.assertEqual(result.returncode, code, result.stdout + result.stderr)
        return result.stdout + result.stderr

    def test_create_and_select(self):
        self.command('create-plugin', 'widget', 'meter')
        self.command('create-plugin', 'tab', 'panel')
        self.assertEqual(discover(self.plugins)['errors'], {})
        self.command('test-plugin', 'meter', '--static')
        self.command('test-plugin', 'panel', '--static')
        self.command('dev-plugin', 'preview', 'meter', '--theme', '7', code=77)
        self.command('dev-plugin', 'tab', 'panel', code=77)
        self.command('dev-plugin', 'widget', 'panel', code=1)
        self.command('test-plugin', 'meter', code=77)
        (self.plugins / 'meter/Widget.qml').unlink()
        self.assertIn('missing-view', self.command('test-plugin', 'meter', '--static', code=1))
        self.command('test-plugin', 'panel', '--static')

    def test_no_overwrite_or_escape(self):
        for key in ('../escape', 'Upper', 'a' * 65, 'cpu'):
            self.command('create-plugin', 'widget', key, code=1)
        self.command('create-plugin', 'tab', 'accounts', code=1)
        self.assertFalse((self.root / 'escape').exists())
        self.assertEqual(list(self.plugins.iterdir()), [])
        self.command('create-plugin', 'tab', 'panel')
        view = self.plugins / 'panel/StudioPage.qml'
        view.write_text('keep')
        self.command('create-plugin', 'widget', 'panel', code=1)
        self.assertEqual(view.read_text(), 'keep')
        self.plugins.rename(self.root / 'other')
        self.plugins.symlink_to(self.root / 'other')
        self.command('create-plugin', 'widget', 'escape', code=1)
        self.assertFalse((self.plugins / 'escape').exists())

    def test_collision_and_reproducibility(self):
        self.command('create-plugin', 'widget', 'meter')
        folder = self.plugins / 'meter'
        original = {p.name: p.read_bytes() for p in folder.iterdir()}
        folder.rename(self.root / 'saved')
        self.command('create-plugin', 'widget', 'meter')
        self.assertEqual(original, {p.name: p.read_bytes() for p in folder.iterdir()})
        path = folder / 'plugin.json'
        data = json.loads(path.read_text())
        data['widgets'][0]['kind'] = 'occupied'
        path.write_text(json.dumps(data))
        self.command('create-plugin', 'widget', 'occupied', code=1)
        self.assertFalse((self.plugins / 'occupied').exists())
        self.command('test-plugin', 'meter', '--static')

    def test_unavailable_service_takes_priority_over_missing_runner(self):
        self.command('create-plugin', 'widget', 'meter')
        path = self.plugins / 'meter/plugin.json'
        data = json.loads(path.read_text())
        data['services'] = ['metrics']
        data['studioTabs'] = [dict(id='details', title='Details', order=1, view='Widget.qml')]
        path.write_text(json.dumps(data))
        self.command('test-plugin', 'meter', '--static')
        log = self.command('test-plugin', 'meter', code=1)
        self.assertIn('SKIP Lab', log)
        self.assertIn('FAIL Lab', log)

    def test_each_declared_view_and_failure_priority(self):
        self.command('create-plugin', 'widget', 'meter')
        path = self.plugins / 'meter/plugin.json'
        data = json.loads(path.read_text())
        data['widgets'][0]['kind'] = 'reading'
        data['studioTabs'] = [dict(id='details', title='Details', order=1, view='Widget.qml')]
        path.write_text(json.dumps(data))
        fake = self.root / 'quickshell'
        fake.write_text("""#!/usr/bin/env python3
import json, os, sys
config = json.loads(os.environ['EDGE_LAB'])
if config['mode'] == 'preview':
    sys.exit(1)
print('EDGE_LAB_READY')
""")
        fake.chmod(0o700)
        log = self.command('test-plugin', 'meter', code=1)
        self.assertIn('montage widget reading', log)
        self.assertIn('FAIL Lab', log)
        self.assertIn('montage tab details', log)
        self.assertNotIn('montage', self.command('test-plugin', 'meter', '--static'))
