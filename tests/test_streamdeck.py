import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
CONFIG_SCRIPT = ROOT / "modules" / "streamdeck" / "streamdeck_config.py"
WORKER_SCRIPT = ROOT / "modules" / "streamdeck" / "streamdeck_worker.py"
PROFILES_SCRIPT = ROOT / "backend" / "profiles.py"


class StreamDeckTests(unittest.TestCase):
    def test_config_roundtrip_and_sanitization(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, EDGE_STUDIO_CONFIG=tmp)
            env.pop("EDGE_PROFILE_DIR", None)
            payload = {
                "schemaVersion": 1,
                "devices": {
                    "virtual-1": {
                        "model": "xl",
                        "label": "Studio XL",
                        "virtual": True,
                        "brightness": 140,
                        "activePageId": "page-1",
                        "pages": [
                            {
                                "id": "page-1",
                                "name": "Live",
                                "keys": {
                                    "0": {
                                        "actionType": "obs_scene",
                                        "label": "Cam",
                                        "bgColor": "#181b29",
                                        "activeColor": "not-a-color",
                                        "params": {"sceneName": "Main"},
                                    },
                                    "2": {
                                        "actionType": "obs_actions.source_show",
                                        "params": {"sceneName": "Main", "sourceName": "Webcam"},
                                    },
                                    "999": {"actionType": "obs_scene"},
                                    "1": {"actionType": "invalid_action", "label": ""},
                                },
                            }
                        ],
                    }
                },
            }
            save = subprocess.run(
                [sys.executable, str(CONFIG_SCRIPT), "save", "--stdin"],
                input=json.dumps(payload) + "\n",
                text=True,
                capture_output=True,
                env=env,
                check=True,
            )
            saved = json.loads(save.stdout.strip().splitlines()[-1])
            self.assertTrue(saved["ok"])
            dev = saved["config"]["devices"]["virtual-1"]
            self.assertEqual(dev["brightness"], 100)
            self.assertEqual(dev["model"], "xl")
            keys = dev["pages"][0]["keys"]
            self.assertIn("0", keys)
            self.assertIn("2", keys)
            self.assertEqual(keys["2"]["actionType"], "obs_actions.source_show")
            self.assertEqual(keys["0"]["activeColor"], "")
            self.assertNotIn("999", keys)
            self.assertNotIn("1", keys)

            load = subprocess.run(
                [sys.executable, str(CONFIG_SCRIPT), "load"],
                text=True,
                capture_output=True,
                env=env,
                check=True,
            )
            loaded = json.loads(load.stdout.strip().splitlines()[-1])
            self.assertTrue(loaded["ok"])
            self.assertEqual(loaded["config"], saved["config"])

    def test_worker_mock_protocol_end_to_end(self):
        proc = subprocess.Popen(
            [sys.executable, "-u", str(WORKER_SCRIPT), "--mock", "--mock-model", "mk2"],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )
        try:
            assert proc.stdin is not None and proc.stdout is not None
            status = json.loads(proc.stdout.readline())
            self.assertEqual(status["type"], "status")
            self.assertTrue(status["available"])
            self.assertTrue(status["mock"])

            devices = json.loads(proc.stdout.readline())
            self.assertEqual(devices["type"], "devices")
            self.assertEqual(len(devices["devices"]), 1)
            serial = devices["devices"][0]["serial"]
            self.assertEqual(devices["devices"][0]["cols"], 5)
            self.assertEqual(devices["devices"][0]["rows"], 3)

            proc.stdin.write(json.dumps({"type": "set_brightness", "serial": serial, "brightness": 80}) + "\n")
            proc.stdin.write(json.dumps({"type": "set_key", "serial": serial, "key": 0, "spec": {"label": "Live"}}) + "\n")
            proc.stdin.write(json.dumps({"type": "simulate_key", "serial": serial, "key": 0, "pressed": True}) + "\n")
            proc.stdin.write(json.dumps({"type": "clear", "serial": serial}) + "\n")
            proc.stdin.write(json.dumps({"type": "shutdown"}) + "\n")
            proc.stdin.flush()

            ev = json.loads(proc.stdout.readline())
            self.assertEqual(ev["type"], "key_event")
            self.assertEqual(ev["serial"], serial)
            self.assertEqual(ev["key"], 0)
            self.assertTrue(ev["pressed"])

            rc = proc.wait(timeout=5)
            self.assertEqual(rc, 0)
        finally:
            if proc.poll() is None:
                proc.kill()
                proc.wait(timeout=5)
            for stream in (proc.stdin, proc.stdout, proc.stderr):
                if stream is not None:
                    stream.close()

    def test_profile_clone_preserves_streamdecks_json(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, EDGE_STUDIO_CONFIG=tmp, XDG_CONFIG_HOME=tmp)
            env.pop("EDGE_PROFILE_DIR", None)
            # Bootstrap initial profile
            init = subprocess.run(
                [sys.executable, str(PROFILES_SCRIPT), "list"],
                text=True,
                capture_output=True,
                env=env,
                check=True,
            )
            state = json.loads(init.stdout.strip().splitlines()[-1])
            src_id = state["activeProfileId"]
            src_dir = Path(tmp) / "profiles" / src_id
            sd_data = {"schemaVersion": 1, "devices": {"virtual-1": {"model": "mini", "virtual": True, "pages": [{"id": "page-1", "name": "P1", "keys": {}}]}}}
            (src_dir / "streamdecks.json").write_text(json.dumps(sd_data), encoding="utf-8")

            clone = subprocess.run(
                [sys.executable, str(PROFILES_SCRIPT), "clone", "--source", src_id, "--name", "Copie SD"],
                text=True,
                capture_output=True,
                env=env,
                check=True,
            )
            cloned = json.loads(clone.stdout.strip().splitlines()[-1])
            self.assertTrue(cloned["ok"])
            new_id = cloned["profileId"]
            dest_sd = Path(tmp) / "profiles" / new_id / "streamdecks.json"
            self.assertTrue(dest_sd.is_file())
            self.assertEqual(json.loads(dest_sd.read_text(encoding="utf-8")), sd_data)

    def test_standard_actions_config_and_sysaction_runner(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, EDGE_STUDIO_CONFIG=tmp)
            env.pop("EDGE_PROFILE_DIR", None)
            long_steps = json.dumps([
                {"actionType": "music_play_pause", "params": {}, "delayMs": 100},
                {"actionType": "sd_brightness_set", "params": {"level": 80}, "delayMs": 200},
                {"actionType": "sys_url", "params": {"url": "https://example.com/" + "a" * 120}, "delayMs": 0},
            ])
            self.assertGreater(len(long_steps), 256)
            payload = {
                "schemaVersion": 1,
                "devices": {
                    "virtual-1": {
                        "model": "mk2",
                        "virtual": True,
                        "pages": [{
                            "id": "page-1",
                            "name": "P1",
                            "keys": {
                                "0": {"actionType": "sd_home"},
                                "1": {"actionType": "sd_multi_action", "params": {"stepsJson": long_steps}},
                                "2": {"actionType": "sys_hotkey", "params": {"keys": "ctrl+shift+m"}},
                                "3": {"actionType": "sd_timer", "params": {"durationSec": 90}},
                            },
                        }],
                    }
                },
            }
            save = subprocess.run(
                [sys.executable, str(CONFIG_SCRIPT), "save", "--stdin"],
                input=json.dumps(payload) + "\n",
                text=True,
                capture_output=True,
                env=env,
                check=True,
            )
            saved = json.loads(save.stdout.strip().splitlines()[-1])
            keys = saved["config"]["devices"]["virtual-1"]["pages"][0]["keys"]
            self.assertEqual(keys["0"]["actionType"], "sd_home")
            self.assertEqual(keys["1"]["params"]["stepsJson"], long_steps)
            self.assertEqual(keys["2"]["actionType"], "sys_hotkey")
            self.assertEqual(keys["3"]["actionType"], "sd_timer")

        import importlib.util
        spec = importlib.util.spec_from_file_location("streamdeck_sysaction", ROOT / "modules" / "streamdeck" / "streamdeck_sysaction.py")
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)

        launched = []
        fake_which = lambda name: f"/usr/bin/{name}" if name in ("wtype", "xdg-open", "bash") else None
        fake_popen = lambda cmd, **kw: launched.append((cmd, kw))

        res_hk = mod.run_sys_action({"kind": "hotkey", "params": {"keys": "ctrl+shift+m"}}, which=fake_which, popen=fake_popen)
        self.assertTrue(res_hk["ok"])
        self.assertEqual(launched[-1][0], ["wtype", "-M", "ctrl", "-M", "shift", "-k", "m", "-m", "shift", "-m", "ctrl"])

        res_txt = mod.run_sys_action({"kind": "text", "params": {"text": "Hello", "pressEnter": True}}, which=fake_which, popen=fake_popen)
        self.assertTrue(res_txt["ok"])
        self.assertEqual(launched[-1][0], ["wtype", "--", "Hello", "-k", "Return"])

        res_url = mod.run_sys_action({"kind": "url", "params": {"url": "https://example.com"}}, which=fake_which, popen=fake_popen)
        self.assertTrue(res_url["ok"])
        self.assertEqual(launched[-1][0], ["/usr/bin/xdg-open", "https://example.com"])

        res_bad_url = mod.run_sys_action({"kind": "url", "params": {"url": "javascript:alert(1)"}}, which=fake_which, popen=fake_popen)
        self.assertFalse(res_bad_url["ok"])

        res_cmd = mod.run_sys_action({"kind": "command", "params": {"command": "echo hi"}}, which=fake_which, popen=fake_popen)
        self.assertTrue(res_cmd["ok"])
        self.assertEqual(launched[-1][0], ["/usr/bin/bash", "-c", "echo hi"])

    def test_streamdeck_plus_dials_and_touchscreen_end_to_end(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, EDGE_STUDIO_CONFIG=tmp)
            env.pop("EDGE_PROFILE_DIR", None)
            payload = {
                "schemaVersion": 1,
                "devices": {
                    "plus-1": {
                        "model": "plus",
                        "label": "Desk +",
                        "virtual": False,
                        "pages": [{
                            "id": "page-1",
                            "name": "Mix",
                            "keys": {},
                            "dials": {
                                "0": {"actionType": "audio_volume", "label": "Master", "params": {"nodeKey": "out:hp", "step": 5}},
                                "1": {"actionType": "sd_brightness", "params": {"step": 10}},
                            },
                        }],
                    }
                },
            }
            save = subprocess.run(
                [sys.executable, str(CONFIG_SCRIPT), "save", "--stdin"],
                input=json.dumps(payload) + "\n",
                text=True,
                capture_output=True,
                env=env,
                check=True,
            )
            saved = json.loads(save.stdout.strip().splitlines()[-1])
            dev = saved["config"]["devices"]["plus-1"]
            self.assertEqual(dev["model"], "plus")
            self.assertEqual(dev["pages"][0]["dials"]["0"]["actionType"], "audio_volume")
            self.assertEqual(dev["pages"][0]["dials"]["1"]["actionType"], "sd_brightness")

        proc = subprocess.Popen(
            [sys.executable, "-u", str(WORKER_SCRIPT), "--mock", "--mock-model", "plus"],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )
        try:
            assert proc.stdin is not None and proc.stdout is not None
            status = json.loads(proc.stdout.readline())
            self.assertTrue(status["available"])
            devices = json.loads(proc.stdout.readline())
            d0 = devices["devices"][0]
            self.assertEqual(d0["model"], "plus")
            self.assertTrue(d0["supported"])
            self.assertEqual(d0["keys"], 8)
            self.assertEqual(d0["dials"], 4)
            self.assertEqual(d0["touchWidth"], 800)
            self.assertEqual(d0["touchHeight"], 100)
            serial = d0["serial"]

            proc.stdin.write(json.dumps({"type": "set_touchstrip", "serial": serial, "slots": [{"actionType": "sd_brightness", "title": "Lum", "valueText": "75%", "fraction": 0.75}]}) + "\n")
            proc.stdin.write(json.dumps({"type": "simulate_dial", "serial": serial, "dial": 2, "event": "turn", "delta": 1}) + "\n")
            proc.stdin.write(json.dumps({"type": "simulate_dial", "serial": serial, "dial": 2, "event": "push", "pressed": True}) + "\n")
            proc.stdin.write(json.dumps({"type": "simulate_touch", "serial": serial, "event": "short", "value": {"x": 450, "y": 50}}) + "\n")
            proc.stdin.write(json.dumps({"type": "simulate_touch", "serial": serial, "event": "drag", "value": {"x": 600, "y": 50, "x_out": 200, "y_out": 50}}) + "\n")
            proc.stdin.write(json.dumps({"type": "shutdown"}) + "\n")
            proc.stdin.flush()

            ev1 = json.loads(proc.stdout.readline())
            self.assertEqual((ev1["type"], ev1["dial"], ev1["event"], ev1["delta"]), ("dial_event", 2, "turn", 1))
            ev2 = json.loads(proc.stdout.readline())
            self.assertEqual((ev2["type"], ev2["dial"], ev2["event"], ev2["pressed"]), ("dial_event", 2, "push", True))
            ev3 = json.loads(proc.stdout.readline())
            self.assertEqual((ev3["type"], ev3["event"], ev3["slot"]), ("touch_event", "tap", 2))
            ev4 = json.loads(proc.stdout.readline())
            self.assertEqual((ev4["type"], ev4["event"], ev4["delta"]), ("touch_event", "swipe", 1))
            self.assertEqual(proc.wait(timeout=5), 0)
        finally:
            if proc.poll() is None:
                proc.kill()
                proc.wait(timeout=5)
            for s in (proc.stdin, proc.stdout, proc.stderr):
                if s is not None:
                    s.close()

    def test_empty_keys_and_touchstrip_slots_render_black(self):
        import importlib.util
        spec = importlib.util.spec_from_file_location("streamdeck_worker", WORKER_SCRIPT)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)

        worker = mod.StreamDeckWorker(mock_mode=True, mock_model="plus")
        worker.scan()
        serial = next(iter(worker.decks.keys()))
        deck = worker.decks[serial]

        # Blank unconfigured key sends None (pure black on hardware)
        worker._apply_key(serial, 0, {"actionType": "none", "label": "", "badge": "", "iconPath": "", "bg": "#121520"})
        self.assertNotIn(0, deck.images)

        # Configured key renders an image
        worker._apply_key(serial, 0, {"actionType": "obs_scene", "label": "Cam", "bg": "#181b29"})
        self.assertIn(0, deck.images)

        # Clearing back to unconfigured sends None again
        worker._apply_key(serial, 0, {"actionType": "none", "label": "", "badge": "", "iconPath": "", "bg": "#121520"})
        self.assertNotIn(0, deck.images)

        # Custom background color on an empty key is still respected
        worker._apply_key(serial, 1, {"actionType": "none", "label": "", "badge": "", "iconPath": "", "bg": "#ff0000"})
        self.assertIn(1, deck.images)

        # Touchstrip: unconfigured slots stay pure black (0, 0, 0) when Pillow is available
        try:
            from PIL import Image, ImageDraw, ImageFont
            import io
        except Exception:
            return
        renderer = mod.TileRenderer(Image, ImageDraw, ImageFont, None)
        jpeg_bytes = renderer.render_touchstrip(deck, [
            {"actionType": "sd_brightness", "title": "Lum", "valueText": "75%", "fraction": 0.75},
            {"actionType": "none"},
            {"actionType": "none"},
            {"actionType": "none"},
        ])
        img = Image.open(io.BytesIO(jpeg_bytes)).convert("RGB")
        # Slot 0 (configured) is dark indigo, not black
        self.assertGreater(sum(img.getpixel((100, 50))), 20)
        # Slot 2 (unconfigured) is pure black
        self.assertLessEqual(sum(img.getpixel((500, 50))), 3)

    def test_key_appearance_no_topbar_bg_image_and_config_roundtrip(self):
        import importlib.util
        spec = importlib.util.spec_from_file_location("streamdeck_worker", WORKER_SCRIPT)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)

        # Config roundtrip for new appearance fields
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, EDGE_STUDIO_CONFIG=tmp)
            env.pop("EDGE_PROFILE_DIR", None)
            payload = {
                "schemaVersion": 1,
                "devices": {
                    "virtual-app": {
                        "model": "mk2",
                        "virtual": True,
                        "pages": [{
                            "id": "page-1",
                            "name": "P1",
                            "keys": {
                                "0": {
                                    "actionType": "music_play_pause",
                                    "hideLabel": True,
                                    "bgColor": "#204060",
                                    "activeColor": "#ffaa00",
                                    "bgImagePath": "/tmp/idle.png",
                                    "activeBgImagePath": "/tmp/active.png",
                                    "activeIconPath": "/tmp/icon.svg",
                                }
                            },
                        }],
                    }
                },
            }
            save = subprocess.run(
                [sys.executable, str(CONFIG_SCRIPT), "save", "--stdin"],
                input=json.dumps(payload) + "\n",
                text=True,
                capture_output=True,
                env=env,
                check=True,
            )
            saved_key = json.loads(save.stdout.strip().splitlines()[-1])["config"]["devices"]["virtual-app"]["pages"][0]["keys"]["0"]
            self.assertTrue(saved_key["hideLabel"])
            self.assertEqual(saved_key["bgImagePath"], "/tmp/idle.png")
            self.assertEqual(saved_key["activeBgImagePath"], "/tmp/active.png")
            self.assertEqual(saved_key["activeIconPath"], "/tmp/icon.svg")

            # pick_image extended formats (--allow-svg)
            import pick_image
            self.assertFalse(pick_image.valid_image_path("/tmp/icon.svg"))
            self.assertTrue(pick_image.valid_image_path("/tmp/icon.svg", allow_svg=True))
            self.assertTrue(pick_image.valid_image_path("/tmp/bg.webp", allow_svg=True))

            # Blank check respects bgImagePath
            self.assertFalse(mod._is_blank_key_spec({"actionType": "none", "bgImagePath": "/tmp/bg.png"}))

            try:
                from PIL import Image, ImageDraw, ImageFont
                import io
            except Exception:
                return

            worker = mod.StreamDeckWorker(mock_mode=True, mock_model="mk2")
            worker.scan()
            deck = next(iter(worker.decks.values()))
            renderer = mod.TileRenderer(Image, ImageDraw, ImageFont, None)

            # 1) No top accent bar: top-center pixel must match full bg color, not accent
            jpeg_solid = renderer.render(deck, {
                "actionType": "music_play_pause",
                "label": "",
                "iconPath": "",
                "bg": "#104080",
                "accent": "#ff0000",
                "active": True,
            })
            img_solid = Image.open(io.BytesIO(jpeg_solid)).convert("RGB")
            r, g, b = img_solid.getpixel((img_solid.width // 2, 1))
            self.assertLess(r, 40)
            self.assertGreater(b, 100)

            # 2) Full-bleed background image fills the key
            bg_file = Path(tmp) / "green_bg.png"
            Image.new("RGB", (120, 120), (10, 200, 30)).save(bg_file)
            jpeg_bg = renderer.render(deck, {
                "actionType": "music_play_pause",
                "label": "",
                "iconPath": "",
                "bg": "#101010",
                "bgImagePath": str(bg_file),
            })
            img_bg = Image.open(io.BytesIO(jpeg_bg)).convert("RGB")
            r2, g2, b2 = img_bg.getpixel((img_bg.width // 2, img_bg.height // 2))
            self.assertGreater(g2, 170)
            self.assertLess(r2, 40)

    def test_macros_store_roundtrip_and_antirecursion(self):
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, EDGE_STUDIO_CONFIG=tmp)
            env.pop("EDGE_PROFILE_DIR", None)
            sample = {
                "schemaVersion": 1,
                "macros": [
                    {
                        "id": "macro-1",
                        "name": "Intro Live",
                        "mode": "sequence",
                        "steps": [
                            {"actionType": "obs_scene", "params": {"sceneName": "Intro"}, "delayMs": 0},
                            {"actionType": "macro_run", "params": {"macroId": "macro-1"}, "delayMs": 0},
                            {"actionType": "macro_delay", "params": {"ms": 1200}, "delayMs": 0},
                        ],
                    }
                ],
            }
            save_res = subprocess.run(
                [sys.executable, str(CONFIG_SCRIPT), "save-macros", "--stdin", "--root", tmp],
                input=json.dumps(sample) + "\n",
                text=True,
                capture_output=True,
                env=env,
                check=True,
            )
            saved_msg = json.loads(save_res.stdout.strip().splitlines()[-1])
            self.assertTrue(saved_msg["ok"])
            self.assertTrue(Path(saved_msg["path"]).is_file())
            self.assertEqual(Path(saved_msg["path"]).name, "macros.json")
            self.assertEqual(len(saved_msg["macros"]["macros"]), 1)
            self.assertEqual(len(saved_msg["macros"]["macros"][0]["steps"]), 2)

            load_res = subprocess.run(
                [sys.executable, str(CONFIG_SCRIPT), "load-macros", "--root", tmp],
                text=True,
                capture_output=True,
                env=env,
                check=True,
            )
            loaded_msg = json.loads(load_res.stdout.strip().splitlines()[-1])
            self.assertTrue(loaded_msg["ok"])
            self.assertEqual(loaded_msg["macros"]["macros"][0]["name"], "Intro Live")
            self.assertEqual(loaded_msg["macros"]["macros"][0]["steps"][1]["actionType"], "macro_delay")

    def test_device_artwork_local_set_list_and_clear(self):
        art_script = ROOT / "backend" / "device_artwork.py"
        with tempfile.TemporaryDirectory() as tmp:
            env = dict(os.environ, EDGE_STUDIO_CONFIG=tmp)
            # Minimal valid 1x1 PNG bytes
            png_bytes = (
                b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01"
                b"\x08\x02\x00\x00\x00\x90wS\xde\x00\x00\x00\x0cIDATx\x9cc\xf8\xcf\xc0"
                b"\x00\x00\x03\x01\x01\x00\x18\xdd\x8d\xb0\x00\x00\x00\x00IEND\xaeB`\x82"
            )
            src = Path(tmp) / "sample.png"
            src.write_bytes(png_bytes)

            res_set = subprocess.run(
                [sys.executable, str(art_script), "set-file", "--device", "sd:XL-1", "--path", str(src), "--root", tmp],
                text=True, capture_output=True, env=env, check=True,
            )
            msg_set = json.loads(res_set.stdout.strip().splitlines()[-1])
            self.assertTrue(msg_set["ok"])
            self.assertTrue(Path(msg_set["path"]).is_file())
            self.assertIn("sd:XL-1", msg_set["artworks"])

            res_list = subprocess.run(
                [sys.executable, str(art_script), "list", "--root", tmp],
                text=True, capture_output=True, env=env, check=True,
            )
            msg_list = json.loads(res_list.stdout.strip().splitlines()[-1])
            self.assertEqual(msg_list["artworks"]["sd:XL-1"], msg_set["path"])

            # Second replacement must generate a fresh filename (so QML Image reloads) and remove the old file
            import time as _t
            _t.sleep(0.01)
            res_set2 = subprocess.run(
                [sys.executable, str(art_script), "set-file", "--device", "sd:XL-1", "--path", str(src), "--remove-bg", "--root", tmp],
                text=True, capture_output=True, env=env, check=True,
            )
            msg_set2 = json.loads(res_set2.stdout.strip().splitlines()[-1])
            self.assertTrue(msg_set2["ok"])
            self.assertNotEqual(msg_set2["path"], msg_set["path"])
            self.assertTrue(Path(msg_set2["path"]).is_file())
            self.assertFalse(Path(msg_set["path"]).exists())

            res_clr = subprocess.run(
                [sys.executable, str(art_script), "clear", "--device", "sd:XL-1", "--root", tmp],
                text=True, capture_output=True, env=env, check=True,
            )
            msg_clr = json.loads(res_clr.stdout.strip().splitlines()[-1])
            self.assertTrue(msg_clr["ok"])
            self.assertNotIn("sd:XL-1", msg_clr["artworks"])

    def test_sysaction_niri_focus_non_deck_before_launch(self):
        import importlib.util
        spec = importlib.util.spec_from_file_location(
            "streamdeck_sysaction", ROOT / "modules" / "streamdeck" / "streamdeck_sysaction.py"
        )
        sd_sysaction = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(sd_sysaction)
        events = []

        def fake_which(name):
            if name in ("niri", "bash", "sh", "xdg-open"):
                return f"/usr/bin/{name}"
            return None

        def fake_run(cmd, **kwargs):
            events.append(("run", cmd))
            if cmd[-1] == "focused-output":
                return subprocess.CompletedProcess(cmd, 0, stdout='{"name":"DP-3"}', stderr="")
            return subprocess.CompletedProcess(cmd, 0, stdout="", stderr="")

        def fake_popen(cmd, **kwargs):
            events.append(("popen", cmd))
            return None

        old_sock = os.environ.get("NIRI_SOCKET")
        try:
            os.environ["NIRI_SOCKET"] = "/run/user/1000/niri.sock"
            res = sd_sysaction.run_sys_action(
                {
                    "kind": "command",
                    "params": {
                        "command": "firefox",
                        "avoidOutputs": ["DP-3"],
                        "fallbackOutput": "DP-1",
                    },
                },
                which=fake_which,
                popen=fake_popen,
                run=fake_run,
            )
            self.assertTrue(res["ok"])
            self.assertEqual(
                events,
                [
                    ("run", ["/usr/bin/niri", "msg", "-j", "focused-output"]),
                    ("run", ["/usr/bin/niri", "msg", "action", "focus-monitor", "DP-1"]),
                    ("popen", ["/usr/bin/bash", "-c", "firefox"]),
                ],
            )

            # When focused output is NOT a Deck output, do NOT switch monitor.
            events.clear()

            def fake_run_non_deck(cmd, **kwargs):
                events.append(("run", cmd))
                return subprocess.CompletedProcess(cmd, 0, stdout='{"name":"DP-2"}', stderr="")

            res2 = sd_sysaction.run_sys_action(
                {
                    "kind": "command",
                    "params": {
                        "command": "firefox",
                        "avoidOutputs": ["DP-3"],
                        "fallbackOutput": "DP-1",
                    },
                },
                which=fake_which,
                popen=fake_popen,
                run=fake_run_non_deck,
            )
            self.assertTrue(res2["ok"])
            self.assertEqual(
                events,
                [
                    ("run", ["/usr/bin/niri", "msg", "-j", "focused-output"]),
                    ("popen", ["/usr/bin/bash", "-c", "firefox"]),
                ],
            )
        finally:
            if old_sock is None:
                os.environ.pop("NIRI_SOCKET", None)
            else:
                os.environ["NIRI_SOCKET"] = old_sock


if __name__ == "__main__":
    unittest.main()
