import QtQuick

// Unified minimalist 24x24 vector icon renderer backed by Qt's cached SVG Image pipeline.
// Replaces per-instance 2D Canvas FBOs with shared cached SVG pixmaps (identical 1.85px stroke, round caps/joins).
Item {
    id: glyph
    required property string name
    required property color ink
    property real level: 1.0

    implicitWidth: 16
    implicitHeight: 16

    readonly property int _volTier: level <= 0.001 ? 0 : (level > 0.45 ? 2 : 1)
    readonly property string _strokeColor: Qt.color(ink).toString()

    function _svgBody(iconName, c, volTier) {
        if (iconName === "play") {
            return `<path d="M8.5 5.8 L18.5 12 L8.5 18.2 Z" fill="${c}" stroke="${c}" stroke-width="1.6"/>`
        } else if (iconName === "pause") {
            return `<path d="M9 6.5 V17.5 M15 6.5 V17.5" stroke-width="3.2"/>`
        } else if (iconName === "prev") {
            return `<path d="M6.5 6.5 V17.5"/><path d="M17.5 6.8 L10.2 12 L17.5 17.2 Z" fill="${c}" stroke="none"/>`
        } else if (iconName === "next") {
            return `<path d="M6.5 6.8 L13.8 12 L6.5 17.2 Z" fill="${c}" stroke="none"/><path d="M17.5 6.5 V17.5"/>`
        } else if (iconName === "shuffle") {
            return `<path d="M4 7.5 H8.5 L14.5 16.5 H19.5 M4 16.5 H8.5 L14.5 7.5 H19.5 M17 5 L19.8 7.5 L17 10 M17 14 L19.8 16.5 L17 19"/>`
        } else if (iconName === "repeat") {
            return `<path d="M16.5 4.5 L19.5 7.2 L16.5 10 M5 11 V9.2 Q5 7.2 7 7.2 H19.2 M7.5 19.5 L4.5 16.8 L7.5 14 M19 13 V14.8 Q19 16.8 17 16.8 H4.8"/>`
        } else if (iconName === "volume") {
            const spk = `<path d="M4.5 9.5 H8 L12.2 5.8 V18.2 L8 14.5 H4.5 Z"/>`
            if (volTier === 0) return spk + `<path d="M16 9.5 L20.5 14.5 M20.5 9.5 L16 14.5"/>`
            const wave1 = `<path d="M16 9.7 A3.6 3.6 0 0 1 16 14.3"/>`
            if (volTier === 1) return spk + wave1
            return spk + wave1 + `<path d="M18.3 7.8 A6.6 6.6 0 0 1 18.3 16.2"/>`
        } else if (iconName === "playlist") {
            return `<path d="M4.5 7 H19.5 M4.5 12 H19.5 M4.5 17 H13.5"/>`
        } else if (iconName === "plus") {
            return `<path d="M12 5.5 V18.5 M5.5 12 H18.5"/>`
        } else if (iconName === "addTracks") {
            return `<path d="M4.5 7 H15.5 M4.5 12 H12.5 M4.5 17 H10.5 M16.5 12.5 V19.5 M13 16 H20"/>`
        } else if (iconName === "trash") {
            return `<path d="M5.5 7 H18.5 M9.5 7 V5.2 Q9.5 4.5 10.2 4.5 H13.8 Q14.5 4.5 14.5 5.2 V7 M7.5 7 L8.2 18 Q8.3 19.2 9.5 19.2 H14.5 Q15.7 19.2 15.8 18 L16.5 7"/>`
        } else if (iconName === "refresh") {
            return `<path d="M5.9 8.5 A7 7 0 0 1 18.6 9.2 M18.6 5.5 V9.2 H14.9 M18.1 15.5 A7 7 0 0 1 5.4 14.8 M5.4 18.5 V14.8 H9.1"/>`
        } else if (iconName === "back") {
            return `<path d="M14.5 6.5 L9 12 L14.5 17.5"/>`
        } else if (iconName === "up") {
            return `<path d="M7 14.5 L12 9.5 L17 14.5"/>`
        } else if (iconName === "down") {
            return `<path d="M7 9.5 L12 14.5 L17 9.5"/>`
        } else if (iconName === "close") {
            return `<path d="M7.5 7.5 L16.5 16.5 M16.5 7.5 L7.5 16.5"/>`
        } else if (iconName === "check") {
            return `<path d="M5.5 12.5 L10 17 L18.5 7.5"/>`
        } else if (iconName === "eq") {
            return `<path d="M7 18 V11 M12 18 V6 M17 18 V9" stroke-width="2.4"/>`
        } else if (iconName === "grip") {
            return `<g fill="${c}" stroke="none"><circle cx="9" cy="6.5" r="1.35"/><circle cx="15" cy="6.5" r="1.35"/><circle cx="9" cy="12" r="1.35"/><circle cx="15" cy="12" r="1.35"/><circle cx="9" cy="17.5" r="1.35"/><circle cx="15" cy="17.5" r="1.35"/></g>`
        } else if (iconName === "heart" || iconName === "heartFilled") {
            const f = iconName === "heartFilled" ? c : "none"
            return `<path d="M12 19.2 C12 19.2 4.5 14.3 4.5 9.2 C4.5 6.4 6.7 4.8 9.0 4.8 C10.5 4.8 11.5 5.6 12 6.7 C12.5 5.6 13.5 4.8 15.0 4.8 C17.3 4.8 19.5 6.4 19.5 9.2 C19.5 14.3 12 19.2 12 19.2 Z" fill="${f}"/>`
        } else if (iconName === "edit") {
            return `<path d="M15.2 5.2 L18.8 8.8 L9.2 18.4 L5.2 19.2 L6.0 15.2 Z"/>`
        } else if (iconName === "lyrics") {
            return `<path d="M4.5 6.5 H14.5 M4.5 11.5 H12.5 M4.5 16.5 H10.5 M16.5 14.5 V7.5 L20 6.5 V13.5"/><circle cx="15" cy="16" r="2"/><circle cx="18.5" cy="15" r="2"/>`
        } else if (iconName === "mic") {
            return `<rect x="9" y="4" width="6" height="10" rx="3"/><path d="M6.5 11.5 A5.5 5.5 0 0 0 17.5 11.5 M12 17 V20 M9 20 H15"/>`
        } else if (iconName === "copy") {
            return `<rect x="9" y="8.5" width="10" height="11"/><path d="M6.5 15.5 H5 V4.5 H15 V6.2"/>`
        } else if (iconName === "sort") {
            return `<path d="M4.5 7 H19.5 M4.5 12 H15 M4.5 17 H10.5"/>`
        } else if (iconName === "queue") {
            return `<path d="M4.5 6.5 H18.5 M4.5 11.5 H14.5 M4.5 16.5 H11.5"/><path d="M15.5 13.5 L20 16.2 L15.5 18.9 Z" fill="${c}" stroke="none"/>`
        } else if (iconName === "clock") {
            return `<circle cx="12" cy="12" r="7.4"/><path d="M12 7.6 V12 L15.2 14"/>`
        } else if (iconName === "spark") {
            return `<path d="M12 4.5 L14.1 9.9 L19.5 12 L14.1 14.1 L12 19.5 L9.9 14.1 L4.5 12 L9.9 9.9 Z"/>`
        } else if (iconName === "hd") {
            return `<path d="M12 4.8 L19 12 L12 19.2 L5 12 Z"/><circle cx="12" cy="12" r="2.2" fill="${c}" stroke="none"/>`
        } else if (iconName === "more") {
            return `<g fill="${c}" stroke="none"><circle cx="6.5" cy="12" r="1.5"/><circle cx="12" cy="12" r="1.5"/><circle cx="17.5" cy="12" r="1.5"/></g>`
        } else if (iconName === "grid") {
            return `<rect x="5" y="5" width="5.5" height="5.5"/><rect x="13.5" y="5" width="5.5" height="5.5"/><rect x="5" y="13.5" width="5.5" height="5.5"/><rect x="13.5" y="13.5" width="5.5" height="5.5"/>`
        } else if (iconName === "artist") {
            return `<circle cx="12" cy="8.2" r="3.4"/><path d="M5.2 19.2 C5.6 15.2 8.4 13.4 12 13.4 C15.6 13.4 18.4 15.2 18.8 19.2"/>`
        } else if (iconName === "folder") {
            return `<path d="M4.5 7.2 H9.8 L11.6 9.2 H19.5 V17.8 H4.5 Z"/>`
        } else if (iconName === "eyeOff") {
            return `<path d="M4.5 12 Q12 5.8 19.5 12 Q12 18.2 4.5 12"/><circle cx="12" cy="12" r="2.5"/><path d="M5 5 L19 19"/>`
        } else if (iconName === "backdrop") {
            return `<path d="M12 3.5 L13.9 9.1 L19.5 11 L13.9 12.9 L12 18.5 L10.1 12.9 L4.5 11 L10.1 9.1 Z"/><path d="M18 16.5 L18.7 18.3 L20.5 19 L18.7 19.7 L18 21.5 L17.3 19.7 L15.5 19 L17.3 18.3 Z"/>`
        } else if (iconName === "library") {
            return `<path d="M5 6.5 V18.5"/><path d="M9.5 5.5 V18.5"/><path d="M14 7.5 L18.5 18.5"/><path d="M3.5 18.5 H20.5"/>`
        }
        return ""
    }

    Image {
        anchors.fill: parent
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        cache: true
        asynchronous: false
        sourceSize: Qt.size(Math.max(16, Math.round(glyph.width * 2)), Math.max(16, Math.round(glyph.height * 2)))
        source: {
            const body = glyph._svgBody(glyph.name, glyph._strokeColor, glyph._volTier)
            if (!body) return ""
            const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="${glyph._strokeColor}" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round">${body}</svg>`
            return "data:image/svg+xml;utf8," + encodeURIComponent(svg)
        }
    }
}
