import QtQuick

// Minimalist cached SVG weather icon renderer (24x24 viewBox, 1.85px stroke, round caps/joins).
Item {
    id: glyph
    required property string name
    required property color ink

    implicitWidth: 24
    implicitHeight: 24

    readonly property string _strokeColor: Qt.color(ink).toString()

    function _svgBody(iconName, c) {
        if (iconName === "sun") {
            return `<circle cx="12" cy="12" r="4.2"/><path d="M12 2.8 V5.0 M12 19.0 V21.2 M2.8 12 H5.0 M19.0 12 H21.2 M5.5 5.5 L7.1 7.1 M16.9 16.9 L18.5 18.5 M18.5 5.5 L16.9 7.1 M7.1 16.9 L5.5 18.5"/>`
        } else if (iconName === "moon") {
            return `<path d="M19.2 14.5 A7.4 7.4 0 1 1 9.5 4.8 A5.8 5.8 0 0 0 19.2 14.5 Z"/>`
        } else if (iconName === "partlyCloudyDay") {
            return `<path d="M9.5 6.8 A3.2 3.2 0 1 1 13.8 10.2 M9.5 2.5 V4.0 M4.5 5.0 L5.6 6.1 M14.5 5.0 L13.4 6.1 M3.0 9.8 H4.5"/><path d="M7.5 18.8 H17.2 A3.6 3.6 0 0 0 17.6 11.7 A4.8 4.8 0 0 0 8.3 10.8 A3.2 3.2 0 0 0 7.5 18.8 Z"/>`
        } else if (iconName === "partlyCloudyNight") {
            return `<path d="M11.8 4.6 A4.2 4.2 0 0 0 15.8 9.2 A4.2 4.2 0 1 1 11.8 4.6 Z"/><path d="M7.0 19.0 H16.8 A3.5 3.5 0 0 0 17.2 12.1 A4.6 4.6 0 0 0 8.1 11.3 A3.1 3.1 0 0 0 7.0 19.0 Z"/>`
        } else if (iconName === "cloud") {
            return `<path d="M6.8 18.5 H17.6 A3.9 3.9 0 0 0 18.1 10.8 A5.2 5.2 0 0 0 8.0 9.8 A3.6 3.6 0 0 0 6.8 18.5 Z"/>`
        } else if (iconName === "fog") {
            return `<path d="M6.5 13.5 H17.5 A3.3 3.3 0 0 0 17.8 7.0 A4.5 4.5 0 0 0 8.9 6.3 A3.1 3.1 0 0 0 6.5 13.5 Z"/><path d="M4.5 16.8 H19.5 M6.5 20.0 H17.5"/>`
        } else if (iconName === "drizzle") {
            return `<path d="M6.5 14.2 H17.4 A3.5 3.5 0 0 0 17.8 7.3 A4.8 4.8 0 0 0 8.3 6.5 A3.3 3.3 0 0 0 6.5 14.2 Z"/><path d="M8.5 17.2 L7.8 19.4 M12.2 17.2 L11.5 19.4 M15.8 17.2 L15.1 19.4"/>`
        } else if (iconName === "rain") {
            return `<path d="M6.5 13.8 H17.4 A3.5 3.5 0 0 0 17.8 6.9 A4.8 4.8 0 0 0 8.3 6.1 A3.3 3.3 0 0 0 6.5 13.8 Z"/><path d="M8.2 16.6 L6.8 20.6 M12.2 16.6 L10.8 20.6 M16.2 16.6 L14.8 20.6"/>`
        } else if (iconName === "snow") {
            return `<path d="M6.5 13.8 H17.4 A3.5 3.5 0 0 0 17.8 6.9 A4.8 4.8 0 0 0 8.3 6.1 A3.3 3.3 0 0 0 6.5 13.8 Z"/><g fill="${c}" stroke="none"><circle cx="8.2" cy="17.8" r="1.25"/><circle cx="12.0" cy="19.6" r="1.25"/><circle cx="15.8" cy="17.8" r="1.25"/></g>`
        } else if (iconName === "thunder") {
            return `<path d="M6.5 13.4 H17.4 A3.5 3.5 0 0 0 17.8 6.5 A4.8 4.8 0 0 0 8.3 5.7 A3.3 3.3 0 0 0 6.5 13.4 Z"/><path d="M12.8 13.6 L9.8 17.8 H12.6 L11.2 21.4 L15.2 16.6 H12.3 Z" fill="${c}" stroke="none"/>`
        } else if (iconName === "wind") {
            return `<path d="M3.5 9.0 H14.5 A2.5 2.5 0 1 0 12.2 5.5 M3.5 13.0 H18.0 A2.5 2.5 0 1 1 15.8 16.5 M3.5 17.0 H11.0"/>`
        } else if (iconName === "droplet") {
            return `<path d="M12 4.2 C12 4.2 6.5 10.6 6.5 14.5 A5.5 5.5 0 0 0 17.5 14.5 C17.5 10.6 12 4.2 12 4.2 Z"/>`
        } else if (iconName === "refresh") {
            return `<path d="M5.9 8.5 A7 7 0 0 1 18.6 9.2 M18.6 5.5 V9.2 H14.9 M18.1 15.5 A7 7 0 0 1 5.4 14.8 M5.4 18.5 V14.8 H9.1"/>`
        }
        return `<circle cx="12" cy="12" r="5"/>`
    }

    Image {
        anchors.fill: parent
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        cache: true
        asynchronous: false
        sourceSize: Qt.size(Math.max(24, Math.round(glyph.width * 2)), Math.max(24, Math.round(glyph.height * 2)))
        source: {
            const body = glyph._svgBody(glyph.name, glyph._strokeColor)
            if (!body) return ""
            const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="${glyph._strokeColor}" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round">${body}</svg>`
            return "data:image/svg+xml;utf8," + encodeURIComponent(svg)
        }
    }
}
