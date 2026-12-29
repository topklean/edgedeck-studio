import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design" as Design
import "../design/Tokens.js" as Tokens
import "../modules/camera/Camera.js" as Cam
import "CameraControl.js" as CamCtrl

// Native Deck widget `camera_control` (Lot 2):
// - On-demand releasable preview (Direct QtMultimedia or OBS WebSocket mirror fallback)
// - Auto-release on page change, Overview open, or configurable timeout
// - Strictly passive in Studio preview (never opens camera stream or sends commands)
// - Touch D-pad PTZ (tap = step, press-and-hold = continuous), Center, Zoom,
//   AI Tracking + framing, Privacy, Smart Modes, and 1-tap Presets.
Design.EdgeSurface {
    id: root
    required property var theme
    property var service: null
    property var store: null
    property string widgetId: ""
    property string title: ""
    property bool preview: false
    property bool activePage: true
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
        return JSON.parse(CamCtrl.effective(store, widgetId))
    }
    readonly property var cam: {
        if (camService) { camService.configRevision; camService.liveRevision }
        return camService && typeof camService.cameraById === "function"
            ? camService.cameraById(String(prefs.cameraId || ""))
            : null
    }
    readonly property bool isOnline: !!(cam && cam.online)
    readonly property var camState: cam && cam.state ? cam.state : ({})
    readonly property var camCaps: cam && cam.capabilities ? cam.capabilities : ({})
    readonly property var camCtrls: cam && cam.controls ? cam.controls : ({})
    readonly property string ownerKey: widgetId ? ("camera_widget:" + widgetId) : "camera_widget:default"
    readonly property bool isPreviewOwner: !preview && !!camService && !!cam
        && camService.previewCameraId === cam.id
        && camService.previewOwnerId === ownerKey
        && camService.previewMode !== "none"
    readonly property bool directPreviewActive: isPreviewOwner && activePage && camService.previewMode === "direct"
    readonly property bool obsPreviewActive: isPreviewOwner && activePage && camService.previewMode === "obs"
    readonly property bool obsConnected: !!(service && service.obs && service.obs.obs_connected === true)
    readonly property bool canUseObsMirror: !!(cam && cam.obsSource && obsConnected)
    readonly property bool compactMode: width < 380 || height < 210

    property string _holdAxis: ""
    property int _holdDelta: 0
    property string _streamErr: ""
    property string _presetFeedback: ""
    property bool _showImageControls: false
    readonly property bool hasImageControls: !!(camCtrls.focus_auto || camCtrls.focus || camCtrls.exposure_auto || camCtrls.exposure || camCtrls.gain || camCtrls.sharpness || camCtrls.wb_auto || camCtrls.wb_temp || camCtrls.brightness || camCtrls.contrast || camCtrls.saturation)

    function _flashPresetFeedback(msg) {
        _presetFeedback = msg
        presetFeedbackTimer.restart()
    }

    Timer {
        id: presetFeedbackTimer
        interval: 2200
        repeat: false
        onTriggered: root._presetFeedback = ""
    }

    onActivePageChanged: {
        if (!activePage && isPreviewOwner && camService) {
            camService.releasePreview(cam ? cam.id : "")
        }
    }
    Component.onDestruction: {
        if (isPreviewOwner && camService) {
            camService.releasePreview(cam ? cam.id : "")
        }
    }

    function _touchActivity() {
        if (!preview && isPreviewOwner && camService && typeof camService.touchPreviewActivity === "function")
            camService.touchPreviewActivity()
    }

    function togglePreview() {
        if (preview || !camService || !cam || !cam.online) return
        _streamErr = ""
        if (isPreviewOwner) {
            camService.releasePreview(cam.id)
        } else {
            camService.acquirePreview(cam.id, ownerKey, "auto")
        }
    }

    function startHold(axis, delta) {
        if (preview || !camService || !cam || !cam.online) return
        _touchActivity()
        _holdAxis = axis
        _holdDelta = delta
        camService.stepPtz(cam.id, axis, delta, 0, false)
        holdTimer.restart()
    }

    function stopHold() {
        holdTimer.stop()
        _holdAxis = ""
        _holdDelta = 0
    }

    function cycleFraming() {
        if (preview || !camService || !cam || !cam.online) return
        _touchActivity()
        const order = ["head", "half_body", "full_body"]
        const cur = String(camState.framing || "half_body")
        const idx = order.indexOf(cur)
        camService.setFraming(cam.id, order[(idx + 1) % order.length])
    }

    Timer {
        id: holdTimer
        interval: 75
        repeat: true
        onTriggered: {
            if (root.preview || !root.camService || !root.cam || !root._holdAxis || !root._holdDelta) {
                stop()
                return
            }
            root._touchActivity()
            root.camService.stepPtz(root.cam.id, root._holdAxis, root._holdDelta, 0, true)
        }
    }

    // Reusable compact tactile button
    component CamBtn: Button {
        id: cbtn
        property bool activeState: false
        property bool dangerState: false
        hoverEnabled: !root.preview
        focusPolicy: Qt.NoFocus
        padding: 5
        implicitHeight: 36
        background: Design.EdgeButtonFace {
            appearance: root.theme
            baseRadius: 7
            normalColor: cbtn.dangerState ? "#3d1620" : (cbtn.activeState ? "#133022" : root.theme.surface)
            filledColor: cbtn.dangerState ? "#3d1620" : (cbtn.activeState ? "#133022" : root.theme.surface)
            pressedColor: root.theme.border
            pressed: !root.preview && cbtn.down
            strokeColor: cbtn.dangerState ? "#e5484d" : (cbtn.activeState ? root.theme.accent : root.theme.border)
            outlineColor: root.theme.border
            strokeWidth: (cbtn.activeState || cbtn.dangerState) ? 2 : 1
        }
        contentItem: Text {
            text: cbtn.text
            font.pixelSize: 13
            font.bold: cbtn.activeState || cbtn.dangerState
            color: cbtn.enabled ? root.theme.text : root.theme.muted
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 8
        spacing: 6

        // 1. Header bar: camera title, live status badge, Preview / Release button
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                Layout.fillWidth: true
                text: root.title || (root.cam ? root.cam.label : root.tr("widget.cameraControl.title", null, "Caméra Insta360"))
                font.pixelSize: 13
                font.bold: true
                color: root.theme.text
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }

            // Live status badge (Free / Direct 58s / Via OBS / Busy / Offline)
            Rectangle {
                radius: 6
                implicitHeight: 22
                implicitWidth: badgeTxt.implicitWidth + 12
                readonly property string stCode: root.obsPreviewActive ? "obs"
                    : root.directPreviewActive ? "preview"
                    : (root.cam ? String(root.cam.status || "offline") : "offline")
                color: stCode === "free" ? "#1f3d2b"
                    : (stCode === "preview" || stCode === "obs") ? "#1b2d4a"
                    : stCode === "busy" ? "#4a3316"
                    : root.theme.surface
                border.width: 1
                border.color: stCode === "free" ? "#34d399"
                    : (stCode === "preview" || stCode === "obs") ? root.theme.accent
                    : stCode === "busy" ? "#f59e0b"
                    : root.theme.border
                Text {
                    id: badgeTxt
                    anchors.centerIn: parent
                    font.pixelSize: 10
                    font.bold: true
                    color: parent.stCode === "free" ? "#6ee7b7"
                        : (parent.stCode === "preview" || parent.stCode === "obs") ? root.theme.accent
                        : parent.stCode === "busy" ? "#fcd34d"
                        : root.theme.muted
                    textFormat: Text.PlainText
                    text: {
                        if (parent.stCode === "obs") return root.tr("widget.cameraControl.viaObs", null, "Via OBS")
                        if (parent.stCode === "preview" && root.camService)
                            return root.tr("widget.cameraControl.directTimer", { sec: root.camService.previewRemainingSec }, "Direct · " + root.camService.previewRemainingSec + "s")
                        return Cam.statusLabel(parent.stCode, (k, p, fb) => root.tr(k, p, fb))
                    }
                }
            }

            CamBtn {
                objectName: "cameraImagePanelToggleBtn"
                visible: root.hasImageControls
                enabled: !root.preview && root.isOnline
                activeState: root._showImageControls
                text: root._showImageControls
                    ? root.tr("widget.cameraControl.ptzTab", null, "PTZ")
                    : root.tr("widget.cameraControl.imageTab", null, "Image")
                onClicked: root._showImageControls = !root._showImageControls
            }

            CamBtn {
                objectName: "cameraPreviewToggleBtn"
                visible: root.prefs.showPreviewArea !== false
                enabled: !root.preview && root.isOnline && (root.isPreviewOwner || root.cam.status !== "busy" || root.canUseObsMirror)
                activeState: root.isPreviewOwner
                text: root.isPreviewOwner
                    ? root.tr("widget.cameraControl.release", null, "Libérer")
                    : root.tr("widget.cameraControl.preview", null, "Aperçu")
                onClicked: root.togglePreview()
            }
        }

        // 2. Main body: Preview area (left) + PTZ & Toggles (right)
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            // Preview area (strictly closed by default; passive in Studio)
            Rectangle {
                visible: root.prefs.showPreviewArea !== false && !root.compactMode
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 110
                radius: 8
                color: root.theme.black || "#070a10"
                border.width: 1
                border.color: root.isPreviewOwner ? root.theme.accent : root.theme.border
                clip: true

                // Mode A: Lazy-loaded direct QtMultimedia stream (padded inside frame so GPU VideoOutput never bleeds over borders)
                Loader {
                    id: directLoader
                    anchors.fill: parent
                    anchors.margins: 6
                    active: root.directPreviewActive && !root.preview
                    source: "../modules/camera/ui/CameraDirectPreview.qml"
                    onLoaded: {
                        if (item && root.cam) {
                            item.devicePath = root.cam.devicePath || ""
                            item.productName = root.cam.productName || ""
                            item.streamError.connect(function(msg) {
                                root._streamErr = msg
                                if (root.canUseObsMirror && root.camService && root.cam) {
                                    root.camService.acquirePreview(root.cam.id, root.ownerKey, "obs")
                                } else if (root.camService && root.cam) {
                                    root.camService.releasePreview(root.cam.id)
                                }
                            })
                        }
                    }
                }

                // Mode B: OBS WebSocket mirror screenshot (5 FPS)
                Image {
                    anchors.fill: parent
                    anchors.margins: 6
                    visible: root.obsPreviewActive && !root.preview && !!source
                    source: root.obsPreviewActive && root.camService ? (root.camService.obsPreviewRevision, root.camService.obsPreviewImageData) : ""
                    fillMode: Image.PreserveAspectFit
                    cache: false
                    asynchronous: false
                }

                // Placeholder when preview is closed / passive Studio / camera busy without OBS link
                ColumnLayout {
                    anchors.centerIn: parent
                    width: parent.width - 16
                    spacing: 4
                    visible: !root.directPreviewActive && !(root.obsPreviewActive && root.camService && root.camService.obsPreviewImageData)

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: 12
                        font.bold: true
                        color: root.theme.text
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        text: root.preview ? root.tr("widget.cameraControl.studioPassive", null, "Aperçu passif (Studio)")
                            : root.obsPreviewActive ? root.tr("widget.cameraControl.loadingObs", null, "Connexion miroir OBS…")
                            : !root.isOnline ? root.tr("camera.status.offline", null, "Hors ligne")
                            : root.cam.status === "busy" && !root.canUseObsMirror
                                ? root.tr("widget.cameraControl.busyNoObs", null, "Caméra utilisée (OBS/appli)")
                                : root.tr("widget.cameraControl.previewClosed", null, "Flux libéré")
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: 10
                        color: root.theme.muted
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        text: root._streamErr ? root._streamErr
                            : root.preview ? root.tr("widget.cameraControl.studioHint", null, "Le flux vidéo n’est jamais ouvert dans Studio.")
                            : root.isOnline && root.cam.status === "busy" && !root.canUseObsMirror
                                ? root.tr("widget.cameraControl.busyHint", null, "Associe une source OBS dans Périphériques pour le miroir live.")
                                : root.isOnline
                                    ? root.tr("widget.cameraControl.previewHint", null, "Clique sur « Aperçu » pour cadrer sans bloquer /dev/videoX.")
                                    : root.tr("camera.noneDetected", null, "Aucune caméra Insta360 détectée (USB 0x2e1a).")
                    }
                }
            }

            // Right control cluster: D-pad + Zoom + Quick Toggles (or V4L2 Image panel)
            ColumnLayout {
                visible: !root._showImageControls
                Layout.fillWidth: root.compactMode || root.prefs.showPreviewArea === false
                Layout.preferredWidth: (root.compactMode || root.prefs.showPreviewArea === false) ? -1 : 210
                Layout.fillHeight: true
                spacing: 6

                // D-pad 3x3 grid (Pan / Tilt / Center)
                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                    rowSpacing: 5
                    columnSpacing: 5

                    Item { Layout.fillWidth: true; implicitHeight: 34 }
                    CamBtn {
                        Layout.fillWidth: true; implicitHeight: 34; text: "▲"
                        enabled: !root.preview && root.isOnline && !!root.camCaps.tilt
                        onPressed: root.startHold("tilt", 1)
                        onReleased: root.stopHold()
                        onCanceled: root.stopHold()
                    }
                    Item { Layout.fillWidth: true; implicitHeight: 34 }

                    CamBtn {
                        Layout.fillWidth: true; implicitHeight: 34; text: "◀"
                        enabled: !root.preview && root.isOnline && !!root.camCaps.pan
                        onPressed: root.startHold("pan", -1)
                        onReleased: root.stopHold()
                        onCanceled: root.stopHold()
                    }
                    CamBtn {
                        Layout.fillWidth: true; implicitHeight: 34; text: "◎"
                        enabled: !root.preview && root.isOnline
                        onClicked: { root._touchActivity(); if (root.camService && root.cam) root.camService.centerPtz(root.cam.id) }
                    }
                    CamBtn {
                        Layout.fillWidth: true; implicitHeight: 34; text: "▶"
                        enabled: !root.preview && root.isOnline && !!root.camCaps.pan
                        onPressed: root.startHold("pan", 1)
                        onReleased: root.stopHold()
                        onCanceled: root.stopHold()
                    }

                    Item { Layout.fillWidth: true; implicitHeight: 34 }
                    CamBtn {
                        Layout.fillWidth: true; implicitHeight: 34; text: "▼"
                        enabled: !root.preview && root.isOnline && !!root.camCaps.tilt
                        onPressed: root.startHold("tilt", -1)
                        onReleased: root.stopHold()
                        onCanceled: root.stopHold()
                    }
                    Item { Layout.fillWidth: true; implicitHeight: 34 }
                }

                // Zoom row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 5
                    CamBtn {
                        Layout.preferredWidth: 42; implicitHeight: 32; text: "−"
                        enabled: !root.preview && root.isOnline && !!root.camCaps.zoom
                        onPressed: root.startHold("zoom", -1)
                        onReleased: root.stopHold()
                        onCanceled: root.stopHold()
                    }
                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: 12
                        color: root.theme.muted
                        textFormat: Text.PlainText
                        text: root.tr("widget.cameraControl.zoom", null, "Zoom") + " " + Cam.formatAxisPercent(root.camCtrls.zoom, root.camState.zoom)
                    }
                    CamBtn {
                        Layout.preferredWidth: 42; implicitHeight: 32; text: "+"
                        enabled: !root.preview && root.isOnline && !!root.camCaps.zoom
                        onPressed: root.startHold("zoom", 1)
                        onReleased: root.stopHold()
                        onCanceled: root.stopHold()
                    }
                }

                // Quick toggles: AI Tracking (+ framing), Privacy, Mode cycle
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    rowSpacing: 5
                    columnSpacing: 5

                    CamBtn {
                        Layout.fillWidth: true; implicitHeight: 34
                        activeState: !!root.camState.tracking
                        enabled: !root.preview && root.isOnline && !!root.camCaps.xuAvailable
                        text: root.camState.tracking
                            ? root.tr("widget.cameraControl.trackingOn", null, "Suivi IA ON")
                            : root.tr("widget.cameraControl.trackingOff", null, "Suivi IA")
                        onClicked: { root._touchActivity(); if (root.camService && root.cam) root.camService.toggleTracking(root.cam.id) }
                    }
                    CamBtn {
                        Layout.fillWidth: true; implicitHeight: 34
                        dangerState: !!root.camState.privacy
                        enabled: !root.preview && root.isOnline && !!root.camCaps.xuAvailable
                        text: root.tr("camera.badge.privacyOn", null, "Privacy")
                        onClicked: { root._touchActivity(); if (root.camService && root.cam) root.camService.togglePrivacy(root.cam.id) }
                    }
                    CamBtn {
                        Layout.fillWidth: true; implicitHeight: 34
                        activeState: !!(root.camState.mode && root.camState.mode !== "normal" && root.camState.mode !== "tracking")
                        enabled: !root.preview && root.isOnline && !!root.camCaps.xuAvailable
                        text: {
                            const m = String(root.camState.mode || "normal")
                            if (m === "deskview") return root.tr("camera.mode.deskview", null, "DeskView")
                            if (m === "whiteboard") return root.tr("camera.mode.whiteboard", null, "Whiteboard")
                            if (m === "overhead") return root.tr("camera.mode.overhead", null, "Overhead")
                            return root.tr("camera.mode.normal", null, "Normal")
                        }
                        onClicked: { root._touchActivity(); if (root.camService && root.cam) root.camService.cycleMode(root.cam.id) }
                    }
                    CamBtn {
                        Layout.fillWidth: true; implicitHeight: 34
                        enabled: !root.preview && root.isOnline && !!root.camCaps.xuAvailable
                        text: {
                            const f = String(root.camState.framing || "half_body")
                            if (f === "head") return root.tr("camera.framing.head", null, "Tête")
                            if (f === "full_body") return root.tr("camera.framing.fullBody", null, "Corps entier")
                            return root.tr("camera.framing.halfBody", null, "Buste")
                        }
                        onClicked: root.cycleFraming()
                    }
                }
            }

            // Alternate right panel: V4L2 Image, Focus & White Balance sliders
            Flickable {
                visible: root._showImageControls
                Layout.fillWidth: root.compactMode || root.prefs.showPreviewArea === false
                Layout.preferredWidth: (root.compactMode || root.prefs.showPreviewArea === false) ? -1 : 228
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: imgPanelCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: imgPanelCol
                    width: parent.width
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5
                        CamBtn {
                            Layout.fillWidth: true; implicitHeight: 30
                            visible: !!root.camCtrls.focus_auto
                            activeState: !!root.camState.focus_auto
                            enabled: !root.preview && root.isOnline
                            text: root.tr("widget.cameraControl.afShort", null, "AF")
                            onClicked: { root._touchActivity(); if (root.camService && root.cam) root.camService.setControl(root.cam.id, "focus_auto", !root.camState.focus_auto) }
                        }
                        CamBtn {
                            Layout.fillWidth: true; implicitHeight: 30
                            visible: !!root.camCtrls.exposure_auto
                            activeState: !!root.camState.exposure_auto
                            enabled: !root.preview && root.isOnline
                            text: root.tr("widget.cameraControl.aeShort", null, "AE")
                            onClicked: { root._touchActivity(); if (root.camService && root.cam) root.camService.setControl(root.cam.id, "exposure_auto", !root.camState.exposure_auto) }
                        }
                        CamBtn {
                            Layout.fillWidth: true; implicitHeight: 30
                            visible: !!root.camCtrls.wb_auto
                            activeState: !!root.camState.wb_auto
                            enabled: !root.preview && root.isOnline
                            text: root.tr("widget.cameraControl.awbShort", null, "AWB")
                            onClicked: { root._touchActivity(); if (root.camService && root.cam) root.camService.setControl(root.cam.id, "wb_auto", !root.camState.wb_auto) }
                        }
                        CamBtn {
                            Layout.fillWidth: true; implicitHeight: 30
                            enabled: !root.preview && root.isOnline
                            text: root.tr("camera.image.reset", null, "Réinitialiser")
                            onClicked: { root._touchActivity(); if (root.camService && root.cam) root.camService.resetImageControls(root.cam.id) }
                        }
                    }

                    Repeater {
                        model: [
                            { key: "focus",      labelKey: "camera.image.focus",      fallback: "Focus",      unit: "" },
                            { key: "exposure",   labelKey: "camera.image.exposure",   fallback: "Exposition", unit: "" },
                            { key: "gain",       labelKey: "camera.image.gain",       fallback: "Gain",       unit: "" },
                            { key: "wb_temp",    labelKey: "camera.image.wbTemp",     fallback: "WB (K)",     unit: "K" },
                            { key: "brightness", labelKey: "camera.image.brightness", fallback: "Luminosité", unit: "" },
                            { key: "contrast",   labelKey: "camera.image.contrast",   fallback: "Contraste",  unit: "" },
                            { key: "saturation", labelKey: "camera.image.saturation", fallback: "Saturation", unit: "" },
                            { key: "sharpness",  labelKey: "camera.image.sharpness",  fallback: "Netteté",    unit: "" }
                        ]
                        delegate: ColumnLayout {
                            id: imgSliderRow
                            required property var modelData
                            readonly property var cinfo: root.camCtrls ? root.camCtrls[modelData.key] : null
                            visible: !!cinfo
                            Layout.fillWidth: true
                            spacing: 1

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    Layout.fillWidth: true
                                    text: root.tr(imgSliderRow.modelData.labelKey, null, imgSliderRow.modelData.fallback)
                                    font.pixelSize: 10
                                    color: root.theme.muted
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                                Text {
                                    text: String(Math.round(root.camState[imgSliderRow.modelData.key] !== undefined ? root.camState[imgSliderRow.modelData.key] : 0))
                                        + (imgSliderRow.modelData.unit ? (" " + imgSliderRow.modelData.unit) : "")
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: root.theme.text
                                    textFormat: Text.PlainText
                                }
                            }

                            Slider {
                                id: vSlider
                                Layout.fillWidth: true
                                implicitHeight: 20
                                enabled: !root.preview && root.isOnline
                                from: imgSliderRow.cinfo ? imgSliderRow.cinfo.min : 0
                                to: imgSliderRow.cinfo ? imgSliderRow.cinfo.max : 100
                                stepSize: imgSliderRow.cinfo ? Math.max(1, imgSliderRow.cinfo.step) : 1
                                value: root.camState[imgSliderRow.modelData.key] !== undefined ? root.camState[imgSliderRow.modelData.key] : (imgSliderRow.cinfo ? imgSliderRow.cinfo.value : 0)
                                onMoved: {
                                    root._touchActivity()
                                    if (root.camService && root.cam)
                                        root.camService.setControl(root.cam.id, imgSliderRow.modelData.key, Math.round(value))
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
                                    width: 14
                                    height: 14
                                    radius: 7
                                    color: vSlider.pressed ? root.theme.accent : root.theme.text
                                    border.width: 1
                                    border.color: root.theme.accent
                                }
                            }
                        }
                    }
                }
            }
        }

        // 3. Presets 1-tap strip (+ quick save & press-and-hold overwrite)
        RowLayout {
            visible: root.prefs.showPresets !== false
            Layout.fillWidth: true
            spacing: 6

            CamBtn {
                objectName: "cameraQuickSavePresetBtn"
                implicitHeight: 34
                implicitWidth: Math.max(80, implicitContentWidth + 16)
                enabled: !root.preview && root.isOnline
                text: root.tr("widget.cameraControl.addPreset", null, "+ Preset")
                onClicked: {
                    root._touchActivity()
                    if (root.camService && root.cam) {
                        const createdId = root.camService.saveCurrentAsPreset(root.cam.id, "")
                        if (createdId) root._flashPresetFeedback(root.tr("widget.cameraControl.presetSaved", null, "Preset enregistré"))
                    }
                }
            }

            Flickable {
                Layout.fillWidth: true
                implicitHeight: 36
                contentWidth: presetsRow.implicitWidth
                contentHeight: 36
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                RowLayout {
                    id: presetsRow
                    spacing: 6
                    Repeater {
                        model: root.cam && Array.isArray(root.cam.presets) ? root.cam.presets : []
                        delegate: CamBtn {
                            id: pBtn
                            required property var modelData
                            implicitHeight: 34
                            implicitWidth: Math.max(74, implicitContentWidth + 18)
                            enabled: !root.preview && root.isOnline
                            text: modelData.name || root.tr("camera.presets.defaultName", null, "Preset")
                            property bool _held: false
                            onPressed: _held = false
                            onPressAndHold: {
                                if (root.preview || !root.camService || !root.cam) return
                                _held = true
                                root._touchActivity()
                                if (root.camService.overwritePresetWithCurrent(root.cam.id, modelData.id)) {
                                    root._flashPresetFeedback(root.tr("widget.cameraControl.presetUpdated", { name: modelData.name || "Preset" }, "« " + (modelData.name || "Preset") + " » mis à jour"))
                                }
                            }
                            onClicked: {
                                if (_held) { _held = false; return }
                                root._touchActivity()
                                if (root.camService && root.cam) root.camService.recallPreset(root.cam.id, modelData.id)
                            }
                        }
                    }

                    Text {
                        visible: !root.cam || !Array.isArray(root.cam.presets) || root.cam.presets.length === 0
                        text: root.tr("widget.cameraControl.presetsHint", null, "Tap = rappeler · Appui long = mettre à jour")
                        font.pixelSize: 10
                        color: root.theme.muted
                        Layout.alignment: Qt.AlignVCenter
                        textFormat: Text.PlainText
                    }
                }
            }

            Text {
                visible: !!root._presetFeedback
                text: root._presetFeedback
                font.pixelSize: 10
                font.bold: true
                color: root.theme.accent
                textFormat: Text.PlainText
            }
        }
    }
}
