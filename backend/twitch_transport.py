"""Twitch config and HTTP primitives; retry/error policy belongs to callers."""
import json
import os
import re
import stat
import urllib.parse
import urllib.request
from pathlib import Path

CONFIG = Path(os.environ.get('XDG_CONFIG_HOME', str(Path.home()/'.config'))) / 'edge-deck' / 'twitch.json'
ACCOUNTS_FILE = CONFIG.with_name('twitch-accounts.json')
_ACCOUNT_ID_RE = re.compile(r'[0-9]{1,32}\Z')
_LOGIN_RE = re.compile(r'[a-z0-9_]{1,25}\Z')


def load_config(path=None):
    path = CONFIG if path is None else Path(path)
    if not path.exists(): return None
    if stat.S_IMODE(path.stat().st_mode)&0o077: raise PermissionError('Permissions')
    data=json.loads(path.read_text())
    if not all(isinstance(data.get(k),str) and data[k].strip() for k in ('client_id','client_secret','channel')): raise ValueError('Config')
    return data


def load_account_logins(path=None):
    """Return non-secret (user_id, login) pairs from twitch-accounts.json if present."""
    path = ACCOUNTS_FILE if path is None else Path(path)
    if not path.exists():
        return []
    if stat.S_IMODE(path.stat().st_mode) & 0o077:
        return []
    try:
        data = json.loads(path.read_text(encoding='utf-8'))
    except (OSError, ValueError):
        return []
    if not isinstance(data, dict) or not isinstance(data.get('accounts'), dict):
        return []
    order = data.get('order')
    keys = [k for k in order if isinstance(k, str) and k in data['accounts']] if isinstance(order, list) else list(data['accounts'])
    for k in data['accounts']:
        if k not in keys:
            keys.append(k)
    pairs = []
    for uid in keys:
        entry = data['accounts'].get(uid)
        if not isinstance(uid, str) or not _ACCOUNT_ID_RE.fullmatch(uid) or not isinstance(entry, dict):
            continue
        login = entry.get('login', '')
        if isinstance(login, str) and _LOGIN_RE.fullmatch(login.lower()):
            pairs.append((uid, login.lower()))
    return pairs


def request(url, headers=None, form=None):
    req=urllib.request.Request(url,headers=headers or {},data=urllib.parse.urlencode(form).encode() if form is not None else None)
    with urllib.request.urlopen(req,timeout=10) as res: return json.load(res)


def http(url, headers=None, form=None, body=None, timeout=8):
    headers = dict(headers or {})
    data = None
    if form is not None:
        data = urllib.parse.urlencode(form).encode()
        headers['Content-Type'] = 'application/x-www-form-urlencoded'
    elif body is not None:
        data = json.dumps(body).encode()
        headers['Content-Type'] = 'application/json'
    with urllib.request.urlopen(urllib.request.Request(url, data=data, headers=headers), timeout=timeout) as response:
        return json.load(response)
