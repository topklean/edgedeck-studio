#!/usr/bin/env python3
"""Local account operations. JSON lines contain public identity and device user code only."""
import re
import sys
import urllib.error

import chat_auth as auth
from backend_protocol import emit


account_lock = auth.account_lock


def identity(info):
    login = info.get('login', '')
    uid = info.get('user_id', '')
    if not isinstance(login, str) or not re.fullmatch(r'[a-z0-9_]{1,25}', login) or not isinstance(uid, str) or not uid.isdecimal():
        raise auth.AuthRequired('Identité Twitch non vérifiable.')
    scopes = info.get('scopes', [])
    return dict(type='account', configured=True, connected=True, has_token=True, login=login, user_id=uid,
                read=auth.SCOPE in scopes, write=auth.WRITE_SCOPE in scopes, follows=auth.FOLLOWS_SCOPE in scopes, message='Compte Twitch vérifié.')


def disconnected(message, configured=True):
    return dict(type='account', configured=configured, connected=False, has_token=auth.TOKEN_FILE.exists(), login='', user_id='', read=False, write=False, follows=False, message=message)


def inspect():
    try:
        cfg = auth.config()
    except auth.AuthRequired:
        return disconnected('Application Twitch à configurer : python3 backend/configure_twitch.py', False)
    except Exception:
        return disconnected('Configuration Twitch invalide ou inaccessible.', False)
    if not auth.TOKEN_FILE.exists():
        return disconnected('Aucun compte chat connecté.')
    try:
        with account_lock('.account.lock', exclusive=False, timeout=0):
            _, info = auth.token_info(cfg)
        return identity(info)
    except auth.AuthRequired:
        return disconnected('Autorisation Twitch à renouveler ou fichier de jeton inaccessible.')
    except urllib.error.HTTPError as error:
        with error:
            return disconnected('Identité non vérifiable actuellement. Réessayer.')
    except Exception:
        return disconnected('Identité non vérifiable actuellement. Réessayer.')


def change(operation):
    # Wait for existing sends and both EventSub workers to exit; refuse if another
    # instance still owns them. Keep the existing token until authorization succeeds.
    with account_lock('.account.lock'), account_lock('.lock'), account_lock('.favorite.lock'):
        if operation == 'disconnect':
            with account_lock('.refresh.lock'):
                auth.TOKEN_FILE.unlink(missing_ok=True)
            return disconnected('Compte chat déconnecté localement.')
        with account_lock('.refresh.lock'):
            info = auth.authorize(write=True, follows=True, report=emit, check_info=identity)
        return identity(info)


def main():
    operation = sys.argv[1:]
    try:
        if operation == ['status']:
            emit(inspect())
        elif operation in (['authorize'], ['disconnect']):
            emit(change(operation[0]))
        else:
            emit(dict(type='error', message='Commande compte invalide.')); return 2
    except auth.AuthRequired:
        emit(dict(type='error', message='Autorisation impossible ou expirée, ou chat occupé. Réessayer.')); return 1
    except urllib.error.HTTPError as error:
        with error:
            emit(dict(type='error', message=f'Twitch HTTP {error.code} : opération non confirmée.')); return 1
    except Exception:
        emit(dict(type='error', message='Opération compte non confirmée. Réessayer.')); return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
