#!/usr/bin/env python3
"""Private OBS WebSocket v5 configuration (chmod 600) and Studio CLI."""
import ipaddress
import json
import os
import re
import stat
import sys
import tempfile
from pathlib import Path

from backend_protocol import emit

DEFAULT_HOST = '127.0.0.1'
DEFAULT_PORT = 4455
CONFIG = Path(os.environ.get('XDG_CONFIG_HOME', str(Path.home() / '.config'))) / 'edge-deck' / 'obs.json'

_HOST_RE = re.compile(r'^[A-Za-z0-9](?:[A-Za-z0-9.-]{0,251}[A-Za-z0-9])?$')


def normalize_host(raw):
    if not isinstance(raw, str):
        raise ValueError('Hôte OBS invalide.')
    host = raw.strip()
    if not host:
        return DEFAULT_HOST
    if len(host) > 253 or any(c in host for c in '/:\\@ \t\r\n'):
        # Allow bare IPv6 addresses without brackets/whitespace.
        try:
            ipaddress.IPv6Address(host)
            return host
        except ValueError:
            raise ValueError('Hôte OBS invalide.') from None
    try:
        ipaddress.ip_address(host)
        return host
    except ValueError:
        pass
    if not _HOST_RE.match(host) or '..' in host:
        raise ValueError('Hôte OBS invalide.')
    return host


def normalize_port(raw):
    if isinstance(raw, bool):
        raise ValueError('Port OBS invalide.')
    if isinstance(raw, str):
        raw = raw.strip()
        if not raw:
            return DEFAULT_PORT
        if not raw.isdigit():
            raise ValueError('Port OBS invalide.')
        port = int(raw)
    elif isinstance(raw, int):
        port = raw
    else:
        raise ValueError('Port OBS invalide.')
    if port < 1 or port > 65535:
        raise ValueError('Port OBS hors plage (1-65535).')
    return port


def normalize_password(raw):
    if raw is None:
        return ''
    if not isinstance(raw, str):
        raise ValueError('Mot de passe OBS invalide.')
    if len(raw) > 512 or any(c in raw for c in '\r\n\x00'):
        raise ValueError('Mot de passe OBS invalide.')
    return raw


def load_config(path=None):
    path = CONFIG if path is None else Path(path)
    if not path.exists():
        return None
    if stat.S_IMODE(path.stat().st_mode) & 0o077:
        raise PermissionError('obs.json doit être privé (chmod 600).')
    data = json.loads(path.read_text(encoding='utf-8'))
    if not isinstance(data, dict):
        raise ValueError('Configuration OBS invalide.')
    host = normalize_host(data.get('host', DEFAULT_HOST))
    port = normalize_port(data.get('port', DEFAULT_PORT))
    password = normalize_password(data.get('password', ''))
    return {'host': host, 'port': port, 'password': password}


def save_config(host, port, password='', keep_password=False, path=None):
    path = CONFIG if path is None else Path(path)
    norm_host = normalize_host(host)
    norm_port = normalize_port(port)
    norm_password = normalize_password(password)
    if keep_password and norm_password == '':
        existing = None
        try:
            existing = load_config(path)
        except (PermissionError, ValueError, OSError):
            existing = None
        if existing:
            norm_password = existing['password']
    payload = {'host': norm_host, 'port': norm_port, 'password': norm_password}
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(prefix='.obs-', dir=path.parent)
    try:
        os.chmod(tmp, 0o600)
        with os.fdopen(fd, 'w', encoding='utf-8') as f:
            json.dump(payload, f, indent=2)
        os.replace(tmp, path)
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)
    return payload


def clear_config(path=None):
    path = CONFIG if path is None else Path(path)
    try:
        path.unlink()
        return True
    except FileNotFoundError:
        return False


def public_status(path=None):
    path = CONFIG if path is None else Path(path)
    try:
        cfg = load_config(path)
    except PermissionError:
        return {
            'type': 'obs_config',
            'configured': False,
            'host': DEFAULT_HOST,
            'port': DEFAULT_PORT,
            'has_password': False,
            'message': 'obs.json doit être privé (chmod 600).',
        }
    except (ValueError, OSError):
        return {
            'type': 'obs_config',
            'configured': False,
            'host': DEFAULT_HOST,
            'port': DEFAULT_PORT,
            'has_password': False,
            'message': 'Configuration OBS invalide.',
        }
    if cfg is None:
        return {
            'type': 'obs_config',
            'configured': False,
            'host': DEFAULT_HOST,
            'port': DEFAULT_PORT,
            'has_password': False,
            'message': 'OBS WebSocket non configuré (par défaut 127.0.0.1:4455).',
        }
    return {
        'type': 'obs_config',
        'configured': True,
        'host': cfg['host'],
        'port': cfg['port'],
        'has_password': bool(cfg['password']),
        'message': f"Configuré sur {cfg['host']}:{cfg['port']}" + (' (mot de passe enregistré)' if cfg['password'] else ' (sans mot de passe)'),
    }


def _read_stdin_json():
    raw = sys.stdin.readline()
    if not raw.strip():
        raise ValueError('Entrée JSON vide.')
    obj = json.loads(raw)
    if not isinstance(obj, dict):
        raise ValueError('Requête JSON invalide.')
    return obj


def main(argv=None):
    args = sys.argv[1:] if argv is None else argv
    if len(args) != 1 or args[0] not in ('status', 'save', 'clear', 'test'):
        emit({'type': 'error', 'message': 'Commande OBS invalide.'})
        return 2
    mode = args[0]
    if mode == 'status':
        emit(public_status())
        return 0
    if mode == 'clear':
        clear_config()
        status = public_status()
        status['message'] = 'Configuration OBS effacée.'
        emit(status)
        return 0
    if mode == 'save':
        try:
            req = _read_stdin_json()
            save_config(
                req.get('host', DEFAULT_HOST),
                req.get('port', DEFAULT_PORT),
                req.get('password', ''),
                keep_password=bool(req.get('keep_password', False)),
            )
            emit(public_status())
            return 0
        except (ValueError, OSError) as exc:
            emit({'type': 'error', 'message': str(exc)})
            return 0
    if mode == 'test':
        import obs_stream
        try:
            cfg = load_config()
        except PermissionError:
            emit({'type': 'obs_test', 'ok': False, 'message': 'obs.json doit être privé (chmod 600).'})
            return 0
        except (ValueError, OSError):
            emit({'type': 'obs_test', 'ok': False, 'message': 'Configuration OBS invalide.'})
            return 0
        if cfg is None:
            emit({'type': 'obs_test', 'ok': False, 'message': 'Enregistre d’abord l’adresse OBS WebSocket.'})
            return 0
        emit(obs_stream.probe_once(cfg))
        return 0
    return 2


if __name__ == '__main__':
    raise SystemExit(main())
