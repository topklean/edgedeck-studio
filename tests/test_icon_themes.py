import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock
import zipfile

REPO_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(REPO_ROOT / "backend"))
import icon_themes  # noqa: E402


VALID_SVG = b'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><circle cx="12" cy="12" r="8" fill="#4aa8ff"/></svg>'
VALID_DOCTYPE_SVG = (
    b'<?xml version="1.0" encoding="UTF-8"?>\n'
    b'<!DOCTYPE svg PUBLIC "-//W3C//DTD SVG 1.1//EN" "http://www.w3.org/Graphics/SVG/1.1/DTD/svg11.dtd">\n'
    b'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><rect x="2" y="2" width="20" height="20"/></svg>'
)
VALID_INKSCAPE_SVG = (
    b'<svg xmlns="http://www.w3.org/2000/svg" xmlns:inkscape="http://www.inkscape.org/namespaces/inkscape" viewBox="0 0 24 24">'
    b'<defs><inkscape:path-effect only_selected="false"/></defs>'
    b'<path d="M2 2h20v20H2z"/></svg>'
)


class IconThemesTests(unittest.TestCase):
    def test_catalog_integrity_and_builtin_svgs(self):
        catalog = icon_themes.load_catalog()
        taxonomy = catalog["icons"]
        self.assertGreaterEqual(len(taxonomy), 20)
        keys = [item["key"] for item in taxonomy]
        self.assertEqual(len(keys), len(set(keys)))

        themes = {t["id"]: t for t in catalog["themes"]}
        self.assertIn("builtin", themes)
        self.assertIn("openclipart-classic", themes)

        builtin = themes["builtin"]
        self.assertTrue(builtin["builtin"])
        self.assertTrue(builtin["monochrome"])
        for key in keys:
            spec = builtin["icons"][key]
            svg_path = REPO_ROOT / spec["localPath"]
            self.assertTrue(svg_path.is_file(), f"Missing builtin SVG {svg_path}")
            ok, reason = icon_themes.validate_svg_bytes(svg_path.read_bytes())
            self.assertTrue(ok, f"Invalid builtin SVG {svg_path}: {reason}")

        oc = themes["openclipart-classic"]
        self.assertFalse(oc["builtin"])
        self.assertFalse(oc["monochrome"])
        self.assertEqual(oc["sourceName"], "openclipart.org")
        seen_urls = set()
        for key in keys:
            url = oc["icons"][key]["url"]
            self.assertTrue(icon_themes.validate_remote_url(url), f"Unsafe URL for {key}: {url}")
            self.assertNotIn(url, seen_urls, f"Duplicate Openclipart URL for {key}")
            seen_urls.add(url)

    def test_svg_security_validation(self):
        self.assertTrue(icon_themes.validate_svg_bytes(VALID_SVG)[0])
        self.assertTrue(icon_themes.validate_svg_bytes(VALID_DOCTYPE_SVG)[0])
        self.assertTrue(icon_themes.validate_svg_bytes(VALID_INKSCAPE_SVG)[0])

        bad_cases = [
            b"",
            b"<html><body>not svg</body></html>",
            b'<svg xmlns="http://www.w3.org/2000/svg"><script>alert(1)</script></svg>',
            b'<svg xmlns="http://www.w3.org/2000/svg"><foreignObject/></svg>',
            b'<svg xmlns="http://www.w3.org/2000/svg" onload="alert(1)"><rect width="10" height="10"/></svg>',
            b'<svg xmlns="http://www.w3.org/2000/svg"><a href="javascript:alert(1)"><rect width="5" height="5"/></a></svg>',
            b'<!DOCTYPE svg [<!ENTITY xxe SYSTEM "file:///etc/passwd">]><svg xmlns="http://www.w3.org/2000/svg">&xxe;</svg>',
            b'<svg xmlns="http://www.w3.org/2000/svg">' + (b" " * (icon_themes.MAX_SVG_BYTES + 10)) + b"</svg>",
        ]
        for raw in bad_cases:
            ok, _ = icon_themes.validate_svg_bytes(raw)
            self.assertFalse(ok, f"Should reject malicious/invalid SVG: {raw[:60]!r}")

    def test_preview_install_and_uninstall_lifecycle_with_mock_network(self):
        with tempfile.TemporaryDirectory() as tmp:
            data_dir = Path(tmp) / "data"
            cache_dir = Path(tmp) / "cache"

            initial = icon_themes.build_state(data_dir, cache_dir)
            self.assertTrue(initial["ok"])
            by_id = {t["id"]: t for t in initial["themes"]}
            self.assertTrue(by_id["builtin"]["installed"])
            self.assertFalse(by_id["openclipart-classic"]["installed"])
            self.assertFalse(by_id["openclipart-classic"]["previewCached"])

            # Mock network download for preview
            with mock.patch.object(icon_themes, "fetch_svg_url", return_value=(VALID_SVG, "")) as mocked_fetch:
                prev = icon_themes.action_preview("openclipart-classic", data_dir, cache_dir)
                self.assertTrue(prev["ok"])
                self.assertEqual(prev["failed"], [])
                self.assertEqual(prev["downloaded"], 24)
                self.assertGreater(mocked_fetch.call_count, 0)
                oc = next(t for t in prev["themes"] if t["id"] == "openclipart-classic")
                self.assertFalse(oc["installed"])
                self.assertTrue(oc["previewCached"])
                self.assertEqual(oc["previewCount"], 24)

            # Install must reuse cached preview SVGs without touching network!
            with mock.patch.object(icon_themes, "fetch_svg_url", side_effect=AssertionError("Should reuse preview cache")):
                inst = icon_themes.action_install("openclipart-classic", data_dir, cache_dir)
                self.assertTrue(inst["ok"])
                self.assertEqual(inst["downloaded"], 24)
                oc = next(t for t in inst["themes"] if t["id"] == "openclipart-classic")
                self.assertTrue(oc["installed"])
                self.assertEqual(oc["installedCount"], 24)
                self.assertTrue((data_dir / "openclipart-classic" / "manifest.json").is_file())

            # Builtin cannot be uninstalled
            refuse = icon_themes.action_uninstall("builtin", data_dir, cache_dir)
            self.assertFalse(refuse["ok"])

            # Uninstall Openclipart cleanly removes data dir
            removed = icon_themes.action_uninstall("openclipart-classic", data_dir, cache_dir)
            self.assertTrue(removed["ok"])
            self.assertFalse((data_dir / "openclipart-classic").exists())
            oc = next(t for t in removed["themes"] if t["id"] == "openclipart-classic")
            self.assertFalse(oc["installed"])

    def test_import_local_directory_and_zip(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            data_dir = root / "data"
            cache_dir = root / "cache"

            # 1. Directory import with one good taxonomy icon, one custom icon, and one malicious SVG
            pack_dir = root / "My Pack"
            pack_dir.mkdir()
            (pack_dir / "music.svg").write_bytes(VALID_SVG)
            (pack_dir / "custom_rocket.svg").write_bytes(VALID_SVG)
            (pack_dir / "bad.svg").write_bytes(b'<svg xmlns="http://www.w3.org/2000/svg"><script>x()</script></svg>')

            res_dir = icon_themes.action_import(str(pack_dir), data_dir, cache_dir, monochrome=True)
            self.assertTrue(res_dir["ok"])
            self.assertEqual(res_dir["importedCount"], 2)
            self.assertEqual(len(res_dir["rejected"]), 1)
            tid = res_dir["themeId"]
            imported = next(t for t in res_dir["themes"] if t["id"] == tid)
            self.assertTrue(imported["localImport"])
            self.assertTrue(imported["monochrome"])
            self.assertTrue(imported["installed"])
            keys = [i["key"] for i in imported["icons"]]
            self.assertIn("music", keys)
            self.assertIn("custom_rocket", keys)
            self.assertTrue(any(c["id"] == "custom" for c in res_dir["categories"]))

            # 2. ZIP import with manifest.json and a path-traversal entry that must be skipped
            zip_path = root / "pack.zip"
            with zipfile.ZipFile(zip_path, "w") as zf:
                zf.writestr("manifest.json", json.dumps({"name": "Zip Color Pack", "monochrome": False, "author": "Test"}))
                zf.writestr("icons/home.svg", VALID_SVG)
                zf.writestr("icons/star.svg", VALID_DOCTYPE_SVG)
                zf.writestr("../escape.svg", VALID_SVG)

            res_zip = icon_themes.action_import(str(zip_path), data_dir, cache_dir)
            self.assertTrue(res_zip["ok"])
            self.assertEqual(res_zip["importedCount"], 2)
            ztid = res_zip["themeId"]
            ztheme = next(t for t in res_zip["themes"] if t["id"] == ztid)
            self.assertEqual(ztheme["name"], "Zip Color Pack")
            self.assertFalse(ztheme["monochrome"])
            self.assertFalse((data_dir / "escape.svg").exists())

            # Uninstall imported pack
            un = icon_themes.action_uninstall(ztid, data_dir, cache_dir)
            self.assertTrue(un["ok"])
            self.assertFalse(any(t["id"] == ztid for t in un["themes"]))


if __name__ == "__main__":
    unittest.main()
