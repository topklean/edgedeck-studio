"""Runner regressions: simulated commands, not real Qt/Wayland validation."""
import contextlib
import importlib.util
import io
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import Mock, patch

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('qml_validation', ROOT / 'scripts/test-qml.py')
qa = importlib.util.module_from_spec(spec)
spec.loader.exec_module(qa)


class QmlValidationTests(unittest.TestCase):
    def setUp(self):
        # Fake PASS/FAIL/SKIP diagnostics belong to unit tests, not the real QA log.
        output = contextlib.redirect_stdout(io.StringIO())
        output.__enter__()
        self.addCleanup(output.__exit__, None, None, None)

    def test_isolation(self):
        polluted = {'PATH':'/usr/bin', 'HOME':'/real/home', 'EDGE_STUDIO_CONFIG':'/real/config',
                    'EDGE_OUTPUT':'DP-3', 'WAYLAND_DISPLAY':'wayland-real', 'DBUS_SESSION_BUS_ADDRESS':'real',
                    'PIPEWIRE_RUNTIME_DIR':'/real/run', 'PULSE_SERVER':'real', 'TWITCH_TOKEN':'fake-secret',
                    'QT_PLUGIN_PATH':'/real/plugins', 'XDG_RUNTIME_DIR':'/real/run'}
        with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, polluted, clear=True):
            env = qa.isolated_env(Path(tmp))
            for k in ('HOME','EDGE_STUDIO_CONFIG','PIPEWIRE_RUNTIME_DIR','XDG_RUNTIME_DIR','XDG_CONFIG_HOME'):
                self.assertTrue(Path(env[k]).is_relative_to(tmp))
                self.assertTrue(Path(env[k]).is_dir())
            self.assertEqual(Path(env['XDG_RUNTIME_DIR']).stat().st_mode & 0o777, 0o700)
            for key in ('TWITCH_TOKEN','WAYLAND_DISPLAY','EDGE_OUTPUT','QT_PLUGIN_PATH'):
                self.assertNotIn(key, env)
            self.assertNotEqual(env['DBUS_SESSION_BUS_ADDRESS'], 'real')
            self.assertNotEqual(env['PULSE_SERVER'], 'real')

    def test_missing_is_not_success(self):
        with patch.object(qa,'tool', return_value=None), contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(qa.main(['all']), 77)

    def test_aggregate(self):
        self.assertEqual(qa.aggregate([0,0]), 0)
        self.assertEqual(qa.aggregate([0,77]), 77)
        self.assertEqual(qa.aggregate([77,1]), 1)

    def fake_probe(self, args):
        output = 'qmllint 6.12.1' if args[-1] == '--version' else '--ignore-settings'
        return subprocess.CompletedProcess(args, 0, stdout=output)

    def test_qt6_path_priority(self):
        with tempfile.TemporaryDirectory() as tmp:
            qt6 = Path(tmp) / 'qmllint'
            qt6.touch(mode=0o755)
            with patch.object(qa, 'QT_DIRS', (Path(tmp),)), patch.object(qa.shutil, 'which', return_value='/usr/bin/qmllint'):
                self.assertEqual(qa.tool('qmllint'), str(qt6))

    def test_lint_refuses_qt5(self):
        with patch.object(qa, 'tool', return_value='/fake/qmllint'), patch.object(qa, 'probe', return_value=subprocess.CompletedProcess([], 0, stdout='qmllint 1.0')), patch.object(qa, 'command') as run:
            self.assertEqual(qa.lint([]), 77)
            run.assert_not_called()

    def test_lint_without_optional_flag(self):
        outputs = [subprocess.CompletedProcess([], 0, stdout='qmllint 6.5.0'), subprocess.CompletedProcess([], 0, stdout='--help')]
        with patch.object(qa, 'tool', return_value='/fake/qmllint'), patch.object(qa, 'probe', side_effect=outputs), patch.object(qa, 'command', return_value=0) as run:
            self.assertEqual(qa.lint([]), 0)
            self.assertNotIn('--ignore-settings', run.call_args.args[0])

    def test_lint_includes_actual_sources_and_import_path(self):
        with patch.object(qa,'tool',return_value='/fake/qmllint'), patch.object(qa,'probe',side_effect=self.fake_probe), patch.object(qa,'command',return_value=0) as run:
            self.assertEqual(qa.lint(['/tmp/qml-imports']),0)
            args = run.call_args.args[0]
            self.assertIn('shell.qml',args)
            self.assertIn('studio/AccountSettings.qml',args)
            self.assertIn('tests/qml/tst_AccountSettings.qml',args)
            self.assertIn('/tmp/qml-imports',args)
            self.assertIn('--ignore-settings',args)

    def test_lint_error_fails(self):
        with patch.object(qa,'tool',return_value='/fake/qmllint'), patch.object(qa,'probe',side_effect=self.fake_probe), patch.object(qa,'command',return_value=1):
            self.assertEqual(qa.lint([]),1)

    def test_component_runner_offscreen(self):
        with patch.object(qa,'tool',return_value='/fake/qmltestrunner'), patch.object(qa.subprocess,'run',return_value=subprocess.CompletedProcess([],1,stdout='QtTest library 6.12.1')) as run:
            self.assertEqual(qa.components(),1)
            args = run.call_args.args[0]
            env = run.call_args.kwargs['env']
            self.assertEqual(env['QT_QPA_PLATFORM'],'offscreen')
            self.assertIn(str(ROOT / 'tests/qml'),args)

    def test_components_requires_qt6(self):
        for output, code in [('QtTest library 5.15.19',77), ('QtTest library 6.12.1',0), ('unidentified',1)]:
            def fake_run(args, **kwargs):
                fixture = Path(kwargs['env']['HOME']) / 'prefs # % é' / 'studio.ini'
                self.assertEqual(fixture.read_text(encoding='utf-8'), '[Studio]\nzoomPercent=145\nzoomWheelModifier=shift\n')
                fixture.write_text('[Studio]\nzoomPercent=175\nzoomWheelModifier=alt\n', encoding='utf-8')
                return subprocess.CompletedProcess(args, 0, stdout=output)
            with self.subTest(output=output), patch.object(qa,'tool',return_value='/fake/qmltestrunner'), patch.object(qa.subprocess,'run',side_effect=fake_run):
                self.assertEqual(qa.components(), code)

    def test_components_requires_persisted_studio_ini(self):
        # A runner that claims success without writing the fixture must not pass.
        with patch.object(qa,'tool',return_value='/fake/qmltestrunner'), patch.object(qa.subprocess,'run',return_value=subprocess.CompletedProcess([],0,stdout='QtTest library 6.12.1')):
            self.assertEqual(qa.components(), 1)

    def test_components_qtchooser_missing_target_only(self):
        missing = "qmltestrunner: could not exec '/usr/lib/qt5/bin/qmltestrunner': No such file or directory\n"
        with tempfile.TemporaryDirectory() as tmp:
            chooser = Path(tmp) / 'qtchooser'
            chooser.touch(mode=0o755)
            launcher = Path(tmp) / 'qmltestrunner'
            launcher.symlink_to(chooser)
            for path, output, expected in (
                (launcher, missing, 77),
                (launcher, missing.replace('No such file or directory', 'Permission denied'), 1),
                (launcher, 'QtTest library 6.12.1\nFAIL!\n' + missing, 1),
                (Path(tmp) / 'other-runner', missing, 1),
            ):
                with self.subTest(path=path, output=output), patch.object(qa, 'tool', return_value=str(path)), patch.object(qa.subprocess, 'run', return_value=subprocess.CompletedProcess([], 1, stdout=output)):
                    self.assertEqual(qa.components(), expected)

    def test_release_gate_continues_after_offline_skip_or_failure(self):
        # Tiny fixture: no Qt or Node required. Do not recurse into the real suite.
        for offline, runtime, expected in [(77,0,77), (1,77,1), (77,1,1), (0,0,0)]:
            with self.subTest(offline=offline, runtime=runtime), tempfile.TemporaryDirectory() as tmp:
                root = Path(tmp)
                scripts = root / 'scripts'; scripts.mkdir()
                (root / 'VERSION').write_text('fixture')
                (scripts / 'test-release.sh').write_bytes((ROOT / 'scripts/test-release.sh').read_bytes())
                offline_script = scripts / 'test.sh'
                offline_script.write_text(f'#!/bin/bash\necho offline-fixture\nexit {offline}\n')
                offline_script.chmod(0o700)
                (scripts / 'test-qml.py').write_text(f'print("runtime-fixture")\nraise SystemExit({runtime})\n')
                result = subprocess.run(['bash', str(scripts / 'test-release.sh')], cwd=tmp, capture_output=True, text=True, timeout=10)
                self.assertEqual(result.returncode, expected, result.stdout + result.stderr)
                self.assertIn('runtime-fixture', result.stdout)
                self.assertIn('Bilan QA', result.stdout)

    def test_fatal_diagnostics(self):
        for line in ['ERROR: Failed to load configuration','Invalid property assignment: "implicitWidth" is a read-only property',
                     'Type StudioWindow unavailable','Non-existent attached object','ReferenceError: panel is not defined','TypeError: Cannot read property']:
            self.assertIsNotNone(qa.FATAL.search(line))
        self.assertIsNone(qa.FATAL.search('EdgeDeck: hôte tray indisponible'))

    def test_routed_audio_output_imports_lifecycle_type(self):
        # Static guard for the v0.5.17 startup regression, also run without Node.
        # The real instantiation/lifecycle test is tst_AudioRouting.qml.
        source = (ROOT / 'modules/audio/RoutedAudioOutput.qml').read_text(encoding='utf-8')
        self.assertRegex(source, r'(?m)^import QtQml(?:[ \t]+[0-9.]+)?[ \t]*$')
        self.assertIn('Component.onCompleted:', source)
        self.assertIn('Component.onDestruction:', source)

    def test_early_process_exit(self):
        class Exited:
            def poll(self): return 1
        with self.assertRaisesRegex(RuntimeError,'processus termine'):
            qa.wait_for(lambda: True,[Exited()],1,'IPC')

    def test_timeout_not_success(self):
        with self.assertRaisesRegex(RuntimeError,'delai depasse'):
            qa.wait_for(lambda: False,[],0,'IPC')
        with patch.object(qa,'lint',side_effect=subprocess.TimeoutExpired('qmllint',1)), contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(qa.main(['lint']),1)

    def test_root_smoke_refused(self):
        with patch.object(qa,'tool',return_value='/fake/tool'), patch.object(qa.os,'geteuid',return_value=0), contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(qa.smoke(),77)


class StoreConfigTests(unittest.TestCase):
    def test_quickshell_root_contains_store(self):
        spec = importlib.util.spec_from_file_location('store_validation', ROOT / 'scripts/test-store.py')
        runner = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(runner)
        probe = Mock(side_effect=RuntimeError('stop before launch'))
        with patch.object(runner.os, 'geteuid', return_value=1000), \
                patch.dict(runner.qa, missing=lambda *args: False, tool=lambda name: name, probe=probe):
            with self.assertRaisesRegex(RuntimeError, 'stop before launch'):
                runner.main()
        args, env = probe.call_args.args
        self.assertEqual(args[:2], ['quickshell', '-p'])
        entry = Path(args[2]).resolve(strict=True)
        self.assertEqual(entry.parent, ROOT)
        self.assertIn('import "core" as Core', entry.read_text())
        self.assertIn('Core.DashboardStore {', entry.read_text())
        self.assertNotEqual(entry, ROOT / 'shell.qml')
        self.assertEqual(Path(env['EDGE_M04_FILE']).parent, Path(env['EDGE_STUDIO_CONFIG']))


if __name__ == '__main__':
    unittest.main()
