"""Native singleton, M03 Loader, startup/manual scans and passive Lab.

All Python workers in the isolated Quickshell process are intercepted by a
strict double: no physical scan, compositor command or DDC/CI write.
"""
import os
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile

qa = runpy.run_path(str(Path(__file__).with_name('test-qml.py')))


def main():
    if qa['missing']('Devices runtime', ['quickshell']):
        return 77
    if os.geteuid() == 0:
        print('SKIP Devices runtime: utilisateur non-root requis')
        return 77
    with tempfile.TemporaryDirectory(prefix='edge-devices-runtime-') as tmp:
        base = Path(tmp)
        bin_dir = base / 'bin'
        bin_dir.mkdir()
        log = base / 'worker.log'
        # Exact argument shape and path, never dispatch to the real worker.
        double = bin_dir / 'python3'
        double.write_text(f'#!{sys.executable}\n' + f'''
import json
from pathlib import Path
import sys
args = sys.argv[1:]
with Path({str(log)!r}).open('a') as out:
    out.write(json.dumps(args) + '\\n')
if (len(args) != 6 or args[:3] != ['-B', {str(qa['ROOT'] / 'plugins/devices/device_probe.py')!r}, '--request']
        or not args[3].isdigit() or args[4] != '--qt-edge'):
    sys.exit(1)
print(json.dumps(dict(schema=1, request=int(args[3]), status='missing', sources={{}})))
''', encoding='utf-8')
        double.chmod(0o700)

        for lab in (True, False):
            log.unlink(missing_ok=True)
            env = qa['isolated_env'](base / ('lab' if lab else 'active'))
            env.update(QT_QPA_PLATFORM='offscreen', EDGE_DEVICES_RUNTIME_TEST='1',
                       PATH=str(bin_dir) + os.pathsep + env['PATH'])
            if lab:
                env['EDGE_LAB'] = '1'
            label = 'Lab' if lab else 'startup et scan manuel'
            try:
                result = qa['probe']([qa['tool']('quickshell'), '-p',
                                      str(qa['ROOT'] / 'devices-runtime-check.qml')], env)
            except subprocess.TimeoutExpired:
                print('TIMEOUT Devices runtime:', label)
                return 1
            calls = log.read_text().splitlines() if log.exists() else []
            if (result.returncode or 'DEVICES_RUNTIME_CHECK_OK' not in result.stdout
                    or 'DEVICES_RUNTIME_CHECK_FAILED' in result.stdout
                    or 'Unable to assign' in result.stdout or qa['FATAL'].search(result.stdout)
                    or len(calls) != (0 if lab else 2)):
                print('FAIL Devices runtime:', label, 'worker calls:', len(calls), result.stdout)
                return 1
            print('PASS Devices runtime:', label, '(singleton partagé, Loader réel)')
        return 0


if __name__ == '__main__':
    raise SystemExit(main())
