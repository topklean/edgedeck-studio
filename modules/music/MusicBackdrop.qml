import QtQuick
import QtQuick.Effects
import "../../widgets/MusicPlayer.js" as MusicLogic

// Full-bleed multi-mode backdrop for the music player:
// cover_blur (zoomed & GPU-blurred album art with crossfade), solid, gradient,
// personal image, or peaceful animated plasma, plus an adaptive readability scrim.
Item {
    id: backdrop
    required property var theme
    property string coverUrl: ""
    property string mode: "cover_blur"
    property string fallbackMode: "plasma"
    property int blurPercent: 72
    property int dimPercent: 42
    property string color1: ""
    property string color2: ""
    property string imagePath: ""
    property string plasmaPalette: "theme"
    property string animStyle: "aurora_ribbons"
    property int reactivityPercent: 100
    property int speedPercent: 100
    property real liveLevel: 0.0
    property bool isPlaying: false
    property bool active: true
    property bool preview: false
    property bool libraryOpen: false

    clip: true

    readonly property color bgCol: Qt.color(theme && theme.bg ? theme.bg : "#0c1018")
    readonly property color panelCol: Qt.color(theme && theme.panel ? theme.panel : "#131926")
    readonly property color accentCol: Qt.color(theme && theme.accent ? theme.accent : "#7c6bff")
    readonly property bool isLightTheme: (0.299 * bgCol.r + 0.587 * bgCol.g + 0.114 * bgCol.b) > 0.58
    readonly property bool hasCover: coverUrl.length > 0
    readonly property string resolvedImageUrl: {
        const p = (imagePath || "").trim()
        if (!p) return ""
        if (p.startsWith("file://") || p.startsWith("qrc:/")) return p
        return "file://" + p
    }
    readonly property bool hasImage: resolvedImageUrl.length > 0
    readonly property string effectiveMode: MusicLogic.resolveEffectiveBackdrop(mode, fallbackMode, hasCover, hasImage)
    readonly property color resolvedColor1: color1.length === 7 ? Qt.color(color1) : bgCol
    readonly property color resolvedColor2: color2.length === 7
        ? Qt.color(color2)
        : (isLightTheme
            ? Qt.rgba(accentCol.r * 0.22 + 0.78, accentCol.g * 0.22 + 0.78, accentCol.b * 0.22 + 0.78, 1.0)
            : Qt.rgba(accentCol.r * 0.38, accentCol.g * 0.38, accentCol.b * 0.38, 1.0))

    // Dual-slot cover crossfade state
    property string _slotAUrl: ""
    property string _slotBUrl: ""
    property bool _useSlotA: true

    onCoverUrlChanged: {
        const nextUrl = coverUrl || ""
        if (!nextUrl) return
        if (_useSlotA) {
            if (_slotAUrl === nextUrl) return
            _slotBUrl = nextUrl
            _useSlotA = false
        } else {
            if (_slotBUrl === nextUrl) return
            _slotAUrl = nextUrl
            _useSlotA = true
        }
    }
    Component.onCompleted: {
        if (coverUrl) {
            _slotAUrl = coverUrl
            _useSlotA = true
        }
    }

    // 1. Base solid fill (always present beneath other layers)
    Rectangle {
        anchors.fill: parent
        color: backdrop.effectiveMode === "solid" ? backdrop.resolvedColor1 : backdrop.bgCol
    }

    // 2. Gradient layer
    Rectangle {
        anchors.fill: parent
        visible: backdrop.effectiveMode === "gradient"
        gradient: Gradient {
            GradientStop { position: 0.0; color: backdrop.resolvedColor1 }
            GradientStop { position: 1.0; color: backdrop.resolvedColor2 }
        }
    }

    // 3. Personal image layer
    Image {
        id: customBgImage
        anchors.fill: parent
        visible: backdrop.effectiveMode === "image" && status === Image.Ready
        source: backdrop.effectiveMode === "image" ? backdrop.resolvedImageUrl : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        smooth: true
    }

    // 4. Dynamic audio-reactive animated backdrop layer (5 styles: aurora_ribbons, audio_nebula, pulse_rings, starfield_bokeh, plasma)
    Canvas {
        id: plasmaCanvas
        anchors.fill: parent
        visible: backdrop.effectiveMode === "plasma"
        property real phase: 0.0

        function paletteColors() {
            if (backdrop.plasmaPalette === "aurora") {
                return backdrop.isLightTheme
                    ? ["#818cf8", "#22d3ee", "#34d399", "#c084fc"]
                    : ["#4f46e5", "#06b6d4", "#10b981", "#9333ea"]
            }
            if (backdrop.plasmaPalette === "sunset") {
                return backdrop.isLightTheme
                    ? ["#fbbf24", "#fb7185", "#a78bfa", "#fb923c"]
                    : ["#ea580c", "#e11d48", "#7c3aed", "#f59e0b"]
            }
            if (backdrop.plasmaPalette === "ocean") {
                return backdrop.isLightTheme
                    ? ["#60a5fa", "#2dd4bf", "#818cf8", "#38bdf8"]
                    : ["#2563eb", "#0d9488", "#4338ca", "#0284c7"]
            }
            // "theme": harmonizes with active EdgeDeck theme
            const c1 = backdrop.resolvedColor1
            const c2 = backdrop.accentCol
            const c3 = backdrop.panelCol
            const mix = function(a, b, t) {
                return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1.0)
            }
            return [
                mix(c1, c2, 0.58),
                c2,
                mix(c3, c2, 0.78),
                mix(c2, c1, 0.35)
            ]
        }

        function rgbaStr(col, alpha) {
            const c = Qt.color(col)
            return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + Math.max(0, Math.min(1, alpha)) + ")"
        }

        onPaint: {
            const ctx = getContext("2d")
            const w = width
            const h = height
            if (w <= 0 || h <= 0) return
            ctx.clearRect(0, 0, w, h)
            const cols = paletteColors()
            ctx.fillStyle = backdrop.isLightTheme ? "#eef2f8" : "#070b14"
            ctx.fillRect(0, 0, w, h)

            const t = phase
            const react = Math.max(0.0, Math.min(2.0, backdrop.reactivityPercent / 100.0))
            const energy = backdrop.isPlaying
                ? Math.max(0.06, Math.min(1.65, 0.12 + backdrop.liveLevel * react))
                : 0.12
            const style = backdrop.animStyle || "aurora_ribbons"

            if (style === "aurora_ribbons") {
                // Flowing luminous aurora ribbons across the screen, reactive to music energy
                const steps = 28
                for (let b = 0; b < 4; b++) {
                    const baseY = h * (0.24 + b * 0.18)
                    const amp = h * (0.09 + 0.08 * energy) * (1.0 + b * 0.12)
                    const thick = h * (0.14 + 0.06 * energy)
                    ctx.beginPath()
                    for (let i = 0; i <= steps; i++) {
                        const u = i / steps
                        const x = u * w
                        const y = baseY
                            + Math.sin(u * 4.2 + t * (0.75 + b * 0.18) + b * 1.6) * amp
                            + Math.cos(u * 7.5 - t * (0.52 + b * 0.11) + b) * (amp * 0.42)
                        if (i === 0) ctx.moveTo(x, y - thick * 0.5)
                        else ctx.lineTo(x, y - thick * 0.5)
                    }
                    for (let i = steps; i >= 0; i--) {
                        const u = i / steps
                        const x = u * w
                        const y = baseY
                            + Math.sin(u * 4.2 + t * (0.75 + b * 0.18) + b * 1.6) * amp
                            + Math.cos(u * 7.5 - t * (0.52 + b * 0.11) + b) * (amp * 0.42)
                        ctx.lineTo(x, y + thick * 0.65)
                    }
                    ctx.closePath()
                    const g = ctx.createLinearGradient(0, baseY - amp - thick, w, baseY + amp + thick)
                    g.addColorStop(0.0, rgbaStr(cols[b % 4], 0.06))
                    g.addColorStop(0.35, rgbaStr(cols[b % 4], 0.34 + energy * 0.24))
                    g.addColorStop(0.68, rgbaStr(cols[(b + 1) % 4], 0.28 + energy * 0.20))
                    g.addColorStop(1.0, rgbaStr(cols[(b + 2) % 4], 0.05))
                    ctx.fillStyle = g
                    ctx.fill()
                }
                return
            }

            if (style === "audio_nebula") {
                // Vibrant pulsing nebula clouds + drifting luminous sparks
                const pulse = 1.0 + energy * 0.32
                const clouds = [
                    { x: w * (0.24 + 0.22 * Math.sin(t * 0.85)), y: h * (0.36 + 0.24 * Math.cos(t * 0.62)), r: Math.max(w, h) * 0.46 * pulse, c: cols[0], a: 0.58 + energy * 0.22 },
                    { x: w * (0.76 + 0.20 * Math.cos(t * 0.78 + 1.2)), y: h * (0.58 + 0.22 * Math.sin(t * 0.68 + 0.7)), r: Math.max(w, h) * 0.44 * pulse, c: cols[1], a: 0.54 + energy * 0.22 },
                    { x: w * (0.50 + 0.26 * Math.sin(t * 0.54 + 2.5)), y: h * (0.24 + 0.20 * Math.cos(t * 0.74 + 2.0)), r: Math.max(w, h) * 0.40 * pulse, c: cols[2], a: 0.48 + energy * 0.20 },
                    { x: w * (0.42 + 0.24 * Math.cos(t * 0.64 + 3.8)), y: h * (0.78 + 0.18 * Math.sin(t * 0.70 + 3.1)), r: Math.max(w, h) * 0.38 * pulse, c: cols[3], a: 0.45 + energy * 0.20 }
                ]
                for (let i = 0; i < clouds.length; i++) {
                    const o = clouds[i]
                    const grad = ctx.createRadialGradient(o.x, o.y, 0, o.x, o.y, o.r)
                    grad.addColorStop(0.0, rgbaStr(o.c, o.a))
                    grad.addColorStop(0.50, rgbaStr(o.c, o.a * 0.30))
                    grad.addColorStop(1.0, rgbaStr(o.c, 0.0))
                    ctx.fillStyle = grad
                    ctx.fillRect(0, 0, w, h)
                }
                // Drifting bright sparks
                for (let s = 0; s < 26; s++) {
                    const sx = ((s * 0.173 + t * (0.032 + (s % 5) * 0.008)) % 1.0) * w
                    const sy = ((Math.sin(s * 2.7 + t * 0.45) * 0.5 + 0.5) * 0.88 + 0.06) * h
                    const sr = (1.3 + (s % 3) * 0.9) * (0.85 + energy * 0.55)
                    const sa = (0.35 + 0.45 * (0.5 + 0.5 * Math.sin(t * 2.6 + s * 1.9))) * (0.65 + energy * 0.35)
                    ctx.beginPath()
                    ctx.arc(sx, sy, sr, 0, Math.PI * 2)
                    ctx.fillStyle = rgbaStr(cols[s % 4], sa)
                    ctx.fill()
                }
                return
            }

            if (style === "pulse_rings") {
                // Hi-fi sonar concentric rings radiating smoothly from the cover art center
                const cx = w * 0.24
                const cy = h * 0.50
                const maxR = Math.hypot(w - cx, Math.max(cy, h - cy)) * 1.08
                // Soft ambient core glow behind the cover
                const coreGrad = ctx.createRadialGradient(cx, cy, 0, cx, cy, maxR * 0.55)
                coreGrad.addColorStop(0.0, rgbaStr(cols[1], 0.30 + energy * 0.24))
                coreGrad.addColorStop(0.55, rgbaStr(cols[0], 0.14 + energy * 0.10))
                coreGrad.addColorStop(1.0, rgbaStr(cols[0], 0.0))
                ctx.fillStyle = coreGrad
                ctx.fillRect(0, 0, w, h)

                const ringCount = 6
                for (let r = 0; r < ringCount; r++) {
                    const frac = ((t * 0.22 + r / ringCount) % 1.0)
                    const rad = 24 + frac * maxR
                    const fade = Math.sin(frac * Math.PI)
                    const lw = (1.4 + (1.0 - frac) * 2.2) * (0.85 + energy * 0.65)
                    ctx.beginPath()
                    ctx.arc(cx, cy, rad, 0, Math.PI * 2)
                    ctx.strokeStyle = rgbaStr(cols[r % 4], fade * (0.34 + energy * 0.36))
                    ctx.lineWidth = lw
                    ctx.stroke()
                }
                return
            }

            if (style === "starfield_bokeh") {
                // Parallax glowing bokeh circles + twinkling drifting particles
                const bgGrad = ctx.createLinearGradient(0, 0, w, h)
                bgGrad.addColorStop(0.0, rgbaStr(cols[0], 0.28))
                bgGrad.addColorStop(1.0, rgbaStr(cols[2], 0.22))
                ctx.fillStyle = bgGrad
                ctx.fillRect(0, 0, w, h)

                for (let b = 0; b < 14; b++) {
                    const speed = 0.018 + (b % 4) * 0.010
                    const bx = (((b * 0.237 + t * speed) % 1.2) - 0.1) * w
                    const by = ((0.12 + ((b * 0.319) % 0.76)) + 0.05 * Math.sin(t * 0.8 + b * 1.3)) * h
                    const br = (22 + (b % 5) * 18) * (0.90 + energy * 0.30)
                    const twinkle = 0.55 + 0.45 * Math.sin(t * (1.2 + (b % 3) * 0.5) + b * 2.1)
                    const g = ctx.createRadialGradient(bx, by, 0, bx, by, br)
                    g.addColorStop(0.0, rgbaStr(cols[b % 4], (0.32 + energy * 0.22) * twinkle))
                    g.addColorStop(0.65, rgbaStr(cols[b % 4], (0.14 + energy * 0.08) * twinkle))
                    g.addColorStop(1.0, rgbaStr(cols[b % 4], 0.0))
                    ctx.fillStyle = g
                    ctx.beginPath()
                    ctx.arc(bx, by, br, 0, Math.PI * 2)
                    ctx.fill()
                }
                for (let p = 0; p < 24; p++) {
                    const px = (((p * 0.191 + t * (0.045 + (p % 3) * 0.016)) % 1.0)) * w
                    const py = ((p * 0.373 + 0.04 * Math.cos(t * 1.1 + p)) % 1.0) * h
                    const pr = 1.1 + (p % 3) * 0.7
                    const pa = (0.30 + 0.55 * (0.5 + 0.5 * Math.sin(t * 3.1 + p * 1.7))) * (0.6 + energy * 0.4)
                    ctx.beginPath()
                    ctx.arc(px, py, pr, 0, Math.PI * 2)
                    ctx.fillStyle = rgbaStr(cols[(p + 1) % 4], pa)
                    ctx.fill()
                }
                return
            }

            // Default fallback: "plasma" (calm drifting radial orbs)
            const orbs = [
                { x: w * (0.28 + 0.18 * Math.sin(t * 0.55)), y: h * (0.34 + 0.20 * Math.cos(t * 0.40)), r: Math.max(w, h) * 0.62, c: cols[0], a: 0.72 },
                { x: w * (0.74 + 0.16 * Math.cos(t * 0.48 + 1.4)), y: h * (0.62 + 0.18 * Math.sin(t * 0.38 + 0.8)), r: Math.max(w, h) * 0.58, c: cols[1], a: 0.68 },
                { x: w * (0.52 + 0.22 * Math.sin(t * 0.32 + 2.6)), y: h * (0.22 + 0.16 * Math.cos(t * 0.52 + 2.1)), r: Math.max(w, h) * 0.52, c: cols[2], a: 0.60 },
                { x: w * (0.36 + 0.19 * Math.cos(t * 0.36 + 4.1)), y: h * (0.76 + 0.14 * Math.sin(t * 0.45 + 3.2)), r: Math.max(w, h) * 0.48, c: cols[3], a: 0.56 }
            ]
            for (let i = 0; i < orbs.length; i++) {
                const o = orbs[i]
                const grad = ctx.createRadialGradient(o.x, o.y, 0, o.x, o.y, o.r)
                grad.addColorStop(0.0, rgbaStr(o.c, o.a))
                grad.addColorStop(0.55, rgbaStr(o.c, o.a * 0.32))
                grad.addColorStop(1.0, rgbaStr(o.c, 0.0))
                ctx.fillStyle = grad
                ctx.fillRect(0, 0, w, h)
            }
        }

        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: if (visible) requestPaint()
        onHeightChanged: if (visible) requestPaint()
        Connections {
            target: backdrop
            function onPlasmaPaletteChanged() { if (plasmaCanvas.visible) plasmaCanvas.requestPaint() }
            function onAnimStyleChanged() { if (plasmaCanvas.visible) plasmaCanvas.requestPaint() }
            function onReactivityPercentChanged() { if (plasmaCanvas.visible) plasmaCanvas.requestPaint() }
            function onThemeChanged() { if (plasmaCanvas.visible) plasmaCanvas.requestPaint() }
            function onColor1Changed() { if (plasmaCanvas.visible) plasmaCanvas.requestPaint() }
        }
    }

    Timer {
        id: plasmaTimer
        interval: 40
        repeat: true
        running: plasmaCanvas.visible && backdrop.active && !backdrop.preview
        onTriggered: {
            const react = Math.max(0.0, Math.min(2.0, backdrop.reactivityPercent / 100.0))
            const spd = Math.max(0.2, Math.min(3.0, backdrop.speedPercent / 100.0))
            const step = (backdrop.isPlaying ? (0.030 + backdrop.liveLevel * 0.034 * react) : 0.026) * spd
            plasmaCanvas.phase += step
            plasmaCanvas.requestPaint()
        }
    }

    // 5. Zoomed & GPU-blurred album art with smooth crossfade
    Item {
        id: coverBlurSource
        anchors.fill: parent
        visible: backdrop.effectiveMode === "cover_blur"
        layer.enabled: visible
        layer.smooth: true
        layer.effect: MultiEffect {
            blurEnabled: true
            blur: Math.max(0.0, Math.min(1.0, backdrop.blurPercent / 100.0))
            blurMax: 64
            saturation: 0.14
            autoPaddingEnabled: false
        }

        Image {
            id: coverSlotA
            anchors.centerIn: parent
            width: parent.width * 1.24
            height: parent.height * 1.24
            source: backdrop._slotAUrl
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(320, 320)
            asynchronous: true
            cache: true
            smooth: true
            opacity: backdrop._useSlotA ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 520; easing.type: Easing.InOutCubic } }
        }

        Image {
            id: coverSlotB
            anchors.centerIn: parent
            width: parent.width * 1.24
            height: parent.height * 1.24
            source: backdrop._slotBUrl
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(320, 320)
            asynchronous: true
            cache: true
            smooth: true
            opacity: backdrop._useSlotA ? 0.0 : 1.0
            Behavior on opacity { NumberAnimation { duration: 520; easing.type: Easing.InOutCubic } }
        }
    }

    // 6. Adaptive readability scrim (deepens gently when Library overlay is open)
    Rectangle {
        id: scrimRect
        anchors.fill: parent
        readonly property real baseDim: Math.max(0.0, Math.min(0.88, (backdrop.dimPercent / 100.0) + (backdrop.libraryOpen ? 0.28 : 0.0)))
        readonly property color scrimBase: backdrop.isLightTheme
            ? Qt.rgba(0.96, 0.97, 0.99, 1.0)
            : Qt.rgba(0.04, 0.05, 0.09, 1.0)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(scrimRect.scrimBase.r, scrimRect.scrimBase.g, scrimRect.scrimBase.b, Math.min(0.92, scrimRect.baseDim * 0.85)) }
            GradientStop { position: 0.55; color: Qt.rgba(scrimRect.scrimBase.r, scrimRect.scrimBase.g, scrimRect.scrimBase.b, Math.min(0.94, scrimRect.baseDim)) }
            GradientStop { position: 1.0; color: Qt.rgba(scrimRect.scrimBase.r, scrimRect.scrimBase.g, scrimRect.scrimBase.b, Math.min(0.96, scrimRect.baseDim + 0.16)) }
        }
    }
}
