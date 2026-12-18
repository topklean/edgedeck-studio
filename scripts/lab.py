"""Mount one trusted M01 contribution with isolated settings and simulated data."""
import argparse
import json
import os
from pathlib import Path
import runpy
import subprocess
import tempfile

qa = runpy.run_path(str(Path(__file__).with_name('test-qml.py')))
ROOT = qa['ROOT']
discover = runpy.run_path(str(ROOT / 'core/plugin_registry.py'))['discover']


def select(root, mode, key):
    registry = discover(root / 'plugins')
    tab = mode == 'tab'
    for plugin in registry['plugins']:
        for entry in plugin['studioTabs' if tab else 'widgets']:
            if entry['id' if tab else 'kind'] != key:
                continue
            if mode == 'preview' and 'preview' not in entry:
                raise ValueError('aperçu non déclaré')
            allowed = set() if tab else {'metrics', 'stream'}
            if set(plugin['services']) - allowed:
                raise ValueError('service non pris en charge par cet hôte')
            # Only the selected declaration crosses the process boundary.
            item = dict(apiVersion=1, id=plugin['id'], services=plugin['services'],
                        widgets=[] if tab else [entry], studioTabs=[entry] if tab else [])
            return dict(mode=mode, key=key, registry=dict(apiVersion=1, plugins=[item]),
                        width=900 if tab else entry['w'] * 20,
                        height=600 if tab else entry['h'] * 20)
    raise ValueError('contribution absente ou rejetée par le registre')


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=['widget', 'preview', 'tab'])
    parser.add_argument('key', help='kind du widget ou ID de l’onglet')
    parser.add_argument('--fixtures', action='store_true', help='utiliser tests/fixtures/plugins')
    parser.add_argument('--show', action='store_true', help='ouvrir une fenêtre Wayland')
    parser.add_argument('--theme', type=int, choices=range(8), help='index du thème Deck')
    args = parser.parse_args(argv)
    try:
        config = select(ROOT / 'tests/fixtures' if args.fixtures else ROOT, args.mode, args.key)
    except (ValueError, OSError):
        print('FAIL Lab : contribution indisponible, vérifier le registre, la vue et les services')
        return 1
    config.update(fixtures=args.fixtures, show=args.show, theme=args.theme)
    if os.geteuid() == 0:
        print('SKIP Lab : utilisateur non-root requis')
        return 77
    if qa['missing']('Lab', ['quickshell']):
        return 77
    with tempfile.TemporaryDirectory(prefix='edge-lab-') as tmp:
        env = qa['isolated_env'](Path(tmp))
        env.update(QT_QPA_PLATFORM='offscreen', EDGE_LAB=json.dumps(config))
        if args.show:
            display = os.environ.get('WAYLAND_DISPLAY')
            runtime = os.environ.get('XDG_RUNTIME_DIR')
            if not display or not runtime or not (Path(runtime) / display).is_socket():
                print('SKIP Lab : socket Wayland indisponible')
                return 77
            env.update(QT_QPA_PLATFORM='wayland', WAYLAND_DISPLAY=str(Path(runtime) / display))
        cmd = [qa['tool']('quickshell'), '-p', str(ROOT / 'lab.qml')]
        try:
            result = subprocess.run(cmd, cwd=ROOT, env=env, timeout=None if args.show else 15,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                    text=True, errors='replace')
        except subprocess.TimeoutExpired:
            print('TIMEOUT Lab')
            return 1
        if (result.returncode or 'EDGE_LAB_READY' not in result.stdout or
                'EDGE_LAB_LOAD_FAILED' in result.stdout or qa['FATAL'].search(result.stdout)):
            print('FAIL Lab : chargement Qt', result.stdout)
            return 1
        print('PASS Lab : montage', args.mode, args.key)
        return 0


if __name__ == '__main__':
    raise SystemExit(main())
