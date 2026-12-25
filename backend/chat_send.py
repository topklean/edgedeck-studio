#!/usr/bin/env python3
"""One explicit Helix chat send per process; no retry or local echo."""
import json
import re
import sys
import urllib.error

from chat_auth import AuthRequired, HELIX, WRITE_SCOPE, account_lock, config, headers, token_info
from twitch_transport import http
from backend_protocol import emit


def result(ok, message):
    return {'ok': ok, 'message': message}


def send(request):
    if not isinstance(request, dict):
        return result(False, 'Requête invalide.')
    channel = request.get('channel')
    message = request.get('message')
    reply = request.get('reply', '')
    if not isinstance(channel, str) or not re.fullmatch(r'[a-z0-9_]{1,25}', channel):
        return result(False, 'Chaîne invalide.')
    if (not isinstance(message, str) or not message.strip() or len(message) > 500
            or any(ord(c) < 32 or ord(c) == 127 or 0xD800 <= ord(c) <= 0xDFFF for c in message)):
        return result(False, 'Message requis : 1 à 500 caractères, sans retour à la ligne.')
    if not isinstance(reply, str) or (reply and not re.fullmatch(r'[A-Za-z0-9_-]{1,128}', reply)):
        return result(False, 'Identifiant de réponse invalide.')
    try:
        cfg = config()
        expected = request.get('expected_user_id')
        if expected is not None and (not isinstance(expected, str) or not expected):
            return result(False, 'Compte Twitch modifié : vérifier le compte avant de renvoyer.')
        token, info = token_info(cfg, account_id=expected) if expected else token_info(cfg)
        if expected is not None and expected != info.get('user_id'):
            return result(False, 'Compte Twitch modifié : vérifier le compte avant de renvoyer.')
        if WRITE_SCOPE not in info.get('scopes', []):
            return result(False, 'Écriture non autorisée : chat.py authorize --write')
        h = headers(cfg, token)
        users = http(HELIX + 'users?login=' + channel, headers=h).get('data', [])
        if not users:
            return result(False, 'Chaîne Twitch introuvable.')
        body = {'broadcaster_id': users[0]['id'], 'sender_id': info['user_id'], 'message': message}
        if reply:
            body['reply_parent_message_id'] = reply
        response = http(HELIX + 'chat/messages', headers=h, body=body)
        data = response.get('data', [])
        if not data or not isinstance(data[0], dict):
            return result(False, 'Envoi non confirmé : vérifier le chat avant de réessayer.')
        if data[0].get('is_sent') is True:
            return result(True, 'Message envoyé.')
        code = (data[0].get('drop_reason') or {}).get('code')
        reasons = {'msg_duplicate': 'Message identique récent.', 'user_banned': 'Compte banni du chat.',
                   'user_timed_out': 'Compte temporairement exclu.', 'user_warned': 'Avertissement à accepter sur Twitch.',
                   'emote_only_mode': 'Chat en mode emotes uniquement.', 'slow_mode': 'Mode lent : attendre.',
                   'followers_only_mode': 'Chat réservé aux followers.', 'subs_only_mode': 'Chat réservé aux abonnés.'}
        return result(False, reasons.get(code, 'Message refusé par Twitch.'))
    except AuthRequired:
        return result(False, 'Autorisation requise : chat.py authorize --write')
    except urllib.error.HTTPError as error:
        messages = {401: 'Autorisation invalide : chat.py authorize --write', 403: 'Envoi interdit dans ce chat.',
                    429: 'Limite Twitch atteinte : attendre avant de réessayer.'}
        with error:
            return result(False, messages.get(error.code, f'Twitch HTTP {error.code} : envoi non confirmé.'))
    except Exception:
        return result(False, 'Envoi non confirmé : vérifier le chat avant de réessayer.')


def main():
    try:
        line = sys.stdin.readline(16384)
        if not line.endswith('\n'):
            raise ValueError('incomplete request')
        request = json.loads(line)
        if not isinstance(request, dict) or not request.get('expected_user_id'):
            raise ValueError('missing expected identity')
        with account_lock('.account.lock', exclusive=False, timeout=0):
            response = send(request)
    except AuthRequired:
        response = result(False, 'Changement de compte en cours : réessayer.')
    except Exception:
        response = result(False, 'Requête invalide.')
    emit(response)


if __name__ == '__main__':
    main()
