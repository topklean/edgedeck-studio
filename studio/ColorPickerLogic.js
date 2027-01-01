.pragma library
// Pure HSV/RGB/Hex color conversions for StudioColorPickerPopup and StudioColorField.
// No Qt dependency: directly testable in Node.

function clamp(v, lo, hi) {
    if (!Number.isFinite(v)) return lo
    return Math.max(lo, Math.min(hi, v))
}

function normalizeHex(value) {
    if (typeof value !== "string") return ""
    let s = value.trim()
    if (!s) return ""
    if (!s.startsWith("#")) s = "#" + s
    if (/^#[0-9a-fA-F]{3}$/.test(s)) {
        return ("#" + s[1] + s[1] + s[2] + s[2] + s[3] + s[3]).toLowerCase()
    }
    return /^#[0-9a-fA-F]{6}$/.test(s) ? s.toLowerCase() : ""
}

function hexToRgb(hex) {
    const clean = normalizeHex(hex)
    if (!clean) return { r: 0, g: 0, b: 0 }
    return {
        r: parseInt(clean.slice(1, 3), 16),
        g: parseInt(clean.slice(3, 5), 16),
        b: parseInt(clean.slice(5, 7), 16)
    }
}

function rgbToHex(r, g, b) {
    const toByte = x => Math.round(clamp(x, 0, 255)).toString(16).padStart(2, "0")
    return "#" + toByte(r) + toByte(g) + toByte(b)
}

function hexToHsv(hex) {
    const rgb = hexToRgb(hex)
    const r = rgb.r / 255
    const g = rgb.g / 255
    const b = rgb.b / 255
    const max = Math.max(r, g, b)
    const min = Math.min(r, g, b)
    const d = max - min
    let h = 0
    if (d > 0) {
        if (max === r) h = 60 * (((g - b) / d) % 6)
        else if (max === g) h = 60 * (((b - r) / d) + 2)
        else h = 60 * (((r - g) / d) + 4)
    }
    if (h < 0) h += 360
    const s = max === 0 ? 0 : d / max
    const v = max
    return { h: h, s: s, v: v }
}

function hsvToHex(h, s, v) {
    const hue = ((Number.isFinite(h) ? h : 0) % 360 + 360) % 360
    const sat = clamp(s, 0, 1)
    const val = clamp(v, 0, 1)
    const c = val * sat
    const x = c * (1 - Math.abs(((hue / 60) % 2) - 1))
    const m = val - c
    let r = 0, g = 0, b = 0
    if (hue < 60) { r = c; g = x; b = 0 }
    else if (hue < 120) { r = x; g = c; b = 0 }
    else if (hue < 180) { r = 0; g = c; b = x }
    else if (hue < 240) { r = 0; g = x; b = c }
    else if (hue < 300) { r = x; g = 0; b = c }
    else { r = c; g = 0; b = x }
    return rgbToHex((r + m) * 255, (g + m) * 255, (b + m) * 255)
}
