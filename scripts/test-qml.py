#!/usr/bin/env python3
"""Opt-in real Qt/Quickshell validation. No runtime application changes."""
import argparse
import configparser
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
PASS, FAIL, SKIP = 0, 1, 77
QT_DIRS = (Path('/usr/lib/qt6/bin'), Path('/usr/lib/qt6'), Path('/usr/lib64/qt6/bin'), Path('/usr/lib/qt6/libexec'))
FATAL = re.compile(r'Failed to load configuration|Invalid property assignment|\b(?:ReferenceError|TypeError|SyntaxError):|\bType [\w.]+ unavailable|Cannot assign to non-existent property|Non-existent attached object|configuration invalide; sauvegarde automatique suspendue', re.I)


def tool(name):
    if name not in ('qmllint', 'qmltestrunner'):
        return shutil.which(name)
    # Prefer distribution Qt 6 tools over unsuffixed PATH (often Qt 5 on Arch).
    for directory in QT_DIRS:
        candidate = directory / name
        if candidate.is_file() and os.access(candidate, os.X_OK):
            return str(candidate)
    for alias in (name + '6', name + '-qt6', 'qt6-' + name):
        found = shutil.which(alias)
        if found:
            return found
    return shutil.which(name)


def probe(args, env=None):
    return subprocess.run(args, cwd=ROOT, env=env, timeout=15, check=False,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          text=True, errors='replace')


def missing(label, names):
    absent = [name for name in names if not tool(name)]
    if absent:
        print(f'SKIP {label}: outils absents: {", ".join(absent)}', flush=True)
    return bool(absent)


def isolated_env(base):
    # Deliberately do not inherit session sockets, OAuth settings, EDGE_*,
    # Qt plugin overrides or proxy variables. System packages remain visible.
    env = {k: os.environ[k] for k in ('PATH', 'LANG', 'LC_ALL', 'LC_CTYPE') if k in os.environ}
    for key, name in [('HOME','home'), ('XDG_CONFIG_HOME','config'), ('XDG_DATA_HOME','data'),
                      ('XDG_CACHE_HOME','cache'), ('XDG_STATE_HOME','state'), ('XDG_RUNTIME_DIR','run'),
                      ('XDG_CONFIG_DIRS','config-dirs'), ('EDGE_STUDIO_CONFIG','dashboard'), ('EDGE_VIDEOS','videos')]:
        path = base / name
        path.mkdir(mode=0o700, parents=True, exist_ok=True)
        env[key] = str(path)
    run = base / 'run'
    env.update(QT_QUICK_CONTROLS_STYLE='Basic', QT_QUICK_BACKEND='software',
               PYTHONDONTWRITEBYTECODE='1', QS_DISABLE_FILE_WATCHER='1',
               QS_DISABLE_CRASH_HANDLER='1', PIPEWIRE_RUNTIME_DIR=str(run),
               PIPEWIRE_REMOTE='pipewire-0', PULSE_SERVER='unix:' + str(run / 'pulse' / 'native'),
               DBUS_SYSTEM_BUS_ADDRESS='unix:path=' + str(run / 'no-system-bus'),
               DBUS_SESSION_BUS_ADDRESS='unix:path=' + str(run / 'no-session-bus'))
    return env


def command(args, env=None, timeout=120):
    print('+', ' '.join(map(str, args)), flush=True)
    return subprocess.run(args, cwd=ROOT, env=env, timeout=timeout, check=False).returncode


def lint(imports):
    executable = tool('qmllint')
    if not executable:
        print('SKIP lint: qmllint Qt 6 absent', flush=True)
        return SKIP
    version = probe([executable, '--version'])
    print(f'qmllint: {executable} | {version.stdout.strip()}', flush=True)
    if version.returncode or not re.search(r'\bqmllint\s+6\.\d+', version.stdout):
        print('SKIP lint: version Qt 6 non confirmee; Qt 5 non accepte', flush=True)
        return SKIP
    help_result = probe([executable, '--help'])
    if help_result.returncode:
        print(help_result.stdout, flush=True)
        return FAIL
    files = sorted(str(p.relative_to(ROOT)) for p in ROOT.rglob('*.qml') if 'history' not in p.parts)
    args = [executable]
    if '--ignore-settings' in help_result.stdout:
        args.append('--ignore-settings')
    else:
        print('INFO lint: --ignore-settings indisponible; configuration locale applicable', flush=True)
    for path in imports:
        args += ['-I', str(Path(path).resolve())]
    return PASS if command(args + files) == 0 else FAIL


def components():
    executable = tool('qmltestrunner')
    if not executable:
        print('SKIP components: qmltestrunner Qt 6 absent', flush=True)
        return SKIP
    with tempfile.TemporaryDirectory(prefix='edge-qml-') as tmp:
        env = isolated_env(Path(tmp))
        env['QT_QPA_PLATFORM'] = 'offscreen'
        # Private fixture for the actual StudioPreferences QML type.
        fixture = Path(env['HOME']) / 'prefs # % é'
        fixture.mkdir(mode=0o700)
        (fixture / 'studio.ini').write_text('[Studio]\nzoomPercent=145\nzoomWheelModifier=shift\n', encoding='utf-8')
        args = [executable, '-input', str(ROOT / 'tests/qml')]
        print('+', ' '.join(args), flush=True)
        result = subprocess.run(args, cwd=ROOT, env=env, timeout=120, check=False,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                text=True, errors='replace')
        print(result.stdout, end='' if result.stdout.endswith('\n') else '\n', flush=True)
        # Some distributions expose qtchooser even when its target is absent.
        # Only the launcher's exact missing-executable diagnostic is a SKIP;
        # unidentified runners and actual Qt test failures remain FAIL.
        if (result.returncode and Path(executable).resolve().name == 'qtchooser'
                and re.fullmatch(r"qmltestrunner: could not exec '[^'\n]+': No such file or directory",
                                 result.stdout.strip())):
            print('SKIP components: cible qmltestrunner de qtchooser absente', flush=True)
            return SKIP
        if re.search(r'QtTest library\s+5\.', result.stdout):
            print('SKIP components: Qt 5 detecte; Qt 6 requis', flush=True)
            return SKIP
        if result.returncode or not re.search(r'QtTest library\s+6\.', result.stdout):
            print('FAIL components: execution ou identification Qt 6 non confirmee', flush=True)
            return FAIL
        # Verify the on-disk write independently of QSettings' in-process cache.
        persisted = configparser.ConfigParser(interpolation=None)
        try:
            persisted.read(fixture / 'studio.ini', encoding='utf-8')
            valid = (persisted.getint('Studio', 'zoomPercent') == 175
                     and persisted.get('Studio', 'zoomWheelModifier') == 'alt'
                     and not (fixture / 'dashboard.json').exists())
        except (configparser.Error, ValueError, OSError):
            valid = False
        if not valid:
            print('FAIL components: persistance Studio INI non confirmee sur disque', flush=True)
            return FAIL
        print('Studio INI: PASS (ecriture sur disque)', flush=True)
        return PASS


def read_log(path):
    return path.read_text(encoding='utf-8', errors='replace') if path.exists() else ''


def stop_group(proc):
    if proc is None:
        return
    # Kill only the process group created by this harness, including children.
    try:
        os.killpg(proc.pid, signal.SIGTERM)
    except ProcessLookupError:
        pass
    try:
        proc.wait(timeout=3)
    except subprocess.TimeoutExpired:
        pass
    try:
        os.killpg(proc.pid, signal.SIGKILL)
    except ProcessLookupError:
        pass
    proc.wait(timeout=3)


def launch(args, env, log):
    with log.open('wb') as out:
        return subprocess.Popen(args, cwd=ROOT, env=env, stdout=out, stderr=subprocess.STDOUT, start_new_session=True)


def wait_for(predicate, processes, seconds, description):
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        if any(p.poll() is not None for p in processes):
            raise RuntimeError(f'processus termine avant {description}')
        result = predicate()
        if result:
            return result
        time.sleep(0.15)
    raise RuntimeError(f'delai depasse: {description}')


def smoke():
    if missing('smoke', ['quickshell', 'sway', 'swaymsg', 'dbus-daemon', 'python3']):
        return SKIP
    if os.geteuid() == 0:
        print('SKIP smoke: lancer sous un utilisateur non-root')
        return SKIP
    with tempfile.TemporaryDirectory(prefix='edge-smoke-') as tmp:
        base = Path(tmp)
        env = isolated_env(base)
        run = base / 'run'
        cfg = Path(env['EDGE_STUDIO_CONFIG']) / 'dashboard.json'
        shutil.copyfile(ROOT / 'tests/fixtures/smoke-layout.json', cfg)
        env.update(WLR_BACKENDS='headless', WLR_HEADLESS_OUTPUTS='2', WLR_LIBINPUT_NO_DEVICES='1',
                   WLR_RENDERER='pixman', WLR_RENDERER_ALLOW_SOFTWARE='1', XDG_SESSION_TYPE='wayland',
                   XDG_CURRENT_DESKTOP='sway', QT_QPA_PLATFORM='wayland', EDGE_STUDIO_OPEN='1')
        sway_cfg = base / 'sway.conf'
        sway_cfg.write_text('xwayland disable\noutput HEADLESS-1 mode 1280x360\noutput HEADLESS-2 mode 1600x1000\n', encoding='utf-8')
        dbus_log, sway_log, qs_log = (base / n for n in ('dbus.log','sway.log','quickshell.log'))
        bus = compositor = shell = None
        try:
            bus = launch([tool('dbus-daemon'), '--session', '--nofork', '--print-address=1', '--address=unix:path=' + str(run / 'bus')], env, dbus_log)
            wait_for(lambda: (run / 'bus').is_socket(), [bus], 10, 'D-Bus prive')
            env['DBUS_SESSION_BUS_ADDRESS'] = 'unix:path=' + str(run / 'bus')
            compositor = launch([tool('sway'), '-c', str(sway_cfg)], env, sway_log)
            wayland = wait_for(lambda: next((p for p in run.glob('wayland-*') if p.is_socket()), None), [compositor], 15, 'socket Wayland prive')
            ipc = wait_for(lambda: next((p for p in run.glob('sway-ipc.*.sock') if p.is_socket()), None), [compositor], 10, 'IPC Sway prive')
            env['WAYLAND_DISPLAY'] = wayland.name
            env['SWAYSOCK'] = str(ipc)
            def outputs():
                result = subprocess.run([tool('swaymsg'), '-s', str(ipc), '-t', 'get_outputs', '-r'], env=env, capture_output=True, text=True, timeout=5)
                if result.returncode:
                    return None
                active = sorted(o['name'] for o in json.loads(result.stdout) if o.get('active'))
                return active if len(active) == 2 else None
            names = wait_for(outputs, [compositor], 10, 'deux sorties actives')
            env['EDGE_OUTPUT'], env['EDGE_STUDIO_OUTPUT'] = names
            qs = [tool('quickshell'), '-p', str(ROOT / 'shell.qml')]
            shell = launch(qs, env, qs_log)
            def ipc_call(method):
                return subprocess.run(qs + ['ipc', 'call', 'edgedeck', method], env=env, capture_output=True, text=True, timeout=5)
            def ready():
                if FATAL.search(read_log(qs_log)):
                    raise RuntimeError('erreur QML bloquante dans le journal')
                return ipc_call('studio').returncode == 0
            wait_for(ready, [shell, compositor, bus], 25, 'IPC EdgeDeck studio')
            # Keep the actual shell alive beyond one event-loop tick.
            end = time.monotonic() + 3
            while time.monotonic() < end:
                if any(p.poll() is not None for p in (shell, compositor, bus)) or FATAL.search(read_log(qs_log)):
                    raise RuntimeError('erreur ou arret apres chargement')
                time.sleep(0.15)
            for method in ('hide', 'studio', 'overview', 'overview', 'quit'):
                result = ipc_call(method)
                if result.returncode:
                    raise RuntimeError(f'IPC {method}: {result.stderr.strip()}')
            if shell.wait(timeout=10) != 0 or FATAL.search(read_log(qs_log)):
                raise RuntimeError('arret non propre ou erreur QML')
            snapshot = json.loads(cfg.read_text(encoding='utf-8'))
            if snapshot.get('schemaVersion') != 1 or snapshot.get('currentPage') != 'page-1' or snapshot.get('widgets') != [] or not isinstance(snapshot.get('globalSettings'), dict):
                raise RuntimeError('configuration de test inattendue apres arret')
            print('PASS smoke: shell reel, deux sorties virtuelles, IPC et arret propre; aucun widget actif')
            return PASS
        except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as exc:
            print(f'FAIL smoke: {exc}', file=sys.stderr)
            return FAIL
        finally:
            for proc in (shell, compositor, bus):
                stop_group(proc)
            for log in (dbus_log, sway_log, qs_log):
                if log.exists():
                    print(f'--- {log.name} ---\n{read_log(log)}', flush=True)


def aggregate(results):
    return FAIL if FAIL in results else SKIP if SKIP in results else PASS


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('stage', choices=['lint','components','smoke','all'])
    parser.add_argument('-I', '--import-path', action='append', default=[], help='Chemin imports QML supplementaire pour qmllint')
    args = parser.parse_args(argv)
    stages = {'lint': lambda: lint(args.import_path), 'components': components, 'smoke': smoke}
    results = []
    summary = {}
    for name in stages if args.stage == 'all' else [args.stage]:
        try:
            result = stages[name]()
        except (OSError, subprocess.SubprocessError) as exc:
            print(f'FAIL {name}: {exc}', file=sys.stderr)
            result = FAIL
        results.append(result)
        summary[name] = {PASS:"PASS", FAIL:"FAIL", SKIP:"SKIP"}[result]
        print(f'{name}: { {PASS:"PASS", FAIL:"FAIL", SKIP:"SKIP"}[result]}', flush=True)
    print("Bilan Qt: " + ", ".join(f"{name}={status}" for name, status in summary.items()), flush=True)
    return aggregate(results)


if __name__ == '__main__':
    sys.exit(main())
