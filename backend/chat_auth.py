"""Shared user-token lifecycle for Twitch chat, account and explicit sends."""
import contextlib
import fcntl
import json
import os
import tempfile
import time
import urllib.error
from twitch_transport import CONFIG, load_config, http

TOKEN_FILE = CONFIG.with_name('chat-token.json')
AUTH = 'https://id.twitch.tv/oauth2/'
HELIX = 'https://api.twitch.tv/helix/'
SCOPE = 'user:read:chat'
WRITE_SCOPE = 'user:write:chat'
FOLLOWS_SCOPE = 'user:read:follows'

class AuthRequired(Exception): pass

@contextlib.contextmanager
def account_lock(suffix, exclusive=True, timeout=15):
    TOKEN_FILE.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    fd = os.open(TOKEN_FILE.with_suffix(suffix), os.O_CREAT | os.O_RDWR, 0o600)
    with os.fdopen(fd, 'w') as lock:
        until = time.monotonic() + timeout
        while True:
            try:
                fcntl.flock(lock, (fcntl.LOCK_EX if exclusive else fcntl.LOCK_SH) | fcntl.LOCK_NB)
                break
            except BlockingIOError:
                if time.monotonic() >= until:
                    raise AuthRequired('Chat occupé : fermer les autres instances ou réessayer.') from None
                time.sleep(.1)
        yield


def save_token(data, cfg):
    value = {k: data[k] for k in ('access_token', 'refresh_token')}
    value['client_id'] = cfg['client_id']
    TOKEN_FILE.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    fd, path = tempfile.mkstemp(prefix='.chat-', dir=TOKEN_FILE.parent)
    try:
        with os.fdopen(fd, 'w') as f: json.dump(value, f)
        os.replace(path, TOKEN_FILE)
    finally:
        if os.path.exists(path): os.unlink(path)
    return value


def config():
    cfg = load_config()
    if not cfg: raise AuthRequired('Configure Twitch : python3 backend/configure_twitch.py')
    return cfg


def validate(token, cfg):
    result = http(AUTH + 'validate', headers={'Authorization': 'OAuth ' + token['access_token']})
    if result.get('client_id') != cfg['client_id'] or SCOPE not in result.get('scopes', []) or not result.get('user_id'):
        raise AuthRequired('Autorisation chat invalide • relancer chat.py authorize')
    return result


def authorize(write=False, report=None, check_info=None, follows=False):
    cfg = config()
    scopes = SCOPE + (' ' + WRITE_SCOPE if write else '') + (' ' + FOLLOWS_SCOPE if follows else '')
    device = http(AUTH + 'device', form={'client_id': cfg['client_id'], 'scopes': scopes})
    if report is not None:
        report(dict(type='device', code=str(device['user_code']), expires_in=int(device['expires_in'])))
    else:
        print('Ouvre https://www.twitch.tv/activate et saisis ce code :', device['user_code'], flush=True)
        print('Autorise la lecture et l’écriture du chat.' if write else 'Autorise uniquement la lecture du chat.', flush=True)
        print('Ctrl+C pour annuler.', flush=True)
    interval = max(5, int(device['interval']))
    end = time.monotonic() + int(device['expires_in'])
    while time.monotonic() < end:
        time.sleep(interval)
        try:
            data = http(AUTH + 'token', form={'client_id': cfg['client_id'], 'scopes': scopes,
                'device_code': device['device_code'], 'grant_type': 'urn:ietf:params:oauth:grant-type:device_code'})
        except urllib.error.HTTPError as e:
            with e:
                msg = json.load(e).get('message', '')
            if msg == 'authorization_pending': continue
            if msg == 'slow_down' or e.code == 429:
                interval += 5; continue
            raise AuthRequired('Autorisation refusée ou expirée.') from None
        info = validate(data, cfg)
        if write and WRITE_SCOPE not in info.get('scopes', []):
            raise AuthRequired('Autorisation d’écriture absente.')
        if follows and FOLLOWS_SCOPE not in info.get('scopes', []):
            raise AuthRequired('Autorisation de lecture des suivis absente.')
        if check_info is not None: check_info(info)
        save_token(data, cfg)
        if report is None: print('Chat autorisé. Relance EdgeDeck. Jetons stockés en mode 0600.')
        return info
    raise AuthRequired('Code expiré, relance la commande.')


def _token_info(cfg, force=False):
    if not TOKEN_FILE.exists(): raise AuthRequired('Chat non autorisé • python3 backend/chat.py authorize')
    if TOKEN_FILE.stat().st_mode & 0o077: raise AuthRequired('Permissions chat-token.json : utiliser chmod 600')
    token = json.loads(TOKEN_FILE.read_text())
    if token['client_id'] != cfg['client_id']: raise AuthRequired('Client ID modifié • relancer chat.py authorize')
    try:
        info = validate(token, cfg)
        if not force and int(info.get('expires_in', 0)) > 120: return token, info
    except urllib.error.HTTPError as e:
        if e.code != 401: raise
        e.close()
    try:
        data = http(AUTH + 'token', form={'client_id': cfg['client_id'], 'client_secret': cfg['client_secret'],
              'grant_type': 'refresh_token', 'refresh_token': token['refresh_token']})
    except urllib.error.HTTPError as e:
        if e.code in (400, 401, 403):
            e.close()
            raise AuthRequired('Autorisation expirée • relancer chat.py authorize') from None
        raise
    token = save_token(data, cfg)
    return token, validate(token, cfg)


def token_info(cfg, force=False):
    # The own-channel and favorite workers share one refresh token. Serialize
    # validation/refresh so that neither can overwrite a newly rotated token.
    TOKEN_FILE.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    fd = os.open(TOKEN_FILE.with_suffix('.refresh.lock'), os.O_CREAT | os.O_RDWR, 0o600)
    with os.fdopen(fd, 'w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        return _token_info(cfg, force)


def headers(cfg, token):
    return {'Client-Id': cfg['client_id'], 'Authorization': 'Bearer ' + token['access_token']}
