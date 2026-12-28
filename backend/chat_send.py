#!/usr/bin/env python3
"""One explicit Helix chat send per process; no retry or local echo."""
import json
import re
import sys
import urllib.error

from chat_auth import AuthRequired, HELIX, WRITE_SCOPE, account_lock, config, headers, token_info
from twitch_transport import http
from backend_protocol import emit

try:
    from i18n import tr
except ImportError:
    from backend.i18n import tr


def result(ok, message):
    return {'ok': ok, 'message': message}


def send(request):
    if not isinstance(request, dict):
        return result(False, tr('backend.chatSend.invalidRequest', 'Requête invalide.'))
    channel = request.get('channel')
    message = request.get('message')
    reply = request.get('reply', '')
    if not isinstance(channel, str) or not re.fullmatch(r'[a-z0-9_]{1,25}', channel):
        return result(False, tr('backend.chatSend.invalidChannel', 'Chaîne invalide.'))
    if (not isinstance(message, str) or not message.strip() or len(message) > 500
            or any(ord(c) < 32 or ord(c) == 127 or 0xD800 <= ord(c) <= 0xDFFF for c in message)):
        return result(False, tr('backend.chatSend.invalidMessage', 'Message requis : 1 à 500 caractères, sans retour à la ligne.'))
    if not isinstance(reply, str) or (reply and not re.fullmatch(r'[A-Za-z0-9_-]{1,128}', reply)):
        return result(False, tr('backend.chatSend.invalidReplyId', 'Identifiant de réponse invalide.'))
    try:
        cfg = config()
        expected = request.get('expected_user_id')
        if expected is not None and (not isinstance(expected, str) or not expected):
            return result(False, tr('backend.chatSend.accountChanged', 'Compte Twitch modifié : vérifier le compte avant de renvoyer.'))
        token, info = token_info(cfg, account_id=expected) if expected else token_info(cfg)
        if expected is not None and expected != info.get('user_id'):
            return result(False, tr('backend.chatSend.accountChanged', 'Compte Twitch modifié : vérifier le compte avant de renvoyer.'))
        if WRITE_SCOPE not in info.get('scopes', []):
            return result(False, tr('backend.chatSend.writeNotAuthorized', 'Écriture non autorisée : chat.py authorize --write'))
        h = headers(cfg, token)
        users = http(HELIX + 'users?login=' + channel, headers=h).get('data', [])
        if not users:
            return result(False, tr('backend.chatSend.channelNotFound', 'Chaîne Twitch introuvable.'))
        body = {'broadcaster_id': users[0]['id'], 'sender_id': info['user_id'], 'message': message}
        if reply:
            body['reply_parent_message_id'] = reply
        response = http(HELIX + 'chat/messages', headers=h, body=body)
        data = response.get('data', [])
        if not data or not isinstance(data[0], dict):
            return result(False, tr('backend.chatSend.unconfirmed', 'Envoi non confirmé : vérifier le chat avant de réessayer.'))
        if data[0].get('is_sent') is True:
            return result(True, tr('backend.chatSend.sent', 'Message envoyé.'))
        code = (data[0].get('drop_reason') or {}).get('code')
        reasons = {
            'msg_duplicate': tr('backend.chatSend.dropDuplicate', 'Message identique récent.'),
            'user_banned': tr('backend.chatSend.dropBanned', 'Compte banni du chat.'),
            'user_timed_out': tr('backend.chatSend.dropTimedOut', 'Compte temporairement exclu.'),
            'user_warned': tr('backend.chatSend.dropWarned', 'Avertissement à accepter sur Twitch.'),
            'emote_only_mode': tr('backend.chatSend.dropEmoteOnly', 'Chat en mode emotes uniquement.'),
            'slow_mode': tr('backend.chatSend.dropSlowMode', 'Mode lent : attendre.'),
            'followers_only_mode': tr('backend.chatSend.dropFollowersOnly', 'Chat réservé aux followers.'),
            'subs_only_mode': tr('backend.chatSend.dropSubsOnly', 'Chat réservé aux abonnés.'),
        }
        return result(False, reasons.get(code, tr('backend.chatSend.rejected', 'Message refusé par Twitch.')))
    except AuthRequired:
        return result(False, tr('backend.chatSend.authRequired', 'Autorisation requise : chat.py authorize --write'))
    except urllib.error.HTTPError as error:
        messages = {
            401: tr('backend.chatSend.invalidAuth', 'Autorisation invalide : chat.py authorize --write'),
            403: tr('backend.chatSend.forbidden', 'Envoi interdit dans ce chat.'),
            429: tr('backend.chatSend.rateLimited', 'Limite Twitch atteinte : attendre avant de réessayer.'),
        }
        with error:
            return result(False, messages.get(error.code, tr('backend.chatSend.httpError', f'Twitch HTTP {error.code} : envoi non confirmé.', code=error.code)))
    except Exception:
        return result(False, tr('backend.chatSend.unconfirmed', 'Envoi non confirmé : vérifier le chat avant de réessayer.'))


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
        response = result(False, tr('backend.chatSend.accountSwitching', 'Changement de compte en cours : réessayer.'))
    except Exception:
        response = result(False, tr('backend.chatSend.invalidRequest', 'Requête invalide.'))
    emit(response)


if __name__ == '__main__':
    main()
