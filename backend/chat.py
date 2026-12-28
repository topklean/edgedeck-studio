#!/usr/bin/env python3
"""Twitch EventSub chat and optional Helix write access. JSON lines."""
import collections
import datetime as dt
import fcntl
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
from backend_protocol import emit
import chat_auth as auth
from chat_auth import AuthRequired, HELIX, SCOPE, WRITE_SCOPE, authorize, config, headers, token_info
from twitch_transport import http
from chat_icons import BadgeCache, message_icons

try:
    from i18n import tr
except ImportError:
    from backend.i18n import tr

BADGES = BadgeCache()

WS = 'wss://eventsub.wss.twitch.tv/ws?keepalive_timeout_seconds=30'


class Revoked(Exception): pass


def status(message, channel=''):
    emit(dict(type='status', message=message, channel=channel))


def chat_message(packet, badge_catalog=None):
    event = packet['payload']['event']
    text = event['message']['text']
    color = event.get('color', '')
    if not re.fullmatch(r'#[0-9a-fA-F]{6}', color or ''): color = '#b7a0ff'
    try:
        stamp = dt.datetime.fromisoformat(packet['metadata']['message_timestamp'].replace('Z', '+00:00')).astimezone().strftime('%H:%M')
    except (ValueError, KeyError): stamp = dt.datetime.now().strftime('%H:%M')
    fragments, badges = message_icons(event, badge_catalog or {})
    return dict(type='message', message_id=str(event.get('message_id') or '')[:128], reply_sender=str((event.get('reply') or {}).get('parent_user_name') or '')[:100], sender=str(event['chatter_user_name'])[:100], body=str(text)[:2000], stamp=stamp, color=color, fragments=fragments, badges=badges)


def welcome(socket):
    packet = json.loads(socket.recv(timeout=10))
    if packet['metadata']['message_type'] != 'session_welcome': raise ValueError('Welcome missing')
    return packet['payload']['session']


def session(cfg, seen, connect, account_id=None, explicit_channel=False):
    token, info = token_info(cfg, account_id=account_id) if account_id else token_info(cfg)
    channel = cfg['channel'] if explicit_channel or not account_id else (info.get('login') or cfg['channel'])
    h = headers(cfg, token)
    users = http(HELIX + 'users?' + urllib.parse.urlencode({'login': channel}), headers=h)['data']
    if not users: raise AuthRequired(tr('backend.chat.channelNotFound', 'Chaîne Twitch introuvable • vérifier twitch.json'))
    condition = {'broadcaster_user_id': users[0]['id'], 'user_id': info['user_id']}
    # Preload outside the WebSocket welcome/subscription deadline.
    badge_catalog = BADGES.load(http, HELIX, h, condition['broadcaster_user_id'], cfg['client_id'])
    socket = connect(WS, open_timeout=10, close_timeout=2, ping_interval=None, max_size=2**20)
    try:
        ws = welcome(socket)
        response = http(HELIX + 'eventsub/subscriptions', headers=h, body={'type': 'channel.chat.message', 'version': '1', 'condition': condition,
                      'transport': {'method': 'websocket', 'session_id': ws['id']}})
        if not response.get('data'): raise ValueError('Subscription missing')
        status(tr('backend.chat.connectedLive', 'Connecté • messages en direct'), channel)
        checked = time.monotonic()
        while True:
            packet = json.loads(socket.recv(timeout=int(ws.get('keepalive_timeout_seconds') or 30)+5))
            meta = packet['metadata']; kind = meta['message_type']
            if kind == 'notification' and meta.get('subscription_type') == 'channel.chat.message':
                ident = meta['message_id']
                if ident not in seen:
                    emit(chat_message(packet, badge_catalog)); seen[ident] = None
                    if len(seen) > 2048: seen.popitem(last=False)
            elif kind == 'session_reconnect':
                url = packet['payload']['session']['reconnect_url']
                parsed = urllib.parse.urlsplit(url)
                if parsed.scheme != 'wss' or parsed.hostname != 'eventsub.wss.twitch.tv': raise ValueError('Reconnect URL')
                new = connect(url, open_timeout=10, close_timeout=2, ping_interval=None, max_size=2**20)
                try: new_ws = welcome(new)
                except Exception:
                    new.close(); raise
                socket.close(); socket, ws = new, new_ws
            elif kind == 'revocation':
                raise Revoked(tr('backend.chat.revoked', 'Abonnement chat révoqué • vérifier les autorisations Twitch'))
            if time.monotonic() - checked >= 1800:
                token, info = token_info(cfg, account_id=account_id) if account_id else token_info(cfg)
                checked = time.monotonic()
    finally:
        socket.close()


def run(channel_override=None, account_id=None):
    try:
        from websockets.sync.client import connect
    except ImportError:
        status(tr('backend.obsStream.missingWebsockets', 'Dépendance manquante : python-websockets')); return
    seen = collections.OrderedDict(); delay = 5; previous = None
    while True:
        try:
            cfg = dict(config())
            if channel_override: cfg['channel'] = channel_override
            target_key = (account_id or '', cfg['channel'])
            if target_key != previous:
                seen.clear(); previous = target_key
            status(tr('backend.chat.connecting', 'Connexion au chat…'), channel_override or ('' if account_id else cfg['channel']))
            session(cfg, seen, connect, account_id=account_id, explicit_channel=bool(channel_override))
        except (AuthRequired, Revoked) as e:
            status(str(e), channel_override or ''); time.sleep(30); delay = 5
        except urllib.error.HTTPError as e:
            e.close()  # code and headers remain available; the response body is not needed.
            if e.code in (401, 403):
                status(tr('backend.chat.accessDenied', 'Accès Twitch refusé • relancer chat.py authorize'), channel_override or '')
                time.sleep(60); continue
            reset = e.headers.get('Ratelimit-Reset')
            try: retry = max(0, int(reset) - int(time.time())) if reset else 0
            except ValueError: retry = 0
            wait = max(delay, min(3600, retry)) if e.code == 429 else delay
            status(tr('backend.chat.httpReconnect', f'Twitch HTTP {e.code} • reconnexion dans {wait} s', code=e.code, seconds=wait), channel_override or '')
            time.sleep(wait); delay = min(60, delay * 2)
        except Exception as e:
            # Never log exception strings: they may contain request credentials.
            status(tr('backend.chat.unavailableRetry', f'Chat indisponible ({type(e).__name__}) • nouvel essai dans {delay} s', error=type(e).__name__, seconds=delay), channel_override or '')
            time.sleep(delay); delay = min(60, delay * 2)


def main():
    args = sys.argv[1:]
    override = None
    account_id = None
    is_authorize = args in (['authorize'], ['authorize', '--write'])
    if not is_authorize and args:
        i = 0
        while i < len(args):
            if args[i] == '--channel' and i + 1 < len(args) and override is None:
                override = args[i + 1].lower()
                if not re.fullmatch(r'[a-z0-9_]{1,25}', override):
                    status(tr('backend.chat.invalidLogin', 'Pseudo Twitch invalide')); return 1
                i += 2
            elif args[i] == '--account' and i + 1 < len(args) and account_id is None:
                account_id = args[i + 1]
                if not auth.valid_account_id(account_id):
                    status(tr('backend.chat.invalidAccount', 'Compte Twitch invalide')); return 1
                i += 2
            else:
                print('Usage: chat.py [authorize [--write] | [--account ID] [--channel LOGIN]]', file=sys.stderr); return 2
    auth.TOKEN_FILE.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    # Own chat and authorization share the legacy lock. Favorite and per-account
    # workers use distinct lifetime locks while sharing the refresh lock.
    if account_id:
        suffix = f'.favorite-{account_id}.lock' if override else f'.account-{account_id}.lock'
    else:
        suffix = '.favorite.lock' if override else '.lock'
    lock_path = auth.TOKEN_FILE.with_suffix(suffix)
    fd = os.open(lock_path, os.O_CREAT | os.O_RDWR, 0o600)
    with os.fdopen(fd, 'w') as lock:
        try: fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            if is_authorize: print(tr('backend.chat.stopEdgeDeckBeforeAuth', 'Arrête EdgeDeck avant de lancer l’autorisation.')); return 1
            status(tr('backend.chat.alreadyActive', 'Chat déjà actif dans une autre instance')); return 0
        try:
            if is_authorize:
                fd2 = os.open(auth.TOKEN_FILE.with_suffix('.favorite.lock'), os.O_CREAT | os.O_RDWR, 0o600)
                with os.fdopen(fd2, 'w') as favorite_lock:
                    try: fcntl.flock(favorite_lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
                    except BlockingIOError:
                        print(tr('backend.chat.stopEdgeDeckBeforeAuth', 'Arrête EdgeDeck avant de lancer l’autorisation.')); return 1
                    # Fail immediately if an import or account change is running.
                    with auth.account_lock('.account.lock', timeout=0), auth.account_lock('.refresh.lock'):
                        authorize(write='--write' in args)
            else: run(override, account_id=account_id)
        except KeyboardInterrupt: pass
        except AuthRequired as e: print(str(e), file=sys.stderr); return 1
        except urllib.error.HTTPError as e:
            with e:
                print('Erreur : ' + type(e).__name__, file=sys.stderr); return 1
        except Exception as e: print('Erreur : ' + type(e).__name__, file=sys.stderr); return 1
    return 0

if __name__ == '__main__': sys.exit(main())
