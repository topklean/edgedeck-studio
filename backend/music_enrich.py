#!/usr/bin/env python3
"""Opt-in online music metadata, cover art & audio fingerprint (AcoustID) enrichment.

Standard-library only (urllib, sqlite3, subprocess). Never modifies, renames, or
writes into user audio files: all enriched covers, genres, years, and fingerprint
identifications are stored exclusively in EdgeDeck's local SQLite index & cover cache.
API keys (AcoustID / Discogs) are stored in profile accounts/ with chmod 0600 and
are never emitted to stdout.
"""

from __future__ import annotations

import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request

_BACKEND_DIR = str(Path(__file__).resolve().parent)
if _BACKEND_DIR not in sys.path:
    sys.path.insert(0, _BACKEND_DIR)

from profile_paths import accounts_config_dir, studio_config_dir
import music_index
import music_metadata

USER_AGENT = 'EdgeDeckStudio/0.6.10 (+https://github.com/topklean/edgedeck-studio)'
DEFAULT_TIMEOUT_SEC = 10.0
MAX_IMAGE_BYTES = 8 * 1024 * 1024
NEGATIVE_CACHE_TTL_SEC = 14 * 24 * 3600

DOMAIN_MIN_INTERVAL = {
    'musicbrainz.org': 1.10,
    'coverartarchive.org': 0.25,
    'api.deezer.com': 0.15,
    'itunes.apple.com': 3.10,
    'api.discogs.com': 1.05,
    'api.acoustid.org': 0.35,
    'en.wikipedia.org': 0.25,
    'fr.wikipedia.org': 0.25,
    'upload.wikimedia.org': 0.15,
}

_STOP_REQUESTED = False


def _handle_stop_signal(_signum, _frame):
    global _STOP_REQUESTED
    _STOP_REQUESTED = True


def _default_config() -> dict:
    return {
        'version': 1,
        'enabled': False,
        'fetchCovers': True,
        'fetchGenre': True,
        'fetchMetadata': True,
        'onlyMissing': True,
        'useMusicBrainz': True,
        'useDeezer': True,
        'useItunes': True,
        'useWikimedia': True,
        'useDiscogs': False,
        'useAcoustid': False,
    }


def enrich_config_file(pl_dir=None) -> Path:
    if pl_dir is not None:
        return Path(pl_dir) / '.music-enrich.json'
    return studio_config_dir() / 'music-enrich.json'


def enrich_secrets_file(pl_dir=None) -> Path:
    if pl_dir is not None:
        return Path(pl_dir) / '.music-enrich-secrets.json'
    return accounts_config_dir() / 'music-enrich-secrets.json'


def _atomic_write_json(dest: Path, payload: dict, mode: int | None = None) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if mode == 0o600 and dest.parent.name == 'accounts':
        try:
            os.chmod(dest.parent, 0o700)
        except OSError:
            pass
    fd, tmp = tempfile.mkstemp(prefix='.tmp-', dir=str(dest.parent))
    try:
        if mode is not None:
            os.fchmod(fd, mode)
        with os.fdopen(fd, 'w', encoding='utf-8') as handle:
            json.dump(payload, handle, ensure_ascii=False, indent=2)
            handle.write('\n')
            handle.flush()
        os.replace(tmp, dest)
        if mode is not None:
            try:
                os.chmod(dest, mode)
            except OSError:
                pass
    except Exception:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


def load_secrets(pl_dir=None) -> dict:
    path = enrich_secrets_file(pl_dir)
    if not path.is_file() or path.is_symlink():
        return {'acoustidApiKey': '', 'discogsToken': ''}
    try:
        data = json.loads(path.read_text(encoding='utf-8'))
        if not isinstance(data, dict):
            return {'acoustidApiKey': '', 'discogsToken': ''}
        return {
            'acoustidApiKey': str(data.get('acoustidApiKey') or '').strip(),
            'discogsToken': str(data.get('discogsToken') or '').strip(),
        }
    except (OSError, json.JSONDecodeError):
        return {'acoustidApiKey': '', 'discogsToken': ''}


def save_secrets(updates: dict, pl_dir=None) -> dict:
    cur = load_secrets(pl_dir=pl_dir)
    if isinstance(updates, dict):
        if updates.get('clearAcoustidKey'):
            cur['acoustidApiKey'] = ''
        elif isinstance(updates.get('acoustidApiKey'), str) and updates['acoustidApiKey'].strip():
            cur['acoustidApiKey'] = updates['acoustidApiKey'].strip()[:256]
        if updates.get('clearDiscogsToken'):
            cur['discogsToken'] = ''
        elif isinstance(updates.get('discogsToken'), str) and updates['discogsToken'].strip():
            cur['discogsToken'] = updates['discogsToken'].strip()[:256]
    _atomic_write_json(enrich_secrets_file(pl_dir), cur, mode=0o600)
    return {
        'hasAcoustidKey': bool(cur['acoustidApiKey']),
        'hasDiscogsToken': bool(cur['discogsToken']),
    }


def load_config(pl_dir=None) -> dict:
    cfg = _default_config()
    path = enrich_config_file(pl_dir)
    if path.is_file() and not path.is_symlink():
        try:
            data = json.loads(path.read_text(encoding='utf-8'))
            if isinstance(data, dict):
                for key in (
                    'enabled', 'fetchCovers', 'fetchGenre', 'fetchMetadata',
                    'onlyMissing', 'useMusicBrainz', 'useDeezer', 'useItunes',
                    'useWikimedia', 'useDiscogs', 'useAcoustid',
                ):
                    if isinstance(data.get(key), bool):
                        cfg[key] = data[key]
        except (OSError, json.JSONDecodeError):
            pass
    sec = load_secrets(pl_dir=pl_dir)
    cfg['hasAcoustidKey'] = bool(sec['acoustidApiKey'])
    cfg['hasDiscogsToken'] = bool(sec['discogsToken'])
    cfg['fpcalcAvailable'] = bool(shutil.which('fpcalc'))
    return cfg


def save_config(payload: dict, pl_dir=None) -> dict:
    if not isinstance(payload, dict):
        return {'ok': False, 'error': 'invalid-config'}
    cur = load_config(pl_dir=pl_dir)
    persisted = {'version': 1}
    for key in (
        'enabled', 'fetchCovers', 'fetchGenre', 'fetchMetadata',
        'onlyMissing', 'useMusicBrainz', 'useDeezer', 'useItunes',
        'useWikimedia', 'useDiscogs', 'useAcoustid',
    ):
        if isinstance(payload.get(key), bool):
            persisted[key] = payload[key]
        else:
            persisted[key] = bool(cur.get(key, _default_config()[key]))
    try:
        _atomic_write_json(enrich_config_file(pl_dir), persisted)
        if any(k in payload for k in ('acoustidApiKey', 'discogsToken', 'clearAcoustidKey', 'clearDiscogsToken')):
            save_secrets(payload, pl_dir=pl_dir)
    except OSError as exc:
        return {'ok': False, 'error': str(exc)}
    return {'ok': True, 'config': load_config(pl_dir=pl_dir)}


class RateLimitedHttp:
    """Simple stdlib HTTP client enforcing per-domain rate limits & safe size bounds."""

    def __init__(self, timeout: float = DEFAULT_TIMEOUT_SEC, sleep_fn=None):
        self.timeout = timeout
        self._last_hit: dict[str, float] = {}
        self._sleep = time.sleep if sleep_fn is None else sleep_fn

    def _throttle(self, url: str) -> None:
        host = (urllib.parse.urlparse(url).hostname or '').lower()
        min_gap = 0.0
        for dom, gap in DOMAIN_MIN_INTERVAL.items():
            if host == dom or host.endswith('.' + dom):
                min_gap = gap
                break
        if min_gap <= 0:
            return
        now = time.monotonic()
        prev = self._last_hit.get(host, 0.0)
        wait = min_gap - (now - prev)
        if wait > 0:
            self._sleep(wait)
        self._last_hit[host] = time.monotonic()

    def get_json(self, url: str, headers: dict | None = None, data: bytes | None = None):
        self._throttle(url)
        hdrs = {
            'User-Agent': USER_AGENT,
            'Accept': 'application/json',
        }
        if headers:
            hdrs.update(headers)
        req = urllib.request.Request(url, data=data, headers=hdrs)
        try:
            with urllib.request.urlopen(req, timeout=self.timeout) as resp:
                raw = resp.read(2 * 1024 * 1024)
            return json.loads(raw.decode('utf-8', errors='replace'))
        except (urllib.error.URLError, urllib.error.HTTPError, TimeoutError, OSError, json.JSONDecodeError):
            return None

    def get_bytes(self, url: str, headers: dict | None = None, max_bytes: int = MAX_IMAGE_BYTES) -> bytes | None:
        self._throttle(url)
        hdrs = {'User-Agent': USER_AGENT}
        if headers:
            hdrs.update(headers)
        req = urllib.request.Request(url, headers=hdrs)
        try:
            with urllib.request.urlopen(req, timeout=self.timeout) as resp:
                data = resp.read(max_bytes + 1)
            if not data or len(data) > max_bytes:
                return None
            return data
        except (urllib.error.URLError, urllib.error.HTTPError, TimeoutError, OSError):
            return None


_GENERIC_ARTISTS = frozenset({
    'va', 'v a', 'various', 'various artists', 'various artist',
    'multi artistes', 'multi-artistes', 'artistes divers', 'divers',
    'compilation', 'soundtrack', 'ost', 'original soundtrack',
    'unknown', 'unknown artist', 'artiste inconnu', 'inconnu',
})

_ALBUM_NOISE_RE = re.compile(
    r'(?i)(?:\s*[-–—:,/]\s*|\s+)(?:'
    r'(?:cd|disc|disk|disque|vol(?:ume)?|part|pt)\.?\s*\d+'
    r'|(?:deluxe|special|collector\'?s?|anniversary|expanded|limited|bonus|super\s+deluxe|reissue|remastered?)\s*(?:edition|version|remaster|disc|tracks?)?'
    r'|original\s+(?:motion\s+picture\s+|video\s+game\s+|game\s+)?soundtrack'
    r'|\bost\b'
    r'|\b(?:flac|mp3|alac|wav|24\s*bit|16\s*bit|web|vinyl|lp|ep)\b'
    r')+\s*$'
)

_FEAT_RE = re.compile(r'(?i)\s+(?:feat\.?|ft\.?|featuring|with|avec)\s+.*$')


def _clean_query_term(value: str) -> str:
    s = re.sub(r'[\(\[\{].*?[\)\]\}]', ' ', str(value or ''))
    s = re.sub(r'["\\]+', ' ', s)
    return ' '.join(s.split()).strip()


def _clean_album_term(value: str) -> str:
    base = _clean_query_term(value)
    if not base:
        return ''
    cleaned = base
    for _ in range(3):
        nxt = _ALBUM_NOISE_RE.sub('', cleaned).strip(' -–—:,/')
        if nxt == cleaned:
            break
        cleaned = nxt
    return cleaned if len(cleaned) >= 2 else base


def _clean_artist_term(value: str) -> str:
    base = _clean_query_term(value)
    if not base:
        return ''
    cleaned = _FEAT_RE.sub('', base).strip(' -–—:,/')
    return cleaned if len(cleaned) >= 2 else base


def _is_generic_artist(value: str) -> bool:
    norm = music_index.normalize_search_text(_clean_query_term(value))
    return (not norm) or (norm in _GENERIC_ARTISTS)


def _norm_compare(value: str) -> str:
    return music_index.normalize_search_text(_clean_query_term(value))


def _name_matches(expected: str, candidate: str) -> bool:
    a = _norm_compare(expected)
    b = _norm_compare(candidate)
    if not a or not b:
        return True
    if a == b or a in b or b in a:
        return True
    ta = set(a.split())
    tb = set(b.split())
    if not ta or not tb:
        return False
    overlap = len(ta & tb) / max(1, min(len(ta), len(tb)))
    return overlap >= 0.6


def _artist_matches(expected: str, candidate: str) -> bool:
    if _is_generic_artist(expected) or _is_generic_artist(candidate):
        return True
    if _name_matches(expected, candidate):
        return True
    for part in re.split(r'\s*(?:&|,|/|;|\band\b|\bet\b|\bfeat\.?\b|\bft\.?\b|\bx\b)\s*', str(expected or ''), flags=re.IGNORECASE):
        p = part.strip()
        if len(p) >= 2 and _name_matches(p, candidate):
            return True
    return False


def _extract_year(raw: str) -> str:
    m = re.search(r'((?:19|20)\d{2})', str(raw or ''))
    return m.group(1) if m else ''


def _save_online_cover(http, image_url: str, cache_root=None) -> str:
    if not image_url or not re.match(r'^https?://', image_url, re.IGNORECASE):
        return ''
    if 'spacer.gif' in image_url.lower():
        return ''
    img = http.get_bytes(image_url)
    if not img:
        return ''
    return music_metadata.save_embedded_cover(img, cache_root=cache_root)


def lookup_musicbrainz(http, artist: str, album: str = '', title: str = '', fetch_cover: bool = True, cache_root=None) -> dict:
    """Query MusicBrainz (no key) + Cover Art Archive (no key) for album or recording."""
    c_artist = '' if _is_generic_artist(artist) else _clean_artist_term(artist)
    c_album = _clean_album_term(album)
    c_title = _clean_query_term(title)
    if not c_album and not c_title:
        return {}

    result = {}
    release_id = ''
    rg_id = ''

    def _pick_release(releases):
        nonlocal release_id, rg_id
        if not isinstance(releases, list):
            return False
        for rel in releases:
            if not isinstance(rel, dict):
                continue
            score = int(rel.get('score') or 0)
            if score < 70:
                continue
            rel_title = str(rel.get('title') or '').strip()
            ac = rel.get('artist-credit') or []
            rel_artist = ''
            if isinstance(ac, list) and ac and isinstance(ac[0], dict):
                rel_artist = str(ac[0].get('name') or (ac[0].get('artist') or {}).get('name') or '').strip()
            if not _name_matches(c_album, rel_title):
                continue
            if c_artist and rel_artist and not _artist_matches(c_artist, rel_artist):
                continue
            release_id = str(rel.get('id') or '').strip()
            rg = rel.get('release-group') or {}
            if isinstance(rg, dict):
                rg_id = str(rg.get('id') or '').strip()
            result['album'] = rel_title
            if rel_artist:
                result['artist'] = rel_artist
            yr = _extract_year(rel.get('date') or '')
            if yr:
                result['year'] = yr
            tags = rel.get('tags') or (rg.get('tags') if isinstance(rg, dict) else None) or []
            if isinstance(tags, list) and tags:
                sorted_tags = sorted(
                    (t for t in tags if isinstance(t, dict) and t.get('name')),
                    key=lambda t: -int(t.get('count') or 0),
                )
                if sorted_tags:
                    result['genre'] = ', '.join(str(t['name']).strip().title() for t in sorted_tags[:2])
            if release_id:
                result['mbid'] = release_id
            result['source'] = 'musicbrainz'
            return True
        return False

    if c_album:
        # Pass 1: exact quoted query
        parts = [f'release:"{c_album}"']
        if c_artist:
            parts.append(f'artist:"{c_artist}"')
        q = urllib.parse.quote(' AND '.join(parts))
        data = http.get_json(f'https://musicbrainz.org/ws/2/release/?query={q}&fmt=json&limit=5')
        found = _pick_release(data.get('releases') if isinstance(data, dict) else None)

        # Pass 2: relaxed unquoted query (handles punctuation, remasters, accents)
        if not found:
            relaxed_parts = [f'release:({c_album})']
            if c_artist:
                relaxed_parts.append(f'artist:({c_artist})')
            q2 = urllib.parse.quote(' AND '.join(relaxed_parts))
            data2 = http.get_json(f'https://musicbrainz.org/ws/2/release/?query={q2}&fmt=json&limit=8')
            _pick_release(data2.get('releases') if isinstance(data2, dict) else None)

    # Pass 3: track-title fallback (when no album or album lookup failed)
    if not release_id and not rg_id and c_title:
        parts = [f'recording:"{c_title}"']
        if c_artist:
            parts.append(f'artist:"{c_artist}"')
        q = urllib.parse.quote(' AND '.join(parts))
        url = f'https://musicbrainz.org/ws/2/recording/?query={q}&fmt=json&limit=5'
        data = http.get_json(url)
        recs = data.get('recordings') if isinstance(data, dict) else None
        if isinstance(recs, list):
            for rec in recs:
                if not isinstance(rec, dict) or int(rec.get('score') or 0) < 75:
                    continue
                rec_title = str(rec.get('title') or '').strip()
                ac = rec.get('artist-credit') or []
                rec_artist = ''
                if isinstance(ac, list) and ac and isinstance(ac[0], dict):
                    rec_artist = str(ac[0].get('name') or (ac[0].get('artist') or {}).get('name') or '').strip()
                if not _name_matches(c_title, rec_title):
                    continue
                if c_artist and rec_artist and not _artist_matches(c_artist, rec_artist):
                    continue
                result['title'] = rec_title
                if rec_artist:
                    result['artist'] = rec_artist
                rels = rec.get('releases') or []
                if isinstance(rels, list) and rels and isinstance(rels[0], dict):
                    release_id = str(rels[0].get('id') or '').strip()
                    result['album'] = str(rels[0].get('title') or '').strip()
                    yr = _extract_year(rels[0].get('date') or '')
                    if yr:
                        result['year'] = yr
                    rg = rels[0].get('release-group') or {}
                    if isinstance(rg, dict):
                        rg_id = str(rg.get('id') or '').strip()
                tags = rec.get('tags') or []
                if isinstance(tags, list) and tags:
                    sorted_tags = sorted(
                        (t for t in tags if isinstance(t, dict) and t.get('name')),
                        key=lambda t: -int(t.get('count') or 0),
                    )
                    if sorted_tags:
                        result['genre'] = ', '.join(str(t['name']).strip().title() for t in sorted_tags[:2])
                if release_id:
                    result['mbid'] = release_id
                result['source'] = 'musicbrainz'
                break

    # Fetch release-group genre if missing and rg_id available
    if rg_id and not result.get('genre'):
        rg_data = http.get_json(f'https://musicbrainz.org/ws/2/release-group/{rg_id}?inc=genres+tags&fmt=json')
        if isinstance(rg_data, dict):
            genres = rg_data.get('genres') or rg_data.get('tags') or []
            if isinstance(genres, list) and genres:
                sorted_g = sorted(
                    (g for g in genres if isinstance(g, dict) and g.get('name')),
                    key=lambda g: -int(g.get('count') or 0),
                )
                if sorted_g:
                    result['genre'] = ', '.join(str(g['name']).strip().title() for g in sorted_g[:2])

    if fetch_cover and (release_id or rg_id):
        cover_path = ''
        if release_id:
            cover_path = _save_online_cover(
                http, f'https://coverartarchive.org/release/{release_id}/front-1200', cache_root=cache_root,
            ) or _save_online_cover(
                http, f'https://coverartarchive.org/release/{release_id}/front-500', cache_root=cache_root,
            )
        if not cover_path and rg_id:
            cover_path = _save_online_cover(
                http, f'https://coverartarchive.org/release-group/{rg_id}/front-1200', cache_root=cache_root,
            ) or _save_online_cover(
                http, f'https://coverartarchive.org/release-group/{rg_id}/front-500', cache_root=cache_root,
            )
        if cover_path:
            result['coverPath'] = cover_path
            result.setdefault('source', 'coverartarchive')

    return result


def lookup_deezer(http, artist: str, album: str = '', title: str = '', fetch_cover: bool = True, cache_root=None) -> dict:
    """Query Deezer public API (no key) for album cover, release year & genre."""
    c_artist = '' if _is_generic_artist(artist) else _clean_artist_term(artist)
    c_album = _clean_album_term(album)
    c_title = _clean_query_term(title)
    if not c_album and not c_title:
        return {}

    result = {}

    def _pick_album(items):
        if not isinstance(items, list):
            return False
        for it in items:
            if not isinstance(it, dict):
                continue
            it_album = str(it.get('title') or '').strip()
            it_artist = str((it.get('artist') or {}).get('name') or '').strip()
            if not _name_matches(c_album, it_album):
                continue
            if c_artist and it_artist and not _artist_matches(c_artist, it_artist):
                continue
            result['album'] = it_album
            if it_artist:
                result['artist'] = it_artist
            result['source'] = 'deezer'
            alb_id = it.get('id')
            if alb_id:
                det = http.get_json(f'https://api.deezer.com/album/{alb_id}')
                if isinstance(det, dict):
                    yr = _extract_year(det.get('release_date') or '')
                    if yr:
                        result['year'] = yr
                    gdata = (det.get('genres') or {}).get('data') or []
                    if isinstance(gdata, list) and gdata:
                        names = [str(g.get('name') or '').strip() for g in gdata if isinstance(g, dict) and g.get('name')]
                        if names:
                            result['genre'] = ', '.join(names[:2])
            if fetch_cover:
                cov_url = str(it.get('cover_xl') or it.get('cover_big') or it.get('cover_medium') or '').strip()
                cp = _save_online_cover(http, cov_url, cache_root=cache_root)
                if cp:
                    result['coverPath'] = cp
            return True
        return False

    if c_album:
        # Pass 1: strict field query
        q_str = f'artist:"{c_artist}" album:"{c_album}"' if c_artist else c_album
        data = http.get_json('https://api.deezer.com/search/album?limit=5&q=' + urllib.parse.quote(q_str))
        found = _pick_album(data.get('data') if isinstance(data, dict) else None)

        # Pass 2: relaxed unquoted query
        if not found and c_artist:
            relaxed = f'{c_artist} {c_album}'
            data2 = http.get_json('https://api.deezer.com/search/album?limit=8&q=' + urllib.parse.quote(relaxed))
            _pick_album(data2.get('data') if isinstance(data2, dict) else None)

    # Pass 3: track-title fallback when no album or album lookup found nothing/no cover
    if c_title and (not result or (fetch_cover and not result.get('coverPath'))):
        q_str = f'{c_artist} {c_title}'.strip() if c_artist else c_title
        url = 'https://api.deezer.com/search?limit=8&q=' + urllib.parse.quote(q_str)
        data = http.get_json(url)
        items = data.get('data') if isinstance(data, dict) else None
        if isinstance(items, list):
            for it in items:
                if not isinstance(it, dict):
                    continue
                it_title = str(it.get('title') or '').strip()
                it_artist = str((it.get('artist') or {}).get('name') or '').strip()
                if not _name_matches(c_title, it_title):
                    continue
                if c_artist and it_artist and not _artist_matches(c_artist, it_artist):
                    continue
                if not result.get('title'):
                    result['title'] = it_title
                if it_artist and not result.get('artist'):
                    result['artist'] = it_artist
                alb = it.get('album') or {}
                if isinstance(alb, dict):
                    if alb.get('title') and not result.get('album'):
                        result['album'] = str(alb['title']).strip()
                    if fetch_cover and not result.get('coverPath'):
                        cov_url = str(alb.get('cover_xl') or alb.get('cover_big') or alb.get('cover_medium') or '').strip()
                        cp = _save_online_cover(http, cov_url, cache_root=cache_root)
                        if cp:
                            result['coverPath'] = cp
                result.setdefault('source', 'deezer')
                break

    return result


def lookup_itunes(http, artist: str, album: str = '', title: str = '', fetch_cover: bool = True, cache_root=None) -> dict:
    """Query Apple iTunes Search API (no key) for HD cover, genre & year."""
    c_artist = '' if _is_generic_artist(artist) else _clean_artist_term(artist)
    c_album = _clean_album_term(album)
    c_title = _clean_query_term(title)
    if not c_album and not c_title:
        return {}

    def _query(entity: str, term: str, match_album: bool) -> dict:
        url = 'https://itunes.apple.com/search?media=music&limit=8&entity=' + entity + '&term=' + urllib.parse.quote(term)
        data = http.get_json(url)
        items = data.get('results') if isinstance(data, dict) else None
        if not isinstance(items, list):
            return {}
        for it in items:
            if not isinstance(it, dict):
                continue
            it_artist = str(it.get('artistName') or '').strip()
            it_album = str(it.get('collectionName') or '').strip()
            it_title = str(it.get('trackName') or '').strip()
            if match_album and not _name_matches(c_album, it_album):
                continue
            if not match_album and c_title and not _name_matches(c_title, it_title):
                continue
            if c_artist and it_artist and not _artist_matches(c_artist, it_artist):
                continue
            result = {'source': 'itunes'}
            if it_title:
                result['title'] = it_title
            if it_artist:
                result['artist'] = it_artist
            if it_album:
                result['album'] = it_album
            genre = str(it.get('primaryGenreName') or '').strip()
            if genre:
                result['genre'] = genre
            yr = _extract_year(it.get('releaseDate') or '')
            if yr:
                result['year'] = yr
            if fetch_cover:
                art_url = str(it.get('artworkUrl100') or it.get('artworkUrl60') or '').strip()
                if art_url:
                    hd_url = re.sub(r'/\d+x\d+bb\.', '/1000x1000bb.', art_url)
                    fb_url = re.sub(r'/\d+x\d+bb\.', '/600x600bb.', art_url)
                    cp = _save_online_cover(http, hd_url, cache_root=cache_root) or _save_online_cover(http, fb_url, cache_root=cache_root)
                    if cp:
                        result['coverPath'] = cp
            return result
        return {}

    if c_album:
        term = ' '.join(p for p in (c_artist, c_album) if p)
        res = _query('album', term, match_album=True)
        if res:
            return res
    if c_title:
        term = ' '.join(p for p in (c_artist, c_title) if p)
        return _query('song', term, match_album=False)
    return {}


def lookup_wikimedia(http, artist: str, album: str = '', title: str = '', fetch_cover: bool = True, cache_root=None) -> dict:
    """Query Wikipedia MediaWiki API (en + fr fallback, no key) for album cover art."""
    if not fetch_cover:
        return {}
    c_artist = '' if _is_generic_artist(artist) else _clean_artist_term(artist)
    c_album = _clean_album_term(album)
    if not c_album:
        return {}

    query_str = ' '.join(p for p in (c_album, c_artist, 'album') if p)
    for lang in ('en', 'fr'):
        search_url = (
            f'https://{lang}.wikipedia.org/w/api.php?'
            + urllib.parse.urlencode({
                'action': 'query',
                'list': 'search',
                'srsearch': query_str,
                'srlimit': 4,
                'format': 'json',
            })
        )
        sdata = http.get_json(search_url)
        hits = ((sdata.get('query') or {}).get('search')) if isinstance(sdata, dict) else None
        if not isinstance(hits, list):
            continue

        matched_title = ''
        for hit in hits:
            if not isinstance(hit, dict):
                continue
            ptitle = str(hit.get('title') or '').strip()
            snippet = str(hit.get('snippet') or '')
            if not ptitle:
                continue
            clean_ptitle = _clean_query_term(ptitle)
            if not _name_matches(c_album, clean_ptitle):
                continue
            # Ensure the article is actually about the album/artist (avoid unrelated Wikipedia articles)
            combined = f'{ptitle} {snippet}'
            has_music_hint = bool(re.search(r'(?i)\b(album|soundtrack|bande\s+originale|ep|disque|record|studio|lp)\b', combined))
            has_artist_hint = (not c_artist) or _artist_matches(c_artist, combined)
            if has_music_hint or has_artist_hint:
                matched_title = ptitle
                break

        if not matched_title:
            continue

        img_url = (
            f'https://{lang}.wikipedia.org/w/api.php?'
            + urllib.parse.urlencode({
                'action': 'query',
                'prop': 'pageimages',
                'piprop': 'original|thumbnail',
                'pithumbsize': 1000,
                'titles': matched_title,
                'format': 'json',
            })
        )
        idata = http.get_json(img_url)
        pages = ((idata.get('query') or {}).get('pages')) if isinstance(idata, dict) else None
        if not isinstance(pages, dict):
            continue
        for page in pages.values():
            if not isinstance(page, dict):
                continue
            for key in ('thumbnail', 'original'):
                img_info = page.get(key)
                if not isinstance(img_info, dict):
                    continue
                src = str(img_info.get('source') or '').strip()
                if not src or src.lower().endswith('.svg') or '.svg/' in src.lower():
                    continue
                w = int(img_info.get('width') or 0)
                h = int(img_info.get('height') or 0)
                if w > 0 and h > 0:
                    if min(w, h) < 200:
                        continue
                    ratio = w / float(h)
                    if ratio < 0.72 or ratio > 1.38:
                        continue
                cp = _save_online_cover(http, src, cache_root=cache_root)
                if cp:
                    return {
                        'coverPath': cp,
                        'source': f'wikipedia-{lang}',
                    }
    return {}


def lookup_discogs(http, token: str, artist: str, album: str = '', title: str = '', fetch_cover: bool = True, cache_root=None) -> dict:
    """Query Discogs API (optional personal token) for detailed genre/style & cover."""
    if not token:
        return {}
    c_artist = _clean_query_term(artist)
    c_album = _clean_query_term(album)
    c_title = _clean_query_term(title)
    if not c_album and not c_title:
        return {}
    params = {'type': 'release', 'per_page': '5'}
    if c_artist:
        params['artist'] = c_artist
    if c_album:
        params['release_title'] = c_album
    else:
        params['track'] = c_title
    url = 'https://api.discogs.com/database/search?' + urllib.parse.urlencode(params)
    data = http.get_json(url, headers={'Authorization': f'Discogs token={token}'})
    items = data.get('results') if isinstance(data, dict) else None
    if not isinstance(items, list):
        return {}
    for it in items:
        if not isinstance(it, dict):
            continue
        title_str = str(it.get('title') or '').strip()
        if c_album and not _name_matches(c_album, title_str):
            continue
        result = {'source': 'discogs'}
        styles = [str(s).strip() for s in (it.get('style') or []) if isinstance(s, str) and s.strip()]
        genres = [str(g).strip() for g in (it.get('genre') or []) if isinstance(g, str) and g.strip()]
        combined = []
        for tag in styles + genres:
            if tag not in combined:
                combined.append(tag)
        if combined:
            result['genre'] = ', '.join(combined[:3])
        yr = _extract_year(it.get('year') or '')
        if yr:
            result['year'] = yr
        if fetch_cover:
            cov_url = str(it.get('cover_image') or it.get('thumb') or '').strip()
            cp = _save_online_cover(http, cov_url, cache_root=cache_root)
            if cp:
                result['coverPath'] = cp
        return result
    return {}


def compute_chromaprint(track_path: str, runner=None) -> tuple[int, str] | None:
    """Compute (duration_sec, chromaprint_fingerprint) via local `fpcalc` binary."""
    if runner is not None:
        return runner(track_path)
    fpcalc_bin = shutil.which('fpcalc')
    if not fpcalc_bin or not os.path.isfile(track_path):
        return None
    try:
        proc = subprocess.run(
            [fpcalc_bin, '-json', track_path],
            capture_output=True,
            text=True,
            timeout=20,
            check=False,
        )
        if proc.returncode != 0 or not proc.stdout.strip():
            return None
        data = json.loads(proc.stdout.strip())
        dur = int(round(float(data.get('duration') or 0)))
        fp = str(data.get('fingerprint') or '').strip()
        if dur <= 0 or not fp:
            return None
        return dur, fp
    except (OSError, subprocess.SubprocessError, ValueError, json.JSONDecodeError):
        return None


def lookup_acoustid(
    http,
    api_key: str,
    track_path: str,
    *,
    fetch_cover: bool = True,
    cache_root=None,
    fpcalc_runner=None,
) -> dict:
    """Identify an audio file by acoustic fingerprint via Chromaprint + AcoustID API."""
    if not api_key:
        return {'_error': 'missing-acoustid-key'}
    fp_res = compute_chromaprint(track_path, runner=fpcalc_runner)
    if not fp_res:
        return {'_error': 'fpcalc-unavailable'}
    duration, fingerprint = fp_res
    body = urllib.parse.urlencode({
        'client': api_key,
        'meta': 'recordings releasegroups releases compress',
        'duration': str(duration),
        'fingerprint': fingerprint,
    }).encode('utf-8')
    data = http.get_json(
        'https://api.acoustid.org/v2/lookup',
        headers={'Content-Type': 'application/x-www-form-urlencoded'},
        data=body,
    )
    if not isinstance(data, dict) or data.get('status') != 'ok':
        return {}
    results = data.get('results') or []
    if not isinstance(results, list):
        return {}

    best_score = 0.0
    best_match = {}
    release_id = ''
    rg_id = ''

    for item in results:
        if not isinstance(item, dict):
            continue
        score = float(item.get('score') or 0.0)
        if score < 0.5 or score <= best_score:
            continue
        recs = item.get('recordings') or []
        if not isinstance(recs, list):
            continue
        for rec in recs:
            if not isinstance(rec, dict):
                continue
            r_title = str(rec.get('title') or '').strip()
            artists = rec.get('artists') or []
            r_artist = ''
            if isinstance(artists, list) and artists and isinstance(artists[0], dict):
                r_artist = str(artists[0].get('name') or '').strip()
            if not r_title and not r_artist:
                continue
            r_album = ''
            r_year = ''
            r_rel_id = ''
            r_rg_id = ''
            rgs = rec.get('releasegroups') or []
            if isinstance(rgs, list) and rgs and isinstance(rgs[0], dict):
                rg0 = rgs[0]
                r_album = str(rg0.get('title') or '').strip()
                r_rg_id = str(rg0.get('id') or '').strip()
                rels = rg0.get('releases') or []
                if isinstance(rels, list) and rels and isinstance(rels[0], dict):
                    r_rel_id = str(rels[0].get('id') or '').strip()
                    date_obj = rels[0].get('date') or {}
                    if isinstance(date_obj, dict) and date_obj.get('year'):
                        r_year = str(date_obj['year'])
            best_score = score
            release_id = r_rel_id
            rg_id = r_rg_id
            best_match = {
                'title': r_title,
                'artist': r_artist,
                'album': r_album,
                'year': r_year,
                'mbid': str(rec.get('id') or r_rel_id or '').strip(),
                'source': 'acoustid',
                'score': round(score, 3),
                'overrideTags': True,
            }
            break

    if not best_match:
        return {}

    if fetch_cover and (release_id or rg_id):
        cp = ''
        if release_id:
            cp = _save_online_cover(
                http, f'https://coverartarchive.org/release/{release_id}/front-1200', cache_root=cache_root,
            ) or _save_online_cover(
                http, f'https://coverartarchive.org/release/{release_id}/front-500', cache_root=cache_root,
            )
        if not cp and rg_id:
            cp = _save_online_cover(
                http, f'https://coverartarchive.org/release-group/{rg_id}/front-1200', cache_root=cache_root,
            ) or _save_online_cover(
                http, f'https://coverartarchive.org/release-group/{rg_id}/front-500', cache_root=cache_root,
            )
        if cp:
            best_match['coverPath'] = cp

    return best_match


def _merge_provider_results(acc: dict, incoming: dict) -> dict:
    if not isinstance(incoming, dict):
        return acc
    for key in ('title', 'artist', 'albumArtist', 'album', 'year', 'genre', 'coverPath', 'mbid'):
        if not acc.get(key) and incoming.get(key):
            acc[key] = incoming[key]
    if incoming.get('source'):
        prev = acc.get('source') or ''
        src = incoming['source']
        if not prev:
            acc['source'] = src
        elif src not in prev.split('+'):
            acc['source'] = prev + '+' + src
    if incoming.get('overrideTags'):
        acc['overrideTags'] = True
    return acc


def _run_metadata_providers(
    http,
    cfg: dict,
    secrets: dict,
    *,
    artist: str,
    album: str = '',
    title: str = '',
    need_cover: bool = True,
    need_genre: bool = True,
    cache_root=None,
) -> dict:
    merged: dict = {}

    def _done() -> bool:
        cov_ok = (not need_cover) or bool(merged.get('coverPath'))
        gen_ok = (not need_genre) or bool(merged.get('genre'))
        return cov_ok and gen_ok

    if cfg.get('useMusicBrainz', True) and not _done():
        mb = lookup_musicbrainz(
            http, artist=artist, album=album, title=title,
            fetch_cover=need_cover and not merged.get('coverPath'),
            cache_root=cache_root,
        )
        _merge_provider_results(merged, mb)

    if cfg.get('useDeezer', True) and not _done():
        dz = lookup_deezer(
            http, artist=artist, album=album, title=title,
            fetch_cover=need_cover and not merged.get('coverPath'),
            cache_root=cache_root,
        )
        _merge_provider_results(merged, dz)

    if cfg.get('useDiscogs', False) and secrets.get('discogsToken') and not _done():
        dg = lookup_discogs(
            http, secrets['discogsToken'], artist=artist, album=album, title=title,
            fetch_cover=need_cover and not merged.get('coverPath'),
            cache_root=cache_root,
        )
        _merge_provider_results(merged, dg)

    if cfg.get('useItunes', True) and not _done():
        it = lookup_itunes(
            http, artist=artist, album=album, title=title,
            fetch_cover=need_cover and not merged.get('coverPath'),
            cache_root=cache_root,
        )
        _merge_provider_results(merged, it)

    if cfg.get('useWikimedia', True) and need_cover and not merged.get('coverPath'):
        wm = lookup_wikimedia(
            http, artist=artist, album=album, title=title,
            fetch_cover=True,
            cache_root=cache_root,
        )
        _merge_provider_results(merged, wm)

    return merged


def _apply_override_to_paths(conn, rows, patch: dict, only_missing: bool = True, override_tags: bool = False) -> int:
    """Persist enrichment in enrich_overrides + update tracks rows (never touches audio files)."""
    now = int(time.time())
    changed = 0
    for row in rows:
        path = row['path']
        new_title = row['title']
        new_artist = row['artist']
        new_album_artist = row['album_artist']
        new_album = row['album']
        new_album_key = row['album_key']
        new_year = row['year']
        new_genre = row['genre']
        new_cover = row['cover_path']
        new_cover_src = row['cover_source']

        allow_overwrite = bool(override_tags) or not only_missing
        did_change = False

        if patch.get('title') and (allow_overwrite or not new_title):
            if patch['title'] != new_title:
                new_title = patch['title']
                did_change = True
        if patch.get('artist') and (allow_overwrite or not new_artist):
            if patch['artist'] != new_artist:
                new_artist = patch['artist']
                did_change = True
        if patch.get('albumArtist') and (allow_overwrite or not new_album_artist):
            if patch['albumArtist'] != new_album_artist:
                new_album_artist = patch['albumArtist']
                did_change = True
        if patch.get('album') and (allow_overwrite or not new_album):
            if patch['album'] != new_album:
                new_album = patch['album']
                new_album_key = 'alb:' + music_index.normalize_search_text(new_album)
                did_change = True
        if patch.get('year') and (allow_overwrite or not new_year):
            if patch['year'] != new_year:
                new_year = patch['year']
                did_change = True
        if patch.get('genre') and (allow_overwrite or not new_genre):
            if patch['genre'] != new_genre:
                new_genre = patch['genre']
                did_change = True
        if patch.get('coverPath') and os.path.isfile(patch['coverPath']):
            if not new_cover or (not only_missing and new_cover_src == 'online'):
                if patch['coverPath'] != new_cover:
                    new_cover = patch['coverPath']
                    new_cover_src = 'online'
                    did_change = True

        if not did_change:
            continue

        search_blob = music_index.normalize_search_text(' '.join((
            new_title,
            new_artist,
            new_album_artist,
            new_album,
            new_genre,
            new_year,
            row['format'],
            row['codec'],
            row['file_name'],
            os.path.basename(row['folder_path']),
        )))

        conn.execute(
            '''INSERT INTO enrich_overrides (
                   path, title, artist, album_artist, album, year, genre,
                   cover_path, mbid, source, override_tags, updated_at
               ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
               ON CONFLICT(path) DO UPDATE SET
                   title = CASE WHEN excluded.title != '' THEN excluded.title ELSE enrich_overrides.title END,
                   artist = CASE WHEN excluded.artist != '' THEN excluded.artist ELSE enrich_overrides.artist END,
                   album_artist = CASE WHEN excluded.album_artist != '' THEN excluded.album_artist ELSE enrich_overrides.album_artist END,
                   album = CASE WHEN excluded.album != '' THEN excluded.album ELSE enrich_overrides.album END,
                   year = CASE WHEN excluded.year != '' THEN excluded.year ELSE enrich_overrides.year END,
                   genre = CASE WHEN excluded.genre != '' THEN excluded.genre ELSE enrich_overrides.genre END,
                   cover_path = CASE WHEN excluded.cover_path != '' THEN excluded.cover_path ELSE enrich_overrides.cover_path END,
                   mbid = CASE WHEN excluded.mbid != '' THEN excluded.mbid ELSE enrich_overrides.mbid END,
                   source = CASE WHEN excluded.source != '' THEN excluded.source ELSE enrich_overrides.source END,
                   override_tags = MAX(enrich_overrides.override_tags, excluded.override_tags),
                   updated_at = excluded.updated_at''',
            (
                path,
                patch.get('title') or '',
                patch.get('artist') or '',
                patch.get('albumArtist') or '',
                patch.get('album') or '',
                patch.get('year') or '',
                patch.get('genre') or '',
                patch.get('coverPath') or '',
                patch.get('mbid') or '',
                patch.get('source') or '',
                1 if override_tags else 0,
                now,
            ),
        )
        conn.execute(
            '''UPDATE tracks SET
                   title = ?, artist = ?, album_artist = ?, album = ?, album_key = ?,
                   year = ?, genre = ?, cover_path = ?, cover_source = ?, search_blob = ?
               WHERE path = ?''',
            (
                new_title, new_artist, new_album_artist, new_album, new_album_key,
                new_year, new_genre, new_cover, new_cover_src, search_blob, path,
            ),
        )
        changed += 1
    return changed


def enrich_status(pl_dir=None, cache_root=None) -> dict:
    cfg = load_config(pl_dir=pl_dir)
    db_path = music_index.default_index_path(cache_root=cache_root)
    stats = {
        'totalTracks': 0,
        'totalAlbums': 0,
        'missingCoverTracks': 0,
        'missingGenreTracks': 0,
        'missingCoverAlbums': 0,
        'missingGenreAlbums': 0,
        'enrichedTracks': 0,
        'cachedFailures': 0,
    }
    if db_path.is_file():
        conn = music_index.open_db(db_path)
        try:
            row = conn.execute('''
                SELECT
                    COUNT(*) AS total_tracks,
                    COUNT(DISTINCT album_key) AS total_albums,
                    SUM(CASE WHEN cover_path = '' THEN 1 ELSE 0 END) AS missing_cover_tracks,
                    SUM(CASE WHEN genre = '' THEN 1 ELSE 0 END) AS missing_genre_tracks
                FROM tracks
            ''').fetchone()
            stats['totalTracks'] = int(row['total_tracks'] or 0)
            stats['totalAlbums'] = int(row['total_albums'] or 0)
            stats['missingCoverTracks'] = int(row['missing_cover_tracks'] or 0)
            stats['missingGenreTracks'] = int(row['missing_genre_tracks'] or 0)

            alb_row = conn.execute('''
                SELECT
                    SUM(CASE WHEN has_cover = 0 THEN 1 ELSE 0 END) AS missing_cover_albums,
                    SUM(CASE WHEN has_genre = 0 THEN 1 ELSE 0 END) AS missing_genre_albums
                FROM (
                    SELECT
                        album_key,
                        MAX(CASE WHEN cover_path != '' THEN 1 ELSE 0 END) AS has_cover,
                        MAX(CASE WHEN genre != '' THEN 1 ELSE 0 END) AS has_genre
                    FROM tracks
                    GROUP BY album_key
                )
            ''').fetchone()
            stats['missingCoverAlbums'] = int(alb_row['missing_cover_albums'] or 0)
            stats['missingGenreAlbums'] = int(alb_row['missing_genre_albums'] or 0)

            ov_row = conn.execute('SELECT COUNT(*) AS cnt FROM enrich_overrides').fetchone()
            stats['enrichedTracks'] = int(ov_row['cnt'] or 0)
            cf_row = conn.execute("SELECT COUNT(*) AS cnt FROM enrich_cache WHERE status = 'not_found'").fetchone()
            stats['cachedFailures'] = int(cf_row['cnt'] or 0)
        finally:
            conn.close()
    return {'ok': True, 'config': cfg, 'stats': stats}


def reset_enrich_cache(clear_overrides: bool = False, cache_root=None) -> dict:
    db_path = music_index.default_index_path(cache_root=cache_root)
    if not db_path.is_file():
        return {'ok': True, 'clearedCache': 0, 'clearedOverrides': 0}
    conn = music_index.open_db(db_path)
    try:
        c1 = conn.execute('SELECT COUNT(*) AS cnt FROM enrich_cache').fetchone()['cnt']
        c2 = 0
        with conn:
            conn.execute('DELETE FROM enrich_cache')
            if clear_overrides:
                c2 = conn.execute('SELECT COUNT(*) AS cnt FROM enrich_overrides').fetchone()['cnt']
                conn.execute('DELETE FROM enrich_overrides')
                conn.execute("UPDATE tracks SET cover_path = '', cover_source = '' WHERE cover_source = 'online'")
        return {'ok': True, 'clearedCache': int(c1 or 0), 'clearedOverrides': int(c2 or 0)}
    finally:
        conn.close()


def enrich_single_track(
    track_path: str,
    *,
    use_fingerprint: bool = False,
    pl_dir=None,
    cache_root=None,
    http_client=None,
    fpcalc_runner=None,
) -> dict:
    """Enrich one specific track on demand (from Deck track context menu or CLI)."""
    ap = os.path.normpath(os.path.abspath(track_path)) if track_path else ''
    if not ap or not os.path.isfile(ap):
        return {'ok': False, 'error': 'track-not-found'}

    cfg = load_config(pl_dir=pl_dir)
    secrets = load_secrets(pl_dir=pl_dir)
    http = http_client if http_client is not None else RateLimitedHttp()

    db_path = music_index.default_index_path(cache_root=cache_root)
    conn = music_index.open_db(db_path)
    try:
        row = conn.execute('SELECT * FROM tracks WHERE path = ?', (ap,)).fetchone()
        if row is None:
            return {'ok': False, 'error': 'track-not-indexed'}

        patch: dict = {}
        if use_fingerprint:
            fp_res = lookup_acoustid(
                http,
                secrets.get('acoustidApiKey', ''),
                ap,
                fetch_cover=cfg.get('fetchCovers', True),
                cache_root=cache_root,
                fpcalc_runner=fpcalc_runner,
            )
            if fp_res.get('_error'):
                return {'ok': False, 'error': fp_res['_error']}
            _merge_provider_results(patch, fp_res)

        eff_artist = patch.get('artist') or row['album_artist'] or row['artist']
        eff_album = patch.get('album') or row['album']
        eff_title = patch.get('title') or row['title']
        need_cover = cfg.get('fetchCovers', True) and (not row['cover_path'] or not cfg.get('onlyMissing', True)) and not patch.get('coverPath')
        need_genre = cfg.get('fetchGenre', True) and (not row['genre'] or not cfg.get('onlyMissing', True)) and not patch.get('genre')

        if need_cover or need_genre or not patch:
            meta_patch = _run_metadata_providers(
                http, cfg, secrets,
                artist=eff_artist, album=eff_album, title=eff_title,
                need_cover=need_cover, need_genre=need_genre,
                cache_root=cache_root,
            )
            _merge_provider_results(patch, meta_patch)

        if not any(patch.get(k) for k in ('title', 'artist', 'album', 'year', 'genre', 'coverPath')):
            return {'ok': True, 'matched': False, 'updated': 0, 'source': ''}

        # When cover/genre was found for a known album, propagate cover & genre to sibling tracks missing them
        target_rows = [row]
        only_missing = bool(cfg.get('onlyMissing', True))
        override_tags = bool(patch.get('overrideTags'))

        with conn:
            updated = _apply_override_to_paths(
                conn, target_rows, patch,
                only_missing=only_missing,
                override_tags=override_tags,
            )
            if row['album_key'] and row['album_key'] != 'alb:__singles__' and (patch.get('coverPath') or patch.get('genre') or patch.get('year')):
                siblings = conn.execute(
                    'SELECT * FROM tracks WHERE album_key = ? AND path != ?',
                    (row['album_key'], ap),
                ).fetchall()
                if siblings:
                    alb_patch = {k: patch[k] for k in ('coverPath', 'genre', 'year', 'mbid', 'source') if patch.get(k)}
                    updated += _apply_override_to_paths(conn, siblings, alb_patch, only_missing=True, override_tags=False)

        updated_row = conn.execute('SELECT * FROM tracks WHERE path = ?', (ap,)).fetchone()
        return {
            'ok': True,
            'matched': True,
            'updated': updated,
            'source': patch.get('source', ''),
            'coverAdded': bool(patch.get('coverPath')),
            'genre': updated_row['genre'] if updated_row else '',
            'title': updated_row['title'] if updated_row else '',
            'artist': updated_row['artist'] if updated_row else '',
            'album': updated_row['album'] if updated_row else '',
            'coverUrl': Path(updated_row['cover_path']).as_uri() if (updated_row and updated_row['cover_path']) else '',
        }
    finally:
        conn.close()


def enrich_batch(
    *,
    limit: int = 200,
    force: bool = False,
    pl_dir=None,
    cache_root=None,
    progress_cb=None,
    http_client=None,
    fpcalc_runner=None,
) -> dict:
    """Batch-enrich albums (1 lookup per album) + optional AcoustID on untagged singles."""
    global _STOP_REQUESTED
    _STOP_REQUESTED = False
    try:
        signal.signal(signal.SIGTERM, _handle_stop_signal)
        signal.signal(signal.SIGINT, _handle_stop_signal)
    except ValueError:
        pass

    cfg = load_config(pl_dir=pl_dir)
    if not cfg.get('enabled', False) and not force:
        return {'ok': False, 'error': 'enrichment-disabled'}

    secrets = load_secrets(pl_dir=pl_dir)
    http = http_client if http_client is not None else RateLimitedHttp()
    db_path = music_index.default_index_path(cache_root=cache_root)
    if not db_path.is_file():
        return {'ok': False, 'error': 'index-missing'}

    fetch_covers = bool(cfg.get('fetchCovers', True))
    fetch_genre = bool(cfg.get('fetchGenre', True))
    only_missing = bool(cfg.get('onlyMissing', True))
    if not fetch_covers and not fetch_genre:
        return {'ok': True, 'event': 'done', 'processed': 0, 'total': 0, 'enrichedAlbums': 0, 'enrichedTracks': 0, 'coversAdded': 0, 'stopped': False}

    max_items = max(1, min(5000, int(limit or 200)))
    now = int(time.time())
    conn = music_index.open_db(db_path)

    try:
        # Select distinct albums missing cover or genre (grouped: 1 network call per album!)
        need_clauses = []
        if fetch_covers:
            need_clauses.append('has_cover = 0')
        if fetch_genre:
            need_clauses.append('has_genre = 0')
        need_where = ' OR '.join(need_clauses)

        candidates = conn.execute(f'''
            SELECT album_key, album_title, sample_artist, sample_title, has_cover, has_genre, cnt
            FROM (
                SELECT
                    album_key,
                    MAX(CASE WHEN album != '' THEN album ELSE '' END) AS album_title,
                    MAX(COALESCE(NULLIF(album_artist, ''), artist)) AS sample_artist,
                    MAX(title) AS sample_title,
                    MAX(CASE WHEN cover_path != '' THEN 1 ELSE 0 END) AS has_cover,
                    MAX(CASE WHEN genre != '' THEN 1 ELSE 0 END) AS has_genre,
                    COUNT(*) AS cnt
                FROM tracks
                GROUP BY album_key
            )
            WHERE ({need_where})
            ORDER BY cnt DESC, album_title COLLATE NOCASE ASC
        ''').fetchall()

        # Filter out recently failed negative-cache entries unless --force
        cached_fail = {}
        if not force:
            for r in conn.execute("SELECT cache_key, attempted_at FROM enrich_cache WHERE status = 'not_found'"):
                cached_fail[r['cache_key']] = int(r['attempted_at'] or 0)

        todo = []
        for cand in candidates:
            ckey = 'alb:' + cand['album_key']
            if not force and ckey in cached_fail and (now - cached_fail[ckey]) < NEGATIVE_CACHE_TTL_SEC:
                continue
            todo.append(cand)
            if len(todo) >= max_items:
                break

        total = len(todo)
        processed = 0
        enriched_albums = 0
        enriched_tracks = 0
        covers_added = 0
        stopped = False

        if progress_cb is not None:
            progress_cb({
                'event': 'progress',
                'phase': 'enriching',
                'processed': 0,
                'total': total,
                'percent': 0 if total > 0 else 100,
                'enrichedAlbums': 0,
                'enrichedTracks': 0,
                'coversAdded': 0,
                'currentItem': '',
            })

        for cand in todo:
            if _STOP_REQUESTED:
                stopped = True
                break

            processed += 1
            album_key = cand['album_key']
            album_title = (cand['album_title'] or '').strip()
            sample_artist = (cand['sample_artist'] or '').strip()
            sample_title = (cand['sample_title'] or '').strip()
            need_cov = fetch_covers and (int(cand['has_cover'] or 0) == 0)
            need_gen = fetch_genre and (int(cand['has_genre'] or 0) == 0)
            label = ' · '.join(p for p in (sample_artist, album_title or sample_title) if p) or album_key

            if progress_cb is not None:
                pct = int(round(((processed - 1) * 100.0) / max(1, total)))
                progress_cb({
                    'event': 'progress',
                    'phase': 'enriching',
                    'processed': processed - 1,
                    'total': total,
                    'percent': min(99, max(0, pct)),
                    'enrichedAlbums': enriched_albums,
                    'enrichedTracks': enriched_tracks,
                    'coversAdded': covers_added,
                    'currentItem': label,
                })

            patch = _run_metadata_providers(
                http, cfg, secrets,
                artist=sample_artist,
                album=album_title,
                title=sample_title,
                need_cover=need_cov,
                need_genre=need_gen,
                cache_root=cache_root,
            )

            # Optional AcoustID fallback for untagged albums (no artist or no album)
            if (
                not patch
                and cfg.get('useAcoustid', False)
                and secrets.get('acoustidApiKey')
                and (not sample_artist or not album_title)
            ):
                first_row = conn.execute('SELECT path FROM tracks WHERE album_key = ? LIMIT 1', (album_key,)).fetchone()
                if first_row:
                    fp_patch = lookup_acoustid(
                        http,
                        secrets['acoustidApiKey'],
                        first_row['path'],
                        fetch_cover=need_cov,
                        cache_root=cache_root,
                        fpcalc_runner=fpcalc_runner,
                    )
                    if not fp_patch.get('_error'):
                        _merge_provider_results(patch, fp_patch)

            ckey = 'alb:' + album_key
            if patch and any(patch.get(k) for k in ('coverPath', 'genre', 'year', 'album', 'artist')):
                rows = conn.execute('SELECT * FROM tracks WHERE album_key = ?', (album_key,)).fetchall()
                alb_patch = {
                    k: patch[k]
                    for k in ('coverPath', 'genre', 'year', 'albumArtist', 'mbid', 'source')
                    if patch.get(k)
                }
                if not album_title and patch.get('album'):
                    alb_patch['album'] = patch['album']
                if not sample_artist and patch.get('artist'):
                    alb_patch['artist'] = patch['artist']

                with conn:
                    upd = _apply_override_to_paths(conn, rows, alb_patch, only_missing=only_missing, override_tags=False)
                    conn.execute(
                        'INSERT OR REPLACE INTO enrich_cache(cache_key, status, source, payload, attempted_at) VALUES (?, ?, ?, ?, ?)',
                        (ckey, 'ok', patch.get('source', ''), '', int(time.time())),
                    )
                if upd > 0:
                    enriched_albums += 1
                    enriched_tracks += upd
                    if patch.get('coverPath') and need_cov:
                        covers_added += 1
            else:
                with conn:
                    conn.execute(
                        'INSERT OR REPLACE INTO enrich_cache(cache_key, status, source, payload, attempted_at) VALUES (?, ?, ?, ?, ?)',
                        (ckey, 'not_found', '', '', int(time.time())),
                    )

            if progress_cb is not None:
                pct = int(round((processed * 100.0) / max(1, total)))
                progress_cb({
                    'event': 'progress',
                    'phase': 'enriching',
                    'processed': processed,
                    'total': total,
                    'percent': min(99 if processed < total else 100, max(0, pct)),
                    'enrichedAlbums': enriched_albums,
                    'enrichedTracks': enriched_tracks,
                    'coversAdded': covers_added,
                    'currentItem': label,
                })

        return {
            'ok': True,
            'event': 'done',
            'processed': processed,
            'total': total,
            'enrichedAlbums': enriched_albums,
            'enrichedTracks': enriched_tracks,
            'coversAdded': covers_added,
            'stopped': stopped,
        }
    finally:
        conn.close()


def _collect_local_folder_images(folder_path: str, source_root: str = '') -> list[dict]:
    """List all image files in the album folder, artwork subdirs, and parent folder."""
    if not folder_path or not os.path.isdir(folder_path):
        return []
    img_exts = {'.jpg', '.jpeg', '.png', '.webp', '.bmp', '.gif'}
    seen: set[str] = set()
    out: list[dict] = []

    def _scan_dir(dpath: str, scope_label: str) -> None:
        try:
            with os.scandir(dpath) as it:
                entries = sorted(it, key=lambda e: e.name.lower())
        except OSError:
            return
        for de in entries:
            if de.name.startswith('.'):
                continue
            ext = os.path.splitext(de.name)[1].lower()
            if ext not in img_exts:
                continue
            try:
                if not de.is_file() or de.stat().st_size <= 0:
                    continue
            except OSError:
                continue
            ap = os.path.normpath(os.path.abspath(de.path))
            if ap in seen:
                continue
            seen.add(ap)
            out.append({
                'id': f'local:{ap}',
                'source': 'local',
                'label': de.name if not scope_label else f'{scope_label}/{de.name}',
                'previewUrl': Path(ap).as_uri(),
                'localPath': ap,
                'imageUrl': '',
            })

    _scan_dir(folder_path, '')
    # Artwork subfolders (Scans/, Covers/, Artwork/...)
    try:
        with os.scandir(folder_path) as it:
            subdirs = sorted(
                (de for de in it if not de.name.startswith('.') and de.name.lower() in music_index.COVER_SUBDIR_NAMES and de.is_dir()),
                key=lambda e: e.name.lower(),
            )
    except OSError:
        subdirs = []
    for sd in subdirs:
        _scan_dir(sd.path, sd.name)

    # Immediate parent folder (for multi-disc CD1/CD2), strictly below source_root
    parent = os.path.normpath(os.path.dirname(folder_path))
    if parent and parent != folder_path and (not source_root or music_index._strictly_below_root(parent, source_root)):
        _scan_dir(parent, '..')

    return out[:24]


def _collect_online_cover_candidates(http, cfg: dict, artist: str, album: str, title: str, max_items: int = 8) -> list[dict]:
    """Gather candidate cover art URLs from public sources without downloading them yet."""
    c_artist = '' if _is_generic_artist(artist) else _clean_artist_term(artist)
    c_album = _clean_album_term(album)
    c_title = _clean_query_term(title)
    if not c_album and not c_title:
        return []

    seen_urls: set[str] = set()
    candidates: list[dict] = []

    def _add(source: str, label: str, url: str) -> None:
        if not url or url in seen_urls or len(candidates) >= max_items:
            return
        if not re.match(r'^https?://', url, re.IGNORECASE) or 'spacer.gif' in url.lower():
            return
        seen_urls.add(url)
        candidates.append({
            'id': f'{source}:{len(candidates)}',
            'source': source,
            'label': label or source,
            'previewUrl': url,
            'localPath': '',
            'imageUrl': url,
        })

    # 1. Deezer (fast, reliable HD covers)
    if cfg.get('useDeezer', True) and len(candidates) < max_items:
        q_str = ' '.join(p for p in (c_artist, c_album or c_title) if p)
        if c_album:
            data = http.get_json('https://api.deezer.com/search/album?limit=5&q=' + urllib.parse.quote(q_str))
            for it in (data.get('data') if isinstance(data, dict) else None) or []:
                if not isinstance(it, dict):
                    continue
                url = str(it.get('cover_xl') or it.get('cover_big') or it.get('cover_medium') or '').strip()
                lbl = str(it.get('title') or '').strip()
                _add('deezer', f'Deezer · {lbl}' if lbl else 'Deezer', url)
                if len(candidates) >= 3:
                    break
        if c_title and len(candidates) < 3:
            data = http.get_json('https://api.deezer.com/search?limit=5&q=' + urllib.parse.quote(f'{c_artist} {c_title}'.strip()))
            for it in (data.get('data') if isinstance(data, dict) else None) or []:
                if not isinstance(it, dict):
                    continue
                alb = it.get('album') if isinstance(it.get('album'), dict) else {}
                url = str(alb.get('cover_xl') or alb.get('cover_big') or alb.get('cover_medium') or '').strip()
                lbl = str(alb.get('title') or it.get('title') or '').strip()
                _add('deezer', f'Deezer · {lbl}' if lbl else 'Deezer', url)
                if len(candidates) >= 3:
                    break

    # 2. iTunes Search (1000x1000 HD covers)
    if cfg.get('useItunes', True) and len(candidates) < max_items:
        term = ' '.join(p for p in (c_artist, c_album or c_title) if p)
        entity = 'album' if c_album else 'song'
        data = http.get_json('https://itunes.apple.com/search?media=music&limit=5&entity=' + entity + '&term=' + urllib.parse.quote(term))
        added_it = 0
        for it in (data.get('results') if isinstance(data, dict) else None) or []:
            if not isinstance(it, dict):
                continue
            art_url = str(it.get('artworkUrl100') or it.get('artworkUrl60') or '').strip()
            if not art_url:
                continue
            hd_url = re.sub(r'/\d+x\d+bb\.', '/600x600bb.', art_url)
            lbl = str(it.get('collectionName') or it.get('trackName') or '').strip()
            _add('itunes', f'iTunes · {lbl}' if lbl else 'iTunes', hd_url)
            added_it += 1
            if added_it >= 3 or len(candidates) >= max_items:
                break

    # 3. MusicBrainz / Cover Art Archive
    if cfg.get('useMusicBrainz', True) and c_album and len(candidates) < max_items:
        parts = [f'release:({c_album})']
        if c_artist:
            parts.append(f'artist:({c_artist})')
        q = urllib.parse.quote(' AND '.join(parts))
        data = http.get_json(f'https://musicbrainz.org/ws/2/release/?query={q}&fmt=json&limit=4')
        added_mb = 0
        for rel in (data.get('releases') if isinstance(data, dict) else None) or []:
            if not isinstance(rel, dict) or int(rel.get('score') or 0) < 70:
                continue
            rid = str(rel.get('id') or '').strip()
            if not rid:
                continue
            lbl = str(rel.get('title') or '').strip()
            _add('musicbrainz', f'MusicBrainz · {lbl}' if lbl else 'MusicBrainz', f'https://coverartarchive.org/release/{rid}/front-500')
            added_mb += 1
            if added_mb >= 2 or len(candidates) >= max_items:
                break

    # 4. Wikipedia / Wikimedia fallback
    if cfg.get('useWikimedia', True) and c_album and len(candidates) < max_items:
        query_str = ' '.join(p for p in (c_album, c_artist, 'album') if p)
        for lang in ('en', 'fr'):
            sdata = http.get_json(
                f'https://{lang}.wikipedia.org/w/api.php?'
                + urllib.parse.urlencode({'action': 'query', 'list': 'search', 'srsearch': query_str, 'srlimit': 3, 'format': 'json'})
            )
            hits = ((sdata.get('query') or {}).get('search')) if isinstance(sdata, dict) else None
            if not isinstance(hits, list) or not hits:
                continue
            ptitle = str((hits[0] or {}).get('title') or '').strip()
            if not ptitle or not _name_matches(c_album, _clean_query_term(ptitle)):
                continue
            idata = http.get_json(
                f'https://{lang}.wikipedia.org/w/api.php?'
                + urllib.parse.urlencode({'action': 'query', 'prop': 'pageimages', 'piprop': 'thumbnail', 'pithumbsize': 600, 'titles': ptitle, 'format': 'json'})
            )
            pages = ((idata.get('query') or {}).get('pages')) if isinstance(idata, dict) else None
            if isinstance(pages, dict):
                for page in pages.values():
                    thumb = page.get('thumbnail') if isinstance(page, dict) else None
                    if not isinstance(thumb, dict):
                        continue
                    src = str(thumb.get('source') or '').strip()
                    w = int(thumb.get('width') or 0)
                    h = int(thumb.get('height') or 0)
                    if src and not src.lower().endswith('.svg') and '.svg/' not in src.lower():
                        if w <= 0 or h <= 0 or (min(w, h) >= 200 and 0.72 <= (w / float(h)) <= 1.38):
                            _add('wikimedia', f'Wikipedia ({lang.upper()}) · {ptitle}', src)
                            break
            if any(c['source'] == 'wikimedia' for c in candidates):
                break

    return candidates[:max_items]


def list_cover_candidates(
    track_path: str,
    *,
    include_online: bool = True,
    pl_dir=None,
    cache_root=None,
    http_client=None,
) -> dict:
    """Return local folder images + optional online cover candidates for an album/track."""
    ap = os.path.normpath(os.path.abspath(track_path)) if track_path else ''
    if not ap or not os.path.isfile(ap):
        return {'ok': False, 'error': 'track-not-found'}

    cfg = load_config(pl_dir=pl_dir)
    http = http_client if http_client is not None else RateLimitedHttp()
    db_path = music_index.default_index_path(cache_root=cache_root)
    conn = music_index.open_db(db_path)
    try:
        row = conn.execute('SELECT * FROM tracks WHERE path = ?', (ap,)).fetchone()
        if row is None:
            return {'ok': False, 'error': 'track-not-indexed'}
        folder_path = row['folder_path'] or os.path.dirname(ap)
        source_root = row['source_root'] or ''
        artist = row['album_artist'] or row['artist'] or ''
        album = row['album'] or ''
        title = row['title'] or ''
        cur_cov = row['cover_path'] or ''

        local_cands = _collect_local_folder_images(folder_path, source_root)
        online_cands = _collect_online_cover_candidates(http, cfg, artist, album, title) if include_online else []
        return {
            'ok': True,
            'trackPath': ap,
            'folderPath': folder_path,
            'albumTitle': album or title or os.path.basename(folder_path),
            'artistName': artist,
            'currentCoverPath': cur_cov,
            'currentCoverUrl': Path(cur_cov).as_uri() if cur_cov and os.path.isfile(cur_cov) else '',
            'localCandidates': local_cands,
            'onlineCandidates': online_cands,
        }
    finally:
        conn.close()


def apply_album_cover(
    track_path: str,
    *,
    local_path: str = '',
    image_url: str = '',
    reset: bool = False,
    pl_dir=None,
    cache_root=None,
    http_client=None,
) -> dict:
    """Force a chosen local/online cover (or reset to auto detection) across all tracks of the album."""
    ap = os.path.normpath(os.path.abspath(track_path)) if track_path else ''
    if not ap or not os.path.isfile(ap):
        return {'ok': False, 'error': 'track-not-found'}

    db_path = music_index.default_index_path(cache_root=cache_root)
    conn = music_index.open_db(db_path)
    try:
        row = conn.execute('SELECT * FROM tracks WHERE path = ?', (ap,)).fetchone()
        if row is None:
            return {'ok': False, 'error': 'track-not-indexed'}

        if row['album_key'] and row['album_key'] != 'alb:__singles__':
            target_rows = conn.execute('SELECT * FROM tracks WHERE album_key = ?', (row['album_key'],)).fetchall()
        else:
            target_rows = [row]

        now = int(time.time())
        if reset:
            # Clear manual cover override and restore automatic embedded/folder cover
            with conn:
                for tr in target_rows:
                    p = tr['path']
                    conn.execute(
                        "UPDATE enrich_overrides SET cover_path = '', source = CASE WHEN source = 'manual' THEN '' ELSE source END, updated_at = ? WHERE path = ?",
                        (now, p),
                    )
                    # Try embedded cover first, then local folder cover
                    new_cov = ''
                    new_src = ''
                    try:
                        raw_meta = music_metadata.extract_file_metadata(p, cache_root=cache_root)
                        emb = str(raw_meta.get('embeddedCoverPath') or '')
                        if emb and os.path.isfile(emb):
                            new_cov, new_src = emb, 'embedded'
                    except Exception:
                        pass
                    if not new_cov:
                        import music_library as _ml
                        new_cov, new_src = music_index.find_cover_with_parents(
                            p, tr['source_root'] or '', _ml.is_cover_image_file,
                            _ml.COVER_PRIORITY_STEMS, _ml.COVER_KEYWORDS,
                        )
                    conn.execute(
                        'UPDATE tracks SET cover_path = ?, cover_source = ? WHERE path = ?',
                        (new_cov, new_src, p),
                    )
                if row['album_key']:
                    conn.execute('DELETE FROM enrich_cache WHERE cache_key = ?', ('alb:' + row['album_key'],))
            refreshed = conn.execute('SELECT cover_path, cover_source FROM tracks WHERE path = ?', (ap,)).fetchone()
            cp = refreshed['cover_path'] if refreshed else ''
            return {
                'ok': True,
                'reset': True,
                'updated': len(target_rows),
                'coverPath': cp,
                'coverUrl': Path(cp).as_uri() if cp and os.path.isfile(cp) else '',
                'coverFullUrl': Path(cp).as_uri() if cp and os.path.isfile(cp) else '',
                'coverSource': refreshed['cover_source'] if refreshed else '',
            }

        chosen_path = ''
        if local_path:
            lp = os.path.normpath(os.path.abspath(local_path))
            if not os.path.isfile(lp):
                return {'ok': False, 'error': 'cover-file-not-found'}
            chosen_path = lp
        elif image_url:
            http = http_client if http_client is not None else RateLimitedHttp()
            # Prefer 1000x1000 on iTunes URLs when actually downloading the chosen cover
            dl_url = re.sub(r'/600x600bb\.', '/1000x1000bb.', image_url)
            chosen_path = _save_online_cover(http, dl_url, cache_root=cache_root) or _save_online_cover(http, image_url, cache_root=cache_root)
            if not chosen_path:
                return {'ok': False, 'error': 'cover-download-failed'}
        else:
            return {'ok': False, 'error': 'missing-cover-source'}

        with conn:
            for tr in target_rows:
                p = tr['path']
                existing_ov = conn.execute('SELECT * FROM enrich_overrides WHERE path = ?', (p,)).fetchone()
                conn.execute(
                    '''
                    INSERT OR REPLACE INTO enrich_overrides(
                        path, title, artist, album_artist, album, year, genre,
                        cover_path, mbid, source, override_tags, updated_at
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    ''',
                    (
                        p,
                        existing_ov['title'] if existing_ov else '',
                        existing_ov['artist'] if existing_ov else '',
                        existing_ov['album_artist'] if existing_ov else '',
                        existing_ov['album'] if existing_ov else '',
                        existing_ov['year'] if existing_ov else '',
                        existing_ov['genre'] if existing_ov else '',
                        chosen_path,
                        existing_ov['mbid'] if existing_ov else '',
                        'manual',
                        existing_ov['override_tags'] if existing_ov else 0,
                        now,
                    ),
                )
                conn.execute(
                    "UPDATE tracks SET cover_path = ?, cover_source = 'manual' WHERE path = ?",
                    (chosen_path, p),
                )
            if row['album_key']:
                conn.execute(
                    "INSERT OR REPLACE INTO enrich_cache(cache_key, status, source, payload, attempted_at) VALUES (?, 'ok', 'manual', '', ?)",
                    ('alb:' + row['album_key'], now),
                )

        import music_thumbs as _mt
        return {
            'ok': True,
            'reset': False,
            'updated': len(target_rows),
            'coverPath': chosen_path,
            'coverUrl': _mt.thumbnail_url(chosen_path, cache_root=cache_root),
            'coverFullUrl': Path(chosen_path).as_uri(),
            'coverSource': 'manual',
        }
    finally:
        conn.close()
