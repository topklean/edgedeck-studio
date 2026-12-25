.pragma library

// Pure 3-zone color transition helpers for graphical monitoring styles
// (ring, gauge, bar, line, area): 0-70%, 70-90%, 90-100%.
var DEFAULT_WARN_COLOR = "#e5a34d"
var DEFAULT_CRITICAL_COLOR = "#ef7777"
var WARN_THRESHOLD = 0.70
var CRITICAL_THRESHOLD = 0.90
var TRANSITION_HALF = 0.04

function _clamp01(v) {
    if (!Number.isFinite(v)) return 0
    return Math.max(0, Math.min(1, v))
}

function _smoothstep(u) {
    const t = _clamp01(u)
    return t * t * (3 - 2 * t)
}

function parseHex(color, fallback) {
    const raw = typeof color === "string" ? color.trim() : (color !== null && color !== undefined ? String(color).trim() : "")
    let hex = ""
    if (/^#[0-9a-fA-F]{6}$/.test(raw)) hex = raw.slice(1)
    else if (/^#[0-9a-fA-F]{8}$/.test(raw)) hex = raw.slice(3)
    if (hex.length === 6) {
        return [
            parseInt(hex.slice(0, 2), 16),
            parseInt(hex.slice(2, 4), 16),
            parseInt(hex.slice(4, 6), 16)
        ]
    }
    if (fallback && fallback !== color) return parseHex(fallback)
    return [99, 230, 226]
}

function _toHex(rgb) {
    const h = n => Math.max(0, Math.min(255, Math.round(n))).toString(16).padStart(2, "0")
    return "#" + h(rgb[0]) + h(rgb[1]) + h(rgb[2])
}

function normalizeColor(color, fallback) {
    return _toHex(parseHex(color, fallback))
}

function blendHex(colorA, colorB, t) {
    const a = parseHex(colorA)
    const b = parseHex(colorB)
    const u = _clamp01(t)
    return _toHex([
        a[0] + (b[0] - a[0]) * u,
        a[1] + (b[1] - a[1]) * u,
        a[2] + (b[2] - a[2]) * u
    ])
}

// Smoothly interpolates across the three percentage zones:
// 0..70% (lowColor) -> smooth transition -> 70..90% (warnColor) -> smooth transition -> 90..100% (criticalColor).
function colorAt(fraction, lowColor, warnColor, criticalColor) {
    const f = _clamp01(fraction)
    const c1 = normalizeColor(lowColor, "#63e6e2")
    const c2 = normalizeColor(warnColor, DEFAULT_WARN_COLOR)
    const c3 = normalizeColor(criticalColor, DEFAULT_CRITICAL_COLOR)
    const wStart = WARN_THRESHOLD - TRANSITION_HALF
    const wEnd = WARN_THRESHOLD + TRANSITION_HALF
    const cStart = CRITICAL_THRESHOLD - TRANSITION_HALF
    const cEnd = CRITICAL_THRESHOLD + TRANSITION_HALF
    if (f <= wStart) return c1
    if (f < wEnd) return blendHex(c1, c2, _smoothstep((f - wStart) / (wEnd - wStart)))
    if (f <= cStart) return c2
    if (f < cEnd) return blendHex(c2, c3, _smoothstep((f - cStart) / (cEnd - cStart)))
    return c3
}

// Ordered CanvasGradient stops matching colorAt across 0.0..1.0.
function gradientStops(lowColor, warnColor, criticalColor) {
    const c1 = normalizeColor(lowColor, "#63e6e2")
    const c2 = normalizeColor(warnColor, DEFAULT_WARN_COLOR)
    const c3 = normalizeColor(criticalColor, DEFAULT_CRITICAL_COLOR)
    const wStart = WARN_THRESHOLD - TRANSITION_HALF
    const wEnd = WARN_THRESHOLD + TRANSITION_HALF
    const cStart = CRITICAL_THRESHOLD - TRANSITION_HALF
    const cEnd = CRITICAL_THRESHOLD + TRANSITION_HALF
    return [
        { offset: 0.0, color: c1 },
        { offset: wStart, color: c1 },
        { offset: WARN_THRESHOLD, color: blendHex(c1, c2, 0.5) },
        { offset: wEnd, color: c2 },
        { offset: cStart, color: c2 },
        { offset: CRITICAL_THRESHOLD, color: blendHex(c2, c3, 0.5) },
        { offset: cEnd, color: c3 },
        { offset: 1.0, color: c3 }
    ]
}
