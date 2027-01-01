#!/usr/bin/env python3
"""Generate crisp 440x200 PNG widget preview thumbnails on the generic EdgeDeck Original theme.

Uses stdlib Python + `rsvg-convert` (Cairo/Pango/HarfBuzz) so zero extra Python deps are needed.
Output directory: studio/previews/*.png
"""
from __future__ import annotations

import math
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "studio" / "previews"
W, H = 440, 200

# Generic EdgeDeck Original palette
BG = "#090e18"
PANEL = "#121c2c"
SURFACE = "#192437"
BORDER = "#33445e"
TEXT = "#e2edf9"
MUTED = "#8fa3be"
ACCENT = "#63e6e2"
SEC = "#b7a0ff"
GREEN = "#4ade80"
AMBER = "#fbbf24"
RED = "#f87171"
TWITCH = "#9146ff"


def wrap_svg(body: str) -> str:
    return f"""<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">
  <defs>
    <linearGradient id="bgGrad" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#0b111e"/>
      <stop offset="100%" stop-color="#080c15"/>
    </linearGradient>
    <linearGradient id="cyanArea" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="{ACCENT}" stop-opacity="0.45"/>
      <stop offset="100%" stop-color="{ACCENT}" stop-opacity="0.02"/>
    </linearGradient>
    <linearGradient id="secArea" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="{SEC}" stop-opacity="0.40"/>
      <stop offset="100%" stop-color="{SEC}" stop-opacity="0.02"/>
    </linearGradient>
    <linearGradient id="coverGrad" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#6366f1"/>
      <stop offset="50%" stop-color="#a855f7"/>
      <stop offset="100%" stop-color="#06b6d4"/>
    </linearGradient>
    <linearGradient id="thermalGrad" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0%" stop-color="#38bdf8"/>
      <stop offset="50%" stop-color="#fbbf24"/>
      <stop offset="100%" stop-color="#f97316"/>
    </linearGradient>
  </defs>
  <rect width="{W}" height="{H}" fill="url(#bgGrad)"/>
  {body}
</svg>"""


def card(x: int, y: int, w: int, h: int, fill: str = PANEL, stroke: str = BORDER, rx: int = 14, sw: float = 1.5) -> str:
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>'


def txt(x: float, y: float, s: str, size: int = 16, fill: str = TEXT, weight: str = "600", anchor: str = "start") -> str:
    esc = s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    return f'<text x="{x}" y="{y}" font-family="sans-serif" font-size="{size}" font-weight="{weight}" fill="{fill}" text-anchor="{anchor}">{esc}</text>'


def ring(cx: float, cy: float, r: float, pct: float, color: str = ACCENT, sw: float = 10) -> str:
    circ = 2 * math.pi * r
    dash = circ * max(0.0, min(1.0, pct))
    return (
        f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="{SURFACE}" stroke-width="{sw}"/>'
        f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="{color}" stroke-width="{sw}" '
        f'stroke-linecap="round" stroke-dasharray="{dash:.1f} {circ:.1f}" '
        f'transform="rotate(-90 {cx} {cy})"/>'
    )


def semi_gauge(cx: float, cy: float, r: float, pct: float, color: str = AMBER, sw: float = 12) -> str:
    circ = math.pi * r
    dash = circ * max(0.0, min(1.0, pct))
    x0, x1 = cx - r, cx + r
    d = f"M {x0} {cy} A {r} {r} 0 0 1 {x1} {cy}"
    return (
        f'<path d="{d}" fill="none" stroke="{SURFACE}" stroke-width="{sw}" stroke-linecap="round"/>'
        f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{sw}" stroke-linecap="round" '
        f'stroke-dasharray="{dash:.1f} {circ:.1f}"/>'
    )


def sparkline(x: int, y: int, w: int, h: int, vals: list[float], color: str = ACCENT, area_id: str | None = "cyanArea") -> str:
    pts = []
    n = len(vals) - 1
    for i, v in enumerate(vals):
        px = x + (w * i / n)
        py = y + h - (h * v)
        pts.append((px, py))
    line_d = "M " + " L ".join(f"{px:.1f} {py:.1f}" for px, py in pts)
    out = ""
    if area_id:
        area_d = line_d + f" L {x + w} {y + h} L {x} {y + h} Z"
        out += f'<path d="{area_d}" fill="url(#{area_id})"/>'
    out += f'<path d="{line_d}" fill="none" stroke="{color}" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>'
    return out


def prog_bar(x: int, y: int, w: int, h: int, pct: float, color: str = ACCENT) -> str:
    fw = max(6, int(w * max(0.0, min(1.0, pct))))
    r = h // 2
    return (
        f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{SURFACE}"/>'
        f'<rect x="{x}" y="{y}" width="{fw}" height="{h}" rx="{r}" fill="{color}"/>'
    )


def build_previews() -> dict[str, str]:
    p: dict[str, str] = {}

    # --- 7 Monitoring Sensors ---
    p["sensor_cpu"] = (
        card(34, 22, 372, 156)
        + txt(56, 52, "CPU", 15, MUTED, "700")
        + txt(56, 102, "42 %", 40, TEXT, "800")
        + txt(56, 130, "58 °C · 4.8 GHz", 14, ACCENT, "600")
        + sparkline(196, 48, 190, 106, [0.28, 0.34, 0.45, 0.39, 0.52, 0.48, 0.61, 0.44, 0.42], ACCENT, "cyanArea")
    )

    p["sensor_gpu"] = (
        card(34, 22, 372, 156)
        + ring(126, 100, 48, 0.68, SEC, 11)
        + txt(126, 106, "68%", 22, TEXT, "800", "middle")
        + txt(202, 66, "GPU", 14, MUTED, "700")
        + txt(202, 98, "RTX 4090", 20, TEXT, "700")
        + txt(202, 126, "64 °C · 210 W", 14, SEC, "600")
        + prog_bar(202, 142, 174, 8, 0.68, SEC)
    )

    p["sensor_ram"] = (
        card(34, 22, 372, 156)
        + txt(56, 54, "MÉMOIRE RAM", 14, MUTED, "700")
        + txt(384, 54, "56 %", 18, ACCENT, "800", "end")
        + txt(56, 104, "18.2 Gio", 34, TEXT, "800")
        + txt(210, 104, "/ 32 Gio", 18, MUTED, "600")
        + prog_bar(56, 130, 328, 14, 0.56, ACCENT)
    )

    p["sensor_storage"] = (
        card(34, 22, 372, 156)
        + txt(56, 54, "STOCKAGE / NVME", 14, MUTED, "700")
        + txt(384, 54, "64 %", 18, AMBER, "800", "end")
        + txt(56, 98, "640 Gio libres", 26, TEXT, "800")
        + prog_bar(56, 116, 328, 12, 0.64, AMBER)
        + txt(56, 154, "R 420 Mo/s   ·   W 185 Mo/s", 13, MUTED, "600")
    )

    p["sensor_network"] = (
        card(34, 22, 372, 156)
        + txt(56, 50, "RÉSEAU RX / TX", 14, MUTED, "700")
        + txt(274, 50, "↓ 124 Mo/s", 14, ACCENT, "700", "end")
        + txt(384, 50, "↑ 18 Mo/s", 14, SEC, "700", "end")
        + sparkline(56, 66, 328, 92, [0.22, 0.48, 0.64, 0.55, 0.78, 0.72, 0.85, 0.62, 0.70], ACCENT, "cyanArea")
        + sparkline(56, 96, 328, 62, [0.12, 0.18, 0.25, 0.20, 0.32, 0.28, 0.22, 0.30, 0.26], SEC, None)
    )

    p["sensor_hardware"] = (
        card(34, 22, 372, 156)
        + semi_gauge(148, 134, 56, 0.62, AMBER, 13)
        + txt(148, 128, "61 °C", 24, TEXT, "800", "middle")
        + txt(242, 70, "CAPTEURS", 13, MUTED, "700")
        + txt(242, 102, "1 420 RPM", 20, TEXT, "700")
        + txt(242, 130, "Pompe 2 600 RPM", 13, ACCENT, "600")
    )

    p["sensor_linux"] = (
        card(34, 22, 372, 156)
        + f'<circle cx="64" cy="54" r="6" fill="{GREEN}"/>'
        + txt(80, 59, "SYSTÈME LINUX · ACTIF", 13, GREEN, "700")
        + txt(56, 102, "4j 12h 18m", 30, TEXT, "800")
        + txt(56, 136, "Arch Linux · Kernel 6.12 · 284 proc.", 13, MUTED, "600")
    )

    # --- Monitoring Styles (for all 94 individual probes) ---
    p["style_ring"] = card(60, 22, 320, 156) + ring(146, 100, 48, 0.72, ACCENT, 11) + txt(146, 107, "72%", 22, TEXT, "800", "middle") + txt(220, 92, "MÉTRIQUE", 13, MUTED, "700") + txt(220, 120, "Temps réel", 17, TEXT, "700")
    p["style_bar"] = card(44, 26, 352, 148) + txt(68, 64, "UTILISATION", 14, MUTED, "700") + txt(372, 64, "68 %", 22, ACCENT, "800", "end") + prog_bar(68, 96, 304, 18, 0.68, ACCENT) + txt(68, 142, "Barre de progression", 13, MUTED, "600")
    bars_svg = "".join(
        f'<rect x="{64 + i * 38}" y="{148 - h}" width="24" height="{h}" rx="5" fill="{ACCENT if i % 2 == 0 else SEC}"/>'
        for i, h in enumerate([54, 82, 64, 96, 48, 76, 88, 58])
    )
    p["style_bars"] = card(40, 22, 360, 156) + txt(64, 46, "MULTI-CŒURS", 13, MUTED, "700") + bars_svg
    p["style_line"] = card(40, 22, 360, 156) + txt(62, 50, "COURBE", 13, MUTED, "700") + sparkline(62, 64, 316, 92, [0.3, 0.45, 0.4, 0.68, 0.55, 0.72, 0.60, 0.76], ACCENT, None)
    p["style_area"] = card(40, 22, 360, 156) + txt(62, 50, "AIRE", 13, MUTED, "700") + sparkline(62, 64, 316, 92, [0.25, 0.4, 0.62, 0.54, 0.75, 0.66, 0.82, 0.74], ACCENT, "cyanArea")
    p["style_gauge"] = card(60, 22, 320, 156) + semi_gauge(220, 134, 62, 0.66, AMBER, 14) + txt(220, 126, "66 °C", 26, TEXT, "800", "middle") + txt(220, 156, "JAUGE", 12, MUTED, "700", "middle")
    p["style_number"] = card(50, 26, 340, 148) + txt(76, 62, "VALEUR", 13, MUTED, "700") + txt(76, 124, "4.85 GHz", 38, TEXT, "800") + txt(76, 152, "Mesure numérique directe", 13, ACCENT, "600")
    p["style_table"] = (
        card(36, 20, 368, 160)
        + txt(56, 46, "TABLEAU", 12, MUTED, "700")
        + card(54, 58, 332, 28, SURFACE, "none", 6, 0) + txt(66, 77, "obs-studio", 13, TEXT, "600") + txt(372, 77, "18.4 %", 13, ACCENT, "700", "end")
        + card(54, 94, 332, 28, SURFACE, "none", 6, 0) + txt(66, 113, "firefox", 13, TEXT, "600") + txt(372, 113, "11.2 %", 13, SEC, "700", "end")
        + card(54, 130, 332, 28, SURFACE, "none", 6, 0) + txt(66, 149, "edgedeck-core", 13, TEXT, "600") + txt(372, 149, "0.6 %", 13, GREEN, "700", "end")
    )
    p["style_status"] = card(56, 34, 328, 132) + f'<circle cx="106" cy="100" r="16" fill="{GREEN}" opacity="0.22"/><circle cx="106" cy="100" r="8" fill="{GREEN}"/>' + txt(140, 96, "SAIN / ACTIF", 22, TEXT, "800") + txt(140, 122, "État vérifié en direct", 13, GREEN, "600")

    # --- Monitoring Overviews ---
    p["system"] = (
        card(20, 18, 126, 164) + ring(83, 86, 32, 0.42, ACCENT, 8) + txt(83, 91, "42%", 15, TEXT, "800", "middle") + txt(83, 144, "CPU · 58°", 12, MUTED, "700", "middle")
        + card(156, 18, 128, 164) + ring(220, 86, 32, 0.68, SEC, 8) + txt(220, 91, "68%", 15, TEXT, "800", "middle") + txt(220, 144, "GPU · 64°", 12, MUTED, "700", "middle")
        + card(294, 18, 126, 76) + txt(308, 44, "RAM 56%", 12, TEXT, "700") + prog_bar(308, 58, 98, 10, 0.56, ACCENT)
        + card(294, 104, 126, 78) + txt(308, 128, "NET", 11, MUTED, "700") + sparkline(308, 134, 98, 36, [0.2, 0.6, 0.4, 0.8, 0.65], ACCENT, "cyanArea")
    )
    p["monitor_temperatures"] = (
        card(34, 18, 372, 164)
        + txt(54, 44, "TEMPÉRATURES", 13, MUTED, "700")
        + txt(54, 76, "CPU Package", 13, TEXT, "600") + prog_bar(170, 66, 148, 10, 0.58, ACCENT) + txt(386, 76, "58 °C", 13, ACCENT, "700", "end")
        + txt(54, 108, "GPU Core", 13, TEXT, "600") + prog_bar(170, 98, 148, 10, 0.66, AMBER) + txt(386, 108, "66 °C", 13, AMBER, "700", "end")
        + txt(54, 140, "NVMe SSD", 13, TEXT, "600") + prog_bar(170, 130, 148, 10, 0.41, GREEN) + txt(386, 140, "41 °C", 13, GREEN, "700", "end")
        + txt(54, 168, "Liquide AIO", 13, TEXT, "600") + prog_bar(170, 158, 148, 10, 0.32, SEC) + txt(386, 168, "32 °C", 13, SEC, "700", "end")
    )
    p["monitor_network"] = p["sensor_network"]
    p["monitor_storage"] = (
        card(34, 18, 372, 164)
        + txt(54, 44, "STOCKAGE", 13, MUTED, "700")
        + txt(54, 82, "/ (NVMe 1 To)", 13, TEXT, "600") + prog_bar(170, 72, 150, 11, 0.62, ACCENT) + txt(386, 82, "62 %", 13, ACCENT, "700", "end")
        + txt(54, 118, "/home (2 To)", 13, TEXT, "600") + prog_bar(170, 108, 150, 11, 0.48, SEC) + txt(386, 118, "48 %", 13, SEC, "700", "end")
        + txt(54, 154, "Backup (4 To)", 13, TEXT, "600") + prog_bar(170, 144, 150, 11, 0.81, AMBER) + txt(386, 154, "81 %", 13, AMBER, "700", "end")
    )

    # --- Audio & Media ---
    faders = ""
    for i, (lbl, lvl, col) in enumerate([("Master", 0.78, ACCENT), ("Mic", 0.62, GREEN), ("Jeu", 0.50, SEC), ("Musique", 0.70, AMBER)]):
        fx = 48 + i * 90
        fh = int(92 * lvl)
        faders += (
            card(fx, 24, 74, 152, PANEL, BORDER, 10, 1.2)
            + f'<rect x="{fx + 26}" y="42" width="8" height="92" rx="4" fill="{SURFACE}"/>'
            + f'<rect x="{fx + 26}" y="{134 - fh}" width="8" height="{fh}" rx="4" fill="{col}"/>'
            + f'<rect x="{fx + 20}" y="{128 - fh}" width="20" height="10" rx="4" fill="{TEXT}"/>'
            + f'<rect x="{fx + 44}" y="{134 - int(fh * 0.85)}" width="5" height="{int(fh * 0.85)}" rx="2.5" fill="{GREEN}" opacity="0.8"/>'
            + txt(fx + 37, 160, lbl, 11, MUTED, "700", "middle")
        )
    p["audio"] = faders

    wf_bars = ""
    heights = [16, 28, 48, 72, 92, 64, 110, 88, 52, 96, 118, 84, 62, 102, 74, 44, 68, 86, 54, 32, 20]
    for i, h in enumerate(heights):
        bx = 44 + i * 17
        by = 100 - h // 2
        col = ACCENT if i % 3 != 0 else SEC
        wf_bars += f'<rect x="{bx}" y="{by}" width="10" height="{h}" rx="5" fill="{col}"/>'
    p["audio_waveform"] = card(24, 22, 392, 156) + wf_bars

    p["music_player"] = (
        card(24, 22, 392, 156)
        + '<rect x="44" y="40" width="116" height="116" rx="12" fill="url(#coverGrad)"/>'
        + txt(102, 106, "♫", 40, "#ffffff", "700", "middle")
        + txt(180, 68, "Midnight Synth", 20, TEXT, "800")
        + txt(180, 92, "EdgeDeck Radio · FLAC", 13, MUTED, "600")
        + prog_bar(180, 108, 212, 7, 0.58, ACCENT)
        + txt(232, 148, "⏮", 20, MUTED, "700", "middle")
        + f'<circle cx="286" cy="141" r="18" fill="{ACCENT}"/>'
        + txt(287, 148, "▶", 16, BG, "800", "middle")
        + txt(340, 148, "⏭", 20, MUTED, "700", "middle")
    )

    vid_cards = ""
    for i, col in enumerate(["#3b82f6", "#8b5cf6", "#06b6d4"]):
        vx = 30 + i * 132
        vid_cards += (
            card(vx, 30, 118, 140, PANEL, BORDER, 10, 1.2)
            + f'<rect x="{vx + 8}" y="38" width="102" height="74" rx="7" fill="{col}" opacity="0.35"/>'
            + f'<circle cx="{vx + 59}" cy="75" r="15" fill="{BG}" opacity="0.75"/>'
            + txt(vx + 61, 80, "▶", 13, TEXT, "700", "middle")
            + txt(vx + 12, 134, f"Clip 0{i+1}.mp4", 12, TEXT, "600")
            + txt(vx + 12, 154, "02:14 · 1080p", 10, MUTED, "600")
        )
    p["video"] = vid_cards

    p["media_controls"] = (
        card(34, 42, 372, 116)
        + txt(62, 78, "Lecture en cours", 15, TEXT, "700")
        + prog_bar(62, 92, 316, 6, 0.45, ACCENT)
        + txt(158, 134, "⏮", 22, TEXT, "700", "middle")
        + f'<circle cx="220" cy="126" r="18" fill="{ACCENT}"/>'
        + txt(221, 133, "⏯", 15, BG, "800", "middle")
        + txt(282, 134, "⏭", 22, TEXT, "700", "middle")
    )
    p["media_play"] = card(128, 22, 184, 156, PANEL, ACCENT, 16, 2) + '<rect x="142" y="34" width="156" height="132" rx="12" fill="url(#coverGrad)" opacity="0.35"/>' + f'<circle cx="220" cy="100" r="32" fill="{ACCENT}"/>' + txt(223, 111, "▶", 28, BG, "800", "middle")
    p["media_previous"] = card(128, 26, 184, 148) + txt(220, 114, "⏮", 44, TEXT, "700", "middle")
    p["media_next"] = card(128, 26, 184, 148) + txt(220, 114, "⏭", 44, TEXT, "700", "middle")
    p["media_info"] = card(34, 50, 372, 100) + '<rect x="52" y="68" width="64" height="64" rx="10" fill="url(#coverGrad)"/>' + txt(134, 94, "Bohemian Rhapsody", 18, TEXT, "800") + txt(134, 120, "Queen · Greatest Hits", 13, MUTED, "600")

    # --- Streaming & OBS ---
    p["favorites"] = (
        card(20, 18, 266, 164, "#0d1322", TWITCH, 12, 1.5)
        + f'<rect x="34" y="32" width="54" height="22" rx="6" fill="{RED}"/>'
        + txt(61, 47, "LIVE", 11, "#ffffff", "800", "middle")
        + txt(153, 112, "Twitch Live", 18, TEXT, "700", "middle")
        + card(296, 18, 124, 164)
        + f'<circle cx="316" cy="52" r="5" fill="{RED}"/>' + txt(328, 56, "StreamerA", 12, TEXT, "700")
        + f'<circle cx="316" cy="86" r="5" fill="{RED}"/>' + txt(328, 90, "StreamerB", 12, TEXT, "700")
        + f'<circle cx="316" cy="120" r="5" fill="{MUTED}"/>' + txt(328, 124, "StreamerC", 12, MUTED, "600")
    )
    p["twitch_favorites"] = (
        card(64, 18, 312, 164)
        + txt(84, 44, "FAVORIS TWITCH", 12, SEC, "700")
        + card(80, 56, 280, 32, SURFACE, "none", 8, 0) + f'<circle cx="98" cy="72" r="5" fill="{RED}"/>' + txt(112, 77, "Chaîne 1", 13, TEXT, "700") + txt(346, 77, "4.2k", 12, ACCENT, "700", "end")
        + card(80, 96, 280, 32, SURFACE, "none", 8, 0) + f'<circle cx="98" cy="112" r="5" fill="{RED}"/>' + txt(112, 117, "Chaîne 2", 13, TEXT, "700") + txt(346, 117, "890", 12, ACCENT, "700", "end")
        + card(80, 136, 280, 32, SURFACE, "none", 8, 0) + f'<circle cx="98" cy="152" r="5" fill="{MUTED}"/>' + txt(112, 157, "Hors ligne", 13, MUTED, "600")
    )
    p["twitch"] = (
        card(20, 18, 200, 164) + txt(38, 46, "STATISTIQUES", 12, SEC, "700") + txt(38, 92, "1 248", 30, TEXT, "800") + txt(38, 118, "Spectateurs", 12, MUTED, "600") + prog_bar(38, 140, 160, 10, 0.72, TWITCH)
        + card(230, 18, 190, 164) + txt(246, 46, "CHAT", 12, ACCENT, "700") + txt(246, 78, "Alex: GG !", 12, TEXT, "600") + txt(246, 106, "Lina: Super live", 12, SEC, "600") + txt(246, 134, "Mod: Bienvenue", 12, GREEN, "600")
    )
    p["chat"] = (
        card(44, 16, 352, 168)
        + card(58, 28, 324, 28, "#251c3d", TWITCH, 7, 1) + txt(70, 47, "Épinglé : Bienvenue sur le live !", 11, TEXT, "700")
        + txt(62, 82, "Alex :", 13, ACCENT, "700") + txt(106, 82, "Incroyable le setup !", 13, TEXT, "500")
        + txt(62, 110, "Lina :", 13, SEC, "700") + txt(104, 110, "Merci pour le raid !", 13, TEXT, "500")
        + txt(62, 138, "Kev :", 13, GREEN, "700") + txt(102, 138, "GG la game 🔥", 13, TEXT, "500")
        + txt(62, 166, "Nova :", 13, AMBER, "700") + txt(108, 166, "Salut tout le monde", 13, TEXT, "500")
    )
    p["stream_status"] = card(40, 36, 360, 128, PANEL, RED, 14, 1.5) + f'<rect x="64" y="60" width="84" height="28" rx="8" fill="{RED}"/>' + txt(106, 79, "EN DIRECT", 12, "#ffffff", "800", "middle") + txt(168, 80, "01:42:18", 22, TEXT, "800") + txt(64, 128, "6000 kbps · 60 fps · 0% perte", 14, MUTED, "600")
    p["stream_stat"] = card(56, 26, 328, 148) + txt(80, 62, "SPECTATEURS LIVE", 13, SEC, "700") + txt(80, 122, "1 248", 42, TEXT, "800") + txt(80, 150, "Pic : 1 490 · Moy. 1 120", 13, MUTED, "600")
    p["streamtitle"] = card(34, 44, 372, 112) + txt(56, 74, "TWITCH · TITRE DU LIVE", 12, SEC, "700") + txt(56, 108, "Découverte & Chill — Setup Linux", 18, TEXT, "800") + txt(56, 134, "Catégorie : Science & Tech", 13, ACCENT, "600")

    p["obs_scene"] = card(104, 24, 232, 152, "#162a3a", ACCENT, 16, 2.5) + f'<circle cx="132" cy="52" r="6" fill="{ACCENT}"/>' + txt(146, 57, "SCÈNE ACTIVE", 12, ACCENT, "700") + txt(220, 116, "Jeu Principal", 22, TEXT, "800", "middle")
    scene_cells = ""
    names = ["Intro", "Jeu", "Caméra", "Pause", "Fin", "Desktop"]
    for i, nm in enumerate(names):
        col_i, row_i = i % 3, i // 3
        sx, sy = 36 + col_i * 126, 30 + row_i * 74
        active = i == 1
        scene_cells += card(sx, sy, 114, 62, "#162a3a" if active else SURFACE, ACCENT if active else BORDER, 10, 2 if active else 1) + txt(sx + 57, sy + 37, nm, 14, ACCENT if active else TEXT, "700", "middle")
    p["obs_scene_grid"] = card(22, 18, 396, 164) + scene_cells
    p["obs_source"] = card(104, 24, 232, 152, PANEL, GREEN, 16, 2) + f'<circle cx="132" cy="54" r="6" fill="{GREEN}"/>' + txt(146, 59, "SOURCE OBS", 12, GREEN, "700") + txt(220, 114, "Webcam", 22, TEXT, "800", "middle") + txt(220, 142, "Visible", 13, MUTED, "600", "middle")
    p["obs_filter"] = card(104, 24, 232, 152, PANEL, SEC, 16, 2) + f'<circle cx="132" cy="54" r="6" fill="{SEC}"/>' + txt(146, 59, "FILTRE OBS", 12, SEC, "700") + txt(220, 114, "Flou / LUT", 22, TEXT, "800", "middle") + txt(220, 142, "Activé", 13, MUTED, "600", "middle")
    p["obs_broadcast"] = card(104, 24, 232, 152, PANEL, RED, 16, 2) + f'<circle cx="220" cy="84" r="24" fill="{RED}" opacity="0.22"/><circle cx="220" cy="84" r="12" fill="{RED}"/>' + txt(220, 138, "Direct / Capture", 17, TEXT, "800", "middle")
    p["obs_audio"] = card(104, 24, 232, 152, PANEL, ACCENT, 16, 2) + txt(220, 74, "MICRO OBS", 13, ACCENT, "700", "middle") + prog_bar(132, 96, 176, 14, 0.72, GREEN) + txt(220, 142, "Actif · -6 dB", 14, TEXT, "700", "middle")
    p["obs_tools"] = card(104, 24, 232, 152, PANEL, BORDER, 16, 2) + txt(220, 82, "OBS STUDIO", 13, MUTED, "700", "middle") + txt(220, 118, "Outils & Profils", 18, TEXT, "800", "middle")

    # --- Camera ---
    p["camera_control"] = (
        card(24, 18, 196, 164, "#0d1626", BORDER, 12, 1.5)
        + f'<circle cx="122" cy="84" r="26" fill="{SURFACE}" stroke="{ACCENT}" stroke-width="2"/>'
        + txt(122, 148, "Insta360 Link", 13, MUTED, "700", "middle")
        + card(234, 18, 182, 164)
        + card(304, 34, 42, 34, SURFACE, BORDER, 8, 1) + txt(325, 57, "▲", 14, TEXT, "700", "middle")
        + card(256, 74, 42, 34, SURFACE, BORDER, 8, 1) + txt(277, 97, "◀", 14, TEXT, "700", "middle")
        + card(304, 74, 42, 34, "#162a3a", ACCENT, 8, 1.5) + txt(325, 97, "●", 14, ACCENT, "700", "middle")
        + card(352, 74, 42, 34, SURFACE, BORDER, 8, 1) + txt(373, 97, "▶", 14, TEXT, "700", "middle")
        + card(304, 114, 42, 34, SURFACE, BORDER, 8, 1) + txt(325, 137, "▼", 14, TEXT, "700", "middle")
    )
    p["camera_image"] = (
        card(34, 20, 372, 160)
        + txt(56, 48, "IMAGE & FOCUS CAMÉRA", 13, ACCENT, "700")
        + txt(56, 82, "Exposition", 13, TEXT, "600") + prog_bar(164, 72, 214, 10, 0.55, ACCENT)
        + txt(56, 116, "Luminosité", 13, TEXT, "600") + prog_bar(164, 106, 214, 10, 0.68, SEC)
        + txt(56, 150, "Balance blancs", 13, TEXT, "600") + prog_bar(164, 140, 214, 10, 0.48, AMBER)
    )
    p["camera_action"] = card(104, 24, 232, 152, PANEL, ACCENT, 16, 2) + txt(220, 76, "CAMÉRA", 13, ACCENT, "700", "middle") + txt(220, 116, "Suivi IA / Preset", 19, TEXT, "800", "middle")

    # --- Utilities & Apps ---
    p["clock"] = card(48, 22, 344, 156) + txt(186, 122, "21:30", 58, TEXT, "800", "middle") + txt(294, 122, ":45", 28, ACCENT, "700", "start") + txt(220, 154, "HEURE LOCALE", 12, MUTED, "700", "middle")
    p["date"] = card(48, 28, 344, 144) + txt(220, 74, "VENDREDI", 14, ACCENT, "800", "middle") + txt(220, 122, "01 Janvier 2027", 28, TEXT, "800", "middle")
    p["weather"] = (
        card(34, 20, 372, 160)
        + f'<circle cx="94" cy="78" r="22" fill="{AMBER}"/>'
        + txt(138, 92, "21°", 42, TEXT, "800")
        + txt(216, 72, "Ensoleillé", 16, TEXT, "700")
        + txt(216, 94, "Min 14° · Max 23°", 12, MUTED, "600")
        + '<rect x="56" y="128" width="328" height="12" rx="6" fill="url(#thermalGrad)"/>'
        + txt(56, 162, "12h        15h        18h        21h        00h", 11, MUTED, "600")
    )
    p["text"] = card(44, 34, 352, 132) + txt(68, 72, "NOTE / MÉMO", 12, ACCENT, "700") + txt(68, 108, "Pense-bête & raccourcis", 20, TEXT, "700") + txt(68, 136, "Texte personnalisé sur le Deck", 13, MUTED, "500")
    p["group_frame"] = (
        f'<rect x="30" y="22" width="380" height="156" rx="16" fill="{PANEL}" fill-opacity="0.55" stroke="{ACCENT}" stroke-width="2" stroke-dasharray="8 6"/>'
        + txt(52, 50, "CADRE DE REGROUPEMENT", 13, ACCENT, "800")
        + card(52, 68, 158, 88, SURFACE, BORDER, 10, 1)
        + card(226, 68, 162, 88, SURFACE, BORDER, 10, 1)
    )
    p["image"] = (
        card(48, 20, 344, 160, "#101b2e", BORDER, 14, 1.5)
        + '<polygon points="62,164 166,78 258,164" fill="#2b4263"/>'
        + '<polygon points="184,164 278,94 378,164" fill="#3b5a82"/>'
        + f'<circle cx="316" cy="60" r="18" fill="{AMBER}"/>'
    )

    sd_keys = ""
    key_cols = [ACCENT, SEC, GREEN, AMBER, "#38bdf8", RED, "#f472b6", "#a3e635"]
    for i in range(8):
        cx_i, cy_i = i % 4, i // 4
        kx, ky = 48 + cx_i * 88, 30 + cy_i * 74
        sd_keys += card(kx, ky, 74, 62, SURFACE, key_cols[i], 10, 1.6) + f'<circle cx="{kx + 37}" cy="{ky + 31}" r="11" fill="{key_cols[i]}" opacity="0.85"/>'
    p["streamdeck_pad"] = card(28, 18, 384, 164, "#0d1320", BORDER, 16, 1.8) + sd_keys

    p["sys_command"] = card(88, 26, 264, 148, PANEL, ACCENT, 16, 2) + card(112, 54, 52, 52, "#162a3a", ACCENT, 12, 1.5) + txt(138, 88, ">_", 22, ACCENT, "800", "middle") + txt(180, 78, "Application", 18, TEXT, "800") + txt(180, 102, "Lancer / Script", 13, MUTED, "600")
    p["sys_open"] = card(88, 26, 264, 148, PANEL, AMBER, 16, 2) + txt(220, 84, "📂", 32, AMBER, "700", "middle") + txt(220, 134, "Ouvrir fichier / app", 16, TEXT, "700", "middle")
    p["sys_url"] = card(88, 26, 264, 148, PANEL, "#38bdf8", 16, 2) + txt(220, 86, "https://", 24, "#38bdf8", "800", "middle") + txt(220, 132, "Ouvrir un site web", 15, TEXT, "700", "middle")
    p["sys_hotkey"] = card(64, 34, 312, 132, PANEL, SEC, 16, 2) + card(90, 68, 70, 44, SURFACE, SEC, 9, 1.5) + txt(125, 96, "Ctrl", 16, TEXT, "800", "middle") + txt(176, 96, "+", 18, MUTED, "700", "middle") + card(192, 68, 74, 44, SURFACE, SEC, 9, 1.5) + txt(229, 96, "Shift", 16, TEXT, "800", "middle") + txt(282, 96, "+", 18, MUTED, "700", "middle") + card(298, 68, 52, 44, "#251c3d", SEC, 9, 1.5) + txt(324, 96, "M", 16, SEC, "800", "middle")
    p["sys_text"] = card(88, 26, 264, 148, PANEL, BORDER, 16, 2) + txt(220, 88, "AaBb", 30, ACCENT, "800", "middle") + txt(220, 134, "Saisie texte auto", 15, TEXT, "700", "middle")
    p["sd_action"] = card(88, 26, 264, 148, PANEL, SEC, 16, 2) + txt(220, 84, "ACTION", 14, SEC, "800", "middle") + txt(220, 118, "Raccourci Deck", 19, TEXT, "800", "middle")

    return p


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    previews = build_previews()
    for name, body in previews.items():
        svg = wrap_svg(body)
        out_png = OUT_DIR / f"{name}.png"
        proc = subprocess.run(
            ["rsvg-convert", "-w", str(W), "-h", str(H), "-o", str(out_png)],
            input=svg.encode("utf-8"),
            capture_output=True,
            check=False,
        )
        if proc.returncode != 0:
            print(f"ERROR rendering {name}: {proc.stderr.decode()}", file=sys.stderr)
            return 1
    total_kb = sum(f.stat().st_size for f in OUT_DIR.glob("*.png")) / 1024.0
    print(f"Generated {len(previews)} PNG previews in {OUT_DIR} ({total_kb:.1f} KiB total)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
