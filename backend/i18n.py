#!/usr/bin/env python3
"""Shared single-source i18n loader for EdgeDeck Studio Python backends.

Reads the same i18n/*.js dictionary files (strict JSON payloads inside `.pragma library`)
used natively by Qt 6 / QML without duplication or build step.

Resolves language in priority order:
  1. explicit argument (--lang / code)
  2. EDGE_LANG environment variable
  3. LC_ALL / LC_MESSAGES / LANG system locale variables
  4. default fallback ('en')
"""
from __future__ import annotations

import json
import os
import re
from pathlib import Path
from typing import Any

I18N_DIR = Path(__file__).resolve().parents[1] / 'i18n'
_PLACEHOLDER_RE = re.compile(r'\{([A-Za-z0-9_]+)\}')


def load_js_json(path: Path) -> dict[str, Any]:
    raw = path.read_text(encoding='utf-8')
    start = raw.find('{')
    end = raw.rfind('}')
    if start < 0 or end < start:
        raise ValueError(f'Invalid i18n dictionary payload: {path}')
    return json.loads(raw[start:end + 1])


def load_manifest(i18n_dir: Path | None = None) -> dict[str, Any]:
    base = I18N_DIR if i18n_dir is None else Path(i18n_dir)
    path = base / 'languages.js'
    if not path.is_file():
        return {'defaultFallback': 'en', 'languages': [{'code': 'en', 'qtLocale': 'en_US'}]}
    return load_js_json(path)


def supported_codes(i18n_dir: Path | None = None) -> list[str]:
    manifest = load_manifest(i18n_dir)
    codes = [item['code'] for item in manifest.get('languages', []) if isinstance(item, dict) and item.get('code')]
    return codes or ['en']


def normalize_locale(raw: str | None, codes: list[str] | None = None, fallback: str = 'en') -> str:
    if not isinstance(raw, str):
        return ''
    clean = raw.strip().split('.')[0].split('@')[0].lower()
    if not clean or clean in ('c', 'posix', 'system', 'auto'):
        return ''
    allowed = codes if codes is not None else supported_codes()
    if clean in allowed:
        return clean
    primary = re.split(r'[-_]', clean)[0]
    if primary in allowed:
        return primary
    return ''


def _read_app_ini_language(config_dir: Path | None = None) -> str:
    base = config_dir
    if base is None:
        raw_dir = os.environ.get('EDGE_STUDIO_CONFIG', '').strip()
        base = Path(raw_dir) if raw_dir else (Path.home() / '.config' / 'edge-deck-studio')
    ini_path = base / 'app.ini'
    try:
        if not ini_path.is_file():
            return ''
        in_app = False
        for raw_line in ini_path.read_text(encoding='utf-8', errors='replace').splitlines():
            line = raw_line.strip()
            if not line or line.startswith(('#', ';')):
                continue
            if line.startswith('[') and line.endswith(']'):
                in_app = line[1:-1].strip().lower() == 'app'
                continue
            if in_app and '=' in line:
                k, v = line.split('=', 1)
                if k.strip().lower() == 'language':
                    return v.strip().strip('"\'')
    except OSError:
        return ''
    return ''


def detect_locale(explicit: str | None = None, env: dict[str, str] | None = None, i18n_dir: Path | None = None) -> str:
    manifest = load_manifest(i18n_dir)
    fallback = manifest.get('defaultFallback', 'en') or 'en'
    codes = [item['code'] for item in manifest.get('languages', []) if isinstance(item, dict) and item.get('code')] or [fallback]
    environ = os.environ if env is None else env
    app_pref = _read_app_ini_language() if (env is None and not explicit and not environ.get('EDGE_LANG')) else ''
    candidates = [
        explicit,
        environ.get('EDGE_LANG'),
        app_pref,
        environ.get('LC_ALL'),
        environ.get('LC_MESSAGES'),
        environ.get('LANG'),
    ]
    for candidate in candidates:
        code = normalize_locale(candidate, codes, fallback)
        if code:
            return code
    return fallback


class Translator:
    def __init__(self, lang: str | None = None, env: dict[str, str] | None = None, i18n_dir: Path | None = None):
        self.i18n_dir = I18N_DIR if i18n_dir is None else Path(i18n_dir)
        self.manifest = load_manifest(self.i18n_dir)
        self.fallback = self.manifest.get('defaultFallback', 'en') or 'en'
        self.codes = supported_codes(self.i18n_dir)
        self.dicts: dict[str, dict[str, str]] = {}
        for code in self.codes:
            fp = self.i18n_dir / f'{code}.js'
            if fp.is_file():
                data = load_js_json(fp)
                if isinstance(data, dict):
                    self.dicts[code] = {k: v for k, v in data.items() if isinstance(v, str)}
        self.locale = detect_locale(explicit=lang, env=env, i18n_dir=self.i18n_dir)

    def set_locale(self, lang: str | None) -> str:
        code = normalize_locale(lang, self.codes, self.fallback)
        self.locale = code or self.fallback
        return self.locale

    def t(self, key: str, default: str | None = None, **params: Any) -> str:
        active = self.dicts.get(self.locale, {})
        fb = self.dicts.get(self.fallback, {})
        template = active.get(key)
        if template is None:
            template = fb.get(key)
        if template is None:
            template = key if default is None else default
        if not params:
            return template
        return _PLACEHOLDER_RE.sub(lambda m: str(params[m.group(1)]) if m.group(1) in params else m.group(0), template)


_DEFAULT_TRANSLATOR: Translator | None = None
_DEFAULT_SIGNATURE: tuple[Any, ...] | None = None


def _runtime_signature() -> tuple[Any, ...]:
    cfg_dir = os.environ.get('EDGE_STUDIO_CONFIG', '').strip()
    base = Path(cfg_dir) if cfg_dir else (Path.home() / '.config' / 'edge-deck-studio')
    ini_path = base / 'app.ini'
    try:
        mtime = ini_path.stat().st_mtime_ns if ini_path.is_file() else 0
    except OSError:
        mtime = 0
    return (
        os.environ.get('EDGE_LANG', ''),
        os.environ.get('LC_ALL', ''),
        os.environ.get('LC_MESSAGES', ''),
        os.environ.get('LANG', ''),
        cfg_dir,
        mtime,
    )


def get_translator() -> Translator:
    global _DEFAULT_TRANSLATOR, _DEFAULT_SIGNATURE
    sig = _runtime_signature()
    if _DEFAULT_TRANSLATOR is None:
        _DEFAULT_TRANSLATOR = Translator()
        _DEFAULT_SIGNATURE = sig
    elif sig != _DEFAULT_SIGNATURE:
        _DEFAULT_TRANSLATOR.locale = detect_locale(i18n_dir=_DEFAULT_TRANSLATOR.i18n_dir)
        _DEFAULT_SIGNATURE = sig
    return _DEFAULT_TRANSLATOR


def tr(key: str, default: str | None = None, **params: Any) -> str:
    return get_translator().t(key, default=default, **params)
