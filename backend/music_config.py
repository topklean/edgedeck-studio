#!/usr/bin/env python3
"""Profile-shared music library source/excluded folder configuration (music-library.json)."""

import json
import os


def normalize_folder_list(raw_list, *, clean_path_fn, limit=64):
    if not isinstance(raw_list, (list, tuple)):
        return []
    seen = set()
    out = []
    for item in raw_list:
        if not isinstance(item, str):
            continue
        p = clean_path_fn(item)
        if not p:
            continue
        ap = os.path.normpath(os.path.abspath(p))
        if ap in seen:
            continue
        seen.add(ap)
        out.append(ap)
        if len(out) >= limit:
            break
    return out


def default_library_config():
    return {
        'version': 1,
        'folders': [],
        'excludedFolders': [],
        'useDefaultMusicDir': True,
    }


def load_library_config(*, config_file_fn, clean_path_fn, pl_dir=None):
    path = config_file_fn(pl_dir)
    if not path.is_file():
        return {'exists': False, **default_library_config()}
    try:
        data = json.loads(path.read_text(encoding='utf-8'))
    except (OSError, json.JSONDecodeError):
        return {'exists': False, **default_library_config()}
    if not isinstance(data, dict):
        return {'exists': False, **default_library_config()}
    return {
        'exists': True,
        'version': 1,
        'folders': normalize_folder_list(data.get('folders'), clean_path_fn=clean_path_fn, limit=32),
        'excludedFolders': normalize_folder_list(data.get('excludedFolders'), clean_path_fn=clean_path_fn, limit=128),
        'useDefaultMusicDir': bool(data.get('useDefaultMusicDir', True)),
    }


def seed_library_config_if_missing(*, config_file_fn, clean_path_fn, pl_dir=None, seed_folder=''):
    cfg = load_library_config(config_file_fn=config_file_fn, clean_path_fn=clean_path_fn, pl_dir=pl_dir)
    if cfg['exists']:
        return {
            'version': 1,
            'folders': list(cfg['folders']),
            'excludedFolders': list(cfg['excludedFolders']),
            'useDefaultMusicDir': bool(cfg['useDefaultMusicDir']),
        }
    seeded = default_library_config()
    if seed_folder:
        sp = clean_path_fn(seed_folder)
        if sp:
            seeded['folders'] = normalize_folder_list([sp], clean_path_fn=clean_path_fn, limit=32)
    return seeded


def save_library_config(payload, *, config_file_fn, clean_path_fn, atomic_write_fn, pl_dir=None):
    if not isinstance(payload, dict):
        return {'ok': False, 'error': 'invalid-config'}
    cfg = {
        'version': 1,
        'folders': normalize_folder_list(payload.get('folders'), clean_path_fn=clean_path_fn, limit=32),
        'excludedFolders': normalize_folder_list(payload.get('excludedFolders'), clean_path_fn=clean_path_fn, limit=128),
        'useDefaultMusicDir': bool(payload.get('useDefaultMusicDir', True)),
    }
    try:
        atomic_write_fn(config_file_fn(pl_dir), json.dumps(cfg, ensure_ascii=False, indent=2) + '\n')
    except OSError as exc:
        return {'ok': False, 'error': str(exc)}
    return {'ok': True, 'config': cfg}


def add_source_folder(path_str, *, config_file_fn, clean_path_fn, atomic_write_fn, pl_dir=None, seed_folder=''):
    cleaned = clean_path_fn(path_str)
    if not cleaned:
        return {'ok': False, 'error': 'invalid-path'}
    ap = os.path.normpath(os.path.abspath(cleaned))
    cfg = seed_library_config_if_missing(
        config_file_fn=config_file_fn, clean_path_fn=clean_path_fn, pl_dir=pl_dir, seed_folder=seed_folder,
    )
    if ap not in cfg['folders'] and len(cfg['folders']) < 32:
        cfg['folders'].append(ap)
    cfg['excludedFolders'] = [p for p in cfg['excludedFolders'] if p != ap]
    return save_library_config(
        cfg, config_file_fn=config_file_fn, clean_path_fn=clean_path_fn, atomic_write_fn=atomic_write_fn, pl_dir=pl_dir,
    )


def remove_source_folder(path_str, *, config_file_fn, clean_path_fn, atomic_write_fn, pl_dir=None, seed_folder=''):
    cleaned = clean_path_fn(path_str)
    if not cleaned:
        return {'ok': False, 'error': 'invalid-path'}
    ap = os.path.normpath(os.path.abspath(cleaned))
    cfg = seed_library_config_if_missing(
        config_file_fn=config_file_fn, clean_path_fn=clean_path_fn, pl_dir=pl_dir, seed_folder=seed_folder,
    )
    cfg['folders'] = [p for p in cfg['folders'] if p != ap]
    if not cfg['folders']:
        cfg['useDefaultMusicDir'] = False
    return save_library_config(
        cfg, config_file_fn=config_file_fn, clean_path_fn=clean_path_fn, atomic_write_fn=atomic_write_fn, pl_dir=pl_dir,
    )


def set_use_default_dir(enabled, *, config_file_fn, clean_path_fn, atomic_write_fn, pl_dir=None, seed_folder=''):
    cfg = seed_library_config_if_missing(
        config_file_fn=config_file_fn, clean_path_fn=clean_path_fn, pl_dir=pl_dir, seed_folder=seed_folder,
    )
    cfg['useDefaultMusicDir'] = bool(enabled)
    return save_library_config(
        cfg, config_file_fn=config_file_fn, clean_path_fn=clean_path_fn, atomic_write_fn=atomic_write_fn, pl_dir=pl_dir,
    )


def exclude_folder(path_str, *, config_file_fn, clean_path_fn, atomic_write_fn, pl_dir=None, seed_folder=''):
    cleaned = clean_path_fn(path_str)
    if not cleaned:
        return {'ok': False, 'error': 'invalid-path'}
    ap = os.path.normpath(os.path.abspath(cleaned))
    cfg = seed_library_config_if_missing(
        config_file_fn=config_file_fn, clean_path_fn=clean_path_fn, pl_dir=pl_dir, seed_folder=seed_folder,
    )
    if ap not in cfg['excludedFolders'] and len(cfg['excludedFolders']) < 128:
        cfg['excludedFolders'].append(ap)
    return save_library_config(
        cfg, config_file_fn=config_file_fn, clean_path_fn=clean_path_fn, atomic_write_fn=atomic_write_fn, pl_dir=pl_dir,
    )


def restore_excluded_folder(path_str, *, config_file_fn, clean_path_fn, atomic_write_fn, pl_dir=None):
    cleaned = clean_path_fn(path_str)
    if not cleaned:
        return {'ok': False, 'error': 'invalid-path'}
    ap = os.path.normpath(os.path.abspath(cleaned))
    cfg = seed_library_config_if_missing(
        config_file_fn=config_file_fn, clean_path_fn=clean_path_fn, pl_dir=pl_dir,
    )
    cfg['excludedFolders'] = [p for p in cfg['excludedFolders'] if p != ap]
    return save_library_config(
        cfg, config_file_fn=config_file_fn, clean_path_fn=clean_path_fn, atomic_write_fn=atomic_write_fn, pl_dir=pl_dir,
    )


def clear_excluded_folders(*, config_file_fn, clean_path_fn, atomic_write_fn, pl_dir=None):
    cfg = seed_library_config_if_missing(
        config_file_fn=config_file_fn, clean_path_fn=clean_path_fn, pl_dir=pl_dir,
    )
    cfg['excludedFolders'] = []
    return save_library_config(
        cfg, config_file_fn=config_file_fn, clean_path_fn=clean_path_fn, atomic_write_fn=atomic_write_fn, pl_dir=pl_dir,
    )
