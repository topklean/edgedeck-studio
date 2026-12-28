#!/usr/bin/env python3
"""Local multi-account Twitch operations. JSON lines contain public identity and device user code only."""
import re
import sys
import urllib.error

import chat_auth as auth
from backend_protocol import emit

try:
    from i18n import tr
except ImportError:
    from backend.i18n import tr


account_lock = auth.account_lock


def account_entry(info):
    login = info.get('login', '')
    uid = info.get('user_id', '')
    if not isinstance(login, str) or not re.fullmatch(r'[a-z0-9_]{1,25}', login) or not isinstance(uid, str) or not uid.isdecimal():
        raise auth.AuthRequired(tr('backend.twitchAccount.identityUnverifiable', 'Identité Twitch non vérifiable.'))
    scopes = info.get('scopes', [])
    return dict(connected=True, has_token=True, login=login, user_id=uid,
                read=auth.SCOPE in scopes, write=auth.WRITE_SCOPE in scopes, follows=auth.FOLLOWS_SCOPE in scopes,
                message=tr('backend.twitchAccount.verified', 'Compte Twitch vérifié.'))


def identity(info, accounts=None):
    entry = account_entry(info)
    rows = list(accounts) if isinstance(accounts, list) else [entry]
    return dict(type='account', configured=True, accounts=rows, **entry)


def disconnected(message, configured=True, accounts=None):
    rows = list(accounts) if isinstance(accounts, list) else []
    has_tok = auth.TOKEN_FILE.exists() or bool(rows)
    return dict(type='account', configured=configured, connected=False, has_token=has_tok,
                login='', user_id='', read=False, write=False, follows=False,
                message=message, accounts=rows)


def _offline_entry(uid, login, message):
    return dict(connected=False, has_token=True, login=login or '', user_id=uid,
                read=False, write=False, follows=False, message=message)


def _summarize(entries, configured=True):
    if not entries:
        return disconnected(tr('backend.twitchAccount.noneConnected', 'Aucun compte chat connecté.'), configured=configured, accounts=[])
    primary = next((e for e in entries if e.get('connected')), entries[0])
    if primary.get('connected'):
        return dict(type='account', configured=configured, accounts=entries, **primary)
    return dict(type='account', configured=configured, connected=False, has_token=True,
                login=primary.get('login', ''), user_id=primary.get('user_id', ''),
                read=False, write=False, follows=False,
                message=primary.get('message', tr('backend.twitchAccount.renewAuth', 'Autorisation Twitch à renouveler.')), accounts=entries)


def _inspect_single_account(cfg, uid, login_hint=''):
    try:
        _, info = auth.token_info(cfg, account_id=uid)
        return account_entry(info)
    except auth.AuthRequired:
        return _offline_entry(uid, login_hint, tr('backend.twitchAccount.renewOrInaccessible', 'Autorisation Twitch à renouveler ou fichier de jeton inaccessible.'))
    except urllib.error.HTTPError as error:
        with error:
            return _offline_entry(uid, login_hint, tr('backend.twitchAccount.retryIdentity', 'Identité non vérifiable actuellement. Réessayer.'))
    except Exception:
        return _offline_entry(uid, login_hint, tr('backend.twitchAccount.retryIdentity', 'Identité non vérifiable actuellement. Réessayer.'))


def inspect():
    try:
        cfg = auth.config()
    except auth.AuthRequired:
        return disconnected(tr('backend.twitchAccount.configureApp', 'Application Twitch à configurer : python3 backend/configure_twitch.py'), False)
    except Exception:
        return disconnected(tr('backend.twitchAccount.invalidConfig', 'Configuration Twitch invalide ou inaccessible.'), False)
    store = None
    try:
        if auth.accounts_file().exists():
            store = auth.load_accounts_store()
    except auth.AuthRequired:
        return disconnected(tr('backend.twitchAccount.renewOrInaccessible', 'Autorisation Twitch à renouveler ou fichier de jeton inaccessible.'))
    except Exception:
        return disconnected(tr('backend.twitchAccount.retryIdentity', 'Identité non vérifiable actuellement. Réessayer.'))
    entries = []
    seen = set()
    if store and store['order']:
        with account_lock('.account.lock', exclusive=False, timeout=0):
            for uid in store['order']:
                entry = _inspect_single_account(cfg, uid, store['accounts'][uid].get('login', ''))
                entries.append(entry)
                seen.add(uid)
    if auth.TOKEN_FILE.exists():
        try:
            with account_lock('.account.lock', exclusive=False, timeout=0):
                _, info = auth.token_info(cfg)
            legacy = account_entry(info)
            if legacy['user_id'] not in seen:
                entries.insert(0, legacy)
                seen.add(legacy['user_id'])
        except auth.AuthRequired:
            if not entries:
                return disconnected(tr('backend.twitchAccount.renewOrInaccessible', 'Autorisation Twitch à renouveler ou fichier de jeton inaccessible.'))
        except urllib.error.HTTPError as error:
            with error:
                if not entries:
                    return disconnected(tr('backend.twitchAccount.retryIdentity', 'Identité non vérifiable actuellement. Réessayer.'))
        except Exception:
            if not entries:
                return disconnected(tr('backend.twitchAccount.retryIdentity', 'Identité non vérifiable actuellement. Réessayer.'))
    return _summarize(entries, configured=True)


def _seed_legacy_account(cfg):
    """Preserve an existing legacy chat-token.json inside twitch-accounts.json before adding another account."""
    if auth.accounts_file().exists() or not auth.TOKEN_FILE.exists():
        return None
    if auth.TOKEN_FILE.stat().st_mode & 0o077:
        return None
    try:
        legacy_token, info = auth._legacy_token_info(cfg)
        entry = account_entry(info)
        auth.save_account_token(entry['user_id'], entry['login'], legacy_token, cfg,
                                update_legacy=False, legacy_owner=entry['user_id'])
        return entry['user_id']
    except Exception:
        return None


def _sync_legacy_token_from_store(store):
    if store['order']:
        first = store['accounts'][store['order'][0]]
        auth.save_token(first, {'client_id': first['client_id']})
    else:
        auth.TOKEN_FILE.unlink(missing_ok=True)


def change(operation, account_id=None):
    # Wait for existing sends and both EventSub workers to exit; refuse if another
    # instance still owns them. Keep existing tokens until authorization succeeds.
    if account_id is not None and account_id != '' and not auth.valid_account_id(account_id):
        raise auth.AuthRequired(tr('backend.twitchAccount.invalidAccountId', 'Identifiant de compte Twitch invalide.'))
    with account_lock('.account.lock'), account_lock('.lock'), account_lock('.favorite.lock'):
        if operation == 'disconnect':
            with account_lock('.refresh.lock'):
                if account_id:
                    cfg = None
                    try:
                        cfg = auth.config()
                    except Exception:
                        cfg = None
                    if cfg and not auth.accounts_file().exists() and auth.TOKEN_FILE.exists():
                        _seed_legacy_account(cfg)
                    if auth.accounts_file().exists():
                        store = auth.remove_account_token(account_id)
                        _sync_legacy_token_from_store(store)
                    else:
                        auth.TOKEN_FILE.unlink(missing_ok=True)
                else:
                    auth.TOKEN_FILE.unlink(missing_ok=True)
                    if auth.accounts_file().exists():
                        store = auth.load_accounts_store()
                        if store['order']:
                            store = auth.remove_account_token(store['order'][0])
                            _sync_legacy_token_from_store(store)
        else:
            with account_lock('.refresh.lock'):
                cfg = auth.config()
                seeded_owner = None
                if operation == 'add' or account_id:
                    seeded_owner = _seed_legacy_account(cfg)
                data, info = auth.authorize(write=True, follows=True, report=emit,
                                            check_info=account_entry, save_legacy=False, return_token=True)
                entry = account_entry(info)
                store = auth.load_accounts_store()
                owner_hint = seeded_owner or (entry['user_id'] if not store['order'] and not store.get('legacyFavoritesOwner') else None)
                should_update_legacy = (operation == 'authorize' and not account_id) or not auth.TOKEN_FILE.exists() or (bool(store['order']) and store['order'][0] == entry['user_id'])
                auth.save_account_token(entry['user_id'], entry['login'], data, cfg,
                                        update_legacy=should_update_legacy, legacy_owner=owner_hint)
            if operation == 'authorize' and not account_id and not auth.load_accounts_store()['order'][1:]:
                return identity(info, [entry])
    result = inspect()
    if operation == 'disconnect' and not result['accounts']:
        return disconnected(tr('backend.twitchAccount.disconnectedLocally', 'Compte chat déconnecté localement.'), configured=result['configured'], accounts=[])
    return result


def main():
    operation = sys.argv[1:]
    try:
        if operation == ['status']:
            emit(inspect())
        elif operation in (['authorize'], ['add'], ['disconnect']):
            emit(change(operation[0]))
        elif len(operation) == 2 and operation[0] in ('authorize', 'disconnect'):
            emit(change(operation[0], operation[1]))
        else:
            emit(dict(type='error', message=tr('backend.twitchAccount.invalidCommand', 'Commande compte invalide.'))); return 2
    except auth.AuthRequired:
        emit(dict(type='error', message=tr('backend.twitchAccount.authFailedOrBusy', 'Autorisation impossible ou expirée, ou chat occupé. Réessayer.'))); return 1
    except urllib.error.HTTPError as error:
        with error:
            emit(dict(type='error', message=tr('backend.twitchAccount.httpError', f'Twitch HTTP {error.code} : opération non confirmée.', code=error.code))); return 1
    except Exception:
        emit(dict(type='error', message=tr('backend.twitchAccount.opUnconfirmed', 'Opération compte non confirmée. Réessayer.'))); return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
