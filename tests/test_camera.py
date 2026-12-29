import json
import struct
import tempfile
import time
import unittest
from pathlib import Path

from modules.camera import camera_config as cam_cfg
from modules.camera import camera_worker as cam_w


def _build_uvc_xu_descriptor(unit_id: int, guid_str: str, num_controls: int = 8, bm_controls: bytes = b"\xff\x03") -> bytes:
    parts = guid_str.split("-")
    d1 = int(parts[0], 16)
    d2 = int(parts[1], 16)
    d3 = int(parts[2], 16)
    d4 = bytes.fromhex(parts[3])
    d5 = bytes.fromhex(parts[4])
    guid_bytes = struct.pack("<IHH", d1, d2, d3) + d4 + d5
    nr_in_pins = 1
    in_pins = bytes([0x01])
    body = bytes([0x24, 0x06, unit_id]) + guid_bytes + bytes([num_controls, nr_in_pins]) + in_pins + bytes([len(bm_controls)]) + bm_controls + bytes([0x00])
    return bytes([len(body) + 1]) + body


class MockCameraBackend:
    def __init__(self, busy: bool = False):
        self.busy = busy
        self.controls = {
            "pan": {"id": cam_w.V4L2_CONTROLS["pan"], "min": -522000, "max": 522000, "step": 3600, "default": 0, "value": 0},
            "tilt": {"id": cam_w.V4L2_CONTROLS["tilt"], "min": -324000, "max": 360000, "step": 3600, "default": 0, "value": 0},
            "zoom": {"id": cam_w.V4L2_CONTROLS["zoom"], "min": 100, "max": 400, "step": 1, "default": 100, "value": 100},
            "focus_auto": {"id": cam_w.V4L2_CONTROLS["focus_auto"], "min": 0, "max": 1, "step": 1, "default": 1, "value": 1},
            "focus": {"id": cam_w.V4L2_CONTROLS["focus"], "min": 0, "max": 100, "step": 1, "default": 50, "value": 50},
            "exposure_auto": {"id": cam_w.V4L2_CONTROLS["exposure_auto"], "min": 1, "max": 3, "step": 1, "default": 3, "value": 3},
            "exposure": {"id": cam_w.V4L2_CONTROLS["exposure"], "min": 3, "max": 2047, "step": 1, "default": 166, "value": 166},
            "exposure_auto_priority": {"id": cam_w.V4L2_CONTROLS["exposure_auto_priority"], "min": 0, "max": 1, "step": 1, "default": 0, "value": 0},
            "gain": {"id": cam_w.V4L2_CONTROLS["gain"], "min": 0, "max": 100, "step": 1, "default": 0, "value": 0},
            "sharpness": {"id": cam_w.V4L2_CONTROLS["sharpness"], "min": 0, "max": 100, "step": 1, "default": 50, "value": 50},
            "power_line_frequency": {"id": cam_w.V4L2_CONTROLS["power_line_frequency"], "min": 0, "max": 2, "step": 1, "default": 1, "value": 1},
            "backlight_compensation": {"id": cam_w.V4L2_CONTROLS["backlight_compensation"], "min": 0, "max": 1, "step": 1, "default": 0, "value": 0},
            "wb_auto": {"id": cam_w.V4L2_CONTROLS["wb_auto"], "min": 0, "max": 1, "step": 1, "default": 1, "value": 1},
            "wb_temp": {"id": cam_w.V4L2_CONTROLS["wb_temp"], "min": 2000, "max": 10000, "step": 100, "default": 4500, "value": 4500},
            "brightness": {"id": cam_w.V4L2_CONTROLS["brightness"], "min": 0, "max": 100, "step": 1, "default": 50, "value": 50},
            "contrast": {"id": cam_w.V4L2_CONTROLS["contrast"], "min": 0, "max": 100, "step": 1, "default": 50, "value": 50},
            "saturation": {"id": cam_w.V4L2_CONTROLS["saturation"], "min": 0, "max": 100, "step": 1, "default": 50, "value": 50},
        }
        self.set_calls = []
        self.xu_calls = []
        self.xu_state = {
            cam_w.XU_SELECTORS["mode"]: bytes([0x00, 0x00]),
            cam_w.XU_SELECTORS["privacy"]: bytes([0x00]),
            cam_w.XU_SELECTORS["gesture"]: bytes([cam_w.GESTURE_ALL_MASK]),
        }

    def discover(self):
        return [{
            "id": "insta360_4c04_TEST001",
            "devicePath": "/dev/video2",
            "usbPath": "1-2",
            "vendorId": "2e1a",
            "productId": "4c04",
            "serial": "TEST001",
            "productName": "Insta360 Link 2",
            "model": "link2",
            "modelName": "Insta360 Link 2",
            "busInfo": "usb-0000:00:14.0-2",
            "controls": {k: dict(v) for k, v in self.controls.items()},
            "xuUnits": [{"unitId": 9, "guid": cam_w.KNOWN_XU_GUIDS[0], "numControls": 8, "bmControls": "ff03"}],
            "xuUnitId": 9,
            "capabilities": {
                **cam_w.model_spec_for_pid("4c04")["capabilities"],
                "pan": True, "tilt": True, "zoom": True, "xuAvailable": True,
            },
        }]

    def get_control(self, dev_path, ctrl_name):
        if ctrl_name in self.controls:
            return int(self.controls[ctrl_name]["value"])
        return None

    def set_control(self, dev_path, ctrl_name, value):
        self.set_calls.append((dev_path, ctrl_name, int(value)))
        if ctrl_name in self.controls:
            self.controls[ctrl_name]["value"] = int(value)
        return True, ""

    def get_xu(self, dev_path, unit_id, selector):
        return self.xu_state.get(selector)

    def send_xu(self, dev_path, unit_id, selector, payload):
        self.xu_calls.append((dev_path, unit_id, selector, bytes(payload)))
        self.xu_state[selector] = bytes(payload)
        return True, ""

    def is_video_busy(self, dev_path):
        return self.busy


class CameraWorkerTests(unittest.TestCase):
    def test_uvc_xu_descriptor_parsing_and_selection(self):
        other_guid = "11223344-5566-7788-99aa-bbccddeeff00"
        known_guid = cam_w.KNOWN_XU_GUIDS[0]
        raw = (
            bytes([4, 0x02, 0x00, 0x00])  # unrelated descriptor
            + _build_uvc_xu_descriptor(4, other_guid, 2, b"\x03")
            + _build_uvc_xu_descriptor(9, known_guid, 8, b"\xff\x03")
        )
        units = cam_w.parse_uvc_extension_units(raw)
        self.assertEqual(len(units), 2)
        self.assertEqual(units[0]["unitId"], 4)
        self.assertEqual(units[0]["guid"], other_guid)
        self.assertEqual(units[1]["unitId"], 9)
        self.assertEqual(units[1]["guid"], known_guid)
        self.assertEqual(cam_w.select_best_xu_unit(units), 9)

    def test_model_matrix_capabilities(self):
        self.assertTrue(cam_w.model_spec_for_pid("4c01")["capabilities"]["overhead"])
        self.assertTrue(cam_w.model_spec_for_pid("4c04")["capabilities"]["gimbal"])
        self.assertFalse(cam_w.model_spec_for_pid("4c05")["capabilities"]["gimbal"])
        self.assertTrue(cam_w.model_spec_for_pid("4c05")["capabilities"]["eptz"])

    def test_tracking_arbitration_on_manual_ptz(self):
        events = []
        backend = MockCameraBackend()
        ctrl = cam_w.CameraController(backend, coalesce_sec=0.0, emit_fn=events.append)
        ctrl.rescan()

        res = ctrl.handle_command({"type": "set_tracking", "enabled": True})
        self.assertTrue(res["ok"])
        self.assertTrue(res["tracking"])
        self.assertEqual(backend.xu_calls[-1], ("/dev/video2", 9, cam_w.XU_SELECTORS["mode"], cam_w.MODE_PAYLOADS["tracking"]))

        # Manual pan must disable AI tracking first, then send V4L2 pan
        res2 = ctrl.handle_command({"type": "step_ptz", "axis": "pan", "delta": 1, "immediate": True})
        self.assertTrue(res2["ok"])
        self.assertEqual(backend.xu_calls[-1], ("/dev/video2", 9, cam_w.XU_SELECTORS["mode"], cam_w.MODE_PAYLOADS["normal"]))
        self.assertEqual(backend.set_calls[-1][1], "pan")
        self.assertGreater(backend.set_calls[-1][2], 0)
        snap = ctrl.snapshot()[0]["state"]
        self.assertFalse(snap["tracking"])

    def test_coalescing_batches_rapid_ptz_steps(self):
        events = []
        backend = MockCameraBackend()
        ctrl = cam_w.CameraController(backend, coalesce_sec=0.05, emit_fn=events.append)
        ctrl.rescan()
        try:
            for _ in range(5):
                ctrl.handle_command({"type": "step_ptz", "axis": "zoom", "delta": 1, "step": 10})
            # Not flushed yet synchronously
            self.assertEqual(len(backend.set_calls), 0)
            time.sleep(0.12)
            # Single consolidated ioctl with +50 zoom (100 -> 150)
            self.assertEqual(len(backend.set_calls), 1)
            self.assertEqual(backend.set_calls[0], ("/dev/video2", "zoom", 150))
        finally:
            ctrl.shutdown()

    def test_privacy_mode_and_preset_recall(self):
        events = []
        backend = MockCameraBackend()
        ctrl = cam_w.CameraController(backend, coalesce_sec=0.0, emit_fn=events.append)
        ctrl.rescan()

        res = ctrl.handle_command({"type": "toggle_privacy"})
        self.assertTrue(res["ok"])
        self.assertTrue(res["privacy"])
        self.assertEqual(backend.xu_calls[-1], ("/dev/video2", 9, cam_w.XU_SELECTORS["privacy"], cam_w.PRIVACY_PAYLOADS[True]))

        res_preset = ctrl.handle_command({
            "type": "recall_preset",
            "preset": {"pan": 36000, "tilt": -18000, "zoom": 180, "tracking": True, "mode": "normal"},
        })
        self.assertTrue(res_preset["ok"])
        snap = ctrl.snapshot()[0]["state"]
        self.assertEqual(snap["pan"], 36000)
        self.assertEqual(snap["tilt"], -18000)
        self.assertEqual(snap["zoom"], 180)
        self.assertTrue(snap["tracking"])

    def test_busy_status_detection(self):
        events = []
        backend = MockCameraBackend(busy=False)
        ctrl = cam_w.CameraController(backend, coalesce_sec=0.0, emit_fn=events.append)
        ctrl.rescan()
        self.assertFalse(ctrl.snapshot()[0]["state"]["busy"])

        backend.busy = True
        ctrl.handle_command({"type": "check_busy"})
        self.assertTrue(ctrl.snapshot()[0]["state"]["busy"])

    def test_v4l2_image_controls_auto_override_and_reset(self):
        events = []
        backend = MockCameraBackend()
        ctrl = cam_w.CameraController(backend, coalesce_sec=0.0, emit_fn=events.append)
        ctrl.rescan()

        # Manual focus must auto-disable focus_auto first
        res_f = ctrl.handle_command({"type": "set_control", "control": "focus", "value": 72})
        self.assertTrue(res_f["ok"])
        self.assertEqual(backend.set_calls[-2:], [("/dev/video2", "focus_auto", 0), ("/dev/video2", "focus", 72)])
        self.assertFalse(ctrl.snapshot()[0]["state"]["focus_auto"])
        self.assertEqual(ctrl.snapshot()[0]["state"]["focus"], 72)

        # Manual wb_temp must auto-disable wb_auto first and align to step=100
        res_wb = ctrl.handle_command({"type": "set_control", "control": "wb_temp", "value": 5640})
        self.assertTrue(res_wb["ok"])
        self.assertEqual(backend.set_calls[-2:], [("/dev/video2", "wb_auto", 0), ("/dev/video2", "wb_temp", 5600)])
        self.assertFalse(ctrl.snapshot()[0]["state"]["wb_auto"])
        self.assertEqual(ctrl.snapshot()[0]["state"]["wb_temp"], 5600)

        # Brightness, contrast, saturation
        for cname, val in (("brightness", 65), ("contrast", 40), ("saturation", 80)):
            r = ctrl.handle_command({"type": "set_control", "control": cname, "value": val})
            self.assertTrue(r["ok"])
            self.assertEqual(ctrl.snapshot()[0]["state"][cname], val)

        # Reset restores hardware defaults
        res_rst = ctrl.handle_command({"type": "reset_image_controls"})
        self.assertTrue(res_rst["ok"])
        st = ctrl.snapshot()[0]["state"]
        self.assertTrue(st["focus_auto"])
        self.assertEqual(st["focus"], 50)
        self.assertTrue(st["wb_auto"])
        self.assertEqual(st["wb_temp"], 4500)
        self.assertEqual(st["brightness"], 50)
        self.assertEqual(st["contrast"], 50)
        self.assertEqual(st["saturation"], 50)

    def test_wb_auto_syncs_live_temperature(self):
        events = []
        backend = MockCameraBackend()
        ctrl = cam_w.CameraController(backend, coalesce_sec=0.0, emit_fn=events.append)
        ctrl.rescan()

        # Switch to manual WB 3200K
        ctrl.handle_command({"type": "set_control", "control": "wb_temp", "value": 3200})
        self.assertFalse(ctrl.snapshot()[0]["state"]["wb_auto"])
        self.assertEqual(ctrl.snapshot()[0]["state"]["wb_temp"], 3200)

        # Simulate hardware AWB converging to 5400K when wb_auto is re-enabled
        orig_set = backend.set_control
        def _set_with_awb(dev_path, ctrl_name, value):
            res = orig_set(dev_path, ctrl_name, value)
            if ctrl_name == "wb_auto" and int(value) == 1:
                backend.controls["wb_temp"]["value"] = 5400
            return res
        backend.set_control = _set_with_awb

        res = ctrl.handle_command({"type": "set_control", "control": "wb_auto", "value": True})
        self.assertTrue(res["ok"])
        self.assertTrue(ctrl.snapshot()[0]["state"]["wb_auto"])
        self.assertEqual(ctrl.snapshot()[0]["state"]["wb_temp"], 5400)

        # Subsequent periodic poll picks up AWB drift to 5800K
        backend.controls["wb_temp"]["value"] = 5800
        ctrl.handle_command({"type": "check_busy"})
        self.assertEqual(ctrl.snapshot()[0]["state"]["wb_temp"], 5800)

    def test_focus_auto_syncs_live_focus(self):
        events = []
        backend = MockCameraBackend()
        ctrl = cam_w.CameraController(backend, coalesce_sec=0.0, emit_fn=events.append)
        ctrl.rescan()

        # Switch to manual focus 25
        ctrl.handle_command({"type": "set_control", "control": "focus", "value": 25})
        self.assertFalse(ctrl.snapshot()[0]["state"]["focus_auto"])
        self.assertEqual(ctrl.snapshot()[0]["state"]["focus"], 25)

        # Simulate hardware AF converging to 68 when focus_auto is re-enabled
        orig_set = backend.set_control
        def _set_with_af(dev_path, ctrl_name, value):
            res = orig_set(dev_path, ctrl_name, value)
            if ctrl_name == "focus_auto" and int(value) == 1:
                backend.controls["focus"]["value"] = 68
            return res
        backend.set_control = _set_with_af

        res = ctrl.handle_command({"type": "set_control", "control": "focus_auto", "value": True})
        self.assertTrue(res["ok"])
        self.assertTrue(ctrl.snapshot()[0]["state"]["focus_auto"])
        self.assertEqual(ctrl.snapshot()[0]["state"]["focus"], 68)

        # Subsequent periodic poll picks up AF movement to 74
        backend.controls["focus"]["value"] = 74
        ctrl.handle_command({"type": "check_busy"})
        self.assertEqual(ctrl.snapshot()[0]["state"]["focus"], 74)

    def test_ptz_step_granularity_and_fine_hold_mode(self):
        events = []
        backend = MockCameraBackend()
        ctrl = cam_w.CameraController(backend, coalesce_sec=0.0, emit_fn=events.append)
        ctrl.rescan()

        ctrl.handle_command({"type": "step_ptz", "axis": "pan", "delta": 1, "immediate": True})
        tap_step = ctrl.snapshot()[0]["state"]["pan"]
        self.assertGreater(tap_step, 0)
        # Tap step = 0.75% of full span (1_044_000 * 0.0075 = 7_830 -> aligned to step 3600 = 7200)
        self.assertLessEqual(tap_step, 7830)

        ctrl.handle_command({"type": "center"})
        ctrl.handle_command({"type": "step_ptz", "axis": "pan", "delta": 1, "fine": True, "immediate": True})
        fine_step = ctrl.snapshot()[0]["state"]["pan"]
        self.assertGreater(fine_step, 0)
        self.assertLessEqual(fine_step, 5220)
        self.assertLess(fine_step, tap_step)

        # Custom stepPct from profile config (e.g. 2.5%)
        ctrl.handle_command({"type": "center"})
        ctrl.handle_command({"type": "step_ptz", "axis": "pan", "delta": 1, "stepPct": 2.5, "immediate": True})
        custom_step = ctrl.snapshot()[0]["state"]["pan"]
        self.assertGreater(custom_step, tap_step)
        self.assertLessEqual(custom_step, 26100)

    def test_gesture_recognition_mask_and_toggle(self):
        events = []
        backend = MockCameraBackend()
        ctrl = cam_w.CameraController(backend, coalesce_sec=0.0, emit_fn=events.append)
        ctrl.rescan()

        # Enable only AI Tracking (0x02) + Zoom (0x04) = 0x06
        r1 = ctrl.handle_command({"type": "set_gesture_mask", "mask": 0x06})
        self.assertTrue(r1["ok"])
        self.assertEqual(backend.xu_calls[-1], ("/dev/video2", 9, cam_w.XU_SELECTORS["gesture"], bytes([0x06])))
        st = ctrl.snapshot()[0]["state"]
        self.assertTrue(st["gesturesEnabled"])
        self.assertTrue(st["gestureTracking"])
        self.assertTrue(st["gestureZoom"])
        self.assertFalse(st["gestureWhiteboard"])

        # Toggle OFF -> sends 0x00
        r2 = ctrl.handle_command({"type": "toggle_gestures"})
        self.assertTrue(r2["ok"])
        self.assertFalse(r2["gesturesEnabled"])
        self.assertEqual(backend.xu_calls[-1], ("/dev/video2", 9, cam_w.XU_SELECTORS["gesture"], bytes([0x00])))

        # Toggle ON -> restores previous mask 0x06
        r3 = ctrl.handle_command({"type": "toggle_gestures"})
        self.assertTrue(r3["ok"])
        self.assertTrue(r3["gesturesEnabled"])
        self.assertEqual(backend.xu_calls[-1], ("/dev/video2", 9, cam_w.XU_SELECTORS["gesture"], bytes([0x06])))

    def test_exposure_gain_antiflicker_and_backlight(self):
        events = []
        backend = MockCameraBackend()
        ctrl = cam_w.CameraController(backend, coalesce_sec=0.0, emit_fn=events.append)
        ctrl.rescan()

        # Manual exposure auto-disables exposure_auto (1 = Manual)
        r_exp = ctrl.handle_command({"type": "set_control", "control": "exposure", "value": 300})
        self.assertTrue(r_exp["ok"])
        self.assertEqual(backend.set_calls[-2:], [("/dev/video2", "exposure_auto", 1), ("/dev/video2", "exposure", 300)])
        self.assertFalse(ctrl.snapshot()[0]["state"]["exposure_auto"])

        # Gain, sharpness, anti-flicker 50Hz/60Hz, backlight
        self.assertTrue(ctrl.handle_command({"type": "set_control", "control": "gain", "value": 42})["ok"])
        self.assertTrue(ctrl.handle_command({"type": "set_control", "control": "sharpness", "value": 70})["ok"])
        self.assertTrue(ctrl.handle_command({"type": "set_control", "control": "power_line_frequency", "value": 2})["ok"])
        self.assertTrue(ctrl.handle_command({"type": "set_control", "control": "backlight_compensation", "value": 1})["ok"])
        st = ctrl.snapshot()[0]["state"]
        self.assertEqual(st["gain"], 42)
        self.assertEqual(st["sharpness"], 70)
        self.assertEqual(st["power_line_frequency"], 2)
        self.assertEqual(st["backlight_compensation"], 1)

        # Tracking speed XU (selector 0x09)
        self.assertTrue(ctrl.handle_command({"type": "set_tracking_speed", "speed": "fast"})["ok"])
        self.assertEqual(backend.xu_calls[-1], ("/dev/video2", 9, cam_w.XU_SELECTORS["tracking_speed"], cam_w.TRACKING_SPEED_PAYLOADS["fast"]))
        self.assertEqual(ctrl.snapshot()[0]["state"]["trackingSpeed"], "fast")

    def test_disable_tracking_smooth_return_and_manual_interrupt(self):
        events = []
        backend = MockCameraBackend()
        ctrl = cam_w.CameraController(backend, coalesce_sec=0.0, emit_fn=events.append)
        ctrl.rescan()

        # Simulate AI tracking having moved camera off-center
        ctrl.handle_command({"type": "set_tracking", "enabled": True})
        backend.controls["pan"]["value"] = 72000
        backend.controls["tilt"]["value"] = -36000
        backend.controls["zoom"]["value"] = 180
        backend.set_calls.clear()

        # Disabling tracking glides smoothly back to default (0, 0, 100) in multiple steps
        res = ctrl.handle_command({"type": "set_tracking", "enabled": False})
        self.assertTrue(res["ok"])
        pan_writes = [v for _, name, v in backend.set_calls if name == "pan"]
        self.assertGreater(len(pan_writes), 3)
        self.assertEqual(pan_writes[-1], 0)
        st = ctrl.snapshot()[0]["state"]
        self.assertEqual(st["pan"], 0)
        self.assertEqual(st["tilt"], 0)
        self.assertEqual(st["zoom"], 100)

        # Now test live interruption during an async smooth return
        ctrl_async = cam_w.CameraController(backend, coalesce_sec=0.02, emit_fn=events.append)
        ctrl_async.rescan()
        try:
            ctrl_async.handle_command({"type": "set_tracking", "enabled": True})
            backend.controls["pan"]["value"] = 72000
            ctrl_async.handle_command({"type": "set_tracking", "enabled": False})
            time.sleep(0.08)
            # Manual user command must cancel the glide immediately and hold the user target
            ctrl_async.handle_command({"type": "set_ptz", "pan": -36000, "immediate": True})
            time.sleep(0.20)
            self.assertEqual(ctrl_async.snapshot()[0]["state"]["pan"], -36000)
        finally:
            ctrl_async.shutdown()

    def test_physical_hand_gestures_sync_ui_state(self):
        events = []
        backend = MockCameraBackend()
        ctrl = cam_w.CameraController(backend, coalesce_sec=0.0, emit_fn=events.append)
        ctrl.rescan()
        self.assertFalse(ctrl.snapshot()[0]["state"]["tracking"])
        self.assertEqual(ctrl.snapshot()[0]["state"]["mode"], "normal")

        # User shows ✋ gesture -> camera hardware activates AI tracking
        backend.xu_state[cam_w.XU_SELECTORS["mode"]] = bytes([0x01, 0x00])
        ctrl.handle_command({"type": "poll_state"})
        st = ctrl.snapshot()[0]["state"]
        self.assertTrue(st["tracking"])
        self.assertEqual(st["mode"], "tracking")

        # User shows ☝️ gesture -> camera hardware zooms to 220
        backend.controls["zoom"]["value"] = 220
        ctrl.handle_command({"type": "poll_state"})
        self.assertEqual(ctrl.snapshot()[0]["state"]["zoom"], 220)

        # User shows ✋ gesture again -> camera hardware disables AI tracking
        backend.xu_state[cam_w.XU_SELECTORS["mode"]] = bytes([0x00, 0x00])
        ctrl.handle_command({"type": "check_busy"})
        st2 = ctrl.snapshot()[0]["state"]
        self.assertFalse(st2["tracking"])
        self.assertEqual(st2["mode"], "normal")


class CameraConfigTests(unittest.TestCase):
    def test_atomic_save_and_load_presets(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "cameras.json"
            cfg = {
                "version": 1,
                "cameras": {
                    "insta360_4c04_TEST": {
                        "label": "Cam Bureau",
                        "model": "link2",
                        "obsSource": "Webcam Insta360",
                        "autoReleaseSec": 90,
                        "presets": [
                            {"id": "p1", "name": "Face", "pan": 0, "tilt": 0, "zoom": 120, "tracking": True},
                            {"id": "p2", "name": "Bureau", "pan": 7200, "tilt": -36000, "zoom": 100, "tracking": False, "mode": "deskview"},
                        ],
                    }
                },
            }
            saved = cam_cfg.save_config(cfg, path=path)
            loaded = cam_cfg.load_config(path=path)
            self.assertEqual(saved, loaded)
            self.assertEqual(loaded["cameras"]["insta360_4c04_TEST"]["obsSource"], "Webcam Insta360")
            self.assertEqual(len(loaded["cameras"]["insta360_4c04_TEST"]["presets"]), 2)
            # Clamp autoReleaseSec out of bounds
            bad = cam_cfg.sanitize_config({"cameras": {"c1": {"autoReleaseSec": 9999}}})
            self.assertEqual(bad["cameras"]["c1"]["autoReleaseSec"], cam_cfg.MAX_AUTO_RELEASE_SEC)


if __name__ == "__main__":
    unittest.main()
