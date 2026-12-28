#!/usr/bin/env python3
"""Optional local JSON exporter for EdgeDeck Studio dashboard configuration (no secrets)."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

DEFAULT_FILENAME = 'edgedeck-dashboard.json'


from profile_paths import studio_config_dir

try:
    from i18n import tr
except ImportError:
    from backend.i18n import tr


def state_file_path():
    return studio_config_dir() / 'export-picker.json'


def load_last_dir(state_path=None):
    path = Path(state_path) if state_path is not None else state_file_path()
    try:
        data = json.loads(path.read_text(encoding='utf-8'))
        last_dir = data.get('last_dir') if isinstance(data, dict) else None
        if isinstance(last_dir, str) and last_dir.startswith('/') and os.path.isdir(last_dir):
            return last_dir
    except Exception:
        pass
    return ''


def save_last_dir(directory, state_path=None):
    if not isinstance(directory, str) or not directory.startswith('/') or not os.path.isdir(directory):
        return False
    path = Path(state_path) if state_path is not None else state_file_path()
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        tmp = path.with_suffix('.tmp')
        tmp.write_text(json.dumps({'last_dir': directory}, ensure_ascii=False) + '\n', encoding='utf-8')
        os.replace(tmp, path)
        return True
    except OSError:
        return False


def resolve_start_dir(start_dir=None, state_path=None):
    remembered = load_last_dir(state_path=state_path)
    if remembered:
        return remembered
    if isinstance(start_dir, str) and start_dir.startswith('/') and os.path.isdir(start_dir):
        return start_dir
    return os.path.expanduser('~')


def normalize_export_path(path):
    if not isinstance(path, str):
        return ''
    p = path.strip()
    if p.startswith('file://'):
        p = p[7:]
    if not p.startswith('/') or len(p) > 1024:
        return ''
    if any(ord(c) < 32 or ord(c) == 127 for c in p):
        return ''
    if p.endswith('/'):
        return ''
    if not p.lower().endswith('.json'):
        p += '.json'
    return p


def _run_picker(cmd):
    res = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
    if res.returncode == 0:
        return res.stdout.strip()
    return ''


def pick_export_path(start_dir=None, state_path=None, runner=None, which=None):
    initial_dir = resolve_start_dir(start_dir=start_dir, state_path=state_path)
    initial_file = os.path.join(initial_dir, DEFAULT_FILENAME)
    run_cmd = _run_picker if runner is None else runner
    find_bin = shutil.which if which is None else which

    title = tr('backend.export.dialogTitle', 'Exporter la configuration EdgeDeck (JSON)')
    json_filter_label = tr('backend.export.jsonFilter', 'Configuration JSON')
    if find_bin('zenity'):
        chosen = run_cmd([
            'zenity', '--file-selection', '--save', '--confirm-overwrite',
            f'--title={title}',
            f'--filename={initial_file}',
            f'--file-filter={json_filter_label} (*.json) | *.json *.JSON',
        ])
        return chosen, False

    if find_bin('kdialog'):
        chosen = run_cmd([
            'kdialog', '--title', title,
            '--getsavefilename', initial_file, f'*.json|{json_filter_label}',
        ])
        return chosen, False

    if find_bin('yad'):
        chosen = run_cmd([
            'yad', '--file', '--save', '--confirm-overwrite',
            f'--title={title}',
            f'--filename={initial_file}',
            f'--file-filter={json_filter_label} | *.json *.JSON',
        ])
        return chosen, False

    try:
        import tkinter as tk
        from tkinter import filedialog
        root = tk.Tk()
        root.withdraw()
        try:
            chosen = filedialog.asksaveasfilename(
                title=title,
                initialdir=initial_dir,
                initialfile=DEFAULT_FILENAME,
                defaultextension='.json',
                filetypes=[(json_filter_label, '*.json')],
            )
        finally:
            root.destroy()
        return chosen or '', False
    except Exception:
        return '', True


def write_export(payload_text, target_path, state_path=None):
    try:
        parsed = json.loads(payload_text)
    except Exception:
        return {'ok': False, 'cancelled': False, 'path': '', 'message': tr('backend.export.invalidJson', 'Configuration JSON invalide.')}
    if not isinstance(parsed, dict) or parsed.get('schemaVersion') != 1:
        return {'ok': False, 'cancelled': False, 'path': '', 'message': tr('backend.export.unknownFormat', 'Format de configuration non reconnu.')}
    norm = normalize_export_path(target_path)
    if not norm:
        return {'ok': False, 'cancelled': False, 'path': '', 'message': tr('backend.export.invalidPath', 'Chemin d’export invalide.')}
    dest = Path(norm)
    try:
        dest.parent.mkdir(parents=True, exist_ok=True)
        formatted = json.dumps(parsed, ensure_ascii=False, indent=2) + '\n'
        fd, tmp = tempfile.mkstemp(prefix='.edgedeck-export-', dir=dest.parent)
        try:
            with os.fdopen(fd, 'w', encoding='utf-8') as f:
                f.write(formatted)
            os.replace(tmp, dest)
        finally:
            if os.path.exists(tmp):
                os.unlink(tmp)
        save_last_dir(str(dest.parent), state_path=state_path)
        return {'ok': True, 'cancelled': False, 'path': str(dest), 'message': tr('backend.export.exported', 'Configuration exportée.')}
    except OSError as exc:
        err = exc.strerror or type(exc).__name__
        return {'ok': False, 'cancelled': False, 'path': '', 'message': tr('backend.export.writeFailed', f'Échec d’écriture ({err}).', error=err)}


def export_dashboard(payload_text, start_dir=None, state_path=None, runner=None, which=None):
    try:
        parsed = json.loads(payload_text)
        if not isinstance(parsed, dict) or parsed.get('schemaVersion') != 1:
            return {'ok': False, 'cancelled': False, 'path': '', 'message': tr('backend.export.unknownFormat', 'Format de configuration non reconnu.')}
    except Exception:
        return {'ok': False, 'cancelled': False, 'path': '', 'message': tr('backend.export.invalidJson', 'Configuration JSON invalide.')}

    chosen, unavailable = pick_export_path(start_dir=start_dir, state_path=state_path, runner=runner, which=which)
    if unavailable:
        return {
            'ok': False,
            'cancelled': False,
            'path': '',
            'message': tr('backend.export.noPicker', 'Aucun sélecteur de fichiers graphique disponible (zenity/kdialog/yad/tk).'),
        }
    if not chosen:
        return {'ok': False, 'cancelled': True, 'path': '', 'message': ''}
    return write_export(payload_text, chosen, state_path=state_path)


if __name__ == '__main__':
    raw = sys.stdin.readline(16 * 1024 * 1024)
    start = sys.argv[1] if len(sys.argv) > 1 else None
    print(json.dumps(export_dashboard(raw, start_dir=start), ensure_ascii=False))
