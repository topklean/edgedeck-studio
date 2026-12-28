"""Shared user-token lifecycle for Twitch chat, account and explicit sends."""
import contextlib
import fcntl
import json
import os
import re
import tempfile
import time
import urllib.error
from twitch_transport import CONFIG, load_config, http

try:
    from i18n import tr
except ImportError:
    from backend.i18n import tr

TOKEN_FILE = CONFIG.with_name('chat-token.json')
AUTH = 'https://id.twitch.tv/oauth2/'
HELIX = 'https://api.twitch.tv/helix/'
SCOPE = 'user:read:chat'
WRITE_SCOPE = 'user:write:chat'
FOLLOWS_SCOPE = 'user:read:follows'
_ACCOUNT_ID_RE = re.compile(r'[0-9]{1,32}\Z')
_LOGIN_RE = re.compile(r'[a-z0-9_]{1,25}\Z')


class AuthRequired(Exception): pass


def accounts_file():
    """Keep multi-account storage beside TOKEN_FILE so tests patching TOKEN_FILE stay isolated."""
    return TOKEN_FILE.with_name('twitch-accounts.json')


def valid_account_id(value):
    return isinstance(value, str) and _ACCOUNT_ID_RE.fullmatch(value) is not None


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
                    raise AuthRequired(tr('backend.chatAuth.busy', 'Chat occupé : fermer les autres instances ou réessayer.')) from None
                time.sleep(.1)
        yield


def _write_private_json(target, payload, prefix):
    target.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    fd, path = tempfile.mkstemp(prefix=prefix, dir=target.parent)
    try:
        with os.fdopen(fd, 'w', encoding='utf-8') as f:
            json.dump(payload, f, ensure_ascii=False, indent=2)
        os.replace(path, target)
    finally:
        if os.path.exists(path):
            os.unlink(path)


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


def load_accounts_store():
    path = accounts_file()
    if not path.exists():
        return {'schemaVersion': 1, 'order': [], 'accounts': {}, 'legacyFavoritesOwner': ''}
    if path.stat().st_mode & 0o077:
        raise AuthRequired(tr('backend.chatAuth.accountsPerms', 'Permissions twitch-accounts.json : utiliser chmod 600'))
    raw = json.loads(path.read_text(encoding='utf-8'))
    if not isinstance(raw, dict) or not isinstance(raw.get('accounts'), dict):
        raise AuthRequired(tr('backend.chatAuth.accountsInvalid', 'Fichier twitch-accounts.json invalide.'))
    accounts = {}
    for uid, entry in raw['accounts'].items():
        if not valid_account_id(uid) or not isinstance(entry, dict):
            continue
        if not all(isinstance(entry.get(k), str) and entry[k] for k in ('access_token', 'refresh_token', 'client_id')):
            continue
        login = entry.get('login', '')
        accounts[uid] = {
            'user_id': uid,
            'login': login.lower() if isinstance(login, str) and _LOGIN_RE.fullmatch(login.lower()) else '',
            'client_id': entry['client_id'],
            'access_token': entry['access_token'],
            'refresh_token': entry['refresh_token'],
        }
    raw_order = raw.get('order') if isinstance(raw.get('order'), list) else []
    order = [uid for uid in raw_order if uid in accounts]
    for uid in accounts:
        if uid not in order:
            order.append(uid)
    owner = raw.get('legacyFavoritesOwner', '')
    if not valid_account_id(owner):
        owner = ''
    return {'schemaVersion': 1, 'order': order, 'accounts': accounts, 'legacyFavoritesOwner': owner}


def save_accounts_store(store):
    payload = {
        'schemaVersion': 1,
        'order': [uid for uid in store.get('order', []) if uid in store.get('accounts', {})],
        'accounts': store.get('accounts', {}),
        'legacyFavoritesOwner': store.get('legacyFavoritesOwner', '') if valid_account_id(store.get('legacyFavoritesOwner', '')) else '',
    }
    _write_private_json(accounts_file(), payload, '.twitch-accounts-')
    return payload


def save_account_token(user_id, login, data, cfg, *, update_legacy=False, legacy_owner=None):
    if not valid_account_id(user_id):
        raise AuthRequired(tr('backend.twitchAccount.invalidAccountId', 'Identifiant de compte Twitch invalide.'))
    store = load_accounts_store()
    entry = {
        'user_id': user_id,
        'login': login.lower() if isinstance(login, str) and _LOGIN_RE.fullmatch(login.lower()) else '',
        'client_id': cfg['client_id'],
        'access_token': data['access_token'],
        'refresh_token': data['refresh_token'],
    }
    store['accounts'][user_id] = entry
    if user_id not in store['order']:
        store['order'].append(user_id)
    if legacy_owner is not None and not store.get('legacyFavoritesOwner'):
        if valid_account_id(legacy_owner):
            store['legacyFavoritesOwner'] = legacy_owner
    save_accounts_store(store)
    if update_legacy:
        save_token(data, cfg)
    return {k: entry[k] for k in ('access_token', 'refresh_token', 'client_id')}


def remove_account_token(user_id):
    if not valid_account_id(user_id):
        raise AuthRequired(tr('backend.twitchAccount.invalidAccountId', 'Identifiant de compte Twitch invalide.'))
    store = load_accounts_store()
    removed = user_id in store['accounts']
    store['accounts'].pop(user_id, None)
    store['order'] = [uid for uid in store['order'] if uid != user_id]
    if accounts_file().exists() or removed:
        save_accounts_store(store)
    return store


def config():
    cfg = load_config()
    if not cfg: raise AuthRequired(tr('backend.chatAuth.configureTwitch', 'Configure Twitch : python3 backend/configure_twitch.py'))
    return cfg


def validate(token, cfg):
    result = http(AUTH + 'validate', headers={'Authorization': 'OAuth ' + token['access_token']})
    if result.get('client_id') != cfg['client_id'] or SCOPE not in result.get('scopes', []) or not result.get('user_id'):
        raise AuthRequired(tr('backend.chatAuth.invalidChatAuth', 'Autorisation chat invalide • relancer chat.py authorize'))
    return result


def _device_authorize(cfg, write=False, report=None, check_info=None, follows=False):
    scopes = SCOPE + (' ' + WRITE_SCOPE if write else '') + (' ' + FOLLOWS_SCOPE if follows else '')
    device = http(AUTH + 'device', form={'client_id': cfg['client_id'], 'scopes': scopes})
    if report is not None:
        report(dict(type='device', code=str(device['user_code']), expires_in=int(device['expires_in'])))
    else:
        print(tr('backend.chatAuth.activatePrompt', 'Ouvre https://www.twitch.tv/activate et saisis ce code :'), device['user_code'], flush=True)
        print(tr('backend.chatAuth.allowReadWrite', 'Autorise la lecture et l’écriture du chat.') if write else tr('backend.chatAuth.allowReadOnly', 'Autorise uniquement la lecture du chat.'), flush=True)
        print(tr('backend.chatAuth.ctrlCCancel', 'Ctrl+C pour annuler.'), flush=True)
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
            raise AuthRequired(tr('backend.chatAuth.deniedOrExpired', 'Autorisation refusée ou expirée.')) from None
        info = validate(data, cfg)
        if write and WRITE_SCOPE not in info.get('scopes', []):
            raise AuthRequired(tr('backend.chatAuth.missingWriteScope', 'Autorisation d’écriture absente.'))
        if follows and FOLLOWS_SCOPE not in info.get('scopes', []):
            raise AuthRequired(tr('backend.chatAuth.missingFollowsScope', 'Autorisation de lecture des suivis absente.'))
        if check_info is not None: check_info(info)
        return data, info
    raise AuthRequired(tr('backend.chatAuth.codeExpired', 'Code expiré, relance la commande.'))


def authorize(write=False, report=None, check_info=None, follows=False, save_legacy=True, return_token=False):
    cfg = config()
    data, info = _device_authorize(cfg, write=write, report=report, check_info=check_info, follows=follows)
    if save_legacy:
        save_token(data, cfg)
    if report is None: print(tr('backend.chatAuth.authorizedRestart', 'Chat autorisé. Relance EdgeDeck. Jetons stockés en mode 0600.'))
    return (data, info) if return_token else info


def _validate_or_refresh_raw(token, cfg, force, persist):
    if token['client_id'] != cfg['client_id']:
        raise AuthRequired(tr('backend.chatAuth.clientIdChanged', 'Client ID modifié • relancer chat.py authorize'))
    try:
        info = validate(token, cfg)
        if not force and int(info.get('expires_in', 0)) > 120:
            return token, info
    except urllib.error.HTTPError as e:
        if e.code != 401: raise
        e.close()
    try:
        data = http(AUTH + 'token', form={'client_id': cfg['client_id'], 'client_secret': cfg['client_secret'],
              'grant_type': 'refresh_token', 'refresh_token': token['refresh_token']})
    except urllib.error.HTTPError as e:
        if e.code in (400, 401, 403):
            e.close()
            raise AuthRequired(tr('backend.chatAuth.authExpired', 'Autorisation expirée • relancer chat.py authorize')) from None
        raise
    new_info = validate(data, cfg)
    saved = persist(data, new_info)
    return saved, new_info


def _legacy_token_info(cfg, force=False):
    if not TOKEN_FILE.exists(): raise AuthRequired(tr('backend.chatAuth.chatNotAuthorized', 'Chat non autorisé • python3 backend/chat.py authorize'))
    if TOKEN_FILE.stat().st_mode & 0o077: raise AuthRequired(tr('backend.chatAuth.tokenPerms', 'Permissions chat-token.json : utiliser chmod 600'))
    token = json.loads(TOKEN_FILE.read_text())
    return _validate_or_refresh_raw(token, cfg, force, lambda data, _info: save_token(data, cfg))


def _token_info(cfg, force=False, account_id=None):
    if account_id is not None and account_id != '':
        if not valid_account_id(account_id):
            raise AuthRequired(tr('backend.twitchAccount.invalidAccountId', 'Identifiant de compte Twitch invalide.'))
        store = load_accounts_store()
        entry = store['accounts'].get(account_id)
        if entry is not None:
            token = {k: entry[k] for k in ('access_token', 'refresh_token', 'client_id')}
            def persist_account(data, info):
                uid = info.get('user_id') or account_id
                login = info.get('login') or entry.get('login', '')
                return save_account_token(uid, login, data, cfg, update_legacy=(TOKEN_FILE.exists() and store['order'] and store['order'][0] == uid))
            return _validate_or_refresh_raw(token, cfg, force, persist_account)
        if TOKEN_FILE.exists():
            token, info = _legacy_token_info(cfg, force)
            if info.get('user_id') == account_id:
                return token, info
        raise AuthRequired(tr('backend.chatAuth.accountNotFound', 'Compte Twitch introuvable ou déconnecté.'))
    if TOKEN_FILE.exists():
        return _legacy_token_info(cfg, force)
    store = load_accounts_store()
    if store['order']:
        return _token_info(cfg, force=force, account_id=store['order'][0])
    raise AuthRequired(tr('backend.chatAuth.chatNotAuthorized', 'Chat non autorisé • python3 backend/chat.py authorize'))


def token_info(cfg, force=False, account_id=None):
    # The own-channel and favorite workers share refresh locking. Serialize
    # validation/refresh so that neither can overwrite a newly rotated token.
    TOKEN_FILE.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    fd = os.open(TOKEN_FILE.with_suffix('.refresh.lock'), os.O_CREAT | os.O_RDWR, 0o600)
    with os.fdopen(fd, 'w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if account_id is None:
            return _token_info(cfg, force)
        return _token_info(cfg, force, account_id=account_id)


def headers(cfg, token):
    return {'Client-Id': cfg['client_id'], 'Authorization': 'Bearer ' + token['access_token']}
