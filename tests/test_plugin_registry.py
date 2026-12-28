"""M01: temporary metadata and inert files only."""
from pathlib import Path
import json
import tempfile
import unittest

from core.plugin_registry import discover, Invalid, native_kinds


class RegistryTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name) / "plugins"

    def add(self, folder_id, **changes):
        name = folder_id
        folder = self.root / name
        folder.mkdir(parents=True, exist_ok=True)
        (folder / "View.qml").write_text("deliberately not QML")
        data = dict(id=name, name="Démo", version="1.0.0", apiVersion=1,
                    widgets=[dict(kind=name, name="Test", category="Divers",
                                  view="View.qml", w=4, h=3, mw=2, mh=1)])
        data.update(changes)
        (folder / "plugin.json").write_text(json.dumps(data))
        return data

    def scan(self):
        return discover(self.root)

    def test_absent_and_empty(self):
        self.assertEqual(self.scan(), dict(apiVersion=1, plugins=[], errors={}))
        self.root.mkdir()
        (self.root / "README.md").touch()
        self.assertEqual(self.scan()["plugins"], [])

    def test_order_and_no_execution_or_writes(self):
        results = []
        for order in ("azb", "bza"):
            self.root = self.root.parent / order
            for name in order:
                self.add(name, dependencies=["z"] if name == "a" else [], services=["media", "audio"])
            self.add("broken", apiVersion=2)
            self.add("missing", dependencies=["absent"])
            files = {p: p.read_bytes() for p in self.root.rglob("*") if p.is_file()}
            results.append(json.dumps(self.scan()))
            self.assertEqual(files, {p: p.read_bytes() for p in self.root.rglob("*") if p.is_file()})
        self.assertEqual(*results)
        result = self.scan()
        self.assertEqual([p["id"] for p in result["plugins"]], ["b", "z", "a"])
        self.assertEqual(result["plugins"][0]["services"], ["audio", "media"])
        self.assertEqual(result["errors"], {"broken": "apiVersion", "missing": "dependency:absent"})

    def test_mixed_contributions_and_tab_only(self):
        def tab(name, order):
            return dict(id=name, title=name, order=order, view="View.qml")
        widget = self.add("demo")["widgets"][0]
        widget.update(single=True, settings="ui/Edit.qml", preview="View.qml")
        (self.root / "demo/ui").mkdir()
        (self.root / "demo/ui/Edit.qml").touch()
        self.add("demo", widgets=[widget], studioTabs=[tab("c", 2), tab("b", 1), tab("a", 1)])
        self.add("other", widgets=[], studioTabs=[tab("d", 3)])
        result = self.scan()
        self.assertFalse(result["errors"])
        self.assertEqual(len(result["plugins"]), 2)
        self.assertEqual([t["id"] for t in result["plugins"][0]["studioTabs"]], list("abc"))

    def test_native_collisions(self):
        self.assertEqual(len(native_kinds()), 132)
        for kind in native_kinds():
            self.add(kind)
        for name in ("pages", "global", "drawer", "accounts"):
            self.add("tab_" + name, studioTabs=[dict(id=name, title="T", order=1, view="View.qml")])
        result = self.scan()
        self.assertFalse(result["plugins"])
        self.assertEqual(len(result["errors"]), 136)
        self.assertTrue(all(v.startswith("collision-") for v in result["errors"].values()))

    def test_all_conflicting_owners_rejected(self):
        widget = self.add("a")["widgets"][0]
        self.add("b", widgets=[widget])
        self.add("c", dependencies=["b"])
        self.add("d", id="a")
        tab = dict(id="extra", title="T", order=1, view="View.qml")
        self.add("e", studioTabs=[tab])
        self.add("f", studioTabs=[tab])
        self.add("g", studioTabs=[dict(tab, id="more")]*2)
        self.add("ok")
        result = self.scan()
        self.assertEqual([p["id"] for p in result["plugins"]], ["ok"])
        self.assertEqual(result["errors"], dict(a="collision-kind:a", b="collision-kind:a",
                         c="dependency:b", d="folder-id", e="collision-tab:extra",
                         f="collision-tab:extra", g="collision-tab:more"))

    def test_cycles_and_transitive_failure(self):
        for name, dep in zip("abcdefg", "bacaxef"):
            self.add(name, dependencies=[dep])
        errors = self.scan()["errors"]
        for name in "abcd":
            self.assertEqual(errors[name], "cycle-or-dependent")
        for name in "efg":
            self.assertTrue(errors[name].startswith("dependency:"))

    def test_bad_manifest(self):
        folder = self.root / "bad"
        folder.mkdir(parents=True)
        self.assertEqual(self.scan()["errors"]["bad"], "missing-manifest")
        for raw in (b'{', b'[]', b'{"id":"bad","id":"bad"}', b'\xff', b'{"token":"private"}'):
            (folder / "plugin.json").write_bytes(raw)
            self.assertIn("bad", self.scan()["errors"])
            self.assertNotIn("private", str(self.scan()))

    def test_invalid_fields(self):
        for change in (dict(apiVersion=True), dict(apiVersion=1.0), dict(version="1"),
                       dict(name=" "), dict(id="../bad"), dict(unknown=1), dict(widgets=[]),
                       dict(services=["secret"]), dict(services=["media"]*2),
                       dict(dependencies=["a"]*2), dict(dependencies=[{}]),
                       dict(studioTabs={}), dict(widgets=[None])):
            with self.subTest(change=change):
                self.add("bad", **change)
                self.assertIn("bad", self.scan()["errors"])

    def test_invalid_widget_and_tab(self):
        widget = self.add("bad")["widgets"][0]
        for changes in (dict(w=True), dict(mh=4), dict(w=65), dict(h=19), dict(mw=0),
                        dict(kind="Bad!"), dict(single=1), dict(settings="Absent.qml")):
            self.add("bad", widgets=[dict(widget, **changes)])
            self.assertIn("bad", self.scan()["errors"])
        for order in (-1, True, 2.5):
            self.add("bad", studioTabs=[dict(id="tab", title="T", view="View.qml", order=order)])
            self.assertFalse(self.scan()["plugins"])

    def test_path_rejection(self):
        widget = self.add("bad")["widgets"][0]
        outside = self.root / "Outside.qml"
        outside.touch()
        for path in ("../Outside.qml", str(outside), "file:///View.qml", "a\\View.qml",
                     "ui//View.qml", "./View.qml", "absent.qml", "plugin.json", None):
            self.add("bad", widgets=[dict(widget, view=path)])
            self.assertIn("bad", self.scan()["errors"])

    def test_links(self):
        self.add("bad")
        folder = self.root / "bad"
        (self.root / "alias").symlink_to(folder)
        (folder / "View.qml").unlink()
        (folder / "View.qml").symlink_to(self.root.parent / "Outside.qml")
        (self.root.parent / "Outside.qml").touch()
        self.assertEqual(self.scan()["errors"], {"alias": "symlink", "bad": "symlink"})
        (folder / "ui").symlink_to(self.root.parent)
        widget = dict(kind="test", name="Test", category="C", view="ui/Outside.qml",
                      w=2, h=2, mw=1, mh=1)
        (folder / "plugin.json").write_text(json.dumps(dict(id="bad", name="Test", version="1.0.0",
                                                       apiVersion=1, widgets=[widget])))
        self.assertEqual(self.scan()["errors"]["bad"], "symlink")
        (folder / "plugin.json").unlink()
        (folder / "plugin.json").symlink_to(self.root.parent / "Outside.qml")
        self.assertEqual(self.scan()["errors"]["bad"], "symlink")
        alias = self.root.parent / "alias"
        alias.symlink_to(self.root)
        with self.assertRaises(Invalid):
            discover(alias)

    def test_repository_registry(self):
        from core.plugin_registry import ROOT
        self.assertEqual(discover(ROOT / "plugins")["errors"], {})

    def test_opt_in_user_plugins_discovery_and_collision(self):
        from core.plugin_registry import ROOT
        with tempfile.TemporaryDirectory() as user_tmp:
            user_root = Path(user_tmp)
            pdir = user_root / "custom_btn"
            pdir.mkdir()
            (pdir / "run.py").write_text("#!/usr/bin/env python3\n", encoding="utf-8")
            (pdir / "plugin.json").write_text(json.dumps({
                "id": "custom_btn",
                "name": "Custom Button",
                "version": "1.0.0",
                "apiVersion": 1,
                "actions": [{
                    "id": "custom_btn.ping",
                    "name": "Ping",
                    "category": "Custom",
                    "targets": ["streamdeck", "deck"],
                    "handler": "run.py",
                    "params": [{"key": "url", "type": "string", "label": "URL"}]
                }]
            }), encoding="utf-8")
            coll = user_root / "obs_actions"
            coll.mkdir()
            (coll / "plugin.json").write_text(json.dumps({
                "id": "obs_actions",
                "name": "Shadow OBS",
                "version": "1.0.0",
                "apiVersion": 1,
                "services": ["obs"],
                "actions": [{"id": "obs_actions.fake", "name": "Fake", "category": "OBS", "serviceCommand": "obs.reconnect"}]
            }), encoding="utf-8")

            reg = discover(ROOT / "plugins", extra_roots=[user_root])
            ids = [p["id"] for p in reg["plugins"]]
            self.assertIn("custom_btn", ids)
            self.assertIn("obs_actions", ids)
            custom = next(p for p in reg["plugins"] if p["id"] == "custom_btn")
            self.assertEqual(custom["source"], "user")
            self.assertEqual(custom["rootPath"], str(pdir.resolve()))
            self.assertIn("user:obs_actions", reg["errors"])

    def test_command_exit_codes(self):
        import shutil
        import subprocess
        import sys
        from core.plugin_registry import ROOT

        core = self.root.parent / "core"
        core.mkdir()
        for filename in ("plugin_registry.py", "LayoutCatalog.js"):
            shutil.copyfile(ROOT / "core" / filename, core / filename)

        def run():
            return subprocess.run([sys.executable, str(core / "plugin_registry.py")],
                                  cwd=core, capture_output=True, text=True, timeout=10)

        self.add("good")
        result = run()
        self.assertEqual(result.returncode, 0)
        self.assertEqual(json.loads(result.stdout), self.scan())
        self.add("bad", version="invalid")
        result = run()
        self.assertEqual(result.returncode, 1)
        self.assertEqual(json.loads(result.stdout), self.scan())
        (core / "LayoutCatalog.js").write_text("unexpected source format")
        result = run()
        self.assertEqual(result.returncode, 2)
        self.assertEqual(result.stdout, "")
        self.assertEqual(result.stderr.strip(), "catalog-format")
