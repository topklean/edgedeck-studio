#!/usr/bin/env python3
"""Local multi-account YouTube (Google OAuth 2.0) operations.

JSON lines emitted to stdout contain public channel identity and OAuth authorize
URL only — never client secrets, access tokens, or refresh tokens.
"""
from __future__ import annotations

import json
import sys
import urllib.error

import youtube_auth as auth
from backend_protocol import emit

try:
    from i18n import tr
except ImportError:
    from backend.i18n import tr


def account_entry(info: dict) -> dict:
    cid = info.get('channel_id', '')
    if not auth.valid_channel_id(cid):
        raise auth.AuthRequired(tr('backend.youtubeAccount.identityUnverifiable', 'Identité YouTube non vérifiable.'))
    scopes = info.get('scopes') if isinstance(info.get('scopes'), list) else []
    has_write = auth.SCOPE_WRITE in scopes
    has_read = has_write or (auth.SCOPE_READ in scopes)
    return {
        'connected': True,
        'has_token': True,
        'channel_id': cid,
        'title': str(info.get('title') or ''),
        'handle': str(info.get('handle') or ''),
        'read': has_read,
        'write': has_write,
        'message': tr('backend.youtubeAccount.verified', 'Compte YouTube vérifié.'),
    }


def _offline_entry(cid: str, title: str, handle: str, message: str) -> dict:
    return {
        'connected': False,
        'has_token': True,
        'channel_id': cid,
        'title': title or '',
        'handle': handle or '',
        'read': False,
        'write': False,
        'message': message,
    }


def _app_meta(cfg: dict | None) -> dict:
    if not cfg:
        return {'configured': False, 'client_id_hint': '', 'has_secret': False, 'auth_method': 'browser'}
    return {
        'configured': True,
        'client_id_hint': auth.mask_client_id(cfg.get('client_id', '')),
        'has_secret': bool(cfg.get('client_secret')),
        'auth_method': auth.normalize_auth_method(cfg.get('auth_method', 'browser')),
    }


def disconnected(message: str, cfg: dict | None = None, accounts: list | None = None) -> dict:
    rows = list(accounts) if isinstance(accounts, list) else []
    meta = _app_meta(cfg)
    return {
        'type': 'account',
        **meta,
        'connected': False,
        'has_token': bool(rows),
        'channel_id': '',
        'title': '',
        'handle': '',
        'read': False,
        'write': False,
        'message': message,
        'accounts': rows,
    }


def _summarize(entries: list, cfg: dict | None) -> dict:
    if not entries:
        return disconnected(tr('backend.youtubeAccount.noneConnected', 'Aucun compte YouTube connecté.'), cfg=cfg, accounts=[])
    meta = _app_meta(cfg)
    primary = next((e for e in entries if e.get('connected')), entries[0])
    return {
        'type': 'account',
        **meta,
        'accounts': entries,
        **primary,
    }


def _inspect_single_account(cfg: dict, cid: str, stored: dict) -> dict:
    title = str(stored.get('title') or '')
    handle = str(stored.get('handle') or '')
    try:
        _, info = auth.token_info(cfg, cid)
        return account_entry(info)
    except auth.AuthRequired:
        return _offline_entry(cid, title, handle, tr('backend.youtubeAccount.renewOrInaccessible', 'Autorisation YouTube à renouveler ou fichier de jeton inaccessible.'))
    except urllib.error.HTTPError as error:
        with error:
            return _offline_entry(cid, title, handle, tr('backend.youtubeAccount.retryIdentity', 'Identité non vérifiable actuellement. Réessayer.'))
    except Exception:
        return _offline_entry(cid, title, handle, tr('backend.youtubeAccount.retryIdentity', 'Identité non vérifiable actuellement. Réessayer.'))


def inspect() -> dict:
    try:
        cfg = auth.load_app_config()
    except auth.AuthRequired:
        return disconnected(tr('backend.youtubeAccount.configureApp', 'Application Google OAuth à configurer (Client ID Desktop).'), cfg=None)
    except Exception:
        return disconnected(tr('backend.youtubeAccount.invalidConfig', 'Configuration Google OAuth invalide.'), cfg=None)
    try:
        store = auth.load_accounts_store()
    except auth.AuthRequired:
        return disconnected(tr('backend.youtubeAccount.renewOrInaccessible', 'Autorisation YouTube à renouveler ou fichier de jeton inaccessible.'), cfg=cfg)
    except Exception:
        return disconnected(tr('backend.youtubeAccount.retryIdentity', 'Identité non vérifiable actuellement. Réessayer.'), cfg=cfg)
    entries = []
    if store['order']:
        with auth.account_lock(exclusive=False, timeout=0):
            for cid in store['order']:
                entries.append(_inspect_single_account(cfg, cid, store['accounts'][cid]))
    return _summarize(entries, cfg=cfg)


def save_config_from_payload(payload: dict) -> dict:
    if not isinstance(payload, dict):
        raise ValueError(tr('backend.youtubeAccount.invalidConfig', 'Configuration Google OAuth invalide.'))
    with auth.account_lock():
        auth.save_app_config(
            payload.get('client_id', ''),
            payload.get('client_secret', ''),
            keep_secret=payload.get('keep_secret') is True,
            auth_method=payload.get('auth_method'),
            keep_client_id=payload.get('keep_client_id') is True,
        )
    result = inspect()
    result['feedback'] = tr('backend.youtubeAccount.configSaved', 'Identifiants Google OAuth enregistrés (mode 600).')
    return result


def import_config_from_payload(payload: dict) -> dict:
    if not isinstance(payload, dict):
        raise ValueError(tr('backend.youtubeAccount.importInvalidFile', 'Fichier JSON Google Cloud invalide ou introuvable.'))
    with auth.account_lock():
        auth.import_google_client_json(
            payload.get('path', ''),
            auth_method=payload.get('auth_method'),
        )
    result = inspect()
    result['feedback'] = tr('backend.youtubeAccount.configImported', 'Fichier Google OAuth importé et enregistré (mode 600, partagé entre profils).')
    return result


def clear_config() -> dict:
    with auth.account_lock():
        auth.clear_app_config()
    result = inspect()
    result['feedback'] = tr('backend.youtubeAccount.configCleared', 'Identifiants Google OAuth supprimés.')
    return result


def change(operation: str, channel_id: str | None = None) -> dict:
    if channel_id is not None and channel_id != '' and not auth.valid_channel_id(channel_id):
        raise auth.AuthRequired(tr('backend.youtubeAccount.invalidAccountId', 'Identifiant de chaîne YouTube invalide.'))
    with auth.account_lock():
        if operation == 'disconnect':
            if channel_id:
                auth.remove_account_token(channel_id)
            else:
                store = auth.load_accounts_store()
                if store['order']:
                    auth.remove_account_token(store['order'][0])
        else:
            cfg = auth.load_app_config()
            use_device = operation in ('authorize-device', 'add-device') or (
                operation in ('authorize', 'add') and cfg.get('auth_method') == 'device'
            )
            if use_device:
                tok, info = auth.authorize_device(cfg, report=emit)
            else:
                tok, info = auth.authorize(cfg, report=emit)
            auth.save_account_token(info['channel_id'], info['title'], info['handle'], tok, cfg)
    result = inspect()
    if operation == 'disconnect' and not result['accounts']:
        result['message'] = tr('backend.youtubeAccount.disconnectedLocally', 'Compte YouTube déconnecté localement.')
    return result


def main(argv=None) -> int:
    operation = sys.argv[1:] if argv is None else list(argv)
    try:
        if operation == ['status']:
            emit(inspect())
        elif operation == ['save-config']:
            raw = sys.stdin.readline()
            payload = json.loads(raw) if raw.strip() else {}
            emit(save_config_from_payload(payload))
        elif operation == ['import-config']:
            raw = sys.stdin.readline()
            payload = json.loads(raw) if raw.strip() else {}
            emit(import_config_from_payload(payload))
        elif operation == ['clear-config']:
            emit(clear_config())
        elif operation in (['authorize'], ['add'], ['authorize-device'], ['add-device'], ['disconnect']):
            emit(change(operation[0]))
        elif len(operation) == 2 and operation[0] in ('authorize', 'authorize-device', 'disconnect'):
            emit(change(operation[0], operation[1]))
        else:
            emit({'type': 'error', 'message': tr('backend.youtubeAccount.invalidCommand', 'Commande compte YouTube invalide.')})
            return 2
    except ValueError as err:
        emit({'type': 'error', 'message': str(err)})
        return 1
    except auth.AuthRequired as err:
        emit({'type': 'error', 'message': str(err) or tr('backend.youtubeAccount.authFailedOrBusy', 'Autorisation YouTube impossible ou expirée. Réessayer.')})
        return 1
    except urllib.error.HTTPError as error:
        with error:
            emit({'type': 'error', 'message': tr('backend.youtubeAccount.httpError', f'YouTube HTTP {error.code} : opération non confirmée.', code=error.code)})
            return 1
    except Exception:
        emit({'type': 'error', 'message': tr('backend.youtubeAccount.opUnconfirmed', 'Opération compte YouTube non confirmée. Réessayer.')})
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
