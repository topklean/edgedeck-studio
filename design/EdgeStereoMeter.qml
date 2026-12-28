import QtQuick
import "Tokens.js" as Tokens

// Passive view: mode 0 unavailable, 1 genuine mono, 2 FL/FR. Never duplicates a level.
Item {
    id: meter
    property int mode: 0
    property var levels: []
    property bool active: false
    property color idleColor: "#26303b"
    property color labelColor: "#a6b0bd"
    property var i18n: null
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    function tr(key, fallbackText) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, null, fallbackText)
        return fallbackText
    }
    readonly property bool validSample: (mode === 1 || mode === 2) && levels.length === mode
    readonly property bool unavailable: mode === 0 || (active && !validSample)
    width: Tokens.audioMeterWidth
    Accessible.name: unavailable ? tr("meter.unavailable", "Vumètre indisponible")
        : mode === 1 ? tr("meter.mono", "Vumètre mono")
        : tr("meter.stereo", "Vumètre stéréo gauche droite")
    Row {
        anchors.centerIn: parent; height: parent.height
        spacing: Tokens.audioMeterChannelGap
        visible: !meter.unavailable
        Repeater {
            model: meter.mode === 2 ? 2 : meter.mode === 1 ? 1 : 0
            Item {
                id: channel
                required property int index
                width: Tokens.audioMeterChannelWidth; height: meter.height
                Text {
                    anchors.bottom: parent.top; anchors.horizontalCenter: parent.horizontalCenter
                    text: meter.mode === 1 ? "M" : index === 0 ? "L" : "R"
                    color: meter.labelColor; font.pixelSize: 7
                }
                EdgeAudioMeter {
                    objectName: "peakChannel" + channel.index
                    anchors.fill: parent
                    receiving: meter.active && meter.validSample
                    level: receiving ? meter.levels[channel.index] : 0
                    idleColor: meter.idleColor
                }
            }
        }
    }
    Text {
        anchors.fill: parent; visible: meter.unavailable
        text: "–"; color: meter.labelColor; font.pixelSize: 11
        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
    }
}
