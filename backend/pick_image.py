#!/usr/bin/env python3
"""Optional local JPG file picker for Studio OBS widgets. Prints one JSON object."""
import json
import os
import shutil
import subprocess
import sys

VALID_EXTS = ('.jpg', '.jpeg')


def valid_jpg_path(path):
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


def normalize_jpg_path(path):
    if not isinstance(path, str):
        return ''
    p = path.strip()
    if p.startswith('file://'):
        p = p[7:]
    return p if valid_jpg_path(p) else ''


def _run_picker(cmd):
    res = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
    if res.returncode == 0:
        return res.stdout.strip()
    return ''


def pick_jpg(start_dir=None):
    initial = start_dir if isinstance(start_dir, str) and os.path.isdir(start_dir) else os.path.expanduser('~')

    if shutil.which('zenity'):
        chosen = _run_picker([
            'zenity', '--file-selection',
            '--title=Choisir une image JPG',
            f'--filename={initial}/',
            '--file-filter=Images JPG (*.jpg *.jpeg) | *.jpg *.jpeg *.JPG *.JPEG',
        ])
        return _finish(chosen)

    if shutil.which('kdialog'):
        chosen = _run_picker([
            'kdialog', '--title', 'Choisir une image JPG',
            '--getopenfilename', initial, '*.jpg *.jpeg|Images JPG',
        ])
        return _finish(chosen)

    if shutil.which('yad'):
        chosen = _run_picker([
            'yad', '--file', '--title=Choisir une image JPG',
            f'--filename={initial}/',
            '--file-filter=Images JPG | *.jpg *.jpeg *.JPG *.JPEG',
        ])
        return _finish(chosen)

    try:
        import tkinter as tk
        from tkinter import filedialog
        root = tk.Tk()
        root.withdraw()
        try:
            chosen = filedialog.askopenfilename(
                title='Choisir une image JPG',
                initialdir=initial,
                filetypes=[('Images JPG', '*.jpg *.jpeg *.JPG *.JPEG')],
            )
        finally:
            root.destroy()
        return _finish(chosen or '')
    except Exception:
        return {
            'ok': False,
            'cancelled': False,
            'unavailable': True,
            'path': '',
            'message': 'Aucun sélecteur graphique disponible : saisis le chemin absolu du fichier .jpg.',
        }


def _finish(chosen):
    if not chosen:
        return {'ok': False, 'cancelled': True, 'unavailable': False, 'path': '', 'message': ''}
    norm = normalize_jpg_path(chosen)
    if not norm:
        return {
            'ok': False,
            'cancelled': False,
            'unavailable': False,
            'path': '',
            'message': 'Format non supporté : choisis une image .jpg ou .jpeg.',
        }
    return {'ok': True, 'cancelled': False, 'unavailable': False, 'path': norm, 'message': ''}


if __name__ == '__main__':
    start = sys.argv[1] if len(sys.argv) > 1 else None
    print(json.dumps(pick_jpg(start), ensure_ascii=False))
