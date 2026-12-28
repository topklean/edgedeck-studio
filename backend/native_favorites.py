#!/usr/bin/env python3
"""Favorites state, direct HLS resolution and optional Streamlink relay."""
import json
import sys
from urllib.error import HTTPError
from chat_auth import AuthRequired
from urllib.parse import urlsplit
from favorites import CONFIG, transact, normalize, ORGANIZE, ensure_account_favorites

try:
    from i18n import tr
except ImportError:
    from backend.i18n import tr

QUALITIES = ('360p', '480p', '720p', '1080p', 'best')


def resolve(channel, quality, relay=False):
    channel = normalize(channel)
    if quality not in QUALITIES:
        raise ValueError(tr('backend.nativeFavorites.invalidQuality', 'Qualité invalide'))
    from streamlink import Streamlink
    from streamlink.stream.hls import HLSStream
    session = Streamlink()
    session.set_option('http-timeout', 12)
    url = 'https://www.twitch.tv/' + channel
    if relay:
        from streamlink.options import Options
        session.set_option('hls-live-edge', 2)
        session.set_option('hls-segment-stream-data', True)
        session.set_option('stream-timeout', 12)
        streams = session.streams(url, options=Options({'low-latency': True}))
    else:
        streams = session.streams(url)
    if not streams:
        return {'ok': False, 'message': tr('backend.nativeFavorites.offlineOrUnavailable', 'Chaîne hors ligne ou flux indisponible.')}
    # Do not silently use a higher quality than requested.
    name = quality if quality in streams else quality + '60' if quality + '60' in streams else None
    if not name:
        return {'ok': False, 'message': tr('backend.nativeFavorites.qualityUnavailable', 'Qualité indisponible. Essaie une autre qualité ou Auto.')}
    stream = streams[name]
    if not isinstance(stream, HLSStream):
        return {'ok': False, 'message': tr('backend.nativeFavorites.externalPlayerRequired', 'Ce flux exige un lecteur externe.')}
    url = stream.url
    parsed = urlsplit(url)
    if parsed.scheme != 'https' or not parsed.hostname or parsed.username or parsed.password:
        return {'ok': False, 'message': tr('backend.nativeFavorites.noDirectHttps', 'Flux HTTPS direct indisponible. Utilise le navigateur.')}
    if relay:
        return {'ok': True, 'stream': stream, 'quality': name}
    return {'ok': True, 'url': url, 'quality': name}


def state(action, channel='', account_id=None):
    target = ensure_account_favorites(account_id, CONFIG) if account_id else CONFIG
    data = transact(target, action, channel, detailed=True)
    return {'ok': True, **data}


def emit(message):
    print(json.dumps(message, ensure_ascii=False), flush=True)


def main(args):
    try:
        account_id = None
        if len(args) >= 2 and args[0] == '--account':
            account_id = args[1]
            args = args[2:]
            ensure_account_favorites(account_id, CONFIG)
        if len(args) == 3 and args[0] == 'relay':
            from twitch_relay import serve
            result = resolve(args[1], args[2], relay=True)
            if result['ok']:
                return 0 if serve(result['stream'], result['quality'], emit) else 1
        elif len(args) == 3 and args[0] == 'resolve':
            result = resolve(args[1], args[2])
        elif len(args) == 2 and args[0] == 'import':
            from followed_channels import import_followed
            target = ensure_account_favorites(account_id, CONFIG) if account_id else CONFIG
            result = {'ok': True, **import_followed(target, args[1], detailed=True)}
        elif len(args) == 2 and args[0] in ORGANIZE:
            result = state(args[0], json.loads(args[1]), account_id=account_id)
        elif args == ['load']:
            result = state('load', account_id=account_id)
        elif len(args) == 2 and args[0] in ('add', 'select', 'remove'):
            result = state(*args, account_id=account_id)
        else:
            result = {'ok': False, 'message': tr('backend.nativeFavorites.invalidCommand', 'Commande invalide.')}
    except AuthRequired:
        result = {'ok': False, 'message': tr('backend.nativeFavorites.accountOrFollowsError', 'Compte Twitch non vérifié, occupé ou suivis non autorisés : vérifier Studio → Comptes.')}
    except HTTPError as exc:
        with exc:
            result = {'ok': False, 'message': tr('backend.twitchAccount.httpError', f'Twitch HTTP {exc.code} : opération non confirmée.', code=exc.code)}
    except TimeoutError:
        result = {'ok': False, 'message': tr('backend.nativeFavorites.timeout', 'Délai Twitch dépassé : opération non confirmée.')}
    except ImportError:
        result = {'ok': False, 'message': tr('backend.nativeFavorites.missingStreamlink', 'Dépendance manquante : streamlink.')}
    except ValueError:
        result = {'ok': False, 'message': tr('backend.nativeFavorites.importInvalidData', 'Import non confirmé : données Twitch ou favoris invalides.') if args and args[0] == 'import' else tr('backend.nativeFavorites.invalidInput', 'Pseudo, qualité ou fichier de favoris invalide.')}
    except Exception as exc:
        # Never log signed playback URLs or raw exception messages.
        result = {'ok': False, 'message': tr('backend.nativeFavorites.serviceUnavailable', f'Service indisponible ({type(exc).__name__}).', error=type(exc).__name__)}
    emit(result)
    return 0 if result['ok'] else 1


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
