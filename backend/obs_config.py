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
from profile_paths import accounts_config_dir

try:
    from i18n import tr
except ImportError:
    from backend.i18n import tr

DEFAULT_HOST = '127.0.0.1'
DEFAULT_PORT = 4455
DEFAULT_AUTO_RECONNECT = True
DEFAULT_RECONNECT_ATTEMPTS = 5
MAX_RECONNECT_ATTEMPTS = 99
CONFIG = accounts_config_dir() / 'obs.json'

_HOST_RE = re.compile(r'^[A-Za-z0-9](?:[A-Za-z0-9.-]{0,251}[A-Za-z0-9])?$')


def normalize_host(raw):
    if not isinstance(raw, str):
        raise ValueError(tr('backend.obsConfig.invalidHost', 'Hôte OBS invalide.'))
    host = raw.strip()
    if not host:
        return DEFAULT_HOST
    if len(host) > 253 or any(c in host for c in '/:\\@ \t\r\n'):
        # Allow bare IPv6 addresses without brackets/whitespace.
        try:
            ipaddress.IPv6Address(host)
            return host
        except ValueError:
            raise ValueError(tr('backend.obsConfig.invalidHost', 'Hôte OBS invalide.')) from None
    try:
        ipaddress.ip_address(host)
        return host
    except ValueError:
        pass
    if not _HOST_RE.match(host) or '..' in host:
        raise ValueError(tr('backend.obsConfig.invalidHost', 'Hôte OBS invalide.'))
    return host


def normalize_port(raw):
    if isinstance(raw, bool):
        raise ValueError(tr('backend.obsConfig.invalidPort', 'Port OBS invalide.'))
    if isinstance(raw, str):
        raw = raw.strip()
        if not raw:
            return DEFAULT_PORT
        if not raw.isdigit():
            raise ValueError(tr('backend.obsConfig.invalidPort', 'Port OBS invalide.'))
        port = int(raw)
    elif isinstance(raw, int):
        port = raw
    else:
        raise ValueError(tr('backend.obsConfig.invalidPort', 'Port OBS invalide.'))
    if port < 1 or port > 65535:
        raise ValueError(tr('backend.obsConfig.portOutOfRange', 'Port OBS hors plage (1-65535).'))
    return port


def normalize_password(raw):
    if raw is None:
        return ''
    if not isinstance(raw, str):
        raise ValueError(tr('backend.obsConfig.invalidPassword', 'Mot de passe OBS invalide.'))
    if len(raw) > 512 or any(c in raw for c in '\r\n\x00'):
        raise ValueError(tr('backend.obsConfig.invalidPassword', 'Mot de passe OBS invalide.'))
    return raw


def normalize_auto_reconnect(raw):
    if raw is None:
        return DEFAULT_AUTO_RECONNECT
    if isinstance(raw, bool):
        return raw
    raise ValueError(tr('backend.obsConfig.invalidAutoReconnect', 'Option reconnexion automatique invalide.'))


def normalize_reconnect_attempts(raw):
    if raw is None or raw == '':
        return DEFAULT_RECONNECT_ATTEMPTS
    if isinstance(raw, bool):
        raise ValueError(tr('backend.obsConfig.invalidAttempts', 'Nombre de tentatives invalide.'))
    if isinstance(raw, str):
        raw = raw.strip()
        if not raw:
            return DEFAULT_RECONNECT_ATTEMPTS
        if not raw.isdigit():
            raise ValueError(tr('backend.obsConfig.invalidAttempts', 'Nombre de tentatives invalide.'))
        val = int(raw)
    elif isinstance(raw, int):
        val = raw
    else:
        raise ValueError(tr('backend.obsConfig.invalidAttempts', 'Nombre de tentatives invalide.'))
    if val < 0 or val > MAX_RECONNECT_ATTEMPTS:
        raise ValueError(tr('backend.obsConfig.attemptsOutOfRange', f'Tentatives hors plage (0-{MAX_RECONNECT_ATTEMPTS}).', max=MAX_RECONNECT_ATTEMPTS))
    return val


def load_config(path=None):
    path = CONFIG if path is None else Path(path)
    if not path.exists():
        return None
    if stat.S_IMODE(path.stat().st_mode) & 0o077:
        raise PermissionError(tr('backend.obsConfig.mustBePrivate', 'obs.json doit être privé (chmod 600).'))
    data = json.loads(path.read_text(encoding='utf-8'))
    if not isinstance(data, dict):
        raise ValueError(tr('backend.obsConfig.invalidConfig', 'Configuration OBS invalide.'))
    host = normalize_host(data.get('host', DEFAULT_HOST))
    port = normalize_port(data.get('port', DEFAULT_PORT))
    password = normalize_password(data.get('password', ''))
    auto_reconnect = normalize_auto_reconnect(data.get('auto_reconnect', DEFAULT_AUTO_RECONNECT))
    reconnect_attempts = normalize_reconnect_attempts(data.get('reconnect_attempts', DEFAULT_RECONNECT_ATTEMPTS))
    return {
        'host': host,
        'port': port,
        'password': password,
        'auto_reconnect': auto_reconnect,
        'reconnect_attempts': reconnect_attempts,
    }


def save_config(host, port, password='', keep_password=False, auto_reconnect=DEFAULT_AUTO_RECONNECT,
                reconnect_attempts=DEFAULT_RECONNECT_ATTEMPTS, path=None):
    path = CONFIG if path is None else Path(path)
    norm_host = normalize_host(host)
    norm_port = normalize_port(port)
    norm_password = normalize_password(password)
    norm_auto = normalize_auto_reconnect(auto_reconnect)
    norm_attempts = normalize_reconnect_attempts(reconnect_attempts)
    if keep_password and norm_password == '':
        existing = None
        try:
            existing = load_config(path)
        except (PermissionError, ValueError, OSError):
            existing = None
        if existing:
            norm_password = existing['password']
    payload = {
        'host': norm_host,
        'port': norm_port,
        'password': norm_password,
        'auto_reconnect': norm_auto,
        'reconnect_attempts': norm_attempts,
    }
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
    base_defaults = {
        'type': 'obs_config',
        'configured': False,
        'host': DEFAULT_HOST,
        'port': DEFAULT_PORT,
        'has_password': False,
        'auto_reconnect': DEFAULT_AUTO_RECONNECT,
        'reconnect_attempts': DEFAULT_RECONNECT_ATTEMPTS,
    }
    try:
        cfg = load_config(path)
    except PermissionError:
        return dict(base_defaults, message=tr('backend.obsConfig.mustBePrivate', 'obs.json doit être privé (chmod 600).'))
    except (ValueError, OSError):
        return dict(base_defaults, message=tr('backend.obsConfig.invalidConfig', 'Configuration OBS invalide.'))
    if cfg is None:
        return dict(base_defaults, message=tr('backend.obsConfig.unconfigured', 'OBS WebSocket non configuré (par défaut 127.0.0.1:4455).'))
    msg_key = 'backend.obsConfig.configuredWithPassword' if cfg['password'] else 'backend.obsConfig.configuredNoPassword'
    msg_fb = f"Configuré sur {cfg['host']}:{cfg['port']}" + (' (mot de passe enregistré)' if cfg['password'] else ' (sans mot de passe)')
    return {
        'type': 'obs_config',
        'configured': True,
        'host': cfg['host'],
        'port': cfg['port'],
        'has_password': bool(cfg['password']),
        'auto_reconnect': cfg['auto_reconnect'],
        'reconnect_attempts': cfg['reconnect_attempts'],
        'message': tr(msg_key, msg_fb, host=cfg['host'], port=cfg['port']),
    }


def _read_stdin_json():
    raw = sys.stdin.readline()
    if not raw.strip():
        raise ValueError(tr('backend.obsConfig.emptyJsonInput', 'Entrée JSON vide.'))
    obj = json.loads(raw)
    if not isinstance(obj, dict):
        raise ValueError(tr('backend.obsConfig.invalidJsonRequest', 'Requête JSON invalide.'))
    return obj


def main(argv=None):
    args = sys.argv[1:] if argv is None else argv
    if len(args) != 1 or args[0] not in ('status', 'save', 'clear', 'test'):
        emit({'type': 'error', 'message': tr('backend.obsConfig.invalidCommand', 'Commande OBS invalide.')})
        return 2
    mode = args[0]
    if mode == 'status':
        emit(public_status())
        return 0
    if mode == 'clear':
        clear_config()
        status = public_status()
        status['message'] = tr('backend.obsConfig.cleared', 'Configuration OBS effacée.')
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
                auto_reconnect=req.get('auto_reconnect', DEFAULT_AUTO_RECONNECT),
                reconnect_attempts=req.get('reconnect_attempts', DEFAULT_RECONNECT_ATTEMPTS),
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
            emit({'type': 'obs_test', 'ok': False, 'message': tr('backend.obsConfig.mustBePrivate', 'obs.json doit être privé (chmod 600).')})
            return 0
        except (ValueError, OSError):
            emit({'type': 'obs_test', 'ok': False, 'message': tr('backend.obsConfig.invalidConfig', 'Configuration OBS invalide.')})
            return 0
        if cfg is None:
            emit({'type': 'obs_test', 'ok': False, 'message': tr('backend.obsConfig.saveAddressFirst', 'Enregistre d’abord l’adresse OBS WebSocket.')})
            return 0
        emit(obs_stream.probe_once(cfg))
        return 0
    return 2


if __name__ == '__main__':
    raise SystemExit(main())
