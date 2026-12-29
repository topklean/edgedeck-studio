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

    // 4. Peaceful animated plasma layer (slow drifting soft radial orbs, ~20 FPS)
    Canvas {
        id: plasmaCanvas
        anchors.fill: parent
        visible: backdrop.effectiveMode === "plasma"
        property real phase: 0.0

        function paletteColors() {
            if (backdrop.plasmaPalette === "aurora") {
                return backdrop.isLightTheme
                    ? ["#c7d2fe", "#a5f3fc", "#bbf7d0", "#ddd6fe"]
                    : ["#312e81", "#0e7490", "#065f46", "#4c1d95"]
            }
            if (backdrop.plasmaPalette === "sunset") {
                return backdrop.isLightTheme
                    ? ["#fde68a", "#fecaca", "#ddd6fe", "#fed7aa"]
                    : ["#7c2d12", "#831843", "#4c1d95", "#9a3412"]
            }
            if (backdrop.plasmaPalette === "ocean") {
                return backdrop.isLightTheme
                    ? ["#bfdbfe", "#99f6e4", "#c7d2fe", "#bae6fd"]
                    : ["#0f172a", "#115e59", "#1e3a8a", "#164e63"]
            }
            // "theme": harmonizes with active EdgeDeck theme
            const c1 = backdrop.resolvedColor1
            const c2 = backdrop.accentCol
            const c3 = backdrop.panelCol
            const mix = function(a, b, t) {
                return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1.0)
            }
            return [
                mix(c1, c2, 0.45),
                mix(c3, c2, 0.65),
                mix(c1, c3, 0.55),
                mix(c2, c1, 0.30)
            ]
        }

        function rgbaStr(col, alpha) {
            const c = Qt.color(col)
            return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + alpha + ")"
        }

        onPaint: {
            const ctx = getContext("2d")
            const w = width
            const h = height
            if (w <= 0 || h <= 0) return
            ctx.clearRect(0, 0, w, h)
            const cols = paletteColors()
            ctx.fillStyle = backdrop.isLightTheme ? "#eef2f8" : "#090d16"
            ctx.fillRect(0, 0, w, h)

            const t = phase
            const orbs = [
                { x: w * (0.28 + 0.18 * Math.sin(t * 0.43)), y: h * (0.34 + 0.20 * Math.cos(t * 0.31)), r: Math.max(w, h) * 0.62, c: cols[0], a: 0.72 },
                { x: w * (0.74 + 0.16 * Math.cos(t * 0.37 + 1.4)), y: h * (0.62 + 0.18 * Math.sin(t * 0.29 + 0.8)), r: Math.max(w, h) * 0.58, c: cols[1], a: 0.68 },
                { x: w * (0.52 + 0.22 * Math.sin(t * 0.23 + 2.6)), y: h * (0.22 + 0.16 * Math.cos(t * 0.41 + 2.1)), r: Math.max(w, h) * 0.52, c: cols[2], a: 0.60 },
                { x: w * (0.36 + 0.19 * Math.cos(t * 0.27 + 4.1)), y: h * (0.76 + 0.14 * Math.sin(t * 0.35 + 3.2)), r: Math.max(w, h) * 0.48, c: cols[3], a: 0.56 }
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
            function onThemeChanged() { if (plasmaCanvas.visible) plasmaCanvas.requestPaint() }
            function onColor1Changed() { if (plasmaCanvas.visible) plasmaCanvas.requestPaint() }
        }
    }

    Timer {
        id: plasmaTimer
        interval: 50
        repeat: true
        running: plasmaCanvas.visible && backdrop.active && !backdrop.preview
        onTriggered: {
            plasmaCanvas.phase += 0.032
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
