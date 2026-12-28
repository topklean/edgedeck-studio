"""Tests for shared JSON i18n dictionaries, key/placeholder parity, backend/i18n.py and tray.py."""
from pathlib import Path
import importlib.util
import json
import os
import re
import sys
import tempfile
import unittest
from unittest import mock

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

    def test_app_ini_language_preference_and_tr_helper(self):
        with tempfile.TemporaryDirectory() as tmp:
            app_ini = Path(tmp) / 'app.ini'
            app_ini.write_text('[App]\nlanguage=fr\n', encoding='utf-8')
            env_base = {'EDGE_STUDIO_CONFIG': tmp, 'LANG': 'en_US.UTF-8'}
            with mock.patch.dict(os.environ, env_base, clear=False):
                os.environ.pop('EDGE_LANG', None)
                self.assertEqual(i18n.detect_locale(), 'fr')
                self.assertEqual(i18n.tr('backend.chatSend.sent'), 'Message envoyé.')
                app_ini.write_text('[App]\nlanguage=en\n', encoding='utf-8')
                self.assertEqual(i18n.detect_locale(), 'en')
                self.assertEqual(i18n.tr('backend.chatSend.sent'), 'Message sent.')
                # EDGE_LANG takes precedence over app.ini.
                with mock.patch.dict(os.environ, {'EDGE_LANG': 'fr'}):
                    self.assertEqual(i18n.detect_locale(), 'fr')
                    self.assertEqual(i18n.tr('backend.chatSend.sent'), 'Message envoyé.')

    def test_backend_modules_localized_en_and_fr(self):
        import chat_send
        import export_dashboard
        import favorites
        import obs_config
        import pick_image
        import profiles

        with mock.patch.dict(os.environ, {'EDGE_LANG': 'en'}):
            self.assertEqual(chat_send.send('bad')['message'], 'Invalid request.')
            self.assertEqual(export_dashboard.write_export('{bad', '/tmp/a.json')['message'], 'Invalid JSON configuration.')
            self.assertEqual(pick_image._finish('/tmp/file.txt')['message'], 'Unsupported format: choose a .jpg, .jpeg, or .png image.')
            self.assertIn('not configured', obs_config.public_status(Path('/nonexistent/obs.json'))['message'])
            # Stored data invariants must remain untranslated.
            model = favorites.model({'channels': ['demo'], 'selected': 'demo'})
            self.assertEqual(model['groups'][0]['name'], 'Non classés')
            with tempfile.TemporaryDirectory() as tmp:
                res = profiles.action_create('', '', False, Path(tmp), Path(tmp) / 'legacy')
                self.assertFalse(res['ok'])
                self.assertEqual(res['message'], 'Profile name cannot be empty.')
                self.assertEqual(res['activeProfileName'], 'Principal')

        with mock.patch.dict(os.environ, {'EDGE_LANG': 'fr'}):
            self.assertEqual(chat_send.send('bad')['message'], 'Requête invalide.')
            self.assertEqual(export_dashboard.write_export('{bad', '/tmp/a.json')['message'], 'Configuration JSON invalide.')
            self.assertEqual(pick_image._finish('/tmp/file.txt')['message'], 'Format non supporté : choisis une image .jpg, .jpeg ou .png.')
            self.assertIn('non configuré', obs_config.public_status(Path('/nonexistent/obs.json'))['message'])
            with tempfile.TemporaryDirectory() as tmp:
                res = profiles.action_create('', '', False, Path(tmp), Path(tmp) / 'legacy')
                self.assertFalse(res['ok'])
                self.assertEqual(res['message'], 'Le nom du profil ne peut pas être vide.')

    def test_all_python_backend_tr_keys_exist_in_catalogs(self):
        dicts = {code: i18n.load_js_json(ROOT / 'i18n' / f'{code}.js') for code in i18n.supported_codes()}
        pat = re.compile(r"""(?:^|[^A-Za-z0-9_])tr\(\s*['"]([a-zA-Z][a-zA-Z0-9_.-]+)['"]""")
        seen = set()
        for py in sorted(BACKEND.glob('*.py')):
            if py.name == 'i18n.py':
                continue
            text = py.read_text(encoding='utf-8')
            for match in pat.finditer(text):
                key = match.group(1)
                if '.' not in key:
                    continue
                seen.add(key)
                for code, data in dicts.items():
                    self.assertIn(key, data, f'{key} referenced in {py.name} missing from i18n/{code}.js')
        self.assertGreaterEqual(len(seen), 150)


if __name__ == '__main__':
    unittest.main()
