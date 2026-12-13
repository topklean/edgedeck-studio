"""Twitch config and HTTP primitives; retry/error policy belongs to callers."""
import json
import os
import stat
import urllib.parse
import urllib.request
from pathlib import Path

CONFIG = Path(os.environ.get('XDG_CONFIG_HOME', str(Path.home()/'.config'))) / 'edge-deck' / 'twitch.json'


def load_config(path=None):
    path = CONFIG if path is None else Path(path)
    if not path.exists(): return None
    if stat.S_IMODE(path.stat().st_mode)&0o077: raise PermissionError('Permissions')
    data=json.loads(path.read_text())
    if not all(isinstance(data.get(k),str) and data[k].strip() for k in ('client_id','client_secret','channel')): raise ValueError('Config')
    return data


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
