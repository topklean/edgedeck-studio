import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design" as Design
import "../design/Tokens.js" as Tokens
import "../modules/camera/Camera.js" as Cam
import "CameraImage.js" as CamImg

// Native Deck widget `camera_image`:
// Compact touch-friendly equivalent of Devices -> Camera -> "Image, Focus & White Balance (V4L2)".
// Strictly passive when preview === true (Studio canvas never triggers live V4L2 writes).
Design.EdgeSurface {
    id: root
    required property var theme
    property var service: null
    property var store: null
    property string widgetId: ""
    property string title: ""
    property bool preview: false
    property var i18n: null

    radius: Tokens.cardRadius
    color: theme.panel
    border.color: theme.border

    readonly property var camService: service && service.cameraService ? service.cameraService : null
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    function tr(key, params, fallbackText) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params || null, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    readonly property var prefs: {
        if (store) store.revision
        return JSON.parse(CamImg.effective(store, widgetId))
    }
    readonly property var cam: {
        if (camService) { camService.configRevision; camService.liveRevision }
        return camService && typeof camService.cameraById === "function"
            ? camService.cameraById(String(prefs.cameraId || ""))
            : null
    }
    readonly property bool isOnline: !!(cam && cam.online)
    readonly property var camState: cam && cam.state ? cam.state : ({})
    readonly property var camCtrls: cam && cam.controls ? cam.controls : ({})

    component ImgBtn: Button {
        id: ibtn
        property bool activeState: false
        hoverEnabled: !root.preview
        focusPolicy: Qt.NoFocus
        padding: 4
        implicitHeight: 30
        background: Design.EdgeButtonFace {
            appearance: root.theme
            baseRadius: 7
            normalColor: ibtn.activeState ? "#133022" : root.theme.surface
            filledColor: ibtn.activeState ? "#133022" : root.theme.surface
            pressedColor: root.theme.border
            pressed: !root.preview && ibtn.down
            strokeColor: ibtn.activeState ? root.theme.accent : root.theme.border
            outlineColor: root.theme.border
            strokeWidth: ibtn.activeState ? 2 : 1
        }
        contentItem: Text {
            text: ibtn.text
            font.pixelSize: 12
            font.bold: ibtn.activeState
            color: ibtn.enabled ? root.theme.text : root.theme.muted
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8

        // Optional title bar (hideable via Studio inspector to save vertical height)
        Text {
            Layout.fillWidth: true
            visible: root.prefs.showTitle !== false
            text: root.title || root.tr("widget.cameraImage.title", null, "Image & Focus caméra")
            font.pixelSize: 13
            font.bold: true
            color: root.theme.text
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        // Single-row top controls: AF / AWB / AE / FPS Auto / Reset
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            visible: root.isOnline

            ImgBtn {
                Layout.fillWidth: true
                visible: !!root.camCtrls.focus_auto
                activeState: !!root.camState.focus_auto
                enabled: !root.preview && root.isOnline
                text: root.tr("widget.cameraControl.afShort", null, "AF")
                onClicked: if (root.camService && root.cam) root.camService.setControl(root.cam.id, "focus_auto", !root.camState.focus_auto)
            }
            ImgBtn {
                Layout.fillWidth: true
                visible: !!root.camCtrls.wb_auto
                activeState: !!root.camState.wb_auto
                enabled: !root.preview && root.isOnline
                text: root.tr("widget.cameraControl.awbShort", null, "AWB")
                onClicked: if (root.camService && root.cam) root.camService.setControl(root.cam.id, "wb_auto", !root.camState.wb_auto)
            }
            ImgBtn {
                Layout.fillWidth: true
                visible: !!root.camCtrls.exposure_auto
                activeState: !!root.camState.exposure_auto
                enabled: !root.preview && root.isOnline
                text: root.tr("widget.cameraControl.aeShort", null, "AE")
                onClicked: if (root.camService && root.cam) root.camService.setControl(root.cam.id, "exposure_auto", !root.camState.exposure_auto)
            }
            ImgBtn {
                Layout.fillWidth: true
                visible: !!root.camCtrls.exposure_auto_priority
                activeState: !!root.camState.exposure_auto_priority
                enabled: !root.preview && root.isOnline
                text: root.tr("widget.cameraImage.fpsShort", null, "FPS Auto")
                onClicked: if (root.camService && root.cam) root.camService.setControl(root.cam.id, "exposure_auto_priority", !root.camState.exposure_auto_priority)
            }
            ImgBtn {
                objectName: "cameraImageResetBtn"
                Layout.fillWidth: true
                enabled: !root.preview && root.isOnline
                text: root.tr("camera.image.reset", null, "Réinitialiser")
                onClicked: if (root.camService && root.cam) root.camService.resetImageControls(root.cam.id)
            }
        }

        // Auto-distributed single-line V4L2 sliders (fills vertical height evenly; scrolls if widget is very short)
        Flickable {
            id: slidersFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: Math.max(height, slidersCol.implicitHeight)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            visible: root.isOnline

            ColumnLayout {
                id: slidersCol
                width: slidersFlick.width
                height: Math.max(slidersFlick.height, implicitHeight)
                spacing: 4

                Repeater {
                    model: [
                        { key: "focus",                  labelKey: "camera.image.focus",      fallback: "Focus",            unit: "" },
                        { key: "wb_temp",                labelKey: "camera.image.wbTemp",     fallback: "Température (K)",  unit: "K" },
                        { key: "brightness",             labelKey: "camera.image.brightness", fallback: "Luminosité",       unit: "" },
                        { key: "contrast",               labelKey: "camera.image.contrast",   fallback: "Contraste",        unit: "" },
                        { key: "saturation",             labelKey: "camera.image.saturation", fallback: "Saturation",       unit: "" },
                        { key: "exposure",               labelKey: "camera.image.exposure",   fallback: "Exposition",       unit: "" },
                        { key: "gain",                   labelKey: "camera.image.gain",       fallback: "Gain (ISO)",       unit: "" },
                        { key: "sharpness",              labelKey: "camera.image.sharpness",  fallback: "Netteté",          unit: "" },
                        { key: "backlight_compensation", labelKey: "camera.image.backlight",  fallback: "Contre-jour",      unit: "" }
                    ]
                    delegate: RowLayout {
                        id: sRow
                        required property var modelData
                        readonly property var cinfo: root.camCtrls ? root.camCtrls[modelData.key] : null
                        visible: !!cinfo
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 22
                        implicitHeight: 26
                        spacing: 8

                        Text {
                            Layout.preferredWidth: Math.min(126, Math.round(slidersCol.width * 0.34))
                            text: root.tr(sRow.modelData.labelKey, null, sRow.modelData.fallback)
                            font.pixelSize: 12
                            color: root.theme.muted
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }

                        Slider {
                            id: vSlider
                            Layout.fillWidth: true
                            implicitHeight: 24
                            enabled: !root.preview && root.isOnline
                            from: sRow.cinfo ? sRow.cinfo.min : 0
                            to: sRow.cinfo ? sRow.cinfo.max : 100
                            stepSize: sRow.cinfo ? Math.max(1, sRow.cinfo.step) : 1
                            value: root.camState[sRow.modelData.key] !== undefined ? root.camState[sRow.modelData.key] : (sRow.cinfo ? sRow.cinfo.value : 0)
                            onMoved: {
                                if (root.camService && root.cam)
                                    root.camService.setControl(root.cam.id, sRow.modelData.key, Math.round(value))
                            }
                            background: Design.EdgeSliderTrack {
                                x: vSlider.leftPadding
                                y: vSlider.topPadding + vSlider.availableHeight / 2 - height / 2
                                width: vSlider.availableWidth
                                height: 6
                                color: root.theme.surface
                                border.color: root.theme.border
                                fillColor: root.theme.accent
                                fraction: vSlider.visualPosition
                            }
                            handle: Rectangle {
                                x: vSlider.leftPadding + vSlider.visualPosition * (vSlider.availableWidth - width)
                                y: vSlider.topPadding + vSlider.availableHeight / 2 - height / 2
                                width: 16
                                height: 16
                                radius: 8
                                color: vSlider.pressed ? root.theme.accent : root.theme.text
                                border.width: 1
                                border.color: root.theme.accent
                            }
                        }

                        Text {
                            Layout.preferredWidth: 48
                            horizontalAlignment: Text.AlignRight
                            text: String(Math.round(root.camState[sRow.modelData.key] !== undefined ? root.camState[sRow.modelData.key] : 0))
                                + (sRow.modelData.unit ? (" " + sRow.modelData.unit) : "")
                            font.pixelSize: 12
                            font.bold: true
                            color: root.theme.text
                            textFormat: Text.PlainText
                        }
                    }
                }

                // Compact anti-flicker row (Off / 50 Hz / 60 Hz)
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 26
                    visible: !!root.camCtrls.power_line_frequency
                    spacing: 6
                    Text {
                        text: root.tr("camera.image.antiFlicker", null, "Anti-scintillement")
                        font.pixelSize: 12
                        color: root.theme.muted
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    Repeater {
                        model: [
                            { val: 0, label: root.tr("camera.image.flickerOff", null, "Désactivé") },
                            { val: 1, label: "50 Hz" },
                            { val: 2, label: "60 Hz" }
                        ]
                        delegate: ImgBtn {
                            required property var modelData
                            implicitHeight: 28
                            implicitWidth: Math.max(50, implicitContentWidth + 12)
                            activeState: Number(root.camState.power_line_frequency) === modelData.val
                            enabled: !root.preview && root.isOnline
                            text: modelData.label
                            onClicked: if (root.camService && root.cam) root.camService.setControl(root.cam.id, "power_line_frequency", modelData.val)
                        }
                    }
                }
            }
        }

        // Offline placeholder
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !root.isOnline
            Text {
                anchors.centerIn: parent
                width: parent.width - 16
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                font.pixelSize: 12
                color: root.theme.muted
                textFormat: Text.PlainText
                text: root.tr("camera.noneDetected", null, "Aucune caméra Insta360 détectée (USB 0x2e1a).")
            }
        }
    }
}
