#!/usr/bin/env python3
"""Persistent Elgato Stream Deck HID worker (M06 JSON-lines protocol).

Features:
- Automatic detection of optional Arch Linux venv:
  ~/.local/share/edge-deck-studio/streamdeck-venv/bin/python
  (or EDGE_STREAMDECK_PYTHON override) before importing StreamDeck/Pillow.
- Graceful degradation when python-elgato-streamdeck / Pillow / hidapi are missing.
- Clear udev permission diagnostic on EACCES / open failures.
- Pillow tile renderer with rsvg-convert PNG icon cache and SHA-1 differential push.
- Deterministic MockStreamDeck backend (--mock or EDGE_STREAMDECK_MOCK=1) for CI/sandbox QA.
"""

from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import threading
import time

ROOT_DIR = Path(__file__).resolve().parents[2]
if str(ROOT_DIR) not in sys.path:
    sys.path.insert(0, str(ROOT_DIR))


def _default_venv_python() -> Path:
    xdg_data = os.environ.get("XDG_DATA_HOME", "").strip()
    base = Path(xdg_data).expanduser() if xdg_data else (Path.home() / ".local" / "share")
    return base / "edge-deck-studio" / "streamdeck-venv" / "bin" / "python"


def _maybe_reexec_venv() -> None:
    if os.environ.get("EDGE_STREAMDECK_REEXEC") == "1":
        return
    if os.environ.get("EDGE_STREAMDECK_MOCK") == "1" or "--mock" in sys.argv:
        return
    override = os.environ.get("EDGE_STREAMDECK_PYTHON", "").strip()
    candidate = Path(override).expanduser() if override else _default_venv_python()
    if not candidate.is_file() or not os.access(candidate, os.X_OK):
        return
    try:
        if candidate.resolve() == Path(sys.executable).resolve():
            return
    except OSError:
        return
    env = dict(os.environ)
    env["EDGE_STREAMDECK_REEXEC"] = "1"
    os.execve(str(candidate), [str(candidate), "-u", __file__, *sys.argv[1:]], env)


_maybe_reexec_venv()

from backend.backend_protocol import emit  # noqa: E402

_EMIT_LOCK = threading.Lock()


def safe_emit(payload: dict) -> None:
    with _EMIT_LOCK:
        emit(payload)


def _icon_cache_dir() -> Path:
    xdg_cache = os.environ.get("XDG_CACHE_HOME", "").strip()
    base = Path(xdg_cache).expanduser() if xdg_cache else (Path.home() / ".cache")
    d = base / "edge-deck-studio" / "streamdeck-icons"
    d.mkdir(parents=True, exist_ok=True)
    return d


def _hex_to_rgb(color: str, fallback: tuple[int, int, int]) -> tuple[int, int, int]:
    if isinstance(color, str) and len(color) == 7 and color.startswith("#"):
        try:
            return (int(color[1:3], 16), int(color[3:5], 16), int(color[5:7], 16))
        except ValueError:
            pass
    return fallback


def _map_model_id(deck_type: str, cols: int, rows: int) -> tuple[str, bool]:
    low = (deck_type or "").lower()
    if "pedal" in low:
        return "pedal", False
    if "plus" in low or "+" in low:
        return "plus", False
    if "mini" in low or (cols == 3 and rows == 2):
        return "mini", True
    if "xl" in low or (cols == 8 and rows == 4):
        return "xl", True
    if "neo" in low or (cols == 4 and rows == 2):
        return "neo", True
    if cols == 5 and rows == 3:
        return "mk2", True
    return "mk2", (cols > 0 and rows > 0)


class MockDeck:
    """In-memory Stream Deck for sandbox/CI tests without USB hardware."""

    def __init__(self, serial: str = "MOCK-MK2-001", model: str = "mk2") -> None:
        layouts = {
            "mini": (2, 3, (80, 80), "Stream Deck Mini"),
            "mk2": (3, 5, (72, 72), "Stream Deck MK.2"),
            "xl": (4, 8, (96, 96), "Stream Deck XL"),
            "neo": (2, 4, (96, 96), "Stream Deck Neo"),
        }
        rows, cols, size, name = layouts.get(model, layouts["mk2"])
        self._serial = serial
        self._rows = rows
        self._cols = cols
        self._size = size
        self._name = name
        self._cb = None
        self.opened = False
        self.brightness = 75
        self.images: dict[int, bytes] = {}

    def open(self) -> None:
        self.opened = True

    def close(self) -> None:
        self.opened = False

    def reset(self) -> None:
        self.images.clear()

    def is_visual(self) -> bool:
        return True

    def deck_type(self) -> str:
        return self._name

    def get_serial_number(self) -> str:
        return self._serial

    def key_layout(self) -> tuple[int, int]:
        return (self._rows, self._cols)

    def key_image_format(self) -> dict:
        return {"size": self._size, "format": "JPEG", "flip": (False, False), "rotation": 0}

    def set_brightness(self, percent: int) -> None:
        self.brightness = max(0, min(100, int(percent)))

    def set_key_image(self, key: int, image_bytes: bytes | None) -> None:
        if image_bytes is None:
            self.images.pop(key, None)
        else:
            self.images[key] = bytes(image_bytes)

    def set_key_callback(self, cb) -> None:
        self._cb = cb

    def trigger_key(self, key: int, state: bool) -> None:
        if self._cb:
            self._cb(self, int(key), bool(state))


class TileRenderer:
    """Renders key specs into device-native image bytes with SVG->PNG caching."""

    def __init__(self, pil_image=None, pil_draw=None, pil_font=None, image_helper=None) -> None:
        self.Image = pil_image
        self.ImageDraw = pil_draw
        self.ImageFont = pil_font
        self.PILHelper = image_helper
        self._rsvg = shutil.which("rsvg-convert")
        self._font_cache: dict[int, object] = {}

    def _resolve_icon_file(self, icon_path: str) -> Path | None:
        if not icon_path:
            return None
        raw = icon_path.strip()
        if raw.startswith("file://"):
            raw = raw[7:]
        p = Path(raw)
        if not p.is_absolute():
            p = ROOT_DIR / raw
        if p.is_file():
            return p
        return None

    def _rasterize_icon(self, icon_file: Path, target_px: int, tint_rgb: tuple[int, int, int]) -> object | None:
        if self.Image is None:
            return None
        try:
            if icon_file.suffix.lower() == ".svg":
                if not self._rsvg:
                    return None
                stat = icon_file.stat()
                key = hashlib.sha1(f"{icon_file}:{stat.st_mtime_ns}:{target_px}".encode()).hexdigest()
                cached = _icon_cache_dir() / f"{key}.png"
                if not cached.is_file():
                    res = subprocess.run(
                        [self._rsvg, "-w", str(target_px), "-h", str(target_px), str(icon_file), "-o", str(cached)],
                        capture_output=True,
                        timeout=3,
                        check=False,
                    )
                    if res.returncode != 0 or not cached.is_file():
                        return None
                img = self.Image.open(cached).convert("RGBA")
            else:
                img = self.Image.open(icon_file).convert("RGBA")
                img.thumbnail((target_px, target_px))
        except Exception:
            return None

        # Tint monochrome SVG/PNG alpha mask to foreground/accent color for clean contrast
        if icon_file.suffix.lower() == ".svg":
            alpha = img.getchannel("A")
            tinted = self.Image.new("RGBA", img.size, tint_rgb + (255,))
            tinted.putalpha(alpha)
            return tinted
        return img

    def _load_font(self, size: int):
        if size in self._font_cache:
            return self._font_cache[size]
        font = None
        if self.ImageFont is not None:
            for candidate in (
                "/usr/share/fonts/TTF/DejaVuSans-Bold.ttf",
                "/usr/share/fonts/TTF/DejaVuSans.ttf",
                "/usr/share/fonts/noto/NotoSans-Bold.ttf",
                "/usr/share/fonts/Adwaita/AdwaitaSans-Regular.ttf",
            ):
                if os.path.isfile(candidate):
                    try:
                        font = self.ImageFont.truetype(candidate, size)
                        break
                    except Exception:
                        pass
            if font is None:
                font = self.ImageFont.load_default()
        self._font_cache[size] = font
        return font

    def render(self, deck, spec: dict) -> bytes:
        fmt = deck.key_image_format()
        w, h = fmt.get("size", (72, 72))
        if self.Image is None or self.ImageDraw is None:
            # Mock/headless fallback payload (deterministic bytes)
            return json.dumps(spec, sort_keys=True).encode("utf-8")

        bg = _hex_to_rgb(spec.get("bg", ""), (24, 27, 41))
        fg = _hex_to_rgb(spec.get("fg", ""), (243, 245, 255))
        accent = _hex_to_rgb(spec.get("accent", ""), (133, 82, 245))
        active = bool(spec.get("active", False))
        label = str(spec.get("label") or "").strip()
        badge = str(spec.get("badge") or "").strip()
        icon_file = self._resolve_icon_file(str(spec.get("iconPath") or ""))

        canvas = self.Image.new("RGB", (w, h), bg)
        draw = self.ImageDraw.Draw(canvas)

        # Top accent bar or active frame
        bar_h = max(3, h // 18)
        if active:
            draw.rectangle([0, 0, w - 1, h - 1], outline=accent, width=max(2, w // 32))
            draw.rectangle([0, 0, w - 1, bar_h], fill=accent)
        elif spec.get("actionType", "none") != "none":
            draw.rectangle([0, 0, w - 1, bar_h - 1], fill=accent)

        # Badge top-right
        if badge:
            bfont = self._load_font(max(9, h // 8))
            try:
                bbox = draw.textbbox((0, 0), badge, font=bfont)
                bw, bh = bbox[2] - bbox[0], bbox[3] - bbox[1]
            except Exception:
                bw, bh = len(badge) * 6, 10
            pad_x, pad_y = 4, 2
            bx1 = w - 4
            bx0 = max(4, bx1 - bw - pad_x * 2)
            by0 = bar_h + 2
            by1 = by0 + bh + pad_y * 2
            draw.rounded_rectangle([bx0, by0, bx1, by1], radius=3, fill=accent)
            draw.text((bx0 + pad_x, by0 + pad_y - 1), badge, fill=(255, 255, 255), font=bfont)

        # Icon centered in upper area
        icon_px = int(min(w, h) * (0.42 if label else 0.56))
        if icon_file is not None:
            icon_img = self._rasterize_icon(icon_file, icon_px, fg)
            if icon_img is not None:
                ix = (w - icon_img.width) // 2
                iy = (h - icon_img.height) // 2 - (h // 9 if label else 0)
                canvas.paste(icon_img, (ix, max(bar_h + 2, iy)), icon_img)

        # Label bottom-centered (1-2 short lines)
        if label:
            lfont = self._load_font(max(10, h // 7))
            text = label[:14]
            try:
                bbox = draw.textbbox((0, 0), text, font=lfont)
                tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
            except Exception:
                tw, th = len(text) * 6, 11
            tx = max(2, (w - tw) // 2)
            ty = h - th - max(4, h // 14)
            draw.text((tx, ty), text, fill=fg, font=lfont)

        if self.PILHelper is not None:
            try:
                return self.PILHelper.to_native_format(deck, canvas)
            except Exception:
                pass
        buf = io.BytesIO()
        canvas.save(buf, format="JPEG", quality=90)
        return buf.getvalue()


class StreamDeckWorker:
    def __init__(self, mock_mode: bool = False, mock_model: str = "mk2") -> None:
        self.mock_mode = mock_mode
        self.mock_model = mock_model
        self.running = True
        self.decks: dict[str, object] = {}
        self.deck_meta: dict[str, dict] = {}
        self.key_hashes: dict[tuple[str, int], str] = {}
        self.missing_deps: list[str] = []
        self.udev_warning = False
        self.last_error = ""
        self._device_manager_cls = None
        self.renderer = TileRenderer()
        self._init_backends()

    def _init_backends(self) -> None:
        if self.mock_mode:
            return
        pil_image = pil_draw = pil_font = pil_helper = None
        try:
            from PIL import Image, ImageDraw, ImageFont  # type: ignore
            pil_image, pil_draw, pil_font = Image, ImageDraw, ImageFont
        except Exception:
            self.missing_deps.append("Pillow")
        try:
            from StreamDeck.DeviceManager import DeviceManager  # type: ignore
            from StreamDeck.ImageHelpers import PILHelper  # type: ignore
            self._device_manager_cls = DeviceManager
            pil_helper = PILHelper
        except Exception as exc:
            err = str(exc).lower()
            if "hidapi" in err or "libhidapi" in err:
                self.missing_deps.append("hidapi")
            else:
                self.missing_deps.append("python-elgato-streamdeck")
        self.renderer = TileRenderer(pil_image, pil_draw, pil_font, pil_helper)

    def _emit_status(self) -> None:
        safe_emit({
            "type": "status",
            "available": self.mock_mode or len(self.missing_deps) == 0,
            "mock": self.mock_mode,
            "missing": list(self.missing_deps),
            "udevWarning": self.udev_warning,
            "error": self.last_error,
            "pythonExecutable": sys.executable,
            "venvPath": str(_default_venv_python().parent.parent),
            "rsvgAvailable": bool(shutil.which("rsvg-convert")),
        })

    def _emit_devices(self) -> None:
        safe_emit({
            "type": "devices",
            "devices": list(self.deck_meta.values()),
        })

    def _on_key_change(self, deck, key: int, state: bool) -> None:
        try:
            serial = deck.get_serial_number()
        except Exception:
            return
        safe_emit({
            "type": "key_event",
            "serial": serial,
            "key": int(key),
            "pressed": bool(state),
        })

    def _close_all(self) -> None:
        for deck in list(self.decks.values()):
            try:
                deck.reset()
                deck.close()
            except Exception:
                pass
        self.decks.clear()
        self.deck_meta.clear()
        self.key_hashes.clear()

    def scan(self) -> None:
        self.udev_warning = False
        self.last_error = ""
        if self.mock_mode:
            if not self.decks:
                deck = MockDeck(model=self.mock_model)
                deck.open()
                deck.set_key_callback(self._on_key_change)
                rows, cols = deck.key_layout()
                w, _h = deck.key_image_format().get("size", (72, 72))
                serial = deck.get_serial_number()
                self.decks[serial] = deck
                self.deck_meta[serial] = {
                    "serial": serial,
                    "model": self.mock_model,
                    "name": deck.deck_type(),
                    "cols": cols,
                    "rows": rows,
                    "keys": cols * rows,
                    "keySize": w,
                    "supported": True,
                    "connected": True,
                    "virtual": False,
                    "mock": True,
                }
            self._emit_status()
            self._emit_devices()
            return

        if self.missing_deps or self._device_manager_cls is None:
            self._emit_status()
            self._emit_devices()
            return

        try:
            found = self._device_manager_cls().enumerate()
        except Exception as exc:
            msg = str(exc)
            self.last_error = msg
            if "hidapi" in msg.lower():
                if "hidapi" not in self.missing_deps:
                    self.missing_deps.append("hidapi")
            self._emit_status()
            self._emit_devices()
            return

        # Close previously opened devices before re-opening cleanly
        self._close_all()
        for deck in found:
            try:
                deck.open()
            except Exception as exc:
                msg = str(exc)
                self.last_error = msg
                low = msg.lower()
                if "permission" in low or "eacces" in low or "open" in low or "hid" in low:
                    self.udev_warning = True
                continue
            try:
                serial = str(deck.get_serial_number() or "").strip() or f"elgato-{len(self.decks) + 1}"
                dtype = str(deck.deck_type() or "Stream Deck")
                rows, cols = deck.key_layout() if hasattr(deck, "key_layout") else (0, 0)
                model_id, supported = _map_model_id(dtype, cols, rows)
                visual = bool(deck.is_visual()) if hasattr(deck, "is_visual") else False
                fmt = deck.key_image_format() if visual else {"size": (0, 0)}
                key_size = int(fmt.get("size", (72, 72))[0]) if visual else 0
                if supported and visual:
                    deck.reset()
                    deck.set_key_callback(self._on_key_change)
                    self.decks[serial] = deck
                else:
                    deck.close()
                self.deck_meta[serial] = {
                    "serial": serial,
                    "model": model_id,
                    "name": dtype,
                    "cols": int(cols),
                    "rows": int(rows),
                    "keys": int(cols * rows),
                    "keySize": key_size,
                    "supported": bool(supported and visual),
                    "connected": True,
                    "virtual": False,
                }
            except Exception as exc:
                self.last_error = str(exc)
                try:
                    deck.close()
                except Exception:
                    pass

        self._emit_status()
        self._emit_devices()

    def _apply_key(self, serial: str, key: int, spec: dict) -> None:
        deck = self.decks.get(serial)
        if deck is None:
            return
        meta = self.deck_meta.get(serial, {})
        if key < 0 or key >= int(meta.get("keys", 0)):
            return
        digest = hashlib.sha1(json.dumps(spec, sort_keys=True, ensure_ascii=False).encode("utf-8")).hexdigest()
        cache_key = (serial, key)
        if self.key_hashes.get(cache_key) == digest:
            return
        try:
            img_bytes = self.renderer.render(deck, spec)
            deck.set_key_image(key, img_bytes)
            self.key_hashes[cache_key] = digest
        except Exception as exc:
            self.last_error = str(exc)
            safe_emit({"type": "error", "serial": serial, "message": str(exc)})

    def handle_command(self, cmd: dict) -> None:
        ctype = str(cmd.get("type") or "").strip()
        if ctype == "rescan":
            self.scan()
        elif ctype == "set_brightness":
            serial = str(cmd.get("serial") or "")
            deck = self.decks.get(serial)
            if deck is not None:
                try:
                    deck.set_brightness(max(0, min(100, int(cmd.get("brightness", 75)))))
                except Exception as exc:
                    safe_emit({"type": "error", "serial": serial, "message": str(exc)})
        elif ctype == "set_key":
            serial = str(cmd.get("serial") or "")
            key = int(cmd.get("key", -1))
            spec = cmd.get("spec") if isinstance(cmd.get("spec"), dict) else cmd
            self._apply_key(serial, key, spec)
        elif ctype == "set_keys":
            serial = str(cmd.get("serial") or "")
            items = cmd.get("keys")
            if isinstance(items, list):
                for item in items:
                    if isinstance(item, dict) and "key" in item:
                        self._apply_key(serial, int(item["key"]), item.get("spec") or item)
        elif ctype == "clear":
            serial = str(cmd.get("serial") or "")
            deck = self.decks.get(serial)
            if deck is not None:
                try:
                    deck.reset()
                    for k in list(self.key_hashes.keys()):
                        if k[0] == serial:
                            self.key_hashes.pop(k, None)
                except Exception as exc:
                    safe_emit({"type": "error", "serial": serial, "message": str(exc)})
        elif ctype == "simulate_key" and self.mock_mode:
            serial = str(cmd.get("serial") or "")
            deck = self.decks.get(serial)
            if isinstance(deck, MockDeck):
                deck.trigger_key(int(cmd.get("key", 0)), bool(cmd.get("pressed", True)))
        elif ctype == "shutdown":
            self.running = False

    def run(self) -> int:
        self.scan()
        while self.running:
            line = sys.stdin.readline()
            if not line:
                break
            text = line.strip()
            if not text:
                continue
            try:
                cmd = json.loads(text)
            except ValueError:
                continue
            if isinstance(cmd, dict):
                self.handle_command(cmd)
        self._close_all()
        return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="EdgeDeck Stream Deck HID worker")
    parser.add_argument("--mock", action="store_true", help="Use deterministic in-memory MockStreamDeck")
    parser.add_argument("--mock-model", default="mk2", choices=("mini", "mk2", "xl", "neo"))
    args = parser.parse_args(argv)
    mock_mode = args.mock or os.environ.get("EDGE_STREAMDECK_MOCK") == "1"
    worker = StreamDeckWorker(mock_mode=mock_mode, mock_model=args.mock_model)

    def _stop(_signum, _frame):
        worker.running = False

    signal.signal(signal.SIGTERM, _stop)
    signal.signal(signal.SIGINT, _stop)
    return worker.run()


if __name__ == "__main__":
    raise SystemExit(main())
