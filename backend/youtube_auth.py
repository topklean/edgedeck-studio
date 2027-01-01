"""Local Google OAuth 2.0 (Loopback + PKCE) lifecycle for YouTube accounts.

Stores credentials per active EdgeDeck Studio profile under:
  <accounts_dir>/youtube-app.json       (chmod 600: client_id, client_secret)
  <accounts_dir>/youtube-accounts.json  (chmod 600: multi-account OAuth tokens)
"""
from __future__ import annotations

import base64
import contextlib
import fcntl
import hashlib
import hmac
import html
import http.server
import json
import os
import re
import secrets
import stat
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

from profile_paths import accounts_config_dir, studio_root_dir

try:
    from i18n import tr
except ImportError:
    from backend.i18n import tr

AUTH_ENDPOINT = 'https://accounts.google.com/o/oauth2/v2/auth'
DEVICE_CODE_ENDPOINT = 'https://oauth2.googleapis.com/device/code'
TOKEN_ENDPOINT = 'https://oauth2.googleapis.com/token'
CHANNELS_ENDPOINT = 'https://www.googleapis.com/youtube/v3/channels?part=snippet&mine=true'
DEVICE_GRANT_TYPE = 'urn:ietf:params:oauth:grant-type:device_code'
DEFAULT_VERIFICATION_URL = 'https://www.google.com/device'

SCOPE_READ = 'https://www.googleapis.com/auth/youtube.readonly'
SCOPE_WRITE = 'https://www.googleapis.com/auth/youtube.force-ssl'
DEFAULT_SCOPES = (SCOPE_READ, SCOPE_WRITE)

_CHANNEL_ID_RE = re.compile(r'^[A-Za-z0-9_-]{4,64}\Z')
_CLIENT_ID_RE = re.compile(r'^[A-Za-z0-9._-]{8,256}\Z')

# Optional overrides for isolated unit tests.
CONFIG_DIR_OVERRIDE: Path | None = None
GLOBAL_APP_CONFIG_OVERRIDE: Path | None = None


class AuthRequired(Exception):
    pass


def config_dir() -> Path:
    if CONFIG_DIR_OVERRIDE is not None:
        return Path(CONFIG_DIR_OVERRIDE)
    return accounts_config_dir()


def app_config_file() -> Path:
    return config_dir() / 'youtube-app.json'


def global_app_config_file() -> Path:
    if GLOBAL_APP_CONFIG_OVERRIDE is not None:
        return Path(GLOBAL_APP_CONFIG_OVERRIDE)
    if CONFIG_DIR_OVERRIDE is not None:
        return Path(CONFIG_DIR_OVERRIDE) / 'youtube-app.json'
    return studio_root_dir() / 'youtube-app.json'


def accounts_file() -> Path:
    return config_dir() / 'youtube-accounts.json'


def valid_channel_id(value) -> bool:
    return isinstance(value, str) and _CHANNEL_ID_RE.fullmatch(value) is not None


def normalize_client_id(raw) -> str:
    if not isinstance(raw, str):
        raise ValueError(tr('backend.youtubeAccount.invalidClientId', 'Client ID Google invalide.'))
    val = raw.strip()
    if not val or not _CLIENT_ID_RE.fullmatch(val):
        raise ValueError(tr('backend.youtubeAccount.invalidClientId', 'Client ID Google invalide.'))
    return val


def normalize_client_secret(raw) -> str:
    if raw is None:
        return ''
    if not isinstance(raw, str):
        raise ValueError(tr('backend.youtubeAccount.invalidClientSecret', 'Client Secret Google invalide.'))
    val = raw.strip()
    if len(val) > 512 or any(c in val for c in '\r\n\x00'):
        raise ValueError(tr('backend.youtubeAccount.invalidClientSecret', 'Client Secret Google invalide.'))
    return val


def mask_client_id(client_id: str) -> str:
    if not isinstance(client_id, str) or not client_id:
        return ''
    if len(client_id) <= 16:
        return client_id[:4] + '…'
    return f'{client_id[:8]}…{client_id[-18:]}' if len(client_id) > 30 else f'{client_id[:6]}…{client_id[-6:]}'


@contextlib.contextmanager
def account_lock(suffix='.youtube.lock', exclusive=True, timeout=15):
    base = config_dir()
    base.mkdir(mode=0o700, parents=True, exist_ok=True)
    lock_path = base / f'youtube-accounts{suffix}'
    fd = os.open(lock_path, os.O_CREAT | os.O_RDWR, 0o600)
    with os.fdopen(fd, 'w') as lock:
        until = time.monotonic() + timeout
        while True:
            try:
                fcntl.flock(lock, (fcntl.LOCK_EX if exclusive else fcntl.LOCK_SH) | fcntl.LOCK_NB)
                break
            except BlockingIOError:
                if time.monotonic() >= until:
                    raise AuthRequired(tr('backend.youtubeAccount.busy', 'Opération YouTube occupée : réessayer.')) from None
                time.sleep(0.1)
        yield


def _write_private_json(target: Path, payload: dict, prefix: str):
    target.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    fd, path = tempfile.mkstemp(prefix=prefix, dir=target.parent)
    try:
        os.fchmod(fd, 0o600)
        with os.fdopen(fd, 'w', encoding='utf-8') as f:
            json.dump(payload, f, ensure_ascii=False, indent=2)
        os.replace(path, target)
    finally:
        if os.path.exists(path):
            os.unlink(path)


def _check_private_mode(path: Path, message: str):
    if stat.S_IMODE(path.stat().st_mode) & 0o077:
        raise AuthRequired(message)


def normalize_auth_method(raw) -> str:
    return 'device' if raw == 'device' else 'browser'


def _read_app_config_at(path: Path) -> dict:
    _check_private_mode(path, tr('backend.youtubeAccount.appPerms', 'youtube-app.json doit être privé (chmod 600).'))
    raw = json.loads(path.read_text(encoding='utf-8'))
    if not isinstance(raw, dict):
        raise AuthRequired(tr('backend.youtubeAccount.invalidConfig', 'Configuration Google OAuth invalide.'))
    client_id = normalize_client_id(raw.get('client_id', ''))
    client_secret = normalize_client_secret(raw.get('client_secret', ''))
    auth_method = normalize_auth_method(raw.get('auth_method', 'browser'))
    return {'client_id': client_id, 'client_secret': client_secret, 'auth_method': auth_method}


def load_app_config() -> dict:
    local_path = app_config_file()
    if local_path.exists():
        return _read_app_config_at(local_path)
    global_path = global_app_config_file()
    if global_path != local_path and global_path.exists():
        return _read_app_config_at(global_path)
    raise AuthRequired(tr('backend.youtubeAccount.configureApp', 'Application Google OAuth à configurer (Client ID Desktop).'))


def save_app_config(client_id: str, client_secret: str, keep_secret: bool = False, auth_method: str | None = None, keep_client_id: bool = False) -> dict:
    existing = {}
    try:
        existing = load_app_config()
    except Exception:
        existing = {}
    raw_cid = (client_id or '').strip()
    cid = normalize_client_id(existing.get('client_id', '') if (keep_client_id and not raw_cid) else raw_cid)
    secret = normalize_client_secret(client_secret)
    if keep_secret and not secret:
        secret = existing.get('client_secret', '')
    method = normalize_auth_method(auth_method if auth_method is not None else existing.get('auth_method', 'browser'))
    payload = {'schemaVersion': 1, 'client_id': cid, 'client_secret': secret, 'auth_method': method}
    target = global_app_config_file()
    _write_private_json(target, payload, '.youtube-app-')
    # Keep profile-local override in sync if one already exists.
    local_path = app_config_file()
    if local_path != target and local_path.exists():
        _write_private_json(local_path, payload, '.youtube-app-')
    return {'client_id': cid, 'client_secret': secret, 'auth_method': method}


def import_google_client_json(file_path: str, auth_method: str | None = None) -> dict:
    if not isinstance(file_path, str) or not file_path.strip():
        raise ValueError(tr('backend.youtubeAccount.importInvalidFile', 'Fichier JSON Google Cloud invalide ou introuvable.'))
    src = Path(file_path.strip()).expanduser()
    if not src.is_file() or src.stat().st_size > 262144:
        raise ValueError(tr('backend.youtubeAccount.importInvalidFile', 'Fichier JSON Google Cloud invalide ou introuvable.'))
    try:
        raw = json.loads(src.read_text(encoding='utf-8'))
    except Exception:
        raise ValueError(tr('backend.youtubeAccount.importInvalidJson', 'Impossible de lire ce fichier JSON Google Cloud.')) from None
    if not isinstance(raw, dict):
        raise ValueError(tr('backend.youtubeAccount.importInvalidJson', 'Impossible de lire ce fichier JSON Google Cloud.'))
    block = raw.get('installed') or raw.get('web') or raw
    if not isinstance(block, dict):
        raise ValueError(tr('backend.youtubeAccount.importInvalidJson', 'Impossible de lire ce fichier JSON Google Cloud.'))
    cid = block.get('client_id', '')
    secret = block.get('client_secret', '')
    return save_app_config(cid, secret, keep_secret=False, auth_method=auth_method)


def clear_app_config():
    app_config_file().unlink(missing_ok=True)
    global_app_config_file().unlink(missing_ok=True)


def load_accounts_store() -> dict:
    path = accounts_file()
    if not path.exists():
        return {'schemaVersion': 1, 'order': [], 'accounts': {}}
    _check_private_mode(path, tr('backend.youtubeAccount.accountsPerms', 'youtube-accounts.json doit être privé (chmod 600).'))
    raw = json.loads(path.read_text(encoding='utf-8'))
    if not isinstance(raw, dict) or not isinstance(raw.get('accounts'), dict):
        raise AuthRequired(tr('backend.youtubeAccount.accountsInvalid', 'Fichier youtube-accounts.json invalide.'))
    accounts = {}
    for cid, entry in raw['accounts'].items():
        if not valid_channel_id(cid) or not isinstance(entry, dict):
            continue
        if not isinstance(entry.get('access_token'), str) or not entry['access_token']:
            continue
        if not isinstance(entry.get('client_id'), str) or not entry['client_id']:
            continue
        scopes = entry.get('scopes') if isinstance(entry.get('scopes'), list) else []
        accounts[cid] = {
            'channel_id': cid,
            'title': str(entry.get('title') or ''),
            'handle': str(entry.get('handle') or ''),
            'client_id': entry['client_id'],
            'access_token': entry['access_token'],
            'refresh_token': str(entry.get('refresh_token') or ''),
            'expires_at': float(entry.get('expires_at') or 0),
            'scopes': [str(s) for s in scopes if isinstance(s, str)],
        }
    order = [cid for cid in (raw.get('order') if isinstance(raw.get('order'), list) else []) if cid in accounts]
    for cid in accounts:
        if cid not in order:
            order.append(cid)
    return {'schemaVersion': 1, 'order': order, 'accounts': accounts}


def save_accounts_store(store: dict) -> dict:
    payload = {
        'schemaVersion': 1,
        'order': list(store.get('order') or []),
        'accounts': dict(store.get('accounts') or {}),
    }
    _write_private_json(accounts_file(), payload, '.youtube-accounts-')
    return payload


def save_account_token(channel_id: str, title: str, handle: str, token_data: dict, cfg: dict) -> dict:
    if not valid_channel_id(channel_id):
        raise AuthRequired(tr('backend.youtubeAccount.invalidAccountId', 'Identifiant de chaîne YouTube invalide.'))
    store = load_accounts_store()
    existing = store['accounts'].get(channel_id, {})
    refresh_token = str(token_data.get('refresh_token') or existing.get('refresh_token') or '')
    expires_in = token_data.get('expires_in')
    try:
        expires_at = time.time() + max(60, int(expires_in)) if expires_in is not None else float(token_data.get('expires_at') or 0)
    except (TypeError, ValueError):
        expires_at = 0.0
    raw_scope = token_data.get('scope')
    if isinstance(raw_scope, str) and raw_scope.strip():
        scopes = [s for s in raw_scope.strip().split() if s]
    elif isinstance(token_data.get('scopes'), list):
        scopes = [str(s) for s in token_data['scopes'] if isinstance(s, str)]
    else:
        scopes = list(existing.get('scopes') or DEFAULT_SCOPES)
    store['accounts'][channel_id] = {
        'channel_id': channel_id,
        'title': str(title or existing.get('title') or ''),
        'handle': str(handle or existing.get('handle') or ''),
        'client_id': cfg['client_id'],
        'access_token': str(token_data['access_token']),
        'refresh_token': refresh_token,
        'expires_at': expires_at,
        'scopes': scopes,
    }
    if channel_id not in store['order']:
        store['order'].append(channel_id)
    return save_accounts_store(store)


def remove_account_token(channel_id: str) -> dict:
    if not valid_channel_id(channel_id):
        raise AuthRequired(tr('backend.youtubeAccount.invalidAccountId', 'Identifiant de chaîne YouTube invalide.'))
    store = load_accounts_store()
    store['accounts'].pop(channel_id, None)
    store['order'] = [cid for cid in store['order'] if cid != channel_id]
    if store['order']:
        return save_accounts_store(store)
    accounts_file().unlink(missing_ok=True)
    return {'schemaVersion': 1, 'order': [], 'accounts': {}}


def http_json(url: str, data: dict | None = None, headers: dict | None = None, timeout: int = 15) -> dict:
    req_headers = {'Accept': 'application/json'}
    if headers:
        req_headers.update(headers)
    encoded = None
    if data is not None:
        encoded = urllib.parse.urlencode(data).encode('utf-8')
        req_headers['Content-Type'] = 'application/x-www-form-urlencoded'
    req = urllib.request.Request(url, data=encoded, headers=req_headers)
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode('utf-8'))


def fetch_channel_info(access_token: str) -> dict:
    payload = http_json(CHANNELS_ENDPOINT, headers={'Authorization': f'Bearer {access_token}'})
    items = payload.get('items') if isinstance(payload, dict) else None
    if not isinstance(items, list) or not items:
        raise AuthRequired(tr('backend.youtubeAccount.noChannel', 'Aucune chaîne YouTube associée à ce compte Google.'))
    ch = items[0] if isinstance(items[0], dict) else {}
    cid = str(ch.get('id') or '')
    if not valid_channel_id(cid):
        raise AuthRequired(tr('backend.youtubeAccount.identityUnverifiable', 'Identité YouTube non vérifiable.'))
    snippet = ch.get('snippet') if isinstance(ch.get('snippet'), dict) else {}
    title = str(snippet.get('title') or '').strip()
    custom_url = str(snippet.get('customUrl') or '').strip()
    if custom_url and not custom_url.startswith('@'):
        custom_url = '@' + custom_url
    return {'channel_id': cid, 'title': title, 'handle': custom_url}


def refresh_access_token(cfg: dict, entry: dict) -> dict:
    rt = entry.get('refresh_token') or ''
    if not rt:
        raise AuthRequired(tr('backend.youtubeAccount.renewAuth', 'Autorisation YouTube à renouveler.'))
    form = {
        'client_id': cfg['client_id'],
        'refresh_token': rt,
        'grant_type': 'refresh_token',
    }
    if cfg.get('client_secret'):
        form['client_secret'] = cfg['client_secret']
    try:
        tok = http_json(TOKEN_ENDPOINT, data=form)
    except urllib.error.HTTPError as err:
        with err:
            if err.code in (400, 401):
                raise AuthRequired(tr('backend.youtubeAccount.renewAuth', 'Autorisation YouTube à renouveler.')) from None
            raise
    if not isinstance(tok, dict) or not isinstance(tok.get('access_token'), str) or not tok['access_token']:
        raise AuthRequired(tr('backend.youtubeAccount.renewAuth', 'Autorisation YouTube à renouveler.'))
    merged = dict(entry)
    merged['access_token'] = tok['access_token']
    if tok.get('refresh_token'):
        merged['refresh_token'] = tok['refresh_token']
    if tok.get('expires_in') is not None:
        merged['expires_in'] = tok['expires_in']
    if tok.get('scope'):
        merged['scope'] = tok['scope']
    return merged


def token_info(cfg: dict, channel_id: str) -> tuple[dict, dict]:
    store = load_accounts_store()
    entry = store['accounts'].get(channel_id)
    if not entry:
        raise AuthRequired(tr('backend.youtubeAccount.renewAuth', 'Autorisation YouTube à renouveler.'))
    now = time.time()
    refreshed = False
    if entry.get('expires_at', 0) <= now + 60:
        if entry.get('refresh_token'):
            entry = refresh_access_token(cfg, entry)
            refreshed = True
    try:
        ch = fetch_channel_info(entry['access_token'])
    except urllib.error.HTTPError as err:
        with err:
            if err.code == 401 and not refreshed and entry.get('refresh_token'):
                entry = refresh_access_token(cfg, entry)
                refreshed = True
                ch = fetch_channel_info(entry['access_token'])
            elif err.code in (400, 401, 403):
                raise AuthRequired(tr('backend.youtubeAccount.renewAuth', 'Autorisation YouTube à renouveler.')) from None
            else:
                raise
    if refreshed:
        save_account_token(ch['channel_id'], ch['title'], ch['handle'], entry, cfg)
    scopes = entry.get('scopes') or []
    info = {
        'channel_id': ch['channel_id'],
        'title': ch['title'],
        'handle': ch['handle'],
        'scopes': scopes,
    }
    return entry, info


def _pkce_pair() -> tuple[str, str]:
    verifier = secrets.token_urlsafe(64)
    digest = hashlib.sha256(verifier.encode('ascii')).digest()
    challenge = base64.urlsafe_b64encode(digest).rstrip(b'=').decode('ascii')
    return verifier, challenge


def authorize(cfg: dict, report=None, timeout: int = 300) -> tuple[dict, dict]:
    """Run Google OAuth 2.0 Loopback + PKCE flow and return (token_data, channel_info)."""
    state = secrets.token_urlsafe(24)
    code_verifier, code_challenge = _pkce_pair()
    result = {'code': None, 'error': None}

    ok_title = html.escape(tr('backend.youtubeAccount.callbackOkTitle', 'Autorisation YouTube terminée'))
    ok_body = html.escape(tr('backend.youtubeAccount.callbackOkBody', 'Tu peux fermer cet onglet et revenir dans EdgeDeck Studio.'))
    err_title = html.escape(tr('backend.youtubeAccount.callbackErrTitle', 'Autorisation YouTube annulée'))
    err_body = html.escape(tr('backend.youtubeAccount.callbackErrBody', 'L’autorisation n’a pas abouti. Tu peux fermer cet onglet et réessayer dans EdgeDeck Studio.'))

    class _CallbackHandler(http.server.BaseHTTPRequestHandler):
        def log_message(self, format, *args):  # noqa: A002
            return

        def do_GET(self):
            parsed = urllib.parse.urlsplit(self.path)
            if parsed.path != '/callback':
                self.send_response(404)
                self.end_headers()
                return
            params = urllib.parse.parse_qs(parsed.query)
            got_state = (params.get('state') or [''])[0]
            got_error = (params.get('error') or [''])[0]
            got_code = (params.get('code') or [''])[0]
            if not got_state or not hmac.compare_digest(got_state, state):
                result['error'] = 'invalid_state'
                page = f'<!doctype html><meta charset="utf-8"><title>{err_title}</title><body style="font-family:sans-serif;background:#11131a;color:#eef2ff;padding:40px"><h2>{err_title}</h2><p>{err_body}</p></body>'
                body = page.encode('utf-8')
                self.send_response(400)
                self.send_header('Content-Type', 'text/html; charset=utf-8')
                self.send_header('Content-Length', str(len(body)))
                self.end_headers()
                self.wfile.write(body)
                return
            if got_error or not got_code:
                result['error'] = got_error or 'missing_code'
                page = f'<!doctype html><meta charset="utf-8"><title>{err_title}</title><body style="font-family:sans-serif;background:#11131a;color:#eef2ff;padding:40px"><h2>{err_title}</h2><p>{err_body}</p></body>'
                body = page.encode('utf-8')
                self.send_response(200)
                self.send_header('Content-Type', 'text/html; charset=utf-8')
                self.send_header('Content-Length', str(len(body)))
                self.end_headers()
                self.wfile.write(body)
                return
            result['code'] = got_code
            page = f'<!doctype html><meta charset="utf-8"><title>{ok_title}</title><body style="font-family:sans-serif;background:#11131a;color:#eef2ff;padding:40px"><h2>{ok_title}</h2><p>{ok_body}</p></body>'
            body = page.encode('utf-8')
            self.send_response(200)
            self.send_header('Content-Type', 'text/html; charset=utf-8')
            self.send_header('Content-Length', str(len(body)))
            self.end_headers()
            self.wfile.write(body)

    server = http.server.HTTPServer(('127.0.0.1', 0), _CallbackHandler)
    server.timeout = 0.5
    port = server.server_address[1]
    redirect_uri = f'http://127.0.0.1:{port}/callback'
    params = {
        'client_id': cfg['client_id'],
        'redirect_uri': redirect_uri,
        'response_type': 'code',
        'scope': ' '.join(DEFAULT_SCOPES),
        'state': state,
        'code_challenge': code_challenge,
        'code_challenge_method': 'S256',
        'access_type': 'offline',
        'prompt': 'consent select_account',
    }
    auth_url = f'{AUTH_ENDPOINT}?{urllib.parse.urlencode(params)}'
    if callable(report):
        report({'type': 'auth_url', 'url': auth_url})

    deadline = time.monotonic() + max(10, int(timeout))
    try:
        while result['code'] is None and result['error'] is None:
            if time.monotonic() >= deadline:
                raise AuthRequired(tr('backend.youtubeAccount.authTimeout', 'Délai d’autorisation Google expiré.'))
            server.handle_request()
    finally:
        server.server_close()

    if result['error'] or not result['code']:
        raise AuthRequired(tr('backend.youtubeAccount.authCancelledOrDenied', 'Autorisation Google annulée ou refusée.'))

    form = {
        'client_id': cfg['client_id'],
        'code': result['code'],
        'code_verifier': code_verifier,
        'grant_type': 'authorization_code',
        'redirect_uri': redirect_uri,
    }
    if cfg.get('client_secret'):
        form['client_secret'] = cfg['client_secret']
    tok = http_json(TOKEN_ENDPOINT, data=form)
    if not isinstance(tok, dict) or not isinstance(tok.get('access_token'), str) or not tok['access_token']:
        raise AuthRequired(tr('backend.youtubeAccount.tokenExchangeFailed', 'Échange de jeton Google impossible.'))
    ch = fetch_channel_info(tok['access_token'])
    raw_scope = tok.get('scope')
    scopes = [s for s in raw_scope.strip().split() if s] if isinstance(raw_scope, str) and raw_scope.strip() else list(DEFAULT_SCOPES)
    info = {
        'channel_id': ch['channel_id'],
        'title': ch['title'],
        'handle': ch['handle'],
        'scopes': scopes,
    }
    return tok, info


def _parse_http_error_json(err: urllib.error.HTTPError) -> dict:
    try:
        raw = err.read().decode('utf-8', errors='replace')
        data = json.loads(raw)
        return data if isinstance(data, dict) else {}
    except Exception:
        return {}


def _request_device_code(client_id: str) -> tuple[dict, tuple[str, ...]]:
    """Request a Google Device Code, falling back to youtube.readonly if force-ssl is rejected."""
    attempts = [DEFAULT_SCOPES, (SCOPE_READ,)]
    last_err = None
    for scopes in attempts:
        try:
            payload = http_json(DEVICE_CODE_ENDPOINT, data={
                'client_id': client_id,
                'scope': ' '.join(scopes),
            })
            if isinstance(payload, dict) and payload.get('device_code') and payload.get('user_code'):
                return payload, scopes
        except urllib.error.HTTPError as err:
            with err:
                body = _parse_http_error_json(err)
                err_code = str(body.get('error') or '')
                if err.code == 400 and err_code in ('invalid_scope', 'unauthorized_client') and scopes != (SCOPE_READ,):
                    last_err = err
                    continue
                raise AuthRequired(
                    tr('backend.youtubeAccount.deviceCodeFailed',
                       'Impossible d’obtenir un code Google. Vérifie que le Client ID est de type « TV et appareils à saisie limitée ».')
                ) from None
    raise AuthRequired(
        tr('backend.youtubeAccount.deviceCodeFailed',
           'Impossible d’obtenir un code Google. Vérifie que le Client ID est de type « TV et appareils à saisie limitée ».')
    ) from last_err


def authorize_device(cfg: dict, report=None, timeout: int | None = None, sleep_fn=time.sleep) -> tuple[dict, dict]:
    """Run Google OAuth 2.0 Device Authorization Grant (google.com/device)."""
    dc, requested_scopes = _request_device_code(cfg['client_id'])
    device_code = str(dc['device_code'])
    user_code = str(dc['user_code']).strip()
    verification_url = str(dc.get('verification_url') or DEFAULT_VERIFICATION_URL).strip()
    if not verification_url.startswith('https://'):
        verification_url = DEFAULT_VERIFICATION_URL
    interval = max(1, int(dc.get('interval') or 5))
    expires_in = max(30, int(dc.get('expires_in') or 300))
    limit = min(expires_in, int(timeout)) if timeout is not None else expires_in

    if callable(report):
        report({'type': 'device', 'code': user_code, 'url': verification_url})

    deadline = time.monotonic() + limit
    tok = None
    while time.monotonic() < deadline:
        sleep_fn(min(interval, max(0.1, deadline - time.monotonic())))
        form = {
            'client_id': cfg['client_id'],
            'device_code': device_code,
            'grant_type': DEVICE_GRANT_TYPE,
        }
        if cfg.get('client_secret'):
            form['client_secret'] = cfg['client_secret']
        try:
            tok = http_json(TOKEN_ENDPOINT, data=form)
            break
        except urllib.error.HTTPError as err:
            with err:
                body = _parse_http_error_json(err)
                err_code = str(body.get('error') or '')
                if err_code == 'authorization_pending':
                    continue
                if err_code == 'slow_down':
                    interval += 5
                    continue
                if err_code == 'access_denied':
                    raise AuthRequired(tr('backend.youtubeAccount.authCancelledOrDenied', 'Autorisation Google annulée ou refusée.')) from None
                if err_code == 'expired_token':
                    raise AuthRequired(tr('backend.youtubeAccount.authTimeout', 'Délai d’autorisation Google expiré.')) from None
                raise AuthRequired(tr('backend.youtubeAccount.tokenExchangeFailed', 'Échange de jeton Google impossible.')) from None

    if not isinstance(tok, dict) or not isinstance(tok.get('access_token'), str) or not tok['access_token']:
        raise AuthRequired(tr('backend.youtubeAccount.authTimeout', 'Délai d’autorisation Google expiré.'))

    ch = fetch_channel_info(tok['access_token'])
    raw_scope = tok.get('scope')
    scopes = [s for s in raw_scope.strip().split() if s] if isinstance(raw_scope, str) and raw_scope.strip() else list(requested_scopes)
    info = {
        'channel_id': ch['channel_id'],
        'title': ch['title'],
        'handle': ch['handle'],
        'scopes': scopes,
    }
    return tok, info
