import QtQuick

// Unified minimalist 24x24 vector icon renderer (consistent 1.85px stroke, round caps/joins).
Canvas {
    id: glyph
    required property string name
    required property color ink
    property real level: 1.0
    implicitWidth: 16
    implicitHeight: 16
    onNameChanged: requestPaint()
    onInkChanged: requestPaint()
    onLevelChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    Component.onCompleted: requestPaint()
    onPaint: {
        const c = getContext("2d")
        c.clearRect(0, 0, width, height)
        c.save()
        c.scale(width / 24, height / 24)
        c.strokeStyle = ink
        c.fillStyle = ink
        c.lineWidth = 1.85
        c.lineCap = "round"
        c.lineJoin = "round"

        if (name === "play") {
            c.beginPath()
            c.moveTo(8.5, 5.8)
            c.lineTo(18.5, 12)
            c.lineTo(8.5, 18.2)
            c.closePath()
            c.fill()
            c.lineWidth = 1.6
            c.stroke()
        } else if (name === "pause") {
            c.lineWidth = 3.2
            c.beginPath(); c.moveTo(9, 6.5); c.lineTo(9, 17.5); c.stroke()
            c.beginPath(); c.moveTo(15, 6.5); c.lineTo(15, 17.5); c.stroke()
        } else if (name === "prev") {
            c.beginPath(); c.moveTo(6.5, 6.5); c.lineTo(6.5, 17.5); c.stroke()
            c.beginPath(); c.moveTo(17.5, 6.8); c.lineTo(10.2, 12); c.lineTo(17.5, 17.2); c.closePath(); c.fill()
        } else if (name === "next") {
            c.beginPath(); c.moveTo(6.5, 6.8); c.lineTo(13.8, 12); c.lineTo(6.5, 17.2); c.closePath(); c.fill()
            c.beginPath(); c.moveTo(17.5, 6.5); c.lineTo(17.5, 17.5); c.stroke()
        } else if (name === "shuffle") {
            c.beginPath(); c.moveTo(4, 7.5); c.lineTo(8.5, 7.5); c.lineTo(14.5, 16.5); c.lineTo(19.5, 16.5); c.stroke()
            c.beginPath(); c.moveTo(4, 16.5); c.lineTo(8.5, 16.5); c.lineTo(14.5, 7.5); c.lineTo(19.5, 7.5); c.stroke()
            c.beginPath(); c.moveTo(17, 5); c.lineTo(19.8, 7.5); c.lineTo(17, 10); c.stroke()
            c.beginPath(); c.moveTo(17, 14); c.lineTo(19.8, 16.5); c.lineTo(17, 19); c.stroke()
        } else if (name === "repeat") {
            c.beginPath(); c.moveTo(16.5, 4.5); c.lineTo(19.5, 7.2); c.lineTo(16.5, 10); c.stroke()
            c.beginPath(); c.moveTo(5, 11); c.lineTo(5, 9.2); c.quadraticCurveTo(5, 7.2, 7, 7.2); c.lineTo(19.2, 7.2); c.stroke()
            c.beginPath(); c.moveTo(7.5, 19.5); c.lineTo(4.5, 16.8); c.lineTo(7.5, 14); c.stroke()
            c.beginPath(); c.moveTo(19, 13); c.lineTo(19, 14.8); c.quadraticCurveTo(19, 16.8, 17, 16.8); c.lineTo(4.8, 16.8); c.stroke()
        } else if (name === "volume") {
            c.beginPath()
            c.moveTo(4.5, 9.5); c.lineTo(8, 9.5); c.lineTo(12.2, 5.8); c.lineTo(12.2, 18.2); c.lineTo(8, 14.5); c.lineTo(4.5, 14.5)
            c.closePath(); c.stroke()
            if (level <= 0.001) {
                c.beginPath(); c.moveTo(16, 9.5); c.lineTo(20.5, 14.5); c.moveTo(20.5, 9.5); c.lineTo(16, 14.5); c.stroke()
            } else {
                c.beginPath(); c.arc(13.2, 12, 3.6, -0.68, 0.68); c.stroke()
                if (level > 0.45) {
                    c.beginPath(); c.arc(13.2, 12, 6.6, -0.68, 0.68); c.stroke()
                }
            }
        } else if (name === "playlist") {
            c.beginPath(); c.moveTo(4.5, 7); c.lineTo(19.5, 7); c.stroke()
            c.beginPath(); c.moveTo(4.5, 12); c.lineTo(19.5, 12); c.stroke()
            c.beginPath(); c.moveTo(4.5, 17); c.lineTo(13.5, 17); c.stroke()
        } else if (name === "plus") {
            c.beginPath(); c.moveTo(12, 5.5); c.lineTo(12, 18.5); c.moveTo(5.5, 12); c.lineTo(18.5, 12); c.stroke()
        } else if (name === "addTracks") {
            c.beginPath(); c.moveTo(4.5, 7); c.lineTo(15.5, 7); c.stroke()
            c.beginPath(); c.moveTo(4.5, 12); c.lineTo(12.5, 12); c.stroke()
            c.beginPath(); c.moveTo(4.5, 17); c.lineTo(10.5, 17); c.stroke()
            c.beginPath(); c.moveTo(16.5, 12.5); c.lineTo(16.5, 19.5); c.moveTo(13, 16); c.lineTo(20, 16); c.stroke()
        } else if (name === "trash") {
            c.beginPath(); c.moveTo(5.5, 7); c.lineTo(18.5, 7); c.stroke()
            c.beginPath(); c.moveTo(9.5, 7); c.lineTo(9.5, 5.2); c.quadraticCurveTo(9.5, 4.5, 10.2, 4.5); c.lineTo(13.8, 4.5); c.quadraticCurveTo(14.5, 4.5, 14.5, 5.2); c.lineTo(14.5, 7); c.stroke()
            c.beginPath(); c.moveTo(7.5, 7); c.lineTo(8.2, 18); c.quadraticCurveTo(8.3, 19.2, 9.5, 19.2); c.lineTo(14.5, 19.2); c.quadraticCurveTo(15.7, 19.2, 15.8, 18); c.lineTo(16.5, 7); c.stroke()
        } else if (name === "refresh") {
            c.beginPath(); c.arc(12, 12, 6.8, -2.35, 1.85); c.stroke()
            c.beginPath(); c.moveTo(17.5, 5.5); c.lineTo(17.8, 9.2); c.lineTo(14.1, 8.9); c.stroke()
        } else if (name === "back") {
            c.beginPath(); c.moveTo(14.5, 6.5); c.lineTo(9, 12); c.lineTo(14.5, 17.5); c.stroke()
        } else if (name === "up") {
            c.beginPath(); c.moveTo(7, 14.5); c.lineTo(12, 9.5); c.lineTo(17, 14.5); c.stroke()
        } else if (name === "down") {
            c.beginPath(); c.moveTo(7, 9.5); c.lineTo(12, 14.5); c.lineTo(17, 9.5); c.stroke()
        } else if (name === "close") {
            c.beginPath(); c.moveTo(7.5, 7.5); c.lineTo(16.5, 16.5); c.moveTo(16.5, 7.5); c.lineTo(7.5, 16.5); c.stroke()
        } else if (name === "check") {
            c.beginPath(); c.moveTo(5.5, 12.5); c.lineTo(10, 17); c.lineTo(18.5, 7.5); c.stroke()
        } else if (name === "eq") {
            c.lineWidth = 2.4
            c.beginPath(); c.moveTo(7, 18); c.lineTo(7, 11); c.stroke()
            c.beginPath(); c.moveTo(12, 18); c.lineTo(12, 6); c.stroke()
            c.beginPath(); c.moveTo(17, 18); c.lineTo(17, 9); c.stroke()
        } else if (name === "grip") {
            for (let gx of [9, 15]) {
                for (let gy of [6.5, 12, 17.5]) {
                    c.beginPath(); c.arc(gx, gy, 1.35, 0, Math.PI * 2); c.fill()
                }
            }
        } else if (name === "heart" || name === "heartFilled") {
            c.beginPath()
            c.moveTo(12, 19.2)
            c.bezierCurveTo(12, 19.2, 4.5, 14.3, 4.5, 9.2)
            c.bezierCurveTo(4.5, 6.4, 6.7, 4.8, 9.0, 4.8)
            c.bezierCurveTo(10.5, 4.8, 11.5, 5.6, 12, 6.7)
            c.bezierCurveTo(12.5, 5.6, 13.5, 4.8, 15.0, 4.8)
            c.bezierCurveTo(17.3, 4.8, 19.5, 6.4, 19.5, 9.2)
            c.bezierCurveTo(19.5, 14.3, 12, 19.2, 12, 19.2)
            c.closePath()
            if (name === "heartFilled") c.fill()
            c.stroke()
        } else if (name === "edit") {
            c.beginPath(); c.moveTo(15.2, 5.2); c.lineTo(18.8, 8.8); c.lineTo(9.2, 18.4); c.lineTo(5.2, 19.2); c.lineTo(6.0, 15.2); c.closePath(); c.stroke()
        } else if (name === "copy") {
            c.beginPath(); c.rect(9, 8.5, 10, 11); c.stroke()
            c.beginPath(); c.moveTo(6.5, 15.5); c.lineTo(5, 15.5); c.lineTo(5, 4.5); c.lineTo(15, 4.5); c.lineTo(15, 6.2); c.stroke()
        } else if (name === "sort") {
            c.beginPath(); c.moveTo(4.5, 7); c.lineTo(19.5, 7); c.stroke()
            c.beginPath(); c.moveTo(4.5, 12); c.lineTo(15, 12); c.stroke()
            c.beginPath(); c.moveTo(4.5, 17); c.lineTo(10.5, 17); c.stroke()
        } else if (name === "queue") {
            c.beginPath(); c.moveTo(4.5, 6.5); c.lineTo(18.5, 6.5); c.stroke()
            c.beginPath(); c.moveTo(4.5, 11.5); c.lineTo(14.5, 11.5); c.stroke()
            c.beginPath(); c.moveTo(4.5, 16.5); c.lineTo(11.5, 16.5); c.stroke()
            c.beginPath(); c.moveTo(15.5, 13.5); c.lineTo(20, 16.2); c.lineTo(15.5, 18.9); c.closePath(); c.fill()
        } else if (name === "clock") {
            c.beginPath(); c.arc(12, 12, 7.4, 0, Math.PI * 2); c.stroke()
            c.beginPath(); c.moveTo(12, 7.6); c.lineTo(12, 12); c.lineTo(15.2, 14); c.stroke()
        } else if (name === "spark") {
            c.beginPath()
            c.moveTo(12, 4.5); c.lineTo(14.1, 9.9); c.lineTo(19.5, 12); c.lineTo(14.1, 14.1)
            c.lineTo(12, 19.5); c.lineTo(9.9, 14.1); c.lineTo(4.5, 12); c.lineTo(9.9, 9.9); c.closePath()
            c.stroke()
        } else if (name === "hd") {
            c.beginPath(); c.moveTo(12, 4.8); c.lineTo(19, 12); c.lineTo(12, 19.2); c.lineTo(5, 12); c.closePath(); c.stroke()
            c.beginPath(); c.arc(12, 12, 2.2, 0, Math.PI * 2); c.fill()
        } else if (name === "more") {
            for (let mx of [6.5, 12, 17.5]) {
                c.beginPath(); c.arc(mx, 12, 1.5, 0, Math.PI * 2); c.fill()
            }
        } else if (name === "grid") {
            c.beginPath(); c.rect(5, 5, 5.5, 5.5); c.rect(13.5, 5, 5.5, 5.5); c.rect(5, 13.5, 5.5, 5.5); c.rect(13.5, 13.5, 5.5, 5.5); c.stroke()
        } else if (name === "folder") {
            c.beginPath()
            c.moveTo(4.5, 7.2); c.lineTo(9.8, 7.2); c.lineTo(11.6, 9.2); c.lineTo(19.5, 9.2)
            c.lineTo(19.5, 17.8); c.lineTo(4.5, 17.8); c.closePath(); c.stroke()
        } else if (name === "eyeOff") {
            c.beginPath(); c.moveTo(4.5, 12); c.quadraticCurveTo(12, 5.8, 19.5, 12); c.quadraticCurveTo(12, 18.2, 4.5, 12); c.stroke()
            c.beginPath(); c.arc(12, 12, 2.5, 0, Math.PI * 2); c.stroke()
            c.beginPath(); c.moveTo(5, 5); c.lineTo(19, 19); c.stroke()
        }
        c.restore()
    }
}
