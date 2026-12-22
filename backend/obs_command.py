#!/usr/bin/env python3
"""One explicit OBS WebSocket v5 command per process (JSON stdin -> JSON line stdout)."""
import json
import sys

from backend_protocol import emit
from obs_config import load_config
import obs_stream


def handle_request(req, config_loader=load_config, connect=None):
    if not isinstance(req, dict):
        return {'ok': False, 'message': 'Requête OBS invalide.'}
    action = req.get('action')
    if action != 'set_scene':
        return {'ok': False, 'message': 'Action OBS inconnue.'}
    scene = req.get('scene')
    if not obs_stream.valid_scene_name(scene):
        return {'ok': False, 'message': 'Nom de scène OBS invalide.'}
    try:
        cfg = config_loader()
    except PermissionError:
        return {'ok': False, 'message': 'obs.json doit être privé (chmod 600).'}
    except (ValueError, OSError):
        return {'ok': False, 'message': 'Configuration OBS invalide.'}
    if cfg is None:
        return {'ok': False, 'message': 'OBS WebSocket non configuré.'}
    return obs_stream.set_program_scene(cfg, scene, connect=connect)


def main(argv=None):
    args = sys.argv[1:] if argv is None else argv
    if len(args) != 0:
        sys.exit('Usage: obs_command.py')
    raw = sys.stdin.readline()
    try:
        req = json.loads(raw) if raw.strip() else None
    except ValueError:
        req = None
    emit(handle_request(req))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
