"""Tests for shared JSON i18n dictionaries, key/placeholder parity, backend/i18n.py and tray.py."""
from pathlib import Path
import importlib.util
import json
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
BACKEND = ROOT / 'backend'
if str(BACKEND) not in sys.path:
    sys.path.insert(0, str(BACKEND))

import i18n  # noqa: E402

PLACEHOLDER_RE = re.compile(r'\{([A-Za-z0-9_]+)\}')


class I18nTest(unittest.TestCase):
    def test_manifest_and_dictionary_parity(self):
        manifest = i18n.load_manifest()
        self.assertEqual(manifest.get('defaultFallback'), 'en')
        codes = i18n.supported_codes()
        self.assertIn('en', codes)
        self.assertIn('fr', codes)

        dicts = {}
        for code in codes:
            fp = ROOT / 'i18n' / f'{code}.js'
            self.assertTrue(fp.is_file(), f'Missing dictionary {fp}')
            data = i18n.load_js_json(fp)
            self.assertIsInstance(data, dict)
            self.assertGreater(len(data), 0)
            for k, v in data.items():
                self.assertIsInstance(k, str)
                self.assertIsInstance(v, str)
                self.assertTrue(v.strip(), f'Empty value for {code}:{k}')
            dicts[code] = data

        ref_keys = set(dicts['en'].keys())
        for code, data in dicts.items():
            self.assertEqual(set(data.keys()), ref_keys, f'Key mismatch in i18n/{code}.json')
            for k in ref_keys:
                en_ph = sorted(PLACEHOLDER_RE.findall(dicts['en'][k]))
                cur_ph = sorted(PLACEHOLDER_RE.findall(data[k]))
                self.assertEqual(cur_ph, en_ph, f'Placeholder mismatch for {code}:{k}')

    def test_locale_detection_and_fallback(self):
        self.assertEqual(i18n.detect_locale(env={'LANG': 'en_US.UTF-8'}), 'en')
        self.assertEqual(i18n.detect_locale(env={'LANG': 'fr_FR.UTF-8'}), 'fr')
        self.assertEqual(i18n.detect_locale(env={'LANG': 'fr_CA.UTF-8'}), 'fr')
        self.assertEqual(i18n.detect_locale(env={'LANG': 'de_DE.UTF-8'}), 'en')
        self.assertEqual(i18n.detect_locale(env={'LANG': 'C'}), 'en')
        self.assertEqual(i18n.detect_locale(env={'LANG': 'en_US.UTF-8', 'LC_MESSAGES': 'fr_FR.UTF-8'}), 'fr')
        self.assertEqual(i18n.detect_locale(env={'LANG': 'en_US.UTF-8', 'EDGE_LANG': 'fr'}), 'fr')
        self.assertEqual(i18n.detect_locale(explicit='fr', env={'LANG': 'en_US.UTF-8'}), 'fr')
        self.assertEqual(i18n.detect_locale(explicit='system', env={'LANG': 'en_US.UTF-8'}), 'en')

    def test_translator_runtime_and_live_switch(self):
        tr = i18n.Translator(env={'LANG': 'en_US.UTF-8'})
        self.assertEqual(tr.locale, 'en')
        self.assertEqual(tr.t('tray.openStudio'), 'Open settings')
        self.assertEqual(tr.t('i18n.systemOption', language='English (US)'), 'System (English (US))')
        tr.set_locale('fr')
        self.assertEqual(tr.locale, 'fr')
        self.assertEqual(tr.t('tray.openStudio'), 'Ouvrir la configuration')
        self.assertEqual(tr.t('i18n.systemOption', language='English (US)'), 'Système (English (US))')
        self.assertEqual(tr.t('missing.key', default='Fallback'), 'Fallback')
        self.assertEqual(tr.t('missing.key'), 'missing.key')

    def test_tray_entries_present_in_all_dictionaries(self):
        tray_src = (BACKEND / 'tray.py').read_text(encoding='utf-8')
        block = tray_src[tray_src.index('TRAY_ENTRIES = ['):tray_src.index(']', tray_src.index('TRAY_ENTRIES = ['))]
        keys = re.findall(r"'(tray\.[A-Za-z0-9_]+)'", block)
        self.assertGreaterEqual(len(keys), 6)
        for code in i18n.supported_codes():
            data = i18n.load_js_json(ROOT / 'i18n' / f'{code}.js')
            for key in keys:
                self.assertIn(key, data, f'{key} missing in {code}.js')


if __name__ == '__main__':
    unittest.main()
