#!/usr/bin/env python3
"""Native OS file/folder pickers (zenity / kdialog / yad / tkinter) for music library Studio actions."""

import os
import shutil
import subprocess

from i18n import tr


def _run_picker(cmd):
    try:
        res = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
        return res.returncode, res.stdout.strip(), res.stderr.strip()
    except Exception as exc:
        return -1, '', str(exc)


def _unpack_picker_result(raw):
    # Support legacy test mocks returning plain str as well as (rc, stdout, stderr).
    if isinstance(raw, tuple) and len(raw) == 3:
        return raw
    if isinstance(raw, str):
        return (0 if raw else 1), raw, ''
    return 1, '', ''


def pick_folder(start_dir='', *, clean_path_fn, default_music_dir_fn, runner=None, which=None):
    initial = clean_path_fn(start_dir) if start_dir else default_music_dir_fn()
    if not initial or not os.path.isdir(initial):
        initial = os.path.expanduser('~')
    run_cmd = _run_picker if runner is None else runner
    find_bin = shutil.which if which is None else which
    initial_slash = initial.rstrip('/') + '/'

    chosen = ''
    tried = False
    cancelled = False
    last_err = ''
    dir_title = tr('backend.music.pickFolderTitle', 'Choisir un dossier musical')
    for tool, cmd in (
        ('zenity', ['zenity', '--file-selection', '--directory', f'--title={dir_title}', f'--filename={initial_slash}']),
        ('kdialog', ['kdialog', '--title', dir_title, '--getexistingdirectory', initial]),
        ('yad', ['yad', '--file', '--directory', f'--title={dir_title}', f'--filename={initial_slash}']),
    ):
        if not find_bin(tool):
            continue
        tried = True
        rc, out, err = _unpack_picker_result(run_cmd(cmd))
        if rc == 0 and out:
            chosen = out
            break
        if rc == 1 and not err:
            cancelled = True
            break
        last_err = err or f'{tool} exit {rc}'

    if not chosen and not cancelled and not tried:
        try:
            import tkinter as tk
            from tkinter import filedialog
            root = tk.Tk()
            root.withdraw()
            try:
                chosen = filedialog.askdirectory(title=dir_title, initialdir=initial) or ''
                if not chosen:
                    cancelled = True
            finally:
                root.destroy()
        except Exception as exc:
            return {'ok': False, 'cancelled': False, 'unavailable': True, 'path': '', 'message': tr('backend.music.noPickerWithErr', f'Aucun sélecteur graphique disponible ({exc}).', error=str(exc))}

    cleaned = clean_path_fn(chosen)
    if not cleaned:
        if cancelled:
            return {'ok': False, 'cancelled': True, 'unavailable': False, 'path': '', 'message': ''}
        return {'ok': False, 'cancelled': False, 'unavailable': True, 'path': '', 'message': last_err or tr('backend.music.folderPickerUnavailable', 'Sélecteur de dossier indisponible.')}
    if not os.path.isdir(cleaned):
        return {'ok': False, 'cancelled': False, 'unavailable': False, 'path': '', 'message': tr('backend.music.invalidFolder', 'Dossier invalide.')}
    return {'ok': True, 'cancelled': False, 'unavailable': False, 'path': cleaned, 'message': ''}


def pick_playlist(start_dir='', *, clean_path_fn, default_music_dir_fn, is_playlist_file_fn, runner=None, which=None):
    initial = clean_path_fn(start_dir) if start_dir else default_music_dir_fn()
    if not initial or not os.path.isdir(initial):
        initial = os.path.expanduser('~')
    run_cmd = _run_picker if runner is None else runner
    find_bin = shutil.which if which is None else which
    initial_slash = initial.rstrip('/') + '/'
    pl_patterns = '*.m3u *.m3u8 *.pls *.xspf *.M3U *.M3U8 *.PLS *.XSPF'

    chosen = ''
    tried = False
    cancelled = False
    last_err = ''
    pl_title = tr('backend.music.pickPlaylistTitle', 'Importer une playlist')
    all_files_lbl = tr('backend.music.allFilesFilter', 'Tous les fichiers')
    std_pl_lbl = tr('backend.music.standardPlaylistsFilter', 'Playlists standard')
    for tool, cmd in (
        ('zenity', ['zenity', '--file-selection', f'--title={pl_title}', f'--filename={initial_slash}', f'--file-filter=Playlists | {pl_patterns}', f'--file-filter={all_files_lbl} | *']),
        ('kdialog', ['kdialog', '--title', pl_title, '--getopenfilename', initial, f'{pl_patterns}|Playlists']),
        ('yad', ['yad', '--file', f'--title={pl_title}', f'--filename={initial_slash}', f'--file-filter=Playlists | {pl_patterns}']),
    ):
        if not find_bin(tool):
            continue
        tried = True
        rc, out, err = _unpack_picker_result(run_cmd(cmd))
        if rc == 0 and out:
            chosen = out
            break
        if rc == 1 and not err:
            cancelled = True
            break
        last_err = err or f'{tool} exit {rc}'

    if not chosen and not cancelled and not tried:
        try:
            import tkinter as tk
            from tkinter import filedialog
            root = tk.Tk()
            root.withdraw()
            try:
                chosen = filedialog.askopenfilename(
                    title=pl_title,
                    initialdir=initial,
                    filetypes=[(std_pl_lbl, '*.m3u *.m3u8 *.pls *.xspf')],
                ) or ''
                if not chosen:
                    cancelled = True
            finally:
                root.destroy()
        except Exception:
            return {'ok': False, 'cancelled': False, 'unavailable': True, 'path': '', 'message': tr('backend.music.noPicker', 'Aucun sélecteur graphique disponible.')}

    cleaned = clean_path_fn(chosen)
    if not cleaned:
        if cancelled:
            return {'ok': False, 'cancelled': True, 'unavailable': False, 'path': '', 'message': ''}
        return {'ok': False, 'cancelled': False, 'unavailable': True, 'path': '', 'message': last_err or tr('backend.music.filePickerUnavailable', 'Sélecteur de fichier indisponible.')}
    if not os.path.isfile(cleaned) or not is_playlist_file_fn(cleaned):
        return {'ok': False, 'cancelled': False, 'unavailable': False, 'path': '', 'message': tr('backend.music.unsupportedPlaylistFormat', 'Format de playlist non supporté.')}
    return {'ok': True, 'cancelled': False, 'unavailable': False, 'path': cleaned, 'message': ''}


def pick_cover_image(start_dir='', *, clean_path_fn, default_music_dir_fn, is_cover_fn, runner=None, which=None):
    initial = clean_path_fn(start_dir) if start_dir else default_music_dir_fn()
    if not initial or not os.path.isdir(initial):
        initial = os.path.expanduser('~')
    run_cmd = _run_picker if runner is None else runner
    find_bin = shutil.which if which is None else which
    initial_slash = initial.rstrip('/') + '/'
    img_patterns = '*.jpg *.jpeg *.png *.webp *.bmp *.gif *.JPG *.JPEG *.PNG *.WEBP'

    chosen = ''
    tried = False
    cancelled = False
    last_err = ''
    dlg_title = tr('backend.music.pickCoverTitle', 'Choisir une jaquette (image locale)')
    img_lbl = tr('backend.music.imageFilesFilter', 'Images')
    all_files_lbl = tr('backend.music.allFilesFilter', 'Tous les fichiers')
    for tool, cmd in (
        ('zenity', ['zenity', '--file-selection', f'--title={dlg_title}', f'--filename={initial_slash}', f'--file-filter={img_lbl} | {img_patterns}', f'--file-filter={all_files_lbl} | *']),
        ('kdialog', ['kdialog', '--title', dlg_title, '--getopenfilename', initial, f'{img_patterns}|{img_lbl}']),
        ('yad', ['yad', '--file', f'--title={dlg_title}', f'--filename={initial_slash}', f'--file-filter={img_lbl} | {img_patterns}']),
    ):
        if not find_bin(tool):
            continue
        tried = True
        rc, out, err = _unpack_picker_result(run_cmd(cmd))
        if rc == 0 and out:
            chosen = out
            break
        if rc == 1 and not err:
            cancelled = True
            break
        last_err = err or f'{tool} exit {rc}'

    if not chosen and not cancelled and not tried:
        try:
            import tkinter as tk
            from tkinter import filedialog
            root = tk.Tk()
            root.withdraw()
            try:
                chosen = filedialog.askopenfilename(
                    title=dlg_title,
                    initialdir=initial,
                    filetypes=[(img_lbl, '*.jpg *.jpeg *.png *.webp *.bmp *.gif')],
                ) or ''
                if not chosen:
                    cancelled = True
            finally:
                root.destroy()
        except Exception:
            return {'ok': False, 'cancelled': False, 'unavailable': True, 'path': '', 'message': tr('backend.music.noPicker', 'Aucun sélecteur graphique disponible.')}

    cleaned = clean_path_fn(chosen)
    if not cleaned:
        if cancelled:
            return {'ok': True, 'cancelled': True, 'unavailable': False, 'path': '', 'message': ''}
        return {'ok': False, 'cancelled': False, 'unavailable': True, 'path': '', 'message': last_err or tr('backend.music.filePickerUnavailable', 'Sélecteur de fichier indisponible.')}
    if not os.path.isfile(cleaned) or not is_cover_fn(cleaned):
        return {'ok': False, 'cancelled': False, 'unavailable': False, 'path': '', 'message': tr('backend.music.unsupportedImageFormat', 'Format d’image non supporté.')}
    return {'ok': True, 'cancelled': False, 'unavailable': False, 'path': cleaned, 'message': ''}


def pick_audio_files(start_dir='', *, audio_formats, clean_path_fn, default_music_dir_fn, is_audio_file_fn, runner=None, which=None):
    initial = clean_path_fn(start_dir) if start_dir else default_music_dir_fn()
    if not initial or not os.path.isdir(initial):
        initial = os.path.expanduser('~')
    run_cmd = _run_picker if runner is None else runner
    find_bin = shutil.which if which is None else which
    initial_slash = initial.rstrip('/') + '/'
    patterns = ' '.join(f'*{e} *{e.upper()}' for e in sorted(audio_formats.keys()))

    chosen_list = []
    tried = False
    cancelled = False
    last_err = ''
    tracks_title = tr('backend.music.pickAudioTitle', 'Ajouter des pistes audio')
    audio_lbl = tr('backend.music.audioFilesFilter', 'Fichiers audio')
    all_files_lbl = tr('backend.music.allFilesFilter', 'Tous les fichiers')
    for tool, sep, cmd in (
        ('zenity', '|', ['zenity', '--file-selection', '--multiple', '--separator=|', f'--title={tracks_title}', f'--filename={initial_slash}', f'--file-filter={audio_lbl} | {patterns}', f'--file-filter={all_files_lbl} | *']),
        ('kdialog', '\n', ['kdialog', '--title', tracks_title, '--multiple', '--separate-output', '--getopenfilename', initial, f'{patterns}|{audio_lbl}']),
        ('yad', '|', ['yad', '--file', '--multiple', '--separator=|', f'--title={tracks_title}', f'--filename={initial_slash}', f'--file-filter={audio_lbl} | {patterns}']),
    ):
        if not find_bin(tool):
            continue
        tried = True
        rc, out, err = _unpack_picker_result(run_cmd(cmd))
        if rc == 0 and out:
            parts = out.split(sep) if sep in out else out.splitlines()
            chosen_list = [line.strip() for line in parts if line.strip()]
            break
        if rc == 1 and not err:
            cancelled = True
            break
        last_err = err or f'{tool} exit {rc}'

    if not chosen_list and not cancelled and not tried:
        try:
            import tkinter as tk
            from tkinter import filedialog
            root = tk.Tk()
            root.withdraw()
            try:
                chosen_list = list(filedialog.askopenfilenames(
                    title=tracks_title,
                    initialdir=initial,
                    filetypes=[(audio_lbl, patterns)],
                ) or [])
                if not chosen_list:
                    cancelled = True
            finally:
                root.destroy()
        except Exception:
            return {'ok': False, 'cancelled': False, 'unavailable': True, 'paths': [], 'message': tr('backend.music.noPicker', 'Aucun sélecteur graphique disponible.')}

    valid = [clean_path_fn(p) for p in chosen_list if clean_path_fn(p) and os.path.isfile(clean_path_fn(p)) and is_audio_file_fn(clean_path_fn(p))]
    if not chosen_list:
        if cancelled:
            return {'ok': False, 'cancelled': True, 'unavailable': False, 'paths': [], 'message': ''}
        return {'ok': False, 'cancelled': False, 'unavailable': True, 'paths': [], 'message': last_err or tr('backend.music.filesPickerUnavailable', 'Sélecteur de fichiers indisponible.')}
    return {'ok': True, 'cancelled': False, 'unavailable': False, 'paths': valid, 'message': ''}


def pick_export_path(default_name='playlist', fmt='m3u8', start_dir='', *, slug_fn, clean_path_fn, default_music_dir_fn, runner=None, which=None):
    ext = (fmt or 'm3u8').lower().lstrip('.')
    if ext not in ('m3u8', 'pls', 'xspf'):
        ext = 'm3u8'
    slug = slug_fn(default_name) or 'playlist'
    initial_dir = clean_path_fn(start_dir) if start_dir else default_music_dir_fn()
    if not initial_dir or not os.path.isdir(initial_dir):
        initial_dir = os.path.expanduser('~')
    suggested = os.path.join(initial_dir, f'{slug}.{ext}')
    run_cmd = _run_picker if runner is None else runner
    find_bin = shutil.which if which is None else which

    chosen = ''
    tried = False
    cancelled = False
    last_err = ''
    exp_title = tr('backend.music.exportPlaylistTitle', f'Exporter la playlist (.{ext})', ext=ext)
    std_pl_lbl = tr('backend.music.standardPlaylistsFilter', 'Playlists standard')
    for tool, cmd in (
        ('zenity', [
            'zenity', '--file-selection', '--save', '--confirm-overwrite',
            f'--title={exp_title}',
            f'--filename={suggested}',
            f'--file-filter=Playlist {ext.upper()} | *.{ext}',
            f'--file-filter={std_pl_lbl} | *.m3u8 *.m3u *.pls *.xspf',
        ]),
        ('kdialog', [
            'kdialog', '--title', exp_title,
            '--getsavefilename', suggested,
            f'*.{ext} *.m3u8 *.pls *.xspf|{std_pl_lbl}',
        ]),
        ('yad', [
            'yad', '--file', '--save', '--confirm-overwrite',
            f'--title={exp_title}',
            f'--filename={suggested}',
        ]),
    ):
        if not find_bin(tool):
            continue
        tried = True
        rc, out, err = _unpack_picker_result(run_cmd(cmd))
        if rc == 0 and out:
            chosen = out.splitlines()[0].strip()
            break
        if rc == 1 and not err:
            cancelled = True
            break
        last_err = err or f'{tool} exit {rc}'

    if not chosen and not cancelled and not tried:
        try:
            import tkinter as tk
            from tkinter import filedialog
            root = tk.Tk()
            root.withdraw()
            try:
                chosen = filedialog.asksaveasfilename(
                    title=exp_title,
                    initialdir=initial_dir,
                    initialfile=f'{slug}.{ext}',
                    defaultextension=f'.{ext}',
                    filetypes=[
                        ('Playlist M3U8', '*.m3u8'),
                        ('Playlist PLS', '*.pls'),
                        ('Playlist XSPF', '*.xspf'),
                    ],
                ) or ''
                if not chosen:
                    cancelled = True
            finally:
                root.destroy()
        except Exception:
            return {'ok': False, 'cancelled': False, 'unavailable': True, 'path': '', 'message': tr('backend.music.noPicker', 'Aucun sélecteur graphique disponible.')}

    cleaned = clean_path_fn(chosen)
    if not cleaned:
        if cancelled:
            return {'ok': False, 'cancelled': True, 'unavailable': False, 'path': '', 'message': ''}
        return {'ok': False, 'cancelled': False, 'unavailable': True, 'path': '', 'message': last_err or tr('backend.music.filePickerUnavailable', 'Sélecteur de fichier indisponible.')}
    if os.path.splitext(cleaned)[1].lower() not in ('.m3u', '.m3u8', '.pls', '.xspf'):
        cleaned += f'.{ext}'
    return {'ok': True, 'cancelled': False, 'unavailable': False, 'path': cleaned, 'message': ''}
