"""Twitch chat icon metadata; no per-message HTTP requests or secrets in output."""
import re
import time
import urllib.parse
import urllib.error

CDN = 'https://static-cdn.jtvnw.net/'
BADGE_URL = re.compile(r'https://static-cdn\.jtvnw\.net/badges/v1/[a-zA-Z0-9_-]{1,128}/[123]')
EMOTE_ID = re.compile(r'[a-zA-Z0-9_-]{1,128}')


def badge_catalog(payload):
    result = {}
    for group in payload.get('data', []):
        for version in group.get('versions', []):
            url = version.get('image_url_2x', '')
            if isinstance(url, str) and BADGE_URL.fullmatch(url):
                result[(str(group.get('set_id')), str(version.get('id')))] = url
    return result


class BadgeCache:
    """One cache per chat worker. Channel overrides global, never another channel."""
    def __init__(self):
        self.entries = {}

    def load(self, http, helix, headers, broadcaster, client_id):
        now = time.monotonic()
        for channel in ('', broadcaster):
            key = (client_id, channel)
            expires, previous = self.entries.get(key, (0, {}))
            if now < expires:
                continue
            endpoint = 'chat/badges?' + urllib.parse.urlencode({'broadcaster_id': channel}) if channel else 'chat/badges/global'
            try:
                data = badge_catalog(http(helix + endpoint, headers=headers, timeout=3))
            except (OSError, ValueError, TypeError, KeyError, AttributeError) as error:
                if isinstance(error, urllib.error.HTTPError):
                    error.close()
                # Icons are optional: keep the previous catalog, never interrupt chat.
                self.entries[key] = (now + 60, previous)
                continue
            self.entries[key] = (now + 3600, data)
        # Bounded across channel changes.
        while len(self.entries) > 32:
            self.entries.pop(next(iter(self.entries)))
        return {**self.entries.get((client_id, ''), (0, {}))[1],
                **self.entries.get((client_id, broadcaster), (0, {}))[1]}


def message_icons(event, catalog):
    message = event['message']
    body = str(message['text'])[:2000]
    raw = message.get('fragments')
    pieces = []
    # Reject incomplete or malformed fragment lists rather than dropping text.
    if isinstance(raw, list) and len(raw) <= 500 and all(isinstance(f, dict) and isinstance(f.get('text'), str) for f in raw):
        joined = ''.join(f['text'] for f in raw)
        if joined == str(message['text']) or str(message['text']) == '\x01ACTION ' + joined + '\x01':
            remaining = 2000
            images = 0
            for fragment in raw:
                if remaining <= 0:
                    break
                text = fragment['text'][:remaining]
                remaining -= len(text)
                if not text:
                    continue
                entry = {'text': text}
                emote = fragment.get('emote')
                if fragment.get('type') == 'emote' and isinstance(emote, dict) and text == fragment['text'] and images < 40:
                    ident = emote.get('id')
                    if isinstance(ident, str) and EMOTE_ID.fullmatch(ident):
                        entry['url'] = CDN + 'emoticons/v2/' + ident + '/static/dark/2.0'
                        images += 1
                pieces.append(entry)
    if not pieces:
        pieces = [{'text': body}]
    badges = []
    # EventSub event.badges are for the receiving channel. Do not mix in source_badges.
    raw_badges = event.get('badges') or []
    if isinstance(raw_badges, list):
        for badge in raw_badges[:20]:
            if not isinstance(badge, dict):
                continue
            url = catalog.get((str(badge.get('set_id')), str(badge.get('id'))))
            if isinstance(url, str) and BADGE_URL.fullmatch(url):
                badges.append(url)
    return pieces, badges
