"""Real Quickshell import/Loader regression; Lab passive, no hardware access."""
import os
from pathlib import Path
import runpy
import subprocess
import tempfile

qa = runpy.run_path(str(Path(__file__).with_name('test-qml.py')))


def main():
    if qa['missing']('Devices runtime', ['quickshell']):
        return 77
    if os.geteuid() == 0:
        print('SKIP Devices runtime: utilisateur non-root requis')
        return 77
    with tempfile.TemporaryDirectory(prefix='edge-devices-runtime-') as tmp:
        env = qa['isolated_env'](Path(tmp))
        env.update(QT_QPA_PLATFORM='offscreen', EDGE_LAB='1')
        try:
            result = qa['probe']([qa['tool']('quickshell'), '-p',
                                  str(qa['ROOT'] / 'devices-runtime-check.qml')], env)
        except subprocess.TimeoutExpired:
            print('TIMEOUT Devices runtime')
            return 1
        if (result.returncode or 'DEVICES_RUNTIME_CHECK_OK' not in result.stdout
                or 'DEVICES_RUNTIME_CHECK_FAILED' in result.stdout
                or 'Unable to assign' in result.stdout or qa['FATAL'].search(result.stdout)):
            print('FAIL Devices runtime', result.stdout)
            return 1
        print('PASS Devices runtime: singleton partagé, Loader réel, Lab passif')
        return 0


if __name__ == '__main__':
    raise SystemExit(main())
