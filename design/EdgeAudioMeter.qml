import QtQuick
import "Tokens.js" as Tokens

// Passive segmented peak display; no pointer handlers and no audio writes.
Item {
    id: meter
    property real level: 0
    property bool receiving: false
    property color idleColor: "#26303b"
    readonly property int segmentCount: Tokens.audioMeterSegments
    property real displayedLevel: receiving ? Tokens.audioPeakLevel(level) : 0
    Behavior on displayedLevel {
        enabled: meter.receiving
        NumberAnimation { duration: 100; easing.type: Easing.OutQuad }
    }
    readonly property int lit: receiving ? Tokens.audioPeakSegments(displayedLevel, segmentCount) : 0
    readonly property real gap: Math.min(2, height / (segmentCount * 3))
    readonly property real segmentHeight: Math.max(0, (height - gap * (segmentCount - 1)) / segmentCount)
    Repeater {
        model: meter.segmentCount
        Rectangle {
            required property int index
            x: 0
            y: meter.height - (index + 1) * meter.segmentHeight - index * meter.gap
            width: meter.width; height: meter.segmentHeight
            radius: Math.min(1, height / 2)
            color: index < meter.lit ? Tokens.audioPeakInk(index, meter.segmentCount) : meter.idleColor
            opacity: index < meter.lit ? 1 : .45
        }
    }
}
