"""Optional M04 check with real Quickshell FileView, no Deck or account."""
import json
import os
from pathlib import Path
import runpy
import subprocess
import tempfile

qa = runpy.run_path(str(Path(__file__).with_name('test-qml.py')))
ROOT = qa['ROOT']


def main():
    if qa['missing']('M04', ['quickshell']):
        return 77
    if os.geteuid() == 0:
        print('SKIP M04: Quickshell et utilisateur non-root requis')
        return 77
    with tempfile.TemporaryDirectory(prefix='edge-m04-') as tmp:
        env = qa['isolated_env'](Path(tmp))
        file = Path(env['EDGE_STUDIO_CONFIG']) / 'dashboard.json'
        fixture = ROOT / 'tests/fixtures/dashboard-m04.json'
        file.write_bytes(fixture.read_bytes())
        original = json.loads(file.read_bytes())
        env.update(QT_QPA_PLATFORM='offscreen', EDGE_M04_FILE=str(file))
        # Quickshell confines relative imports to the entry file's directory.
        for phase in ('write', 'reload'):
            env['EDGE_M04_PHASE'] = phase
            try:
                result = qa['probe']([qa['tool']('quickshell'), '-p',
                                      str(ROOT / 'store-m04.qml')], env)
            except subprocess.TimeoutExpired:
                print('TIMEOUT M04', phase)
                return 1
            if result.returncode or 'M04_STORE_OK' not in result.stdout or qa['FATAL'].search(result.stdout):
                print('FAIL M04', phase, result.stdout)
                return 1
            saved = json.loads(file.read_bytes())
            a, b, c = saved['widgets']
            if (a['pluginSettings']['values']['density'] != 4 or
                    b['pluginSettings'] != {'version': 1, 'values': {'density': 1}} or
                    c['pluginSettings'] != original['widgets'][2]['pluginSettings'] or
                    saved['futureRoot'] != original['futureRoot'] or
                    json.loads(a['favoritePrefs']).get('futurePref') is not True):
                print('FAIL M04: contenu disque', phase)
                return 1
        print('PASS M04: FileView, deux instances, disque et relance')
        return 0


if __name__ == '__main__':
    raise SystemExit(main())
