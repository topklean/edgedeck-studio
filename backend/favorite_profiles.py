#!/usr/bin/env python3
"""Read public Twitch profiles and optional live status in batches; never emit OAuth credentials."""
import json
import sys
from urllib.parse import urlencode, urlsplit
from urllib.error import HTTPError
from twitch_transport import load_config, request
from favorites import normalize, HELIX_BATCH_SIZE, CONFIG, transact, ensure_account_favorites


def avatar_url(value):
    if not isinstance(value, str):
        return ''
    try:
        url = urlsplit(value)
        host = url.hostname or ''
        if (url.scheme == 'https' and not url.username and not url.password
                and url.port in (None, 443)
                and (host == 'static-cdn.jtvnw.net' or host.endswith('.jtvnw.net')
                     or host == 'twitchcdn.net' or host.endswith('.twitchcdn.net'))):
            return value
    except ValueError:
        pass
    return ''


def get_profiles(channels, *, include_live=False, diagnostics=None, identities=None):
    channels = list(dict.fromkeys(normalize(c) for c in channels))
    if not channels:
        return {}
    cfg = load_config()
    if not cfg:
        raise ValueError('Twitch not configured')
    for attempt in range(2):
        token = request('https://id.twitch.tv/oauth2/token', form={
            'client_id': cfg['client_id'], 'client_secret': cfg['client_secret'],
            'grant_type': 'client_credentials'})['access_token']
        try:
            headers = {'Client-Id': cfg['client_id'], 'Authorization': 'Bearer ' + token}
            data = []
            for i in range(0, len(channels), HELIX_BATCH_SIZE):
                endpoint = 'https://api.twitch.tv/helix/users?' + urlencode(
                    {'login': channels[i:i + HELIX_BATCH_SIZE]}, doseq=True)
                batch = request(endpoint, headers=headers)['data']
                if not isinstance(batch, list):
                    raise ValueError('Invalid response')
                data.extend(batch)
            break
        except HTTPError as exc:
            if exc.code != 401 or attempt:
                raise
            exc.close()
    if not isinstance(data, list):
        raise ValueError('Invalid response')
    profiles = {}
    for item in data:
        if not isinstance(item, dict):
            continue
        login = item.get('login')
        if not isinstance(login, str) or login not in channels:
            continue
        if identities is not None:
            identities[login] = item.get('id')
        name = item.get('display_name')
        profiles[login] = {'name': name[:100] if isinstance(name, str) and name else login,
                           'avatar': avatar_url(item.get('profile_image_url'))}
    if include_live and profiles:
        # A complete set of filtered batches is required before classifying offline.
        try:
            live = {}
            known = list(profiles)
            for i in range(0, len(known), HELIX_BATCH_SIZE):
                batch = known[i:i + HELIX_BATCH_SIZE]
                endpoint = 'https://api.twitch.tv/helix/streams?' + urlencode(
                    {'user_login': batch, 'first': HELIX_BATCH_SIZE}, doseq=True)
                streams = request(endpoint, headers=headers)['data']
                if not isinstance(streams, list):
                    raise ValueError('Invalid streams response')
                for stream in streams:
                    if (not isinstance(stream, dict) or not isinstance(stream.get('user_login'), str)
                            or stream['user_login'] not in batch or stream.get('type') != 'live'):
                        raise ValueError('Invalid stream entry')
                    live[stream['user_login']] = stream
            for login, profile in profiles.items():
                profile['live'] = login in live
                if login in live:
                    category = live[login].get('game_name')
                    viewers = live[login].get('viewer_count')
                    if isinstance(category, str):
                        profile['category'] = category[:200]
                    if type(viewers) is int and viewers >= 0:
                        profile['viewers'] = viewers
        except (OSError, ValueError, KeyError, TypeError, AttributeError) as exc:
            # Keep names and avatars; missing live means unknown. Only log
            # the HTTP status or exception class, never URLs or response bodies.
            if diagnostics is not None:
                diagnostics['status_error'] = ('HTTP ' + str(exc.code) if isinstance(exc, HTTPError)
                                               else type(exc).__name__)
            if isinstance(exc, HTTPError):
                exc.close()
    return profiles


def main(args):
    try:
        account_id = None
        if len(args) >= 2 and args[0] == '--account':
            account_id = args[1]
            args = args[2:]
            ensure_account_favorites(account_id, CONFIG)
        diagnostics = {}
        identities = {}
        profiles = get_profiles(args, include_live=True, diagnostics=diagnostics, identities=identities)
        if any(isinstance(v, str) and v.isascii() and v.isdecimal() for v in identities.values()):
            try:
                target = ensure_account_favorites(account_id, CONFIG) if account_id else CONFIG
                transact(target, 'resolve_ids', identities)
            except (OSError, ValueError, TypeError, KeyError):
                diagnostics['identity_error'] = 'Persistance indisponible'
        result = {'ok': True, 'profiles': profiles, **diagnostics}
    except HTTPError as exc:
        with exc:
            result = {'ok': False, 'message': 'Twitch HTTP ' + str(exc.code)}
    except Exception as exc:
        result = {'ok': False, 'message': 'Profils indisponibles (' + type(exc).__name__ + ')'}
    print(json.dumps(result, ensure_ascii=False), flush=True)
    return 0 if result['ok'] else 1


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
