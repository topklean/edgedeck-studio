import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../../studio" as Studio
import "../../../studio/StudioPalette.js" as StudioPalette
import "../Camera.js" as Cam

// Embedded in DevicesView left rail as a Global-style group card.
Rectangle {
    id: section
    objectName: "devicesNavGroupCameras"
    property var colors: StudioPalette.fallback
    readonly property var studioThemeScope: ({ colors: colors })
    property var i18n: null
    property real zoom: 1
    property var cameras: []
    property string selectedCameraId: ""
    property var workerStatus: ({ available: false, ready: false, error: "" })

    signal cameraSelected(string cameraId)
    signal rescanRequested()
    signal toggleEnabledRequested(string cameraId, bool enabled)

    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    function tr(key, params, fallback) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params || null, fallback)
        let text = fallback !== undefined ? String(fallback) : String(key)
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    implicitHeight: camGroupCol.implicitHeight + 16
    radius: 10
    color: section.colors.bg
    border.width: 1
    border.color: section.colors.border

    ColumnLayout {
        id: camGroupCol
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            spacing: 6
            Text {
                text: section.tr("camera.sectionTitle", null, "CAMÉRAS").toUpperCase()
                font.pixelSize: 11
                font.bold: true
                font.letterSpacing: 0.7
                color: section.colors.accentText
                Layout.fillWidth: true
                textFormat: Text.PlainText
            }
            Rectangle {
                implicitWidth: 22
                implicitHeight: 18
                radius: 9
                color: section.colors.surface
                border.width: 1
                border.color: section.colors.border
                Text {
                    anchors.centerIn: parent
                    text: String(Array.isArray(section.cameras) ? section.cameras.length : 0)
                    color: section.colors.muted
                    font.pixelSize: 10
                    font.bold: true
                    textFormat: Text.PlainText
                }
            }
            Studio.StudioButton {
                objectName: "cameraDevicesRescanBtn"
                text: section.tr("camera.rescan", null, "Scanner")
                implicitHeight: 26
                onClicked: section.rescanRequested()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: section.colors.border
            opacity: 0.65
        }

    Repeater {
        model: Array.isArray(section.cameras) ? section.cameras : []
        delegate: Rectangle {
            id: camCard
            required property var modelData
            objectName: "cameraDeviceCard_" + modelData.id
            Layout.fillWidth: true
            implicitHeight: Math.max(76, camCardContent.implicitHeight + 22)
            radius: 10
            readonly property bool isSelected: modelData.id === section.selectedCameraId
            readonly property bool isEnabled: modelData.enabled !== false
            readonly property string st: !isEnabled ? "disabled" : String(modelData.status || "offline")
            opacity: isEnabled ? 1.0 : (isSelected ? 0.60 : 0.45)
            color: camCardBtn.pressed ? section.colors.pressed
                : isSelected ? section.colors.selected
                : camCardBtn.containsMouse ? section.colors.hover : section.colors.surface
            border.width: isSelected ? 2 : 1
            border.color: isSelected ? section.colors.accent : (isEnabled && modelData.online ? section.colors.focus : section.colors.border)

            MouseArea {
                id: camCardBtn
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: section.cameraSelected(camCard.modelData.id)
            }

            ColumnLayout {
                id: camCardContent
                anchors.fill: parent
                anchors.margins: 11
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Text {
                        Layout.fillWidth: true
                        text: camCard.modelData.label || camCard.modelData.modelName || "Insta360"
                        font.pixelSize: 13
                        font.bold: true
                        color: section.colors.text
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    Rectangle {
                        radius: 6
                        implicitHeight: 20
                        implicitWidth: statusLbl.implicitWidth + 12
                        color: camCard.st === "free" ? "#1f3d2b"
                            : camCard.st === "preview" ? section.colors.selected
                            : camCard.st === "busy" ? "#4a3316"
                            : section.colors.panel
                        border.width: 1
                        border.color: camCard.st === "free" ? "#34d399"
                            : camCard.st === "preview" ? section.colors.accent
                            : camCard.st === "busy" ? "#f59e0b"
                            : section.colors.border
                        Text {
                            id: statusLbl
                            anchors.centerIn: parent
                            text: Cam.statusLabel(camCard.st, (k, p, fb) => section.tr(k, p, fb))
                            font.pixelSize: 10
                            font.bold: true
                            color: camCard.st === "free" ? "#6ee7b7"
                                : camCard.st === "preview" ? section.colors.accentText
                                : camCard.st === "busy" ? "#fcd34d"
                                : section.colors.muted
                            textFormat: Text.PlainText
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: (camCard.modelData.modelName || "Insta360")
                        + (camCard.modelData.devicePath ? (" · " + camCard.modelData.devicePath) : "")
                    font.pixelSize: 11
                    color: section.colors.muted
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        text: {
                            if (!camCard.isEnabled) return section.tr("camera.disabledCardHint", null, "Désactivée dans ce profil")
                            if (!camCard.modelData.online) return section.tr("camera.status.offline", null, "Hors ligne")
                            const s = camCard.modelData.state || {}
                            const parts = []
                            if (s.privacy) parts.push(section.tr("camera.power.asleep", null, "En veille"))
                            else if (s.tracking) parts.push(section.tr("camera.badge.trackingOn", null, "Suivi IA actif"))
                            const ps = Array.isArray(camCard.modelData.presets) ? camCard.modelData.presets.length : 0
                            if (ps > 0) parts.push(section.tr("camera.presetsCount", { count: ps }, ps + " preset(s)"))
                            return parts.length > 0 ? parts.join(" · ") : section.tr("camera.readyHint", null, "Prête (V4L2 + UVC XU)")
                        }
                        font.pixelSize: 11
                        color: section.colors.muted
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }

                    Studio.StudioSwitch {
                        objectName: "cameraCardEnableSwitch_" + camCard.modelData.id
                        Layout.fillWidth: false
                        Layout.preferredWidth: 46
                        implicitWidth: 46
                        spacing: 0
                        text: ""
                        checked: camCard.isEnabled
                        onToggled: section.toggleEnabledRequested(camCard.modelData.id, checked)
                    }
                }
            }
        }
    }

    Text {
        Layout.fillWidth: true
        visible: !Array.isArray(section.cameras) || section.cameras.length === 0
        text: section.tr("camera.noneDetected", null, "Aucune caméra Insta360 détectée (USB 0x2e1a).")
        font.pixelSize: 11
        color: section.colors.muted
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
    }
    }
}
