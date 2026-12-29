#!/usr/bin/env python3
"""Optional local JPG file picker for Studio OBS widgets. Prints one JSON object."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

VALID_EXTS = ('.jpg', '.jpeg', '.png')
EXTENDED_EXTS = ('.jpg', '.jpeg', '.png', '.webp', '.svg')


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


def valid_image_path(path, allow_svg=False):
    if not isinstance(path, str):
        return False
    p = path.strip()
    if p.startswith('file://'):
        p = p[7:]
    if not p.startswith('/') or len(p) > 1024:
        return False
    if any(ord(c) < 32 or ord(c) == 127 for c in p):
        return False
    exts = EXTENDED_EXTS if allow_svg else VALID_EXTS
    return p.lower().endswith(exts)


def normalize_image_path(path, allow_svg=False):
    if not isinstance(path, str):
        return ''
    p = path.strip()
    if p.startswith('file://'):
        p = p[7:]
    return p if valid_image_path(p, allow_svg=allow_svg) else ''


valid_jpg_path = valid_image_path
normalize_jpg_path = normalize_image_path


def _run_picker(cmd):
    res = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
    if res.returncode == 0:
        return res.stdout.strip()
    return ''


def pick_jpg(start_dir=None, state_path=None, runner=None, which=None, allow_svg=False):
    initial = resolve_start_dir(start_dir=start_dir, state_path=state_path)
    run_cmd = _run_picker if runner is None else runner
    find_bin = shutil.which if which is None else which
    initial_slash = initial.rstrip('/') + '/'

    if allow_svg:
        title = tr('backend.pickImage.dialogTitleAll', 'Choisir une image ou icône (PNG / JPG / WEBP / SVG)')
        images_lbl = tr('backend.pickImage.imagesFilter', 'Images')
        images_filter_lbl = tr('backend.pickImage.imagesAll', 'Images PNG / JPG / WEBP / SVG')
        zenity_pat = '*.png *.jpg *.jpeg *.webp *.svg *.PNG *.JPG *.JPEG *.WEBP *.SVG'
        kdialog_pat = '*.png *.jpg *.jpeg *.webp *.svg'
    else:
        title = tr('backend.pickImage.dialogTitle', 'Choisir une image (JPG / PNG)')
        images_lbl = tr('backend.pickImage.imagesFilter', 'Images')
        images_filter_lbl = tr('backend.pickImage.imagesJpgPng', 'Images JPG / PNG')
        zenity_pat = '*.jpg *.jpeg *.png *.JPG *.JPEG *.PNG'
        kdialog_pat = '*.jpg *.jpeg *.png'
    if find_bin('zenity'):
        chosen = run_cmd([
            'zenity', '--file-selection',
            f'--title={title}',
            f'--filename={initial_slash}',
            f'--file-filter={images_lbl} ({kdialog_pat}) | {zenity_pat}',
        ])
        return _finish(chosen, state_path=state_path, allow_svg=allow_svg)

    if find_bin('kdialog'):
        chosen = run_cmd([
            'kdialog', '--title', title,
            '--getopenfilename', initial, f'{kdialog_pat}|{images_filter_lbl}',
        ])
        return _finish(chosen, state_path=state_path, allow_svg=allow_svg)

    if find_bin('yad'):
        chosen = run_cmd([
            'yad', '--file', f'--title={title}',
            f'--filename={initial_slash}',
            f'--file-filter={images_lbl} | {zenity_pat}',
        ])
        return _finish(chosen, state_path=state_path, allow_svg=allow_svg)

    try:
        import tkinter as tk
        from tkinter import filedialog
        root = tk.Tk()
        root.withdraw()
        try:
            chosen = filedialog.askopenfilename(
                title=title,
                initialdir=initial,
                filetypes=[(images_filter_lbl, zenity_pat)],
            )
        finally:
            root.destroy()
        return _finish(chosen or '', state_path=state_path, allow_svg=allow_svg)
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


def _finish(chosen, state_path=None, allow_svg=False):
    if not chosen:
        return {'ok': False, 'cancelled': True, 'unavailable': False, 'path': '', 'message': ''}
    _remember_from_selection(chosen, state_path=state_path)
    norm = normalize_image_path(chosen, allow_svg=allow_svg)
    if not norm:
        return {
            'ok': False,
            'cancelled': False,
            'unavailable': False,
            'path': '',
            'message': tr(
                'backend.pickImage.unsupportedFormatAll' if allow_svg else 'backend.pickImage.unsupportedFormat',
                'Format non supporté : choisis une image .png, .jpg, .webp ou .svg.' if allow_svg else 'Format non supporté : choisis une image .jpg, .jpeg ou .png.',
            ),
        }
    return {'ok': True, 'cancelled': False, 'unavailable': False, 'path': norm, 'message': ''}


if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if a != '--allow-svg']
    allow_svg = '--allow-svg' in sys.argv[1:]
    start = args[0] if args else None
    print(json.dumps(pick_jpg(start, allow_svg=allow_svg), ensure_ascii=False))
