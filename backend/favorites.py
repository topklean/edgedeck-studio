#!/usr/bin/env python3
"""Local-only Twitch embed and persistent favorite channels; no OAuth secrets."""
import fcntl
import html
import json
import os
import re
import secrets
import tempfile
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlsplit, urlencode
from profile_paths import accounts_config_dir

try:
    from i18n import tr, get_translator
except ImportError:
    from backend.i18n import tr, get_translator

CONFIG = accounts_config_dir() / 'favorites.json'
LOGIN = re.compile(r'[a-z0-9_]{1,25}\Z')
ACCOUNT_ID = re.compile(r'[0-9]{1,32}\Z')
HELIX_BATCH_SIZE = 100


def favorites_path(account_id=None, base_config=None):
    """Return the persistent favorites file path for an account, or legacy favorites.json."""
    base = CONFIG if base_config is None else Path(base_config)
    if account_id is None or account_id == '':
        return base
    if not isinstance(account_id, str) or not ACCOUNT_ID.fullmatch(account_id):
        raise ValueError(tr('backend.twitchAccount.invalidAccountId', 'Identifiant de compte Twitch invalide'))
    return base.with_name(f'favorites-{account_id}.json')


def _legacy_favorites_owner(directory):
    """Read optional legacyFavoritesOwner from twitch-accounts.json without importing auth."""
    accounts_path = directory / 'twitch-accounts.json'
    if not accounts_path.exists():
        return ''
    try:
        raw = json.loads(accounts_path.read_text(encoding='utf-8'))
        owner = raw.get('legacyFavoritesOwner', '') if isinstance(raw, dict) else ''
        return owner if isinstance(owner, str) and ACCOUNT_ID.fullmatch(owner) else ''
    except (OSError, ValueError):
        return ''


def ensure_account_favorites(account_id, base_config=None):
    """Resolve an account's favorites file, copying legacy favorites.json once non-destructively."""
    base = CONFIG if base_config is None else Path(base_config)
    target = favorites_path(account_id, base)
    if target == base or target.exists() or not base.exists():
        return target
    owner = _legacy_favorites_owner(base.parent)
    if owner:
        if owner != account_id:
            return target
    else:
        existing_per_account = [p for p in base.parent.glob('favorites-*.json') if p.name != base.name]
        if existing_per_account:
            return target
    base.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    fd = os.open(target.with_suffix('.lock'), os.O_CREAT | os.O_RDWR, 0o600)
    with os.fdopen(fd, 'r+') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if not target.exists() and base.exists():
            try:
                data = read_model(base)
                save(target, data)
            except (OSError, ValueError, TypeError):
                pass
    return target


def normalize(value):
    if not isinstance(value, str): raise ValueError(tr('backend.favorites.invalidLogin', 'Pseudo invalide'))
    value = value.strip().lower()
    if value.startswith(('https://', 'http://')):
        u = urlsplit(value)
        if u.netloc not in ('www.twitch.tv', 'twitch.tv'):
            raise ValueError(tr('backend.favorites.invalidUrl', 'URL Twitch invalide'))
        value = u.path.strip('/')
    value = value.lstrip('@')
    if not LOGIN.fullmatch(value):
        raise ValueError(tr('backend.favorites.enterValidLogin', 'Saisis un pseudo Twitch valide (lettres, chiffres, _).'))
    return value


def model(data):
    """Convert legacy state without dropping unresolved logins or their order."""
    if not isinstance(data, dict):
        raise ValueError(tr('backend.favorites.invalidFile', 'Fichier de favoris invalide'))
    if 'schemaVersion' in data:
        if data['schemaVersion'] != 1 or not isinstance(data.get('favorites'), list):
            raise ValueError(tr('backend.favorites.invalidSchema', 'Schema de favoris invalide'))
        return data
    if not isinstance(data.get('channels'), list):
        raise ValueError(tr('backend.favorites.invalidFile', 'Fichier de favoris invalide'))
    channels = list(dict.fromkeys(normalize(x) for x in data['channels']))
    selected = data.get('selected', '')
    return {'schemaVersion': 1, 'groups': [{'id': 'ungrouped', 'name': 'Non classés'}],
            'favorites': [{'id': None, 'login': c, 'groupId': 'ungrouped'} for c in channels],
            'excludedIds': [], 'selected': selected if selected in channels else (channels[0] if channels else '')}


def read_model(path):
    try:
        return model(json.loads(path.read_text(encoding='utf-8')))
    except FileNotFoundError:
        return model({'channels': [], 'selected': ''})


def projection(data):
    return {'channels': [x['login'] for x in data['favorites']], 'selected': data['selected']}


def load(path):
    return projection(read_model(path))


def save(path, data):
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    fd, temp = tempfile.mkstemp(prefix='.favorites-', dir=path.parent)
    try:
        with os.fdopen(fd, 'w', encoding='utf-8') as f:
            json.dump(data, f, ensure_ascii=False, indent=2)
        os.replace(temp, path)
    finally:
        if os.path.exists(temp): os.unlink(temp)


def change(data, action, value):
    channel = normalize(value)
    channels = list(data['channels'])
    selected = data['selected']
    if action == 'add':
        if channel not in channels:
            channels.append(channel)
        selected = channel
    elif action == 'select' and channel in channels:
        selected = channel
    elif action == 'remove' and channel in channels:
        channels.remove(channel)
        if selected == channel: selected = channels[0] if channels else ''
    else:
        raise ValueError(tr('backend.favorites.invalidActionOrChannel', 'Action ou chaîne invalide'))
    return {'channels': channels, 'selected': selected}


def valid_id(value):
    return isinstance(value, str) and re.fullmatch(r'[0-9]+', value) is not None


def clear_exclusion(data, login, identity=None):
    # Retain login hints for offline removal/re-add; IDs remain authoritative.
    hints = data.setdefault('excludedLogins', {})
    excluded = data['excludedIds']
    if identity is None:
        identity = hints.get(login)
    hints.pop(login, None)
    if identity:
        data['excludedIds'] = [x for x in excluded if x != identity]
        for name in list(hints):
            if hints[name] == identity:
                del hints[name]


def merge_followed(data, rows):
    """Merge a complete fetched snapshot; never delete existing favorites."""
    favorites = data['favorites']
    by_id = {r['id']: r for r in favorites if r['id']}
    by_login = {r['login']: r for r in favorites}
    if len(by_login) != len(favorites) or len(by_id) != sum(bool(r['id']) for r in favorites):
        raise ValueError(tr('backend.favorites.ambiguousLocal', 'Favoris locaux ambigus'))
    hints = data.setdefault('excludedLogins', {})
    for identity, login in rows:
        current = by_id.get(identity)
        named = by_login.get(login)
        if current is not None:
            if named is not None and named is not current:
                raise ValueError(tr('backend.favorites.collision', 'Collision de favoris Twitch'))
            if current['login'] != login:
                old = current['login']
                del by_login[old]
                current['login'] = login
                by_login[login] = current
                if data['selected'] == old:
                    data['selected'] = login
            continue
        if named is not None:
            if named['id'] is not None:
                raise ValueError(tr('backend.favorites.collision', 'Collision de favoris Twitch'))
            # An explicitly added unresolved login takes precedence over exclusion.
            named['id'] = identity
            by_id[identity] = named
            clear_exclusion(data, login, identity)
            continue
        if login in hints and hints[login] is None:
            hints[login] = identity
            if identity not in data['excludedIds']:
                data['excludedIds'].append(identity)
        if identity in data['excludedIds']:
            continue
        row = {'id': identity, 'login': login, 'groupId': 'ungrouped'}
        favorites.append(row)
        by_id[identity] = by_login[login] = row


# All organization commands run inside the existing file transaction.
ORGANIZE = {'group_create', 'group_rename', 'group_delete', 'group_move',
            'move_many', 'remove_many', 'add_local'}


def organize(data, action, payload):
    if not isinstance(payload, dict):
        raise ValueError(tr('backend.favorites.invalidOperation', 'Opération invalide'))
    groups, rows = data['groups'], data['favorites']
    by_group = {g['id']: g for g in groups}
    by_login = {r['login']: r for r in rows}
    gid = payload.get('group')
    if action in ('group_create', 'group_rename'):
        name = payload.get('name')
        if not isinstance(name, str) or not name.strip() or len(name.strip()) > 80:
            raise ValueError(tr('backend.favorites.invalidGroupName', 'Nom de groupe invalide'))
        name = name.strip()
        if any(g['name'].casefold() == name.casefold() and (action == 'group_create' or g['id'] != gid) for g in groups):
            raise ValueError(tr('backend.favorites.groupExists', 'Groupe déjà présent'))
        if action == 'group_create':
            groups.append({'id': secrets.token_hex(12), 'name': name})
        elif gid in by_group and gid != 'ungrouped':
            by_group[gid]['name'] = name
        else:
            raise ValueError(tr('backend.favorites.invalidGroup', 'Groupe invalide'))
    elif action == 'group_delete':
        if gid not in by_group or gid == 'ungrouped':
            raise ValueError(tr('backend.favorites.protectedGroup', 'Groupe protégé ou inconnu'))
        groups.remove(by_group[gid])
        for row in rows:
            if row['groupId'] == gid:
                row['groupId'] = 'ungrouped'
    elif action == 'group_move':
        before = payload.get('before')
        if gid not in by_group or before == gid or (before is not None and before not in by_group):
            raise ValueError(tr('backend.favorites.invalidPosition', 'Position invalide'))
        group = by_group[gid]
        groups.remove(group)
        groups.insert(len(groups) if before is None else groups.index(by_group[before]), group)
    elif action == 'add_local':
        login = normalize(payload.get('login'))
        if login not in by_login:
            rows.append({'id': None, 'login': login, 'groupId': 'ungrouped'})
            if not data['selected']:
                data['selected'] = login
        clear_exclusion(data, login, by_login.get(login, {}).get('id'))
    elif action in ('move_many', 'remove_many'):
        logins = payload.get('logins')
        if not isinstance(logins, list) or not logins or any(not isinstance(x, str) or x not in by_login for x in logins) or len(set(logins)) != len(logins):
            raise ValueError(tr('backend.favorites.staleSelection', 'Sélection périmée ou invalide'))
        chosen = set(logins)
        moving = [r for r in rows if r['login'] in chosen]
        remaining = [r for r in rows if r['login'] not in chosen]
        if action == 'remove_many':
            for row in moving:
                identity = row['id']
                data.setdefault('excludedLogins', {})[row['login']] = identity
                if identity and identity not in data['excludedIds']:
                    data['excludedIds'].append(identity)
            if data['selected'] in chosen:
                data['selected'] = remaining[0]['login'] if remaining else ''
        else:
            before = payload.get('before')
            if gid not in by_group or (before is not None and (before in chosen or before not in by_login or by_login[before]['groupId'] != gid)):
                raise ValueError(tr('backend.favorites.invalidDestination', 'Destination invalide'))
            for row in moving:
                row['groupId'] = gid
            index = len(remaining) if before is None else remaining.index(by_login[before])
            remaining[index:index] = moving
        data['favorites'] = remaining
    else:
        raise ValueError(tr('backend.favorites.invalidAction', 'Action invalide'))


def transact(path, action, value='', detailed=False):
    """Serialize read/modify/write across native and legacy clients."""
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    fd = os.open(path.with_suffix('.lock'), os.O_CREAT | os.O_RDWR, 0o600)
    with os.fdopen(fd, 'r+') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        data = read_model(path)
        if action == 'resolve_ids':
            # Apply only to current unresolved favorites; never resurrect removed rows.
            used = {row['id'] for row in data['favorites'] if row['id']}
            for row in data['favorites']:
                identity = value.get(row['login'])
                if row['id'] is None and valid_id(identity) and identity not in used:
                    row['id'] = identity
                    used.add(identity)
                    clear_exclusion(data, row['login'], identity)
            # A profile result already in flight may identify a removed login.
            for login, excluded_id in data.get('excludedLogins', {}).items():
                identity = value.get(login)
                if excluded_id is None and valid_id(identity) and identity not in used:
                    data['excludedLogins'][login] = identity
                    if identity not in data['excludedIds']:
                        data['excludedIds'].append(identity)
        elif action == 'import':
            merge_followed(data, value)
        elif action in ORGANIZE:
            organize(data, action, value)
        elif action != 'load':
            updated = change(projection(data), action, value)
            existing = {x['login']: x for x in data['favorites']}
            channel = normalize(value)
            if action == 'remove':
                identity = existing[channel]['id']
                data.setdefault('excludedLogins', {})[channel] = identity
                if identity and identity not in data['excludedIds']:
                    data['excludedIds'].append(identity)
            elif action == 'add':
                clear_exclusion(data, channel, existing.get(channel, {}).get('id'))
            data['favorites'] = [existing.get(c, {'id': None, 'login': c, 'groupId': 'ungrouped'})
                                 for c in updated['channels']]
            data['selected'] = updated['selected']
        if action != 'load' or not path.exists() or 'schemaVersion' not in json.loads(path.read_text(encoding='utf-8')):
            save(path, data)
        result = projection(data)
        if detailed:
            result.update(groups=data['groups'], favorites=data['favorites'])
        return result


def render(data, message=''):
    selected = data['selected']
    lang = get_translator().locale
    options = ''.join(f'<option value="{html.escape(c)}"{" selected" if c == selected else ""}>{html.escape(c)}</option>' for c in data['channels'])
    if selected:
        player = 'https://player.twitch.tv/?' + urlencode({'channel': selected, 'parent': '127.0.0.1', 'autoplay': 'false', 'muted': 'true'})
        chat = f'https://www.twitch.tv/embed/{selected}/chat?' + urlencode({'parent': '127.0.0.1', 'darkpopout': ''})
        player_title = html.escape(tr('backend.favorites.html.playerTitle', 'Lecteur Twitch'), quote=True)
        chat_title = html.escape(tr('backend.favorites.html.chatTitle', 'Chat Twitch'), quote=True)
        small_msg = html.escape(tr('backend.favorites.html.windowTooSmall', 'Fenêtre trop petite : agrandis-la pour respecter la taille minimale du lecteur Twitch (400 × 300).'))
        content = f'''<section class="panes"><article><h2>LIVE · {html.escape(selected)}</h2><iframe title="{player_title}" src="{html.escape(player, quote=True)}" allow="autoplay; fullscreen" allowfullscreen referrerpolicy="origin"></iframe></article><article><h2>CHAT · {html.escape(selected)}</h2><iframe title="{chat_title}" src="{html.escape(chat, quote=True)}" referrerpolicy="origin"></iframe></article></section><div class="small">{small_msg}</div>'''
    else:
        empty_msg = html.escape(tr('backend.favorites.html.empty', 'Ajoute ton premier favori pour afficher le stream et le chat côte à côte.'))
        content = f'<section class="empty">{empty_msg}</section>'
    fav_aria = html.escape(tr('backend.favorites.html.favoritesAria', 'Chaînes favorites'), quote=True)
    watch_lbl = html.escape(tr('backend.favorites.html.watch', 'Regarder'))
    remove_lbl = html.escape(tr('backend.favorites.html.remove', 'Retirer'))
    controls = f'''<form method="post"><select name="channel" aria-label="{fav_aria}">{options}</select><button name="action" value="select">{watch_lbl}</button><button name="action" value="remove" class="remove">{remove_lbl}</button></form>''' if options else ''
    page_title = html.escape(tr('backend.favorites.html.title', 'EdgeDeck Favoris'))
    placeholder = html.escape(tr('backend.favorites.html.inputPlaceholder', 'Pseudo ou URL Twitch'), quote=True)
    add_aria = html.escape(tr('backend.favorites.html.addAria', 'Ajouter un favori'), quote=True)
    add_btn = html.escape(tr('backend.favorites.html.addButton', '+ Ajouter'))
    status_txt = html.escape(tr('backend.favorites.html.statusCount', f"{len(data['channels'])} favori(s) · lecture manuelle", count=len(data['channels'])))
    return f'''<!doctype html><html lang="{html.escape(lang, quote=True)}"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>{page_title}</title><style>
*{{box-sizing:border-box}}html,body{{margin:0;width:100%;height:100%;color:#e2edf9;background:#090e18;font-family:system-ui,sans-serif}}body{{display:flex;flex-direction:column;gap:8px;padding:8px}}header{{display:flex;align-items:center;gap:12px;flex-wrap:wrap;background:#121c2c;border:1px solid #26364d;border-radius:8px;padding:8px}}form{{display:flex;gap:6px;align-items:center;margin:0}}input,select,button{{font:inherit;border:1px solid #40516a;background:#192437;color:#e2edf9;border-radius:6px;padding:7px 10px;min-height:36px}}input{{width:235px;max-width:48vw}}button{{background:#63e6e2;color:#07131d;font-weight:650;cursor:pointer}}button.remove{{background:#192437;color:#e2edf9}}select{{max-width:230px}}.status{{margin-left:auto;color:#b7a0ff}}.panes{{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:10px;flex:1;min-height:0}}article{{display:flex;flex-direction:column;min-width:0;min-height:0;background:#121c2c;border:1px solid #26364d;border-radius:8px;padding:6px}}h2{{font-size:14px;color:#b7a0ff;margin:3px 4px 7px}}iframe{{display:block;border:0;width:100%;flex:1;min-height:0;background:#0e0e10}}.empty,.small{{flex:1;display:grid;place-items:center;text-align:center;padding:20px;color:#9baec8}}.small{{display:none}}.error{{color:#ff9baa;margin:0}}
@media(max-width:899px),(max-height:499px){{.panes{{display:none}}.small{{display:grid}}}}
</style></head><body><header><form method="post"><input name="channel" placeholder="{placeholder}" aria-label="{add_aria}" required maxlength="120" autocomplete="off"><button name="action" value="add">{add_btn}</button></form>{controls}<span class="status">{status_txt}</span></header>{'<p class="error">'+html.escape(message)+'</p>' if message else ''}{content}</body></html>'''


class Handler(BaseHTTPRequestHandler):
    timeout = 5
    def log_message(self, *_): pass  # Never log the per-session capability URL.

    def valid(self):
        return self.headers.get('Host') == self.server.host and self.path == self.server.route

    def reply(self, body, code=200):
        payload = body.encode('utf-8')
        self.send_response(code)
        self.send_header('Content-Type', 'text/html; charset=utf-8')
        self.send_header('Content-Length', str(len(payload)))
        self.send_header('Cache-Control', 'no-store')
        self.send_header('Referrer-Policy', 'origin')
        self.send_header('X-Content-Type-Options', 'nosniff')
        self.send_header('Content-Security-Policy', "default-src 'none'; style-src 'unsafe-inline'; frame-src https://player.twitch.tv https://www.twitch.tv; form-action 'self'; frame-ancestors 'none'; base-uri 'none'")
        self.end_headers(); self.wfile.write(payload)

    def do_GET(self):
        if not self.valid(): return self.reply('Not found', 404)
        try: self.reply(render(load(self.server.config)))
        except (ValueError, TypeError, OSError): self.reply(tr('backend.favorites.html.unreadableFileCheck', 'Fichier de favoris illisible. Vérifier favorites.json.'), 500)

    def do_POST(self):
        if not self.valid(): return self.reply('Not found', 404)
        if self.headers.get('Origin') != 'http://' + self.server.host: return self.reply('Forbidden', 403)
        try:
            n = int(self.headers.get('Content-Length', '0'))
            if not 0 < n <= 2048: return self.reply('Invalid request', 400)
            if self.headers.get_content_type() != 'application/x-www-form-urlencoded': return self.reply('Invalid content type', 415)
            form = parse_qs(self.rfile.read(n).decode(), max_num_fields=4)
            transact(self.server.config, form.get('action', [''])[0], form.get('channel', [''])[0])
        except (ValueError, TypeError, OSError) as exc:
            try: return self.reply(render(load(self.server.config), tr('backend.favorites.html.actionFailed', 'Action impossible : vérifie le pseudo ou le fichier local.')), 400)
            except (ValueError, TypeError, OSError): return self.reply(tr('backend.favorites.html.unreadableFile', 'Fichier de favoris illisible.'), 500)
        self.send_response(303); self.send_header('Location', self.server.route); self.send_header('Content-Length', '0'); self.end_headers()


def make_server(config=CONFIG):
    server = HTTPServer(('127.0.0.1', 0), Handler)
    server.host = f'127.0.0.1:{server.server_port}'
    server.route = '/' + secrets.token_hex(24) + '/'
    server.config = config
    return server


if __name__ == '__main__':
    with make_server() as server:
        print(json.dumps({'url': 'http://' + server.host + server.route}), flush=True)
        try: server.serve_forever()
        except KeyboardInterrupt: pass
