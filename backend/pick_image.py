#!/usr/bin/env python3
"""Optional local JPG file picker for Studio OBS widgets. Prints one JSON object."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

VALID_EXTS = ('.jpg', '.jpeg', '.png')


from profile_paths import studio_config_dir

try:
    from i18n import tr
except ImportError:
    from backend.i18n import tr


def state_file_path():
    return studio_config_dir() / 'image-picker.json'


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


def valid_image_path(path):
    if not isinstance(path, str):
        return False
    p = path.strip()
    if p.startswith('file://'):
        p = p[7:]
    if not p.startswith('/') or len(p) > 1024:
        return False
    if any(ord(c) < 32 or ord(c) == 127 for c in p):
        return False
    return p.lower().endswith(VALID_EXTS)


def normalize_image_path(path):
    if not isinstance(path, str):
        return ''
    p = path.strip()
    if p.startswith('file://'):
        p = p[7:]
    return p if valid_image_path(p) else ''


valid_jpg_path = valid_image_path
normalize_jpg_path = normalize_image_path


def _run_picker(cmd):
    res = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
    if res.returncode == 0:
        return res.stdout.strip()
    return ''


def pick_jpg(start_dir=None, state_path=None, runner=None, which=None):
    initial = resolve_start_dir(start_dir=start_dir, state_path=state_path)
    run_cmd = _run_picker if runner is None else runner
    find_bin = shutil.which if which is None else which
    initial_slash = initial.rstrip('/') + '/'

    title = tr('backend.pickImage.dialogTitle', 'Choisir une image (JPG / PNG)')
    images_lbl = tr('backend.pickImage.imagesFilter', 'Images')
    images_jpg_png = tr('backend.pickImage.imagesJpgPng', 'Images JPG / PNG')
    if find_bin('zenity'):
        chosen = run_cmd([
            'zenity', '--file-selection',
            f'--title={title}',
            f'--filename={initial_slash}',
            f'--file-filter={images_lbl} (*.jpg *.jpeg *.png) | *.jpg *.jpeg *.png *.JPG *.JPEG *.PNG',
        ])
        return _finish(chosen, state_path=state_path)

    if find_bin('kdialog'):
        chosen = run_cmd([
            'kdialog', '--title', title,
            '--getopenfilename', initial, f'*.jpg *.jpeg *.png|{images_jpg_png}',
        ])
        return _finish(chosen, state_path=state_path)

    if find_bin('yad'):
        chosen = run_cmd([
            'yad', '--file', f'--title={title}',
            f'--filename={initial_slash}',
            f'--file-filter={images_lbl} | *.jpg *.jpeg *.png *.JPG *.JPEG *.PNG',
        ])
        return _finish(chosen, state_path=state_path)

    try:
        import tkinter as tk
        from tkinter import filedialog
        root = tk.Tk()
        root.withdraw()
        try:
            chosen = filedialog.askopenfilename(
                title=title,
                initialdir=initial,
                filetypes=[(images_jpg_png, '*.jpg *.jpeg *.png *.JPG *.JPEG *.PNG')],
            )
        finally:
            root.destroy()
        return _finish(chosen or '', state_path=state_path)
    except Exception:
        return {
            'ok': False,
            'cancelled': False,
            'unavailable': True,
            'path': '',
            'message': tr('backend.pickImage.noPicker', 'Aucun sélecteur graphique disponible : saisis le chemin absolu du fichier .jpg ou .png.'),
        }


def _remember_from_selection(chosen, state_path=None):
    if not isinstance(chosen, str) or not chosen.strip():
        return
    p = chosen.strip()
    if p.startswith('file://'):
        p = p[7:]
    if not p.startswith('/'):
        return
    directory = p if os.path.isdir(p) else os.path.dirname(p)
    if directory and os.path.isdir(directory):
        save_last_dir(directory, state_path=state_path)


def _finish(chosen, state_path=None):
    if not chosen:
        return {'ok': False, 'cancelled': True, 'unavailable': False, 'path': '', 'message': ''}
    _remember_from_selection(chosen, state_path=state_path)
    norm = normalize_image_path(chosen)
    if not norm:
        return {
            'ok': False,
            'cancelled': False,
            'unavailable': False,
            'path': '',
            'message': tr('backend.pickImage.unsupportedFormat', 'Format non supporté : choisis une image .jpg, .jpeg ou .png.'),
        }
    return {'ok': True, 'cancelled': False, 'unavailable': False, 'path': norm, 'message': ''}


if __name__ == '__main__':
    start = sys.argv[1] if len(sys.argv) > 1 else None
    print(json.dumps(pick_jpg(start), ensure_ascii=False))
