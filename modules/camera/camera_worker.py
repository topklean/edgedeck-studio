#!/usr/bin/env python3
"""Isolated Python M06 worker for Insta360 Link / Link 2 / Link 2C cameras.

100% stdlib Python:
- Dynamic USB discovery via /sys/class/video4linux & /sys/bus/usb/devices (VID 0x2e1a).
- Dynamic V4L2 capability & control discovery (VIDIOC_QUERYCAP, VIDIOC_QUERYCTRL,
  VIDIOC_G_CTRL, VIDIOC_S_CTRL) without opening video streaming (VIDIOC_STREAMON).
- Dynamic USB UVC Extension Unit (VC_EXTENSION_UNIT) descriptor parsing and
  UVCIOC_CTRL_QUERY ioctl dispatch (AI Tracking, framing, modes, privacy).
- Non-destructive video busy probe (VIDIOC_REQBUFS count=1 -> 0).
- Tracking vs manual PTZ arbitration & ~60 ms coalescing for smooth continuous moves.
"""
from __future__ import annotations

import ctypes
import errno
import fcntl
import json
import os
import struct
import sys
import threading
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from backend.backend_protocol import emit

# ---------------------------------------------------------------------------
# Linux ioctl helpers & V4L2 / UVC structs
# ---------------------------------------------------------------------------
_IOC_NRBITS = 8
_IOC_TYPEBITS = 8
_IOC_SIZEBITS = 14
_IOC_NRSHIFT = 0
_IOC_TYPESHIFT = _IOC_NRSHIFT + _IOC_NRBITS
_IOC_SIZESHIFT = _IOC_TYPESHIFT + _IOC_TYPEBITS
_IOC_DIRSHIFT = _IOC_SIZESHIFT + _IOC_SIZEBITS
_IOC_NONE = 0
_IOC_WRITE = 1
_IOC_READ = 2


def _ioc(direction: int, ioc_type: str, nr: int, size: int) -> int:
    return (
        (direction << _IOC_DIRSHIFT)
        | (ord(ioc_type) << _IOC_TYPESHIFT)
        | (nr << _IOC_NRSHIFT)
        | (size << _IOC_SIZESHIFT)
    )


def _ior(ioc_type: str, nr: int, size: int) -> int:
    return _ioc(_IOC_READ, ioc_type, nr, size)


def _iowr(ioc_type: str, nr: int, size: int) -> int:
    return _ioc(_IOC_READ | _IOC_WRITE, ioc_type, nr, size)


class V4l2Capability(ctypes.Structure):
    _fields_ = [
        ("driver", ctypes.c_char * 16),
        ("card", ctypes.c_char * 32),
        ("bus_info", ctypes.c_char * 32),
        ("version", ctypes.c_uint32),
        ("capabilities", ctypes.c_uint32),
        ("device_caps", ctypes.c_uint32),
        ("reserved", ctypes.c_uint32 * 3),
    ]


class V4l2RequestBuffers(ctypes.Structure):
    _fields_ = [
        ("count", ctypes.c_uint32),
        ("type", ctypes.c_uint32),
        ("memory", ctypes.c_uint32),
        ("capabilities", ctypes.c_uint32),
        ("flags", ctypes.c_uint8),
        ("reserved", ctypes.c_uint8 * 3),
    ]


class V4l2Control(ctypes.Structure):
    _fields_ = [
        ("id", ctypes.c_uint32),
        ("value", ctypes.c_int32),
    ]


class V4l2QueryCtrl(ctypes.Structure):
    _fields_ = [
        ("id", ctypes.c_uint32),
        ("type", ctypes.c_uint32),
        ("name", ctypes.c_char * 32),
        ("minimum", ctypes.c_int32),
        ("maximum", ctypes.c_int32),
        ("step", ctypes.c_int32),
        ("default_value", ctypes.c_int32),
        ("flags", ctypes.c_uint32),
        ("reserved", ctypes.c_uint32 * 2),
    ]


class UvcXuControlQuery(ctypes.Structure):
    _fields_ = [
        ("unit", ctypes.c_uint8),
        ("selector", ctypes.c_uint8),
        ("query", ctypes.c_uint8),
        ("size", ctypes.c_uint16),
        ("data", ctypes.c_void_p),
    ]


VIDIOC_QUERYCAP = _ior("V", 0, ctypes.sizeof(V4l2Capability))
VIDIOC_REQBUFS = _iowr("V", 8, ctypes.sizeof(V4l2RequestBuffers))
VIDIOC_G_CTRL = _iowr("V", 27, ctypes.sizeof(V4l2Control))
VIDIOC_S_CTRL = _iowr("V", 28, ctypes.sizeof(V4l2Control))
VIDIOC_QUERYCTRL = _iowr("V", 36, ctypes.sizeof(V4l2QueryCtrl))
UVCIOC_CTRL_QUERY = _iowr("u", 0x21, ctypes.sizeof(UvcXuControlQuery))

V4L2_CAP_VIDEO_CAPTURE = 0x00000001
V4L2_CAP_DEVICE_CAPS = 0x80000000
V4L2_BUF_TYPE_VIDEO_CAPTURE = 1
V4L2_MEMORY_MMAP = 1
V4L2_CTRL_FLAG_DISABLED = 0x0001

UVC_SET_CUR = 0x01
UVC_GET_CUR = 0x81
UVC_GET_LEN = 0x85

V4L2_CONTROLS = {
    "pan": 0x009A0908,                   # V4L2_CID_PAN_ABSOLUTE
    "tilt": 0x009A0909,                  # V4L2_CID_TILT_ABSOLUTE
    "zoom": 0x009A090D,                  # V4L2_CID_ZOOM_ABSOLUTE
    "focus_auto": 0x009A090C,            # V4L2_CID_FOCUS_AUTO
    "focus": 0x009A090A,                 # V4L2_CID_FOCUS_ABSOLUTE
    "exposure_auto": 0x009A0901,         # V4L2_CID_EXPOSURE_AUTO (1=Manual, 3=Auto)
    "exposure": 0x009A0902,              # V4L2_CID_EXPOSURE_ABSOLUTE
    "exposure_auto_priority": 0x009A0903,# V4L2_CID_EXPOSURE_AUTO_PRIORITY
    "gain": 0x00980913,                  # V4L2_CID_GAIN
    "hflip": 0x00980914,                 # V4L2_CID_HFLIP
    "vflip": 0x00980915,                 # V4L2_CID_VFLIP
    "power_line_frequency": 0x00980918,  # V4L2_CID_POWER_LINE_FREQUENCY (0=Off,1=50Hz,2=60Hz)
    "wb_auto": 0x0098090C,               # V4L2_CID_AUTO_WHITE_BALANCE
    "wb_temp": 0x0098091A,               # V4L2_CID_WHITE_BALANCE_TEMPERATURE
    "sharpness": 0x0098091B,             # V4L2_CID_SHARPNESS
    "backlight_compensation": 0x0098091C,# V4L2_CID_BACKLIGHT_COMPENSATION
    "brightness": 0x00980900,            # V4L2_CID_BRIGHTNESS
    "contrast": 0x00980901,              # V4L2_CID_CONTRAST
    "saturation": 0x00980902,            # V4L2_CID_SATURATION
}

V4L2_IMAGE_CONTROLS = (
    "focus_auto",
    "focus",
    "exposure_auto",
    "exposure",
    "exposure_auto_priority",
    "gain",
    "wb_auto",
    "wb_temp",
    "sharpness",
    "power_line_frequency",
    "backlight_compensation",
    "brightness",
    "contrast",
    "saturation",
)

# ---------------------------------------------------------------------------
# Insta360 Link / Link 2 / Link 2C model matrix & UVC XU definitions
# ---------------------------------------------------------------------------
INSTA360_VID = "2e1a"

MODEL_SPECS = {
    "4c01": {
        "model": "link",
        "name": "Insta360 Link",
        "capabilities": {
            "gimbal": True,
            "eptz": False,
            "zoom": True,
            "aiTracking": True,
            "framing": True,
            "deskView": True,
            "whiteboard": True,
            "overhead": True,
            "privacy": True,
            "audioModes": False,
        },
    },
    "4c04": {
        "model": "link2",
        "name": "Insta360 Link 2",
        "capabilities": {
            "gimbal": True,
            "eptz": False,
            "zoom": True,
            "aiTracking": True,
            "framing": True,
            "deskView": True,
            "whiteboard": True,
            "overhead": False,
            "privacy": True,
            "audioModes": True,
        },
    },
    "4c05": {
        "model": "link2c",
        "name": "Insta360 Link 2C",
        "capabilities": {
            "gimbal": False,
            "eptz": True,
            "zoom": True,
            "aiTracking": True,
            "framing": True,
            "deskView": True,
            "whiteboard": True,
            "overhead": False,
            "privacy": True,
            "audioModes": True,
        },
    },
}

GENERIC_MODEL_SPEC = {
    "model": "insta360_generic",
    "name": "Insta360 Camera",
    "capabilities": {
        "gimbal": True,
        "eptz": False,
        "zoom": True,
        "aiTracking": True,
        "framing": True,
        "deskView": True,
        "whiteboard": True,
        "overhead": False,
        "privacy": True,
        "audioModes": False,
    },
}

# Known Insta360 UVC Extension Unit GUIDs (SDK / linkctl / Link2Cam / open-360-link)
KNOWN_XU_GUIDS = (
    "faf1672d-b71b-4793-8c91-7b1c9b7f95f8",
    "5128a120-21c5-404c-a664-9a4b7d646022",
    "24b04923-5130-4f7c-b39d-933f3b3c3c9d",
)

# UVC XU selector/payload map (Insta360 Link series — verified selectors only)
XU_SELECTORS = {
    "mode": 0x02,
    "framing": 0x03,
    "privacy": 0x04,
    "gesture": 0x05,
    "tracking_speed": 0x09,
}

TRACKING_SPEED_PAYLOADS = {
    "slow": bytes([0x00]),
    "normal": bytes([0x01]),
    "fast": bytes([0x02]),
}

GESTURE_BIT_TRACKING = 0x02
GESTURE_BIT_ZOOM = 0x04
GESTURE_BIT_WHITEBOARD = 0x08
GESTURE_ALL_MASK = GESTURE_BIT_TRACKING | GESTURE_BIT_ZOOM | GESTURE_BIT_WHITEBOARD

MODE_PAYLOADS = {
    "normal": bytes([0x00, 0x00]),
    "tracking": bytes([0x01, 0x00]),
    "whiteboard": bytes([0x04, 0x00]),
    "overhead": bytes([0x05, 0x00]),
    "deskview": bytes([0x06, 0x00]),
}

MODE_BY_CODE = {
    0x00: "normal",
    0x01: "tracking",
    0x04: "whiteboard",
    0x05: "overhead",
    0x06: "deskview",
}

FRAMING_PAYLOADS = {
    "head": bytes([0x00, 0x00]),
    "half_body": bytes([0x01, 0x00]),
    "full_body": bytes([0x02, 0x00]),
}

PRIVACY_PAYLOADS = {
    False: bytes([0x00]),
    True: bytes([0x01]),
}

COALESCE_INTERVAL_SEC = 0.04


# ---------------------------------------------------------------------------
# USB / sysfs & UVC descriptor parsing (pure functions, unit-testable)
# ---------------------------------------------------------------------------
def format_uvc_guid(raw_16: bytes) -> str:
    if len(raw_16) != 16:
        return ""
    d1, d2, d3 = struct.unpack("<IHH", raw_16[:8])
    d4 = raw_16[8:10].hex()
    d5 = raw_16[10:16].hex()
    return f"{d1:08x}-{d2:04x}-{d3:04x}-{d4}-{d5}"


def parse_uvc_extension_units(descriptors: bytes) -> list[dict]:
    """Parse raw USB descriptors bytes and extract VC_EXTENSION_UNIT entries."""
    units = []
    idx = 0
    total = len(descriptors)
    while idx + 2 <= total:
        length = descriptors[idx]
        if length < 2 or idx + length > total:
            break
        desc_type = descriptors[idx + 1]
        # CS_INTERFACE (0x24), VC_EXTENSION_UNIT (0x06), min length 24 bytes
        if desc_type == 0x24 and length >= 24 and descriptors[idx + 2] == 0x06:
            unit_id = descriptors[idx + 3]
            guid = format_uvc_guid(descriptors[idx + 4 : idx + 20])
            num_controls = descriptors[idx + 20]
            nr_in_pins = descriptors[idx + 21]
            ctrl_size_pos = idx + 22 + nr_in_pins
            bm_controls_hex = ""
            if ctrl_size_pos < idx + length:
                ctrl_size = descriptors[ctrl_size_pos]
                end_pos = min(idx + length, ctrl_size_pos + 1 + ctrl_size)
                bm_controls_hex = descriptors[ctrl_size_pos + 1 : end_pos].hex()
            units.append({
                "unitId": unit_id,
                "guid": guid,
                "numControls": num_controls,
                "bmControls": bm_controls_hex,
            })
        idx += length
    return units


def select_best_xu_unit(units: list[dict]) -> int:
    if not units:
        return 0
    known = {g.lower() for g in KNOWN_XU_GUIDS}
    for u in units:
        if str(u.get("guid") or "").lower() in known:
            return int(u["unitId"])
    # Fallback: first unit advertising controls
    for u in units:
        if int(u.get("numControls") or 0) > 0:
            return int(u["unitId"])
    return int(units[0]["unitId"])


def _read_sysfs_text(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8", errors="ignore").strip()
    except OSError:
        return ""


def _find_usb_device_dir(v4l_sysfs_dir: Path) -> Path | None:
    try:
        cur = (v4l_sysfs_dir / "device").resolve()
    except OSError:
        return None
    for _ in range(6):
        if (cur / "idVendor").is_file() and (cur / "idProduct").is_file():
            return cur
        if cur.parent == cur:
            break
        cur = cur.parent
    return None


def model_spec_for_pid(pid: str) -> dict:
    spec = MODEL_SPECS.get(str(pid or "").lower(), GENERIC_MODEL_SPEC)
    return {
        "model": spec["model"],
        "name": spec["name"],
        "capabilities": dict(spec["capabilities"]),
    }


# ---------------------------------------------------------------------------
# Hardware backend (Linux V4L2 + UVC XU)
# ---------------------------------------------------------------------------
class LinuxV4L2Backend:
    """Real Linux V4L2 + UVC Extension Unit backend (no external deps)."""

    def __init__(self, sysfs_v4l_root: Path = Path("/sys/class/video4linux")):
        self.sysfs_v4l_root = sysfs_v4l_root

    def _query_cap(self, dev_path: str) -> dict | None:
        fd = -1
        try:
            fd = os.open(dev_path, os.O_RDWR | os.O_NONBLOCK)
            cap = V4l2Capability()
            fcntl.ioctl(fd, VIDIOC_QUERYCAP, cap)
            caps = cap.device_caps if (cap.capabilities & V4L2_CAP_DEVICE_CAPS) else cap.capabilities
            return {
                "driver": cap.driver.decode("utf-8", errors="ignore").strip("\x00"),
                "card": cap.card.decode("utf-8", errors="ignore").strip("\x00"),
                "busInfo": cap.bus_info.decode("utf-8", errors="ignore").strip("\x00"),
                "isCapture": bool(caps & V4L2_CAP_VIDEO_CAPTURE),
            }
        except OSError:
            return None
        finally:
            if fd >= 0:
                os.close(fd)

    def _query_controls(self, dev_path: str) -> dict:
        controls = {}
        fd = -1
        try:
            fd = os.open(dev_path, os.O_RDWR | os.O_NONBLOCK)
            for name, cid in V4L2_CONTROLS.items():
                qc = V4l2QueryCtrl()
                qc.id = cid
                try:
                    fcntl.ioctl(fd, VIDIOC_QUERYCTRL, qc)
                except OSError:
                    continue
                if qc.flags & V4L2_CTRL_FLAG_DISABLED:
                    continue
                val = qc.default_value
                gc = V4l2Control()
                gc.id = cid
                try:
                    fcntl.ioctl(fd, VIDIOC_G_CTRL, gc)
                    val = gc.value
                except OSError:
                    pass
                controls[name] = {
                    "id": cid,
                    "min": int(qc.minimum),
                    "max": int(qc.maximum),
                    "step": max(1, int(qc.step)),
                    "default": int(qc.default_value),
                    "value": int(val),
                }
        except OSError:
            return {}
        finally:
            if fd >= 0:
                os.close(fd)
        return controls

    def discover(self) -> list[dict]:
        devices = []
        if not self.sysfs_v4l_root.is_dir():
            return devices
        entries = sorted(self.sysfs_v4l_root.iterdir(), key=lambda p: p.name)
        seen_usb = set()
        for entry in entries:
            if not entry.name.startswith("video"):
                continue
            usb_dir = _find_usb_device_dir(entry)
            if usb_dir is None:
                continue
            vid = _read_sysfs_text(usb_dir / "idVendor").lower()
            pid = _read_sysfs_text(usb_dir / "idProduct").lower()
            if vid != INSTA360_VID:
                continue
            dev_path = f"/dev/{entry.name}"
            cap = self._query_cap(dev_path)
            if not cap or not cap["isCapture"]:
                continue
            usb_key = str(usb_dir.name)
            if usb_key in seen_usb:
                continue
            seen_usb.add(usb_key)

            serial = _read_sysfs_text(usb_dir / "serial")
            product = _read_sysfs_text(usb_dir / "product")
            spec = model_spec_for_pid(pid)
            cam_id = f"insta360_{pid}_{serial}" if serial else f"insta360_{pid}_{usb_key}"
            cam_id = "".join(c if (c.isalnum() or c in "_-") else "_" for c in cam_id)[:96]

            xu_units = []
            desc_file = usb_dir / "descriptors"
            if desc_file.is_file():
                try:
                    xu_units = parse_uvc_extension_units(desc_file.read_bytes())
                except OSError:
                    xu_units = []
            controls = self._query_controls(dev_path)
            caps = dict(spec["capabilities"])
            caps["pan"] = "pan" in controls
            caps["tilt"] = "tilt" in controls
            caps["zoom"] = "zoom" in controls
            caps["focus"] = "focus" in controls
            caps["exposure"] = "exposure" in controls
            xu_unit_id = select_best_xu_unit(xu_units)
            caps["xuAvailable"] = xu_unit_id > 0

            devices.append({
                "id": cam_id,
                "devicePath": dev_path,
                "usbPath": usb_key,
                "vendorId": vid,
                "productId": pid,
                "serial": serial,
                "productName": product or cap["card"] or spec["name"],
                "model": spec["model"],
                "modelName": spec["name"],
                "busInfo": cap["busInfo"],
                "controls": controls,
                "xuUnits": xu_units,
                "xuUnitId": xu_unit_id,
                "capabilities": caps,
            })
        return devices

    def get_control(self, dev_path: str, ctrl_name: str) -> int | None:
        cid = V4L2_CONTROLS.get(ctrl_name)
        if cid is None:
            return None
        fd = -1
        try:
            fd = os.open(dev_path, os.O_RDWR | os.O_NONBLOCK)
            gc = V4l2Control()
            gc.id = cid
            fcntl.ioctl(fd, VIDIOC_G_CTRL, gc)
            return int(gc.value)
        except OSError:
            return None
        finally:
            if fd >= 0:
                os.close(fd)

    def set_control(self, dev_path: str, ctrl_name: str, value: int) -> tuple[bool, str]:
        cid = V4L2_CONTROLS.get(ctrl_name)
        if cid is None:
            return False, f"unknown_control:{ctrl_name}"
        fd = -1
        try:
            fd = os.open(dev_path, os.O_RDWR | os.O_NONBLOCK)
            sc = V4l2Control()
            sc.id = cid
            sc.value = int(value)
            fcntl.ioctl(fd, VIDIOC_S_CTRL, sc)
            return True, ""
        except OSError as exc:
            return False, f"v4l2_error:{exc.errno or exc}"
        finally:
            if fd >= 0:
                os.close(fd)

    def get_xu(self, dev_path: str, unit_id: int, selector: int) -> bytes | None:
        if unit_id <= 0:
            return None
        fd = -1
        try:
            fd = os.open(dev_path, os.O_RDWR | os.O_NONBLOCK)
            len_buf = (ctypes.c_uint8 * 2)()
            len_q = UvcXuControlQuery()
            len_q.unit = unit_id
            len_q.selector = selector
            len_q.query = UVC_GET_LEN
            len_q.size = 2
            len_q.data = ctypes.addressof(len_buf)
            target_len = 1
            try:
                fcntl.ioctl(fd, UVCIOC_CTRL_QUERY, len_q)
                queried = int(len_buf[0]) | (int(len_buf[1]) << 8)
                if 1 <= queried <= 1024:
                    target_len = queried
            except OSError:
                pass

            buf = (ctypes.c_uint8 * target_len)()
            q = UvcXuControlQuery()
            q.unit = unit_id
            q.selector = selector
            q.query = UVC_GET_CUR
            q.size = target_len
            q.data = ctypes.addressof(buf)
            fcntl.ioctl(fd, UVCIOC_CTRL_QUERY, q)
            return bytes(buf)
        except OSError:
            return None
        finally:
            if fd >= 0:
                os.close(fd)

    def send_xu(self, dev_path: str, unit_id: int, selector: int, payload: bytes) -> tuple[bool, str]:
        if unit_id <= 0:
            return False, "xu_unit_unavailable"
        fd = -1
        try:
            fd = os.open(dev_path, os.O_RDWR | os.O_NONBLOCK)
            # Query expected length first if supported; pad or trim cleanly
            len_buf = (ctypes.c_uint8 * 2)()
            len_q = UvcXuControlQuery()
            len_q.unit = unit_id
            len_q.selector = selector
            len_q.query = UVC_GET_LEN
            len_q.size = 2
            len_q.data = ctypes.addressof(len_buf)
            target_len = len(payload)
            try:
                fcntl.ioctl(fd, UVCIOC_CTRL_QUERY, len_q)
                queried = int(len_buf[0]) | (int(len_buf[1]) << 8)
                if 1 <= queried <= 1024:
                    target_len = queried
            except OSError:
                pass

            def _try_write(sz: int) -> None:
                padded = (payload + b"\x00" * sz)[:sz]
                buf = (ctypes.c_uint8 * sz)(*padded)
                q = UvcXuControlQuery()
                q.unit = unit_id
                q.selector = selector
                q.query = UVC_SET_CUR
                q.size = sz
                q.data = ctypes.addressof(buf)
                fcntl.ioctl(fd, UVCIOC_CTRL_QUERY, q)

            try:
                _try_write(target_len)
                return True, ""
            except OSError as exc:
                # ENOBUFS (105): driver expects a larger buffer size for this XU selector
                if exc.errno == errno.ENOBUFS:
                    for fallback_len in (2, 4, 8, 16, 32, 64):
                        if fallback_len <= target_len:
                            continue
                        try:
                            _try_write(fallback_len)
                            return True, ""
                        except OSError as exc2:
                            if exc2.errno != errno.ENOBUFS:
                                return False, f"xu_error:{exc2.errno or exc2}"
                return False, f"xu_error:{exc.errno or exc}"
        except OSError as exc:
            return False, f"xu_error:{exc.errno or exc}"
        finally:
            if fd >= 0:
                os.close(fd)

    def is_video_busy(self, dev_path: str) -> bool:
        """Non-destructive check: VIDIOC_REQBUFS count=1 then immediately 0."""
        fd = -1
        try:
            fd = os.open(dev_path, os.O_RDWR | os.O_NONBLOCK)
            rb = V4l2RequestBuffers()
            rb.count = 1
            rb.type = V4L2_BUF_TYPE_VIDEO_CAPTURE
            rb.memory = V4L2_MEMORY_MMAP
            try:
                fcntl.ioctl(fd, VIDIOC_REQBUFS, rb)
            except OSError as exc:
                if exc.errno == errno.EBUSY:
                    return True
                return False
            # Release buffer immediately without ever calling STREAMON
            rb_rel = V4l2RequestBuffers()
            rb_rel.count = 0
            rb_rel.type = V4L2_BUF_TYPE_VIDEO_CAPTURE
            rb_rel.memory = V4L2_MEMORY_MMAP
            try:
                fcntl.ioctl(fd, VIDIOC_REQBUFS, rb_rel)
            except OSError:
                pass
            return False
        except OSError:
            return False
        finally:
            if fd >= 0:
                os.close(fd)


# ---------------------------------------------------------------------------
# Camera manager: state, arbitration (Tracking vs PTZ), ~60ms coalescing
# ---------------------------------------------------------------------------
class CameraController:
    def __init__(self, backend, coalesce_sec: float = COALESCE_INTERVAL_SEC, emit_fn=emit):
        self.backend = backend
        self.coalesce_sec = max(0.0, float(coalesce_sec))
        self.emit_fn = emit_fn
        self._lock = threading.RLock()
        self._cameras: dict[str, dict] = {}
        self._state: dict[str, dict] = {}
        self._pending_ptz: dict[str, dict] = {}
        self._flush_timer: threading.Timer | None = None
        self._return_timers: dict[str, threading.Timer] = {}
        self._return_tokens: dict[str, int] = {}

    def rescan(self) -> list[dict]:
        found = self.backend.discover()
        with self._lock:
            new_cams = {}
            for dev in found:
                cid = dev["id"]
                new_cams[cid] = dev
                prev = self._state.get(cid, {})
                ctrls = dev.get("controls") or {}
                pan_val = ctrls.get("pan", {}).get("value", prev.get("pan", 0))
                tilt_val = ctrls.get("tilt", {}).get("value", prev.get("tilt", 0))
                zoom_val = ctrls.get("zoom", {}).get("value", prev.get("zoom", 100))
                busy = self.backend.is_video_busy(dev["devicePath"])
                g_mask = int(prev.get("gestureMask", GESTURE_ALL_MASK)) & GESTURE_ALL_MASK
                if hasattr(self.backend, "get_xu") and int(dev.get("xuUnitId") or 0) > 0:
                    raw_g = self.backend.get_xu(dev["devicePath"], int(dev["xuUnitId"]), XU_SELECTORS["gesture"])
                    if raw_g and len(raw_g) >= 1:
                        g_mask = int(raw_g[0]) & GESTURE_ALL_MASK
                exp_auto_raw = ctrls.get("exposure_auto", {}).get("value", 3 if prev.get("exposure_auto", True) else 1)
                self._state[cid] = {
                    "pan": int(pan_val),
                    "tilt": int(tilt_val),
                    "zoom": int(zoom_val),
                    "focus_auto": bool(ctrls.get("focus_auto", {}).get("value", prev.get("focus_auto", True))),
                    "focus": int(ctrls.get("focus", {}).get("value", prev.get("focus", 0))),
                    "exposure_auto": int(exp_auto_raw) != 1,
                    "exposure": int(ctrls.get("exposure", {}).get("value", prev.get("exposure", 166))),
                    "exposure_auto_priority": bool(ctrls.get("exposure_auto_priority", {}).get("value", prev.get("exposure_auto_priority", False))),
                    "gain": int(ctrls.get("gain", {}).get("value", prev.get("gain", 0))),
                    "sharpness": int(ctrls.get("sharpness", {}).get("value", prev.get("sharpness", 0))),
                    "power_line_frequency": int(ctrls.get("power_line_frequency", {}).get("value", prev.get("power_line_frequency", 1))),
                    "backlight_compensation": int(ctrls.get("backlight_compensation", {}).get("value", prev.get("backlight_compensation", 0))),
                    "wb_auto": bool(ctrls.get("wb_auto", {}).get("value", prev.get("wb_auto", True))),
                    "wb_temp": int(ctrls.get("wb_temp", {}).get("value", prev.get("wb_temp", 4500))),
                    "brightness": int(ctrls.get("brightness", {}).get("value", prev.get("brightness", 0))),
                    "contrast": int(ctrls.get("contrast", {}).get("value", prev.get("contrast", 0))),
                    "saturation": int(ctrls.get("saturation", {}).get("value", prev.get("saturation", 0))),
                    "tracking": bool(prev.get("tracking", False)),
                    "framing": str(prev.get("framing", "half_body")),
                    "trackingSpeed": str(prev.get("trackingSpeed", "normal")),
                    "mode": str(prev.get("mode", "normal")),
                    "privacy": bool(prev.get("privacy", False)),
                    "gestureMask": g_mask,
                    "lastGestureMask": int(prev.get("lastGestureMask", g_mask or GESTURE_ALL_MASK)) & GESTURE_ALL_MASK or GESTURE_ALL_MASK,
                    "gesturesEnabled": g_mask != 0,
                    "gestureTracking": bool(g_mask & GESTURE_BIT_TRACKING),
                    "gestureZoom": bool(g_mask & GESTURE_BIT_ZOOM),
                    "gestureWhiteboard": bool(g_mask & GESTURE_BIT_WHITEBOARD),
                    "busy": bool(busy),
                }
            self._cameras = new_cams
            return self.snapshot()

    def _resolve_camera(self, camera_id: str | None) -> tuple[str | None, dict | None]:
        if camera_id and camera_id in self._cameras:
            return camera_id, self._cameras[camera_id]
        if not camera_id and self._cameras:
            first = next(iter(self._cameras))
            return first, self._cameras[first]
        return None, None

    def snapshot(self) -> list[dict]:
        with self._lock:
            out = []
            for cid, dev in self._cameras.items():
                st = self._state.get(cid, {})
                out.append({
                    **dev,
                    "state": dict(st),
                    "online": True,
                })
            return out

    def _clamp_ctrl(self, dev: dict, name: str, value: int) -> int:
        info = (dev.get("controls") or {}).get(name)
        if not info:
            return int(value)
        lo = int(info["min"])
        hi = int(info["max"])
        step = max(1, int(info.get("step", 1)))
        clamped = max(lo, min(hi, int(value)))
        if step > 1:
            clamped = lo + round((clamped - lo) / step) * step
            clamped = max(lo, min(hi, clamped))
        return int(clamped)

    def _default_step(self, dev: dict, name: str, fine: bool = False, step_pct: float | None = None) -> int:
        info = (dev.get("controls") or {}).get(name)
        if not info:
            base = 3600 if name in ("pan", "tilt") else 5
            return max(1, base // 2) if fine else base
        span = max(1, int(info["max"]) - int(info["min"]))
        step = max(1, int(info.get("step", 1)))
        # Pan/Tilt: configurable percentage (default 0.75% tap, 0.5% continuous hold).
        # Zoom: ~3% on single tap, ~1.5% continuous.
        if name in ("pan", "tilt"):
            if step_pct is not None and step_pct > 0:
                ratio = max(0.001, min(0.25, float(step_pct) / 100.0))
            else:
                ratio = 0.005 if fine else 0.0075
            raw = max(step, int(round(span * ratio)))
        else:
            divisor = 60 if fine else 30
            raw = max(step, span // divisor)
        return max(step, (raw // step) * step)

    def _disable_tracking_if_active(self, cid: str, dev: dict) -> None:
        st = self._state.get(cid)
        if not st or not st.get("tracking"):
            return
        self.backend.send_xu(
            dev["devicePath"],
            int(dev.get("xuUnitId") or 0),
            XU_SELECTORS["mode"],
            MODE_PAYLOADS["normal"],
        )
        st["tracking"] = False
        if st.get("mode") == "tracking":
            st["mode"] = "normal"

    def _apply_ptz_now(self, cid: str, targets: dict) -> tuple[bool, str]:
        dev = self._cameras.get(cid)
        if not dev:
            return False, "camera_not_found"
        st = self._state.setdefault(cid, {})
        # Arbitration: manual pan/tilt disables AI tracking first
        if ("pan" in targets or "tilt" in targets) and st.get("tracking"):
            self._disable_tracking_if_active(cid, dev)
        ok_all = True
        last_err = ""
        for axis in ("pan", "tilt", "zoom"):
            if axis not in targets:
                continue
            val = self._clamp_ctrl(dev, axis, int(targets[axis]))
            ok, err = self.backend.set_control(dev["devicePath"], axis, val)
            if ok:
                st[axis] = val
            else:
                ok_all = False
                last_err = err
        return ok_all, last_err

    def _flush_pending_ptz(self) -> None:
        with self._lock:
            pending = self._pending_ptz
            self._pending_ptz = {}
            self._flush_timer = None
            updated = []
            for cid, targets in pending.items():
                if cid in self._cameras:
                    self._apply_ptz_now(cid, targets)
                    updated.append(cid)
        for cid in updated:
            self._emit_camera_update(cid)

    def _cancel_smooth_return(self, cid: str) -> None:
        with self._lock:
            self._return_tokens[cid] = self._return_tokens.get(cid, 0) + 1
            timer = self._return_timers.pop(cid, None)
            if timer is not None:
                timer.cancel()

    def _start_smooth_return_to_default(self, cid: str, steps: int = 12, interval_sec: float = 0.05) -> None:
        with self._lock:
            dev = self._cameras.get(cid)
            if not dev:
                return
            self._cancel_smooth_return(cid)
            token = self._return_tokens.get(cid, 0)
            st = self._state.setdefault(cid, {})
            ctrls = dev.get("controls") or {}

            # Read live position from hardware if available so the glide starts from exact tracking angle
            start_pos = {}
            target_pos = {}
            for axis in ("pan", "tilt", "zoom"):
                if axis not in ctrls:
                    continue
                live_v = self.backend.get_control(dev["devicePath"], axis) if hasattr(self.backend, "get_control") else None
                cur_v = int(live_v) if live_v is not None else int(st.get(axis, ctrls[axis]["default"]))
                def_v = int(ctrls[axis]["default"])
                start_pos[axis] = cur_v
                target_pos[axis] = def_v
                st[axis] = cur_v
            if not target_pos or all(start_pos[a] == target_pos[a] for a in target_pos):
                return

            n_steps = max(1, int(steps))

            def _run_step(step_idx: int) -> None:
                with self._lock:
                    if self._return_tokens.get(cid) != token or cid not in self._cameras:
                        return
                    # Ease-out cubic interpolation for natural deceleration
                    t = float(step_idx) / float(n_steps)
                    eased = 1.0 - ((1.0 - t) ** 3)
                    cur_targets = {}
                    for axis in target_pos:
                        v = start_pos[axis] + (target_pos[axis] - start_pos[axis]) * eased
                        cur_targets[axis] = int(round(v))
                    self._apply_ptz_now(cid, cur_targets)
                self._emit_camera_update(cid)
                if step_idx < n_steps:
                    with self._lock:
                        if self._return_tokens.get(cid) != token:
                            return
                        tm = threading.Timer(interval_sec, _run_step, args=(step_idx + 1,))
                        tm.daemon = True
                        self._return_timers[cid] = tm
                        tm.start()
                else:
                    with self._lock:
                        if self._return_tokens.get(cid) == token:
                            self._return_timers.pop(cid, None)

            if interval_sec <= 0:
                for i in range(1, n_steps + 1):
                    _run_step(i)
            else:
                tm = threading.Timer(interval_sec, _run_step, args=(1,))
                tm.daemon = True
                self._return_timers[cid] = tm
                tm.start()

    def _queue_ptz(self, cid: str, targets: dict, immediate: bool = False) -> tuple[bool, str]:
        if immediate or self.coalesce_sec <= 0:
            ok, err = self._apply_ptz_now(cid, targets)
            self._emit_camera_update(cid)
            return ok, err
        with self._lock:
            slot = self._pending_ptz.setdefault(cid, {})
            slot.update(targets)
            if self._flush_timer is None:
                self._flush_timer = threading.Timer(self.coalesce_sec, self._flush_pending_ptz)
                self._flush_timer.daemon = True
                self._flush_timer.start()
        return True, ""

    def _emit_camera_update(self, cid: str) -> None:
        with self._lock:
            dev = self._cameras.get(cid)
            if not dev:
                return
            payload = {**dev, "state": dict(self._state.get(cid, {})), "online": True}
        self.emit_fn({"type": "camera_update", "camera": payload})

    def _refresh_auto_readbacks(self, cid: str) -> None:
        with self._lock:
            dev = self._cameras.get(cid)
            if not dev:
                return
            st = self._state.get(cid)
            if not st:
                return
            ctrls = dev.get("controls") or {}
            changed = False
            if st.get("wb_auto") and "wb_temp" in ctrls:
                val = self.backend.get_control(dev["devicePath"], "wb_temp")
                if val is not None and int(val) != int(st.get("wb_temp", val)):
                    st["wb_temp"] = int(val)
                    ctrls["wb_temp"]["value"] = int(val)
                    changed = True
            if st.get("focus_auto") and "focus" in ctrls:
                val = self.backend.get_control(dev["devicePath"], "focus")
                if val is not None and int(val) != int(st.get("focus", val)):
                    st["focus"] = int(val)
                    ctrls["focus"]["value"] = int(val)
                    changed = True
            if st.get("exposure_auto") and "exposure" in ctrls:
                val = self.backend.get_control(dev["devicePath"], "exposure")
                if val is not None and int(val) != int(st.get("exposure", val)):
                    st["exposure"] = int(val)
                    ctrls["exposure"]["value"] = int(val)
                    changed = True
        if changed:
            self._emit_camera_update(cid)

    def _schedule_auto_readback(self, cid: str, delay_sec: float = 0.4) -> None:
        if delay_sec <= 0:
            self._refresh_auto_readbacks(cid)
            return
        t = threading.Timer(delay_sec, self._refresh_auto_readbacks, args=(cid,))
        t.daemon = True
        t.start()

    def _poll_hardware_state(self, cid: str, dev: dict, check_busy: bool = True) -> bool:
        """Read back live V4L2 + UVC XU states (syncs physical hand gestures ✋/☝️/✌️)."""
        st = self._state.get(cid)
        if not st:
            return False
        ctrls = dev.get("controls") or {}
        changed = False

        if check_busy:
            busy = self.backend.is_video_busy(dev["devicePath"])
            if st.get("busy") != busy:
                st["busy"] = busy
                changed = True

        # Sync UVC XU mode/tracking/privacy changed by physical hand gestures
        xu_id = int(dev.get("xuUnitId") or 0)
        if xu_id > 0 and hasattr(self.backend, "get_xu"):
            raw_mode = self.backend.get_xu(dev["devicePath"], xu_id, XU_SELECTORS["mode"])
            if raw_mode and len(raw_mode) >= 1:
                hw_mode = MODE_BY_CODE.get(int(raw_mode[0]))
                if hw_mode is not None:
                    hw_tracking = (hw_mode == "tracking")
                    if st.get("mode") != hw_mode or bool(st.get("tracking", False)) != hw_tracking:
                        st["mode"] = hw_mode
                        st["tracking"] = hw_tracking
                        changed = True
            raw_priv = self.backend.get_xu(dev["devicePath"], xu_id, XU_SELECTORS["privacy"])
            if raw_priv and len(raw_priv) >= 1:
                hw_priv = bool(raw_priv[0] != 0)
                if bool(st.get("privacy", False)) != hw_priv:
                    st["privacy"] = hw_priv
                    if hw_priv:
                        st["tracking"] = False
                    changed = True

        # Sync PTZ (e.g., ☝️ zoom gesture or AI tracking motion) when no local glide/pending write is active
        if cid not in self._pending_ptz and cid not in self._return_timers and hasattr(self.backend, "get_control"):
            for axis in ("pan", "tilt", "zoom"):
                if axis not in ctrls:
                    continue
                val = self.backend.get_control(dev["devicePath"], axis)
                if val is not None and int(val) != int(st.get(axis, val)):
                    st[axis] = int(val)
                    ctrls[axis]["value"] = int(val)
                    changed = True

        # Sync auto image readbacks (AWB / AF / AE)
        if hasattr(self.backend, "get_control"):
            if st.get("wb_auto") and "wb_temp" in ctrls:
                val = self.backend.get_control(dev["devicePath"], "wb_temp")
                if val is not None and int(val) != int(st.get("wb_temp", val)):
                    st["wb_temp"] = int(val)
                    ctrls["wb_temp"]["value"] = int(val)
                    changed = True
            if st.get("focus_auto") and "focus" in ctrls:
                val = self.backend.get_control(dev["devicePath"], "focus")
                if val is not None and int(val) != int(st.get("focus", val)):
                    st["focus"] = int(val)
                    ctrls["focus"]["value"] = int(val)
                    changed = True
            if st.get("exposure_auto") and "exposure" in ctrls:
                val = self.backend.get_control(dev["devicePath"], "exposure")
                if val is not None and int(val) != int(st.get("exposure", val)):
                    st["exposure"] = int(val)
                    ctrls["exposure"]["value"] = int(val)
                    changed = True
        return changed

    def handle_command(self, msg: dict) -> dict:
        cmd = str(msg.get("type") or "").strip()
        cam_id = str(msg.get("cameraId") or "").strip() or None

        if cmd == "rescan":
            cams = self.rescan()
            self.emit_fn({"type": "cameras_state", "cameras": cams})
            return {"ok": True, "count": len(cams)}

        if cmd in ("check_busy", "poll_state"):
            do_busy = (cmd == "check_busy")
            with self._lock:
                for cid, dev in self._cameras.items():
                    if self._poll_hardware_state(cid, dev, check_busy=do_busy):
                        self._emit_camera_update(cid)
            return {"ok": True}

        with self._lock:
            cid, dev = self._resolve_camera(cam_id)
            if not cid or not dev:
                return {"ok": False, "error": "camera_not_found"}
            st = self._state.setdefault(cid, {})

            if cmd == "set_ptz":
                self._cancel_smooth_return(cid)
                targets = {}
                for axis in ("pan", "tilt", "zoom"):
                    if axis in msg and msg[axis] is not None:
                        targets[axis] = int(round(float(msg[axis])))
                if not targets:
                    return {"ok": False, "error": "no_ptz_axis"}
                ok, err = self._queue_ptz(cid, targets, immediate=bool(msg.get("immediate", False)))
                return {"ok": ok, "error": err, "cameraId": cid}

            if cmd == "step_ptz":
                self._cancel_smooth_return(cid)
                axis = str(msg.get("axis") or "").strip().lower()
                if axis not in ("pan", "tilt", "zoom"):
                    return {"ok": False, "error": f"invalid_axis:{axis}"}
                delta = int(msg.get("delta", 0))
                if delta == 0:
                    return {"ok": True, "cameraId": cid}
                raw_step = msg.get("step")
                fine = bool(msg.get("fine", False))
                raw_pct = msg.get("stepPct")
                step_pct = None
                if raw_pct is not None:
                    try:
                        step_pct = float(raw_pct)
                    except (TypeError, ValueError):
                        step_pct = None
                step = int(raw_step) if raw_step is not None and int(raw_step) > 0 else self._default_step(dev, axis, fine=fine, step_pct=step_pct)
                pending_val = self._pending_ptz.get(cid, {}).get(axis)
                base_val = int(pending_val if pending_val is not None else st.get(axis, 0))
                target = self._clamp_ctrl(dev, axis, base_val + delta * step)
                ok, err = self._queue_ptz(cid, {axis: target}, immediate=bool(msg.get("immediate", False)))
                return {"ok": ok, "error": err, "cameraId": cid, "value": target}

            if cmd == "center":
                self._cancel_smooth_return(cid)
                ctrls = dev.get("controls") or {}
                targets = {}
                for axis in ("pan", "tilt", "zoom"):
                    if axis in ctrls:
                        targets[axis] = int(ctrls[axis]["default"])
                if not targets:
                    targets = {"pan": 0, "tilt": 0, "zoom": 100}
                ok, err = self._queue_ptz(cid, targets, immediate=True)
                return {"ok": ok, "error": err, "cameraId": cid}

            if cmd in ("set_tracking", "toggle_tracking"):
                was_tracking = bool(st.get("tracking", False))
                desired = (not was_tracking) if cmd == "toggle_tracking" else bool(msg.get("enabled", False))
                self._cancel_smooth_return(cid)
                payload = MODE_PAYLOADS["tracking"] if desired else MODE_PAYLOADS["normal"]
                ok, err = self.backend.send_xu(dev["devicePath"], int(dev.get("xuUnitId") or 0), XU_SELECTORS["mode"], payload)
                if ok:
                    st["tracking"] = desired
                    st["mode"] = "tracking" if desired else "normal"
                    self._emit_camera_update(cid)
                    # Smooth glide back to default position when AI tracking is explicitly turned off
                    if was_tracking and not desired:
                        self._start_smooth_return_to_default(cid, steps=12, interval_sec=0.05 if self.coalesce_sec > 0 else 0.0)
                return {"ok": ok, "error": err, "cameraId": cid, "tracking": st.get("tracking", False)}

            if cmd == "set_framing":
                framing = str(msg.get("framing") or "half_body").strip().lower()
                if framing not in FRAMING_PAYLOADS:
                    return {"ok": False, "error": f"invalid_framing:{framing}"}
                ok, err = self.backend.send_xu(
                    dev["devicePath"], int(dev.get("xuUnitId") or 0), XU_SELECTORS["framing"], FRAMING_PAYLOADS[framing]
                )
                if ok:
                    st["framing"] = framing
                    self._emit_camera_update(cid)
                return {"ok": ok, "error": err, "cameraId": cid, "framing": framing}

            if cmd == "set_mode":
                self._cancel_smooth_return(cid)
                mode = str(msg.get("mode") or "normal").strip().lower()
                if mode not in MODE_PAYLOADS:
                    return {"ok": False, "error": f"invalid_mode:{mode}"}
                ok, err = self.backend.send_xu(
                    dev["devicePath"], int(dev.get("xuUnitId") or 0), XU_SELECTORS["mode"], MODE_PAYLOADS[mode]
                )
                if ok:
                    st["mode"] = mode
                    st["tracking"] = (mode == "tracking")
                    self._emit_camera_update(cid)
                return {"ok": ok, "error": err, "cameraId": cid, "mode": mode}

            if cmd in ("set_privacy", "toggle_privacy"):
                self._cancel_smooth_return(cid)
                desired = (not bool(st.get("privacy", False))) if cmd == "toggle_privacy" else bool(msg.get("enabled", False))
                ok, err = self.backend.send_xu(
                    dev["devicePath"], int(dev.get("xuUnitId") or 0), XU_SELECTORS["privacy"], PRIVACY_PAYLOADS[desired]
                )
                if ok:
                    st["privacy"] = desired
                    if desired:
                        st["tracking"] = False
                    self._emit_camera_update(cid)
                return {"ok": ok, "error": err, "cameraId": cid, "privacy": st.get("privacy", False)}

            if cmd in ("set_gesture_mask", "toggle_gestures"):
                if cmd == "toggle_gestures":
                    cur_mask = int(st.get("gestureMask", 0)) & GESTURE_ALL_MASK
                    if cur_mask != 0:
                        st["lastGestureMask"] = cur_mask
                        target_mask = 0
                    else:
                        target_mask = int(st.get("lastGestureMask", GESTURE_ALL_MASK)) & GESTURE_ALL_MASK
                        if target_mask == 0:
                            target_mask = GESTURE_ALL_MASK
                else:
                    target_mask = int(msg.get("mask", 0)) & GESTURE_ALL_MASK
                    if target_mask != 0:
                        st["lastGestureMask"] = target_mask
                ok, err = self.backend.send_xu(
                    dev["devicePath"], int(dev.get("xuUnitId") or 0), XU_SELECTORS["gesture"], bytes([target_mask])
                )
                if ok:
                    st["gestureMask"] = target_mask
                    st["gesturesEnabled"] = target_mask != 0
                    st["gestureTracking"] = bool(target_mask & GESTURE_BIT_TRACKING)
                    st["gestureZoom"] = bool(target_mask & GESTURE_BIT_ZOOM)
                    st["gestureWhiteboard"] = bool(target_mask & GESTURE_BIT_WHITEBOARD)
                    self._emit_camera_update(cid)
                return {"ok": ok, "error": err, "cameraId": cid, "gestureMask": st.get("gestureMask", 0), "gesturesEnabled": st.get("gesturesEnabled", False)}

            if cmd == "set_tracking_speed":
                spd = str(msg.get("speed") or "normal").strip().lower()
                if spd not in TRACKING_SPEED_PAYLOADS:
                    return {"ok": False, "error": f"invalid_tracking_speed:{spd}"}
                ok, err = self.backend.send_xu(
                    dev["devicePath"], int(dev.get("xuUnitId") or 0), XU_SELECTORS["tracking_speed"], TRACKING_SPEED_PAYLOADS[spd]
                )
                if ok:
                    st["trackingSpeed"] = spd
                    self._emit_camera_update(cid)
                return {"ok": ok, "error": err, "cameraId": cid, "trackingSpeed": spd}

            if cmd == "set_control":
                ctrl_name = str(msg.get("control") or "").strip().lower()
                if ctrl_name not in V4L2_CONTROLS:
                    return {"ok": False, "error": f"invalid_control:{ctrl_name}"}
                ctrls = dev.get("controls") or {}
                if ctrl_name not in ctrls:
                    return {"ok": False, "error": f"unsupported_control:{ctrl_name}"}
                raw_val = msg.get("value")
                if ctrl_name in ("focus_auto", "wb_auto", "exposure_auto_priority"):
                    val = 1 if bool(raw_val) else 0
                elif ctrl_name == "exposure_auto":
                    # V4L2_CID_EXPOSURE_AUTO: 3 = Aperture Priority (Auto), 1 = Manual
                    if isinstance(raw_val, bool):
                        val = 3 if raw_val else 1
                    else:
                        val = 3 if int(raw_val) != 1 else 1
                else:
                    val = self._clamp_ctrl(dev, ctrl_name, int(round(float(raw_val))))
                # Auto-disable focus_auto / wb_auto / exposure_auto before manual write
                if ctrl_name == "focus" and "focus_auto" in ctrls and st.get("focus_auto"):
                    ok_a, _ = self.backend.set_control(dev["devicePath"], "focus_auto", 0)
                    if ok_a:
                        st["focus_auto"] = False
                        ctrls["focus_auto"]["value"] = 0
                if ctrl_name == "wb_temp" and "wb_auto" in ctrls and st.get("wb_auto"):
                    ok_a, _ = self.backend.set_control(dev["devicePath"], "wb_auto", 0)
                    if ok_a:
                        st["wb_auto"] = False
                        ctrls["wb_auto"]["value"] = 0
                if ctrl_name == "exposure" and "exposure_auto" in ctrls and st.get("exposure_auto"):
                    ok_a, _ = self.backend.set_control(dev["devicePath"], "exposure_auto", 1)
                    if ok_a:
                        st["exposure_auto"] = False
                        ctrls["exposure_auto"]["value"] = 1
                ok, err = self.backend.set_control(dev["devicePath"], ctrl_name, val)
                if ok:
                    if ctrl_name in ("focus_auto", "wb_auto", "exposure_auto_priority"):
                        st[ctrl_name] = bool(val)
                    elif ctrl_name == "exposure_auto":
                        st["exposure_auto"] = (val != 1)
                    else:
                        st[ctrl_name] = int(val)
                    ctrls[ctrl_name]["value"] = int(val)
                    # When enabling auto WB, auto focus or auto exposure, read back live value
                    if ctrl_name == "wb_auto" and bool(val) and "wb_temp" in ctrls:
                        live_wb = self.backend.get_control(dev["devicePath"], "wb_temp")
                        if live_wb is not None:
                            st["wb_temp"] = int(live_wb)
                            ctrls["wb_temp"]["value"] = int(live_wb)
                        if self.coalesce_sec > 0:
                            self._schedule_auto_readback(cid, 0.4)
                            self._schedule_auto_readback(cid, 0.9)
                        else:
                            self._schedule_auto_readback(cid, 0.0)
                    elif ctrl_name == "focus_auto" and bool(val) and "focus" in ctrls:
                        live_f = self.backend.get_control(dev["devicePath"], "focus")
                        if live_f is not None:
                            st["focus"] = int(live_f)
                            ctrls["focus"]["value"] = int(live_f)
                        if self.coalesce_sec > 0:
                            self._schedule_auto_readback(cid, 0.4)
                            self._schedule_auto_readback(cid, 0.9)
                        else:
                            self._schedule_auto_readback(cid, 0.0)
                    elif ctrl_name == "exposure_auto" and val != 1 and "exposure" in ctrls:
                        live_e = self.backend.get_control(dev["devicePath"], "exposure")
                        if live_e is not None:
                            st["exposure"] = int(live_e)
                            ctrls["exposure"]["value"] = int(live_e)
                        if self.coalesce_sec > 0:
                            self._schedule_auto_readback(cid, 0.4)
                            self._schedule_auto_readback(cid, 0.9)
                        else:
                            self._schedule_auto_readback(cid, 0.0)
                    self._emit_camera_update(cid)
                return {"ok": ok, "error": err, "cameraId": cid, "control": ctrl_name, "value": st.get(ctrl_name)}

            if cmd == "reset_image_controls":
                ctrls = dev.get("controls") or {}
                ok_all = True
                last_err = ""
                ordered = (
                    "focus", "focus_auto",
                    "exposure", "exposure_auto", "exposure_auto_priority",
                    "gain", "wb_temp", "wb_auto",
                    "sharpness", "power_line_frequency", "backlight_compensation",
                    "brightness", "contrast", "saturation",
                )
                for cname in ordered:
                    if cname not in ctrls:
                        continue
                    def_val = int(ctrls[cname]["default"])
                    ok, err = self.backend.set_control(dev["devicePath"], cname, def_val)
                    if ok:
                        if cname in ("focus_auto", "wb_auto", "exposure_auto_priority"):
                            st[cname] = bool(def_val)
                        elif cname == "exposure_auto":
                            st["exposure_auto"] = (def_val != 1)
                        else:
                            st[cname] = def_val
                        ctrls[cname]["value"] = def_val
                    else:
                        ok_all = False
                        last_err = err
                self._emit_camera_update(cid)
                return {"ok": ok_all, "error": last_err, "cameraId": cid}

            if cmd == "recall_preset":
                self._cancel_smooth_return(cid)
                preset = msg.get("preset")
                if not isinstance(preset, dict):
                    return {"ok": False, "error": "invalid_preset"}
                targets = {}
                for axis in ("pan", "tilt", "zoom"):
                    if axis in preset and preset[axis] is not None:
                        targets[axis] = int(round(float(preset[axis])))
                # First apply mode/tracking off if needed, then move PTZ, then restore tracking if requested
                if st.get("tracking"):
                    self._disable_tracking_if_active(cid, dev)
                ok_ptz, err_ptz = self._apply_ptz_now(cid, targets) if targets else (True, "")
                want_tracking = bool(preset.get("tracking", False))
                want_mode = str(preset.get("mode") or "normal").strip().lower()
                if want_tracking:
                    self.backend.send_xu(dev["devicePath"], int(dev.get("xuUnitId") or 0), XU_SELECTORS["mode"], MODE_PAYLOADS["tracking"])
                    st["tracking"] = True
                    st["mode"] = "tracking"
                elif want_mode in MODE_PAYLOADS and want_mode != "normal":
                    self.backend.send_xu(dev["devicePath"], int(dev.get("xuUnitId") or 0), XU_SELECTORS["mode"], MODE_PAYLOADS[want_mode])
                    st["mode"] = want_mode
                    st["tracking"] = False
                self._emit_camera_update(cid)
                return {"ok": ok_ptz, "error": err_ptz, "cameraId": cid}

        return {"ok": False, "error": f"unknown_command:{cmd}"}

    def shutdown(self) -> None:
        with self._lock:
            if self._flush_timer is not None:
                self._flush_timer.cancel()
                self._flush_timer = None
            for tm in self._return_timers.values():
                tm.cancel()
            self._return_timers.clear()
            for cid in list(self._return_tokens.keys()):
                self._return_tokens[cid] += 1


def run_probe() -> int:
    backend = LinuxV4L2Backend()
    ctrl = CameraController(backend, coalesce_sec=0.0)
    cams = ctrl.rescan()
    emit({"type": "camera_probe", "ok": True, "cameras": cams})
    return 0


def run_worker() -> int:
    backend = LinuxV4L2Backend()
    ctrl = CameraController(backend)
    cams = ctrl.rescan()
    emit({"type": "worker_ready", "ok": True, "cameras": cams})

    try:
        while True:
            raw_line = sys.stdin.readline()
            if not raw_line:
                break
            line = raw_line.strip()
            if not line:
                continue
            try:
                msg = json.loads(line)
            except json.JSONDecodeError as exc:
                emit({"type": "error", "error": f"invalid_json:{exc}"})
                continue
            if not isinstance(msg, dict):
                continue
            if msg.get("type") == "quit":
                break
            res = ctrl.handle_command(msg)
            req_id = msg.get("reqId")
            if req_id is not None:
                res["reqId"] = req_id
            emit({"type": "command_result", "command": msg.get("type", ""), **res})
    finally:
        ctrl.shutdown()
    return 0


def main(argv: list[str] | None = None) -> int:
    args = list(sys.argv[1:] if argv is None else argv)
    if "--probe" in args:
        return run_probe()
    return run_worker()


if __name__ == "__main__":
    raise SystemExit(main())
