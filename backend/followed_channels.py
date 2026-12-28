"""Explicit additive import using the existing authenticated Twitch account."""
import time
from urllib.parse import urlencode

import chat_auth as auth
from favorites import LOGIN, valid_id, transact

try:
    from i18n import tr
except ImportError:
    from backend.i18n import tr


def fetch_followed(cfg, token, user_id):
    """Collect every page before the caller may start a local transaction."""
    rows = {}
    logins = {}
    cursors = set()
    cursor = None
    deadline = time.monotonic() + 120
    for _ in range(1000):
        if time.monotonic() >= deadline:
            raise TimeoutError(tr('backend.followed.timeout', 'Import Twitch trop long'))
        params = {'user_id': user_id, 'first': 100}
        if cursor is not None:
            params['after'] = cursor
        page = auth.http(auth.HELIX + 'channels/followed?' + urlencode(params),
                         headers=auth.headers(cfg, token))
        data, pagination = page['data'], page['pagination']
        if not isinstance(data, list) or len(data) > 100 or not isinstance(pagination, dict):
            raise ValueError(tr('backend.followed.invalidPage', 'Page Twitch invalide'))
        for row in data:
            uid, login = row['broadcaster_id'], row['broadcaster_login']
            if not valid_id(uid) or not isinstance(login, str) or not LOGIN.fullmatch(login):
                raise ValueError(tr('backend.followed.invalidIdentity', 'Identité Twitch invalide'))
            if rows.get(uid, login) != login or logins.get(login, uid) != uid:
                raise ValueError(tr('backend.followed.conflictingIdentities', 'Identités Twitch contradictoires'))
            rows[uid] = login
            logins[login] = uid
        if not pagination:
            return list(rows.items())
        cursor = pagination.get('cursor')
        if not isinstance(cursor, str) or not cursor or cursor in cursors:
            raise ValueError(tr('backend.followed.invalidPagination', 'Pagination Twitch invalide'))
        cursors.add(cursor)
    raise ValueError(tr('backend.followed.paginationTooLong', 'Pagination Twitch trop longue'))


def import_followed(path, expected_user_id, detailed=False):
    if not valid_id(expected_user_id):
        raise auth.AuthRequired(tr('backend.followed.accountUnverified', 'Compte Twitch non vérifié.'))
    # Prevent a concurrent account switch until the local merge is committed.
    with auth.account_lock('.account.lock', exclusive=False):
        cfg = auth.config()
        token, info = auth.token_info(cfg, account_id=expected_user_id)
        scopes = info.get('scopes')
        if info.get('user_id') != expected_user_id or not isinstance(scopes, list) or auth.FOLLOWS_SCOPE not in scopes:
            raise auth.AuthRequired(tr('backend.followed.authorizeFollows', 'Autorise la lecture des suivis dans Studio → Comptes.'))
        rows = fetch_followed(cfg, token, expected_user_id)
        return transact(path, 'import', rows, detailed=detailed)
