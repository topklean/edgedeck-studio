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
                                    "99": {"actionType": "obs_scene"},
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
            self.assertNotIn("99", keys)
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


if __name__ == "__main__":
    unittest.main()
