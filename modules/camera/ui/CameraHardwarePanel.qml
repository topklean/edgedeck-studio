import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../../design" as Design
import "../../../design/Tokens.js" as Tokens
import "../../../studio" as Studio
import "../../../studio/StudioPalette.js" as StudioPalette
import "../Camera.js" as Cam

// Contextual right-hand hardware panel shown in DevicesView when an Insta360 camera is selected.
Flickable {
    id: scroller
    contentWidth: width
    contentHeight: panel.implicitHeight + 16
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    property var colors: StudioPalette.fallback
    readonly property var studioThemeScope: ({ colors: colors })
    property var i18n: null
    property real zoom: 1
    property var camera: null
    property var obsSources: []
    property string lastError: ""
    property string previewCameraId: ""
    property string previewOwnerId: ""
    property string previewMode: "none"
    property int previewRemainingSec: 0
    property string obsPreviewImageData: ""
    property bool obsConnected: false

    readonly property string studioTestOwnerId: "studio_device_test"
    property string cameraSubTab: "control"
    property string _lastCameraId: ""
    readonly property bool isPreviewOwner: !!(camera && previewCameraId === camera.id && previewOwnerId === studioTestOwnerId && previewMode !== "none")
    readonly property bool directPreviewActive: visible && cameraSubTab === "control" && isPreviewOwner && previewMode === "direct"
    readonly property bool obsPreviewActive: visible && cameraSubTab === "control" && isPreviewOwner && previewMode === "obs"
    property string _streamTestErr: ""
    property bool _diagRequested: false

    signal renameRequested(string cameraId, string label)
    signal obsSourceChanged(string cameraId, string sourceName)
    signal autoReleaseChanged(string cameraId, int seconds)
    signal ptzTapStepChanged(string cameraId, real pct)
    signal ptzHoldStepChanged(string cameraId, real pct)
    signal rescanRequested()
    signal acquirePreviewRequested(string cameraId, string ownerId, string mode)
    signal releasePreviewRequested(string cameraId)
    signal powerToggled(string cameraId, bool powerOn)
    signal toggleEnabledRequested(string cameraId, bool enabled)
    signal quickDiagnosticRequested(string cameraId)

    onVisibleChanged: {
        if (!visible && previewOwnerId === studioTestOwnerId && previewCameraId) {
            releasePreviewRequested(previewCameraId)
        }
    }
    onCameraSubTabChanged: {
        scroller.contentY = 0
        if (cameraSubTab !== "control" && previewOwnerId === studioTestOwnerId && previewCameraId) {
            releasePreviewRequested(previewCameraId)
        }
    }
    onCameraChanged: {
        const nextId = camera ? String(camera.id || "") : ""
        const switchedCamera = nextId !== _lastCameraId
        _lastCameraId = nextId
        if (switchedCamera) {
            _streamTestErr = ""
            _diagRequested = false
        }
        if (previewOwnerId === studioTestOwnerId && previewCameraId && (!camera || camera.id !== previewCameraId)) {
            releasePreviewRequested(previewCameraId)
        }
        if (camera && (!camera.online || camera.enabled === false) && (cameraSubTab === "control" || cameraSubTab === "image")) {
            cameraSubTab = "profile"
        } else if (switchedCamera && camera && camera.online && camera.enabled !== false) {
            cameraSubTab = "control"
        }
    }
    Component.onDestruction: {
        if (previewOwnerId === studioTestOwnerId && previewCameraId) {
            releasePreviewRequested(previewCameraId)
        }
    }
    signal toggleTrackingRequested(string cameraId)
    signal framingChanged(string cameraId, string framing)
    signal trackingSpeedChanged(string cameraId, string speed)
    signal modeChanged(string cameraId, string mode)
    signal togglePrivacyRequested(string cameraId)
    signal toggleGesturesRequested(string cameraId)
    signal gestureMaskChanged(string cameraId, int mask)
    signal centerPtzRequested(string cameraId)
    signal stepPtzRequested(string cameraId, string axis, int delta)
    signal setControlRequested(string cameraId, string control, var value)
    signal resetImageControlsRequested(string cameraId)
    signal savePresetRequested(string cameraId, string presetName)
    signal recallPresetRequested(string cameraId, string presetId)
    signal renamePresetRequested(string cameraId, string presetId, string newName)
    signal overwritePresetRequested(string cameraId, string presetId)
    signal deletePresetRequested(string cameraId, string presetId)
    signal removeOfflineRequested(string cameraId)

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

    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    ColumnLayout {
        id: panel
        width: scroller.width
        spacing: 12

        readonly property var cam: scroller.camera
        readonly property bool isOnline: !!(cam && cam.online)
        readonly property bool isEnabled: !!(cam && cam.enabled !== false)
        readonly property var st: cam && cam.state ? cam.state : ({})
        readonly property var caps: cam && cam.capabilities ? cam.capabilities : ({})
        readonly property var ctrls: cam && cam.controls ? cam.controls : ({})

        // 1. Modern contextual header (title + tags below, zero redundant subtitle)
        Design.EdgeSurface {
            Layout.fillWidth: true
            implicitHeight: hdrRow.implicitHeight + 28
            radius: Tokens.cardRadius
            color: scroller.colors.panel
            border.color: scroller.colors.border

            RowLayout {
                id: hdrRow
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        objectName: "selectedCameraTitle"
                        Layout.fillWidth: true
                        text: panel.cam ? (panel.cam.label || panel.cam.modelName) : "Insta360"
                        font.pixelSize: 21
                        font.bold: true
                        color: scroller.colors.text
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 6
                        Rectangle {
                            radius: 6
                            implicitHeight: 22
                            implicitWidth: hdrBadgeTxt.implicitWidth + 14
                            readonly property string stCode: panel.cam ? String(panel.cam.status || "offline") : "offline"
                            color: stCode === "free" ? "#1f3d2b"
                                : stCode === "preview" ? scroller.colors.selected
                                : stCode === "busy" ? "#4a3316"
                                : scroller.colors.surface
                            border.width: 1
                            border.color: stCode === "free" ? "#34d399"
                                : stCode === "preview" ? scroller.colors.accent
                                : stCode === "busy" ? "#f59e0b"
                                : scroller.colors.border
                            Text {
                                id: hdrBadgeTxt
                                anchors.centerIn: parent
                                text: Cam.statusLabel(parent.stCode, (k, p, fb) => scroller.tr(k, p, fb))
                                font.pixelSize: 11
                                font.bold: true
                                color: parent.stCode === "free" ? "#6ee7b7"
                                    : parent.stCode === "preview" ? scroller.colors.accentText
                                    : parent.stCode === "busy" ? "#fcd34d"
                                    : scroller.colors.muted
                                textFormat: Text.PlainText
                            }
                        }
                        Rectangle {
                            visible: !!(panel.cam && panel.cam.modelName)
                            radius: 6
                            implicitHeight: 22
                            implicitWidth: camModelTag.implicitWidth + 14
                            color: scroller.colors.surface
                            border.width: 1
                            border.color: scroller.colors.border
                            Text {
                                id: camModelTag
                                anchors.centerIn: parent
                                font.pixelSize: 11
                                color: scroller.colors.muted
                                text: panel.cam ? String(panel.cam.modelName || "") : ""
                                textFormat: Text.PlainText
                            }
                        }
                        Rectangle {
                            visible: !!(panel.cam && panel.cam.devicePath)
                            radius: 6
                            implicitHeight: 22
                            implicitWidth: camDevTag.implicitWidth + 14
                            color: scroller.colors.surface
                            border.width: 1
                            border.color: scroller.colors.border
                            Text {
                                id: camDevTag
                                anchors.centerIn: parent
                                font.pixelSize: 11
                                color: scroller.colors.muted
                                text: panel.cam ? String(panel.cam.devicePath || "") : ""
                                textFormat: Text.PlainText
                            }
                        }
                        Rectangle {
                            visible: !!(panel.cam && panel.cam.productId)
                            radius: 6
                            implicitHeight: 22
                            implicitWidth: camUsbTag.implicitWidth + 14
                            color: scroller.colors.surface
                            border.width: 1
                            border.color: scroller.colors.border
                            Text {
                                id: camUsbTag
                                anchors.centerIn: parent
                                font.pixelSize: 11
                                color: scroller.colors.muted
                                text: panel.cam && panel.cam.productId ? ("USB " + panel.cam.vendorId + ":" + panel.cam.productId) : ""
                                textFormat: Text.PlainText
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.alignment: Qt.AlignTop
                    spacing: 8
                    Studio.StudioButton {
                        objectName: "cameraPowerToggleBtn"
                        visible: panel.isOnline && panel.isEnabled && !!panel.caps.xuAvailable
                        text: panel.st.privacy
                            ? scroller.tr("camera.power.turnOn", null, "Allumer")
                            : scroller.tr("camera.power.sleep", null, "Mettre en veille")
                        highlighted: !panel.st.privacy
                        onClicked: if (panel.cam) scroller.powerToggled(panel.cam.id, !!panel.st.privacy)
                    }
                    Studio.StudioButton {
                        text: scroller.tr("camera.rescan", null, "Scanner")
                        onClicked: scroller.rescanRequested()
                    }
                }
            }
        }

        // Disabled camera banner
        Rectangle {
            objectName: "cameraDisabledBanner"
            Layout.fillWidth: true
            visible: !!panel.cam && !panel.isEnabled
            implicitHeight: camDisRow.implicitHeight + 16
            radius: 10
            color: scroller.colors.panel
            border.width: 1
            border.color: scroller.colors.border

            RowLayout {
                id: camDisRow
                anchors.fill: parent
                anchors.margins: 10
                spacing: 10
                Text {
                    Layout.fillWidth: true
                    text: scroller.tr("camera.disabledBanner", null, "Caméra désactivée dans ce profil — masquée des widgets, sélecteurs et commandes.")
                    color: scroller.colors.muted
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                }
                Studio.StudioButton {
                    objectName: "cameraReenableBtn"
                    text: scroller.tr("devices.reenableBtn", null, "Réactiver")
                    highlighted: true
                    onClicked: if (panel.cam) scroller.toggleEnabledRequested(panel.cam.id, true)
                }
            }
        }

        // Modern segmented sub-tabs bar for Camera details
        Rectangle {
            objectName: "cameraSubTabsBar"
            Layout.fillWidth: true
            implicitHeight: camTabsRow.implicitHeight + 10
            radius: 10
            color: scroller.colors.bg
            border.width: 1
            border.color: scroller.colors.border

            RowLayout {
                id: camTabsRow
                anchors.fill: parent
                anchors.margins: 5
                spacing: 6

                Repeater {
                    model: [
                        { key: "control", label: scroller.tr("camera.tab.control", null, "Aperçu & Contrôle"), needOnline: true },
                        { key: "image",   label: scroller.tr("camera.tab.image", null, "Image (V4L2)"), needOnline: true },
                        { key: "presets", label: scroller.tr("camera.tab.presets", null, "Presets"), needOnline: false },
                        { key: "profile", label: scroller.tr("camera.tab.profile", null, "Profil & Diagnostic"), needOnline: false }
                    ]
                    delegate: Studio.StudioSegmentedTab {
                        required property var modelData
                        objectName: "cameraSubTab_" + modelData.key
                        colors: scroller.colors
                        text: modelData.label
                        enabled: !modelData.needOnline || (panel.isOnline && panel.isEnabled)
                        active: scroller.cameraSubTab === modelData.key
                        onClicked: scroller.cameraSubTab = modelData.key
                    }
                }
                Item { Layout.fillWidth: true }
            }
        }

        // 1 bis. Live video test & quick hardware diagnostic
        Design.EdgeSurface {
            Layout.fillWidth: true
            visible: panel.isOnline && scroller.cameraSubTab === "control"
            implicitHeight: testCol.implicitHeight + 24
            radius: Tokens.cardRadius
            color: scroller.colors.panel
            border.color: scroller.colors.border

            ColumnLayout {
                id: testCol
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: scroller.tr("camera.test.title", null, "Test vidéo & diagnostic rapide")
                        font.pixelSize: 14
                        font.bold: true
                        color: scroller.colors.text
                        textFormat: Text.PlainText
                    }

                    Studio.StudioButton {
                        objectName: "cameraQuickDiagBtn"
                        text: scroller.tr("camera.test.runDiag", null, "Test matériel")
                        onClicked: {
                            if (!panel.cam) return
                            scroller._diagRequested = true
                            scroller.quickDiagnosticRequested(panel.cam.id)
                        }
                    }

                    Studio.StudioButton {
                        objectName: "cameraTestPreviewBtn"
                        text: scroller.isPreviewOwner
                            ? scroller.tr("camera.test.stopPreview", null, "Arrêter le test")
                            : scroller.tr("camera.test.startPreview", null, "Tester le flux vidéo")
                        highlighted: scroller.isPreviewOwner
                        onClicked: {
                            if (!panel.cam) return
                            scroller._streamTestErr = ""
                            if (scroller.isPreviewOwner) {
                                scroller.releasePreviewRequested(panel.cam.id)
                            } else {
                                scroller.acquirePreviewRequested(panel.cam.id, scroller.studioTestOwnerId, "auto")
                            }
                        }
                    }
                }

                // Quick diagnostic summary banner
                Rectangle {
                    Layout.fillWidth: true
                    visible: scroller._diagRequested
                    implicitHeight: diagSummaryTxt.implicitHeight + 14
                    radius: 8
                    readonly property var diagInfo: Cam.summarizeDiagnostic(panel.cam, (k, p, fb) => scroller.tr(k, p, fb))
                    color: diagInfo.ok ? "#173324" : "#3d2222"
                    border.width: 1
                    border.color: diagInfo.ok ? "#34d399" : "#f87171"

                    Text {
                        id: diagSummaryTxt
                        objectName: "cameraQuickDiagSummary"
                        anchors.fill: parent
                        anchors.margins: 7
                        text: parent.diagInfo.summary
                        font.pixelSize: 12
                        color: parent.diagInfo.ok ? "#a7f3d0" : "#fecaca"
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                    }
                }

                // Live preview viewport (lazy-loaded, single-consumer lock)
                Rectangle {
                    Layout.fillWidth: true
                    visible: scroller.isPreviewOwner
                    implicitHeight: 220
                    radius: 8
                    color: "#090b10"
                    border.width: 1
                    border.color: scroller.colors.border
                    clip: true

                    Loader {
                        id: directTestLoader
                        anchors.fill: parent
                        active: scroller.directPreviewActive
                        source: "CameraDirectPreview.qml"
                        onLoaded: {
                            if (!item || !panel.cam) return
                            item.devicePath = String(panel.cam.devicePath || "")
                            item.productName = String(panel.cam.productName || panel.cam.modelName || "")
                        }
                    }

                    Connections {
                        target: directTestLoader.item
                        ignoreUnknownSignals: true
                        function onStreamError(msg) {
                            scroller._streamTestErr = String(msg || "camera_error")
                        }
                    }

                    Image {
                        anchors.fill: parent
                        visible: scroller.obsPreviewActive && !!scroller.obsPreviewImageData
                        source: scroller.obsPreviewActive ? scroller.obsPreviewImageData : ""
                        fillMode: Image.PreserveAspectFit
                        cache: false
                    }

                    // Overlay status pill (mode + auto-release countdown)
                    Rectangle {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 8
                        radius: 6
                        implicitHeight: 22
                        implicitWidth: previewModeTxt.implicitWidth + 14
                        color: "#cc111827"
                        border.width: 1
                        border.color: scroller.colors.accent

                        Text {
                            id: previewModeTxt
                            anchors.centerIn: parent
                            text: scroller.obsPreviewActive
                                ? scroller.tr("camera.test.modeObs", null, "Miroir OBS")
                                : scroller.tr("camera.test.modeDirect", { sec: scroller.previewRemainingSec }, "Flux direct · " + scroller.previewRemainingSec + " s")
                            font.pixelSize: 11
                            font.bold: true
                            color: "#f8fafc"
                            textFormat: Text.PlainText
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: !!scroller._streamTestErr
                    text: scroller.tr("camera.test.streamError", { error: scroller._streamTestErr }, "Erreur flux vidéo : " + scroller._streamTestErr)
                    font.pixelSize: 11
                    color: "#f87171"
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                }

                Text {
                    Layout.fillWidth: true
                    visible: !scroller.isPreviewOwner
                    text: scroller.tr("camera.test.hint", null, "L’aperçu ouvre temporairement le flux vidéo (libéré automatiquement à la fermeture ou après le délai configuré) et bascule en miroir OBS si OBS utilise déjà la caméra.")
                    font.pixelSize: 11
                    color: scroller.colors.muted
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                }
            }
        }

        // 2. Profile settings (name, OBS mirror source, auto-release delay)
        Design.EdgeSurface {
            Layout.fillWidth: true
            visible: scroller.cameraSubTab === "profile"
            implicitHeight: settingsCol.implicitHeight + 24
            radius: Tokens.cardRadius
            color: scroller.colors.panel
            border.color: scroller.colors.border

            ColumnLayout {
                id: settingsCol
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                Text {
                    text: scroller.tr("camera.settings.title", null, "Configuration du profil")
                    font.pixelSize: 14
                    font.bold: true
                    color: scroller.colors.text
                    textFormat: Text.PlainText
                }

                // Custom label
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        text: scroller.tr("camera.settings.label", null, "Nom affiché")
                        font.pixelSize: 12
                        color: scroller.colors.muted
                        Layout.preferredWidth: 150
                        textFormat: Text.PlainText
                    }
                    TextField {
                        id: labelInput
                        Layout.fillWidth: true
                        implicitHeight: 34
                        font.pixelSize: 13
                        color: scroller.colors.text
                        placeholderTextColor: scroller.colors.muted
                        selectionColor: scroller.colors.accent
                        selectedTextColor: scroller.colors.onAccent
                        selectByMouse: true
                        text: panel.cam ? (panel.cam.customLabel || panel.cam.label || "") : ""
                        placeholderText: panel.cam ? (panel.cam.modelName || "Insta360 Link") : ""
                        background: Studio.StudioControlBackground { owner: labelInput; ink: scroller.colors; down: false; focused: labelInput.activeFocus; radius: 8 }
                        onEditingFinished: if (panel.cam) scroller.renameRequested(panel.cam.id, text)
                    }
                }

                // Optional OBS source for mirror preview fallback
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        text: scroller.tr("camera.settings.obsSource", null, "Source OBS (miroir)")
                        font.pixelSize: 12
                        color: scroller.colors.muted
                        Layout.preferredWidth: 150
                        textFormat: Text.PlainText
                    }
                    TextField {
                        id: obsSourceInput
                        Layout.fillWidth: true
                        implicitHeight: 34
                        font.pixelSize: 13
                        color: scroller.colors.text
                        placeholderTextColor: scroller.colors.muted
                        selectionColor: scroller.colors.accent
                        selectedTextColor: scroller.colors.onAccent
                        selectByMouse: true
                        text: panel.cam ? (panel.cam.obsSource || "") : ""
                        placeholderText: scroller.tr("camera.settings.obsSourcePlaceholder", null, "Ex. Webcam Insta360 (optionnel)")
                        background: Studio.StudioControlBackground { owner: obsSourceInput; ink: scroller.colors; down: false; focused: obsSourceInput.activeFocus; radius: 8 }
                        onEditingFinished: if (panel.cam) scroller.obsSourceChanged(panel.cam.id, text)
                    }
                    Studio.StudioComboBox {
                        visible: Array.isArray(scroller.obsSources) && scroller.obsSources.length > 0
                        Layout.preferredWidth: 170
                        popupZoom: scroller.zoom
                        model: [scroller.tr("camera.settings.pickObs", null, "Choisir OBS…")].concat(scroller.obsSources || [])
                        currentIndex: 0
                        onActivated: idx => {
                            if (idx > 0 && panel.cam) {
                                const chosen = String(scroller.obsSources[idx - 1] || "")
                                obsSourceInput.text = chosen
                                scroller.obsSourceChanged(panel.cam.id, chosen)
                            }
                        }
                    }
                }

                // Auto-release timeout
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        text: scroller.tr("camera.settings.autoRelease", null, "Auto-libération aperçu")
                        font.pixelSize: 12
                        color: scroller.colors.muted
                        Layout.preferredWidth: 150
                        textFormat: Text.PlainText
                    }
                    Studio.StudioSlider {
                        Layout.fillWidth: true
                        from: 15
                        to: 300
                        stepSize: 15
                        value: panel.cam ? (panel.cam.autoReleaseSec || 60) : 60
                        onMoved: if (panel.cam) scroller.autoReleaseChanged(panel.cam.id, Math.round(value))
                    }
                    Text {
                        text: (panel.cam ? (panel.cam.autoReleaseSec || 60) : 60) + " s"
                        font.pixelSize: 12
                        font.bold: true
                        color: scroller.colors.text
                        Layout.preferredWidth: 44
                        horizontalAlignment: Text.AlignRight
                        textFormat: Text.PlainText
                    }
                }

                // PTZ tap step (%)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        text: scroller.tr("camera.settings.ptzTapStep", null, "Pas Pan/Tilt (clic)")
                        font.pixelSize: 12
                        color: scroller.colors.muted
                        Layout.preferredWidth: 150
                        textFormat: Text.PlainText
                    }
                    Studio.StudioSlider {
                        Layout.fillWidth: true
                        from: 0.25
                        to: 5.0
                        stepSize: 0.25
                        value: panel.cam && panel.cam.ptzTapStepPct !== undefined ? panel.cam.ptzTapStepPct : 0.75
                        onMoved: if (panel.cam) scroller.ptzTapStepChanged(panel.cam.id, Math.round(value * 100) / 100)
                    }
                    Text {
                        text: (panel.cam && panel.cam.ptzTapStepPct !== undefined ? panel.cam.ptzTapStepPct : 0.75).toFixed(2) + " %"
                        font.pixelSize: 12
                        font.bold: true
                        color: scroller.colors.text
                        Layout.preferredWidth: 52
                        horizontalAlignment: Text.AlignRight
                        textFormat: Text.PlainText
                    }
                }

                // PTZ continuous hold step (%)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        text: scroller.tr("camera.settings.ptzHoldStep", null, "Pas Pan/Tilt (maintenu)")
                        font.pixelSize: 12
                        color: scroller.colors.muted
                        Layout.preferredWidth: 150
                        textFormat: Text.PlainText
                    }
                    Studio.StudioSlider {
                        Layout.fillWidth: true
                        from: 0.25
                        to: 3.0
                        stepSize: 0.25
                        value: panel.cam && panel.cam.ptzHoldStepPct !== undefined ? panel.cam.ptzHoldStepPct : 0.50
                        onMoved: if (panel.cam) scroller.ptzHoldStepChanged(panel.cam.id, Math.round(value * 100) / 100)
                    }
                    Text {
                        text: (panel.cam && panel.cam.ptzHoldStepPct !== undefined ? panel.cam.ptzHoldStepPct : 0.50).toFixed(2) + " %"
                        font.pixelSize: 12
                        font.bold: true
                        color: scroller.colors.text
                        Layout.preferredWidth: 52
                        horizontalAlignment: Text.AlignRight
                        textFormat: Text.PlainText
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    visible: panel.cam && !panel.isOnline
                    Item { Layout.fillWidth: true }
                    Studio.StudioButton {
                        text: scroller.tr("camera.removeOffline", null, "Oublier cette caméra hors ligne")
                        onClicked: if (panel.cam) scroller.removeOfflineRequested(panel.cam.id)
                    }
                }
            }
        }

        // 3. Quick live controls (no video stream opened)
        Design.EdgeSurface {
            Layout.fillWidth: true
            visible: panel.isOnline && scroller.cameraSubTab === "control"
            implicitHeight: controlsCol.implicitHeight + 24
            radius: Tokens.cardRadius
            color: scroller.colors.panel
            border.color: scroller.colors.border

            ColumnLayout {
                id: controlsCol
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: scroller.tr("camera.controls.title", null, "Contrôles rapides (sans ouvrir le flux vidéo)")
                        font.pixelSize: 14
                        font.bold: true
                        color: scroller.colors.text
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                    }
                    Studio.StudioButton {
                        text: scroller.tr("camera.ptz.center", null, "Centrer")
                        onClicked: if (panel.cam) scroller.centerPtzRequested(panel.cam.id)
                    }
                }

                // Toggles row: AI Tracking + Privacy
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Studio.StudioButton {
                        Layout.fillWidth: false
                        Layout.minimumWidth: 165
                        text: panel.st.tracking
                            ? scroller.tr("camera.tracking.active", null, "Suivi IA : ACTIF")
                            : scroller.tr("camera.tracking.inactive", null, "Suivi IA : Inactif")
                        highlighted: !!panel.st.tracking
                        enabled: !!panel.caps.xuAvailable
                        onClicked: if (panel.cam) scroller.toggleTrackingRequested(panel.cam.id)
                    }
                    Studio.StudioButton {
                        Layout.fillWidth: false
                        Layout.minimumWidth: 165
                        text: panel.st.privacy
                            ? scroller.tr("camera.privacy.active", null, "Mode Privacy : ACTIF")
                            : scroller.tr("camera.privacy.inactive", null, "Mode Privacy : Inactif")
                        highlighted: !!panel.st.privacy
                        enabled: !!panel.caps.xuAvailable
                        onClicked: if (panel.cam) scroller.togglePrivacyRequested(panel.cam.id)
                    }
                    Item { Layout.fillWidth: true }
                }

                // Framing & Smart Mode selectors
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            text: scroller.tr("camera.framing.label", null, "Cadrage Suivi IA")
                            font.pixelSize: 11
                            color: scroller.colors.muted
                            textFormat: Text.PlainText
                        }
                        Studio.StudioComboBox {
                            Layout.fillWidth: true
                            popupZoom: scroller.zoom
                            enabled: !!panel.caps.xuAvailable
                            model: Cam.FRAMINGS.map(f => scroller.tr(f.labelKey, null, f.fallback))
                            currentIndex: {
                                const idx = Cam.FRAMINGS.findIndex(f => f.id === (panel.st.framing || "half_body"))
                                return idx >= 0 ? idx : 1
                            }
                            onActivated: idx => {
                                if (panel.cam && idx >= 0 && idx < Cam.FRAMINGS.length)
                                    scroller.framingChanged(panel.cam.id, Cam.FRAMINGS[idx].id)
                            }
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            text: scroller.tr("camera.xu.trackingSpeed", null, "Vitesse du Suivi IA")
                            font.pixelSize: 11
                            color: scroller.colors.muted
                            textFormat: Text.PlainText
                        }
                        Studio.StudioComboBox {
                            Layout.fillWidth: true
                            popupZoom: scroller.zoom
                            enabled: !!panel.caps.xuAvailable
                            readonly property var speeds: ["slow", "normal", "fast"]
                            model: [
                                scroller.tr("camera.xu.speedSlow", null, "Lent"),
                                scroller.tr("camera.xu.speedNormal", null, "Normal"),
                                scroller.tr("camera.xu.speedFast", null, "Rapide")
                            ]
                            currentIndex: Math.max(0, speeds.indexOf(String(panel.st.trackingSpeed || "normal")))
                            onActivated: idx => {
                                if (panel.cam && idx >= 0 && idx < speeds.length)
                                    scroller.trackingSpeedChanged(panel.cam.id, speeds[idx])
                            }
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            text: scroller.tr("camera.mode.label", null, "Mode intelligent")
                            font.pixelSize: 11
                            color: scroller.colors.muted
                            textFormat: Text.PlainText
                        }
                        Studio.StudioComboBox {
                            Layout.fillWidth: true
                            popupZoom: scroller.zoom
                            enabled: !!panel.caps.xuAvailable
                            model: Cam.MODES.map(m => scroller.tr(m.labelKey, null, m.fallback))
                            currentIndex: {
                                const cur = panel.st.mode === "tracking" ? "normal" : (panel.st.mode || "normal")
                                const idx = Cam.MODES.findIndex(m => m.id === cur)
                                return idx >= 0 ? idx : 0
                            }
                            onActivated: idx => {
                                if (panel.cam && idx >= 0 && idx < Cam.MODES.length)
                                    scroller.modeChanged(panel.cam.id, Cam.MODES[idx].id)
                            }
                        }
                    }
                }

                // Gesture recognition (global toggle + individual bitmask switches)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: gestureCol.implicitHeight + 16
                    radius: 8
                    color: scroller.colors.surface
                    border.width: 1
                    border.color: scroller.colors.border
                    visible: !!panel.caps.xuAvailable

                    ColumnLayout {
                        id: gestureCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                Layout.fillWidth: true
                                text: scroller.tr("camera.gestures.title", null, "Reconnaissance de gestes")
                                font.pixelSize: 12
                                font.bold: true
                                color: scroller.colors.text
                                textFormat: Text.PlainText
                            }
                            Studio.StudioSwitch {
                                checked: !!panel.st.gesturesEnabled
                                onToggled: if (panel.cam) scroller.toggleGesturesRequested(panel.cam.id)
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12
                            Studio.StudioSwitch {
                                text: scroller.tr("camera.gestures.tracking", null, "Suivi IA")
                                checked: !!panel.st.gestureTracking
                                onToggled: {
                                    if (!panel.cam) return
                                    const cur = Number(panel.st.gestureMask || 0) & 0x0E
                                    const next = checked ? (cur | 0x02) : (cur & ~0x02)
                                    scroller.gestureMaskChanged(panel.cam.id, next)
                                }
                            }
                            Studio.StudioSwitch {
                                text: scroller.tr("camera.gestures.zoom", null, "Zoom")
                                checked: !!panel.st.gestureZoom
                                onToggled: {
                                    if (!panel.cam) return
                                    const cur = Number(panel.st.gestureMask || 0) & 0x0E
                                    const next = checked ? (cur | 0x04) : (cur & ~0x04)
                                    scroller.gestureMaskChanged(panel.cam.id, next)
                                }
                            }
                            Studio.StudioSwitch {
                                text: scroller.tr("camera.gestures.whiteboard", null, "Whiteboard")
                                checked: !!panel.st.gestureWhiteboard
                                onToggled: {
                                    if (!panel.cam) return
                                    const cur = Number(panel.st.gestureMask || 0) & 0x0E
                                    const next = checked ? (cur | 0x08) : (cur & ~0x08)
                                    scroller.gestureMaskChanged(panel.cam.id, next)
                                }
                            }
                        }
                    }
                }

                // Modern 3x3 Directional PTZ Pad + Vertical Zoom Column
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: ptzStudioRow.implicitHeight + 24
                    radius: 10
                    color: scroller.colors.surface
                    border.width: 1
                    border.color: scroller.colors.border

                    RowLayout {
                        id: ptzStudioRow
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 18

                        // 3x3 Directional Pad
                        GridLayout {
                            columns: 3
                            rowSpacing: 6
                            columnSpacing: 6

                            Item { Layout.preferredWidth: 44; Layout.preferredHeight: 44 }
                            Studio.StudioButton {
                                objectName: "cameraPtzTiltUpBtn"
                                Layout.preferredWidth: 44; Layout.preferredHeight: 44
                                text: "▲"
                                enabled: !!panel.caps.tilt
                                onClicked: if (panel.cam) scroller.stepPtzRequested(panel.cam.id, "tilt", 1)
                            }
                            Item { Layout.preferredWidth: 44; Layout.preferredHeight: 44 }

                            Studio.StudioButton {
                                objectName: "cameraPtzPanLeftBtn"
                                Layout.preferredWidth: 44; Layout.preferredHeight: 44
                                text: "◀"
                                enabled: !!panel.caps.pan
                                onClicked: if (panel.cam) scroller.stepPtzRequested(panel.cam.id, "pan", -1)
                            }
                            Studio.StudioButton {
                                objectName: "cameraPtzCenterBtn"
                                Layout.preferredWidth: 44; Layout.preferredHeight: 44
                                text: "⌖"
                                highlighted: true
                                onClicked: if (panel.cam) scroller.centerPtzRequested(panel.cam.id)
                            }
                            Studio.StudioButton {
                                objectName: "cameraPtzPanRightBtn"
                                Layout.preferredWidth: 44; Layout.preferredHeight: 44
                                text: "▶"
                                enabled: !!panel.caps.pan
                                onClicked: if (panel.cam) scroller.stepPtzRequested(panel.cam.id, "pan", 1)
                            }

                            Item { Layout.preferredWidth: 44; Layout.preferredHeight: 44 }
                            Studio.StudioButton {
                                objectName: "cameraPtzTiltDownBtn"
                                Layout.preferredWidth: 44; Layout.preferredHeight: 44
                                text: "▼"
                                enabled: !!panel.caps.tilt
                                onClicked: if (panel.cam) scroller.stepPtzRequested(panel.cam.id, "tilt", -1)
                            }
                            Item { Layout.preferredWidth: 44; Layout.preferredHeight: 44 }
                        }

                        // Vertical Zoom Column
                        ColumnLayout {
                            spacing: 6
                            Layout.alignment: Qt.AlignVCenter
                            Studio.StudioButton {
                                objectName: "cameraPtzZoomInBtn"
                                Layout.preferredWidth: 48; Layout.preferredHeight: 44
                                text: "+"
                                enabled: !!panel.caps.zoom
                                onClicked: if (panel.cam) scroller.stepPtzRequested(panel.cam.id, "zoom", 1)
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: Cam.formatAxisPercent(panel.ctrls.zoom, panel.st.zoom)
                                font.pixelSize: 12
                                font.bold: true
                                color: scroller.colors.accentText
                                textFormat: Text.PlainText
                            }
                            Studio.StudioButton {
                                objectName: "cameraPtzZoomOutBtn"
                                Layout.preferredWidth: 48; Layout.preferredHeight: 44
                                text: "−"
                                enabled: !!panel.caps.zoom
                                onClicked: if (panel.cam) scroller.stepPtzRequested(panel.cam.id, "zoom", -1)
                            }
                        }

                        // Live PTZ telemetry readout
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 6
                            Text {
                                text: scroller.tr("camera.readout.ptz", {
                                    pan: Cam.formatAxisPercent(panel.ctrls.pan, panel.st.pan),
                                    tilt: Cam.formatAxisPercent(panel.ctrls.tilt, panel.st.tilt),
                                    zoom: Cam.formatAxisPercent(panel.ctrls.zoom, panel.st.zoom)
                                }, "Pan : " + Cam.formatAxisPercent(panel.ctrls.pan, panel.st.pan)
                                    + "  ·  Tilt : " + Cam.formatAxisPercent(panel.ctrls.tilt, panel.st.tilt)
                                    + "  ·  Zoom : " + Cam.formatAxisPercent(panel.ctrls.zoom, panel.st.zoom))
                                font.pixelSize: 12
                                font.bold: true
                                color: scroller.colors.text
                                wrapMode: Text.Wrap
                                textFormat: Text.PlainText
                            }
                            Text {
                                Layout.fillWidth: true
                                text: scroller.tr("camera.wakeHint", null, "Note : en veille matérielle, la caméra ne s’active que lorsqu’une application (OBS, aperçu…) ouvre le flux vidéo ou que le mode Privacy est désactivé.")
                                font.pixelSize: 11
                                color: scroller.colors.muted
                                wrapMode: Text.Wrap
                                textFormat: Text.PlainText
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: !!scroller.lastError
                    text: scroller.tr("camera.errorPrefix", { error: scroller.lastError }, "Dernière erreur matérielle : " + scroller.lastError)
                    font.pixelSize: 11
                    color: "#f87171"
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                }
            }
        }

        // 3 bis. V4L2 Image, Exposure, Focus & White Balance controls
        Design.EdgeSurface {
            Layout.fillWidth: true
            readonly property bool hasAnyImageCtrl: !!(panel.ctrls.focus_auto || panel.ctrls.focus || panel.ctrls.exposure_auto || panel.ctrls.exposure || panel.ctrls.gain || panel.ctrls.sharpness || panel.ctrls.power_line_frequency || panel.ctrls.backlight_compensation || panel.ctrls.wb_auto || panel.ctrls.wb_temp || panel.ctrls.brightness || panel.ctrls.contrast || panel.ctrls.saturation)
            visible: panel.isOnline && scroller.cameraSubTab === "image" && !hasAnyImageCtrl
            implicitHeight: noImgCtrlTxt.implicitHeight + 24
            radius: Tokens.cardRadius
            color: scroller.colors.panel
            border.color: scroller.colors.border
            Text {
                id: noImgCtrlTxt
                anchors.fill: parent
                anchors.margins: 12
                text: scroller.tr("camera.diag.noControls", null, "Aucun contrôle exposé")
                font.pixelSize: 12
                color: scroller.colors.muted
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
            }
        }

        Design.EdgeSurface {
            Layout.fillWidth: true
            readonly property bool hasAnyImageCtrl: !!(panel.ctrls.focus_auto || panel.ctrls.focus || panel.ctrls.exposure_auto || panel.ctrls.exposure || panel.ctrls.gain || panel.ctrls.sharpness || panel.ctrls.power_line_frequency || panel.ctrls.backlight_compensation || panel.ctrls.wb_auto || panel.ctrls.wb_temp || panel.ctrls.brightness || panel.ctrls.contrast || panel.ctrls.saturation)
            visible: panel.isOnline && scroller.cameraSubTab === "image" && hasAnyImageCtrl
            implicitHeight: imageCtrlCol.implicitHeight + 24
            radius: Tokens.cardRadius
            color: scroller.colors.panel
            border.color: scroller.colors.border

            ColumnLayout {
                id: imageCtrlCol
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: scroller.tr("camera.image.title", null, "Image, Focus & Balance des blancs (V4L2)")
                        font.pixelSize: 14
                        font.bold: true
                        color: scroller.colors.text
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                    }
                    Studio.StudioButton {
                        text: scroller.tr("camera.image.reset", null, "Réinitialiser")
                        onClicked: if (panel.cam) scroller.resetImageControlsRequested(panel.cam.id)
                    }
                }

                // Focus auto + manual focus slider
                RowLayout {
                    Layout.fillWidth: true
                    visible: !!panel.ctrls.focus_auto
                    spacing: 8
                    Text {
                        text: scroller.tr("camera.image.focusAuto", null, "Focus automatique")
                        font.pixelSize: 12
                        color: scroller.colors.muted
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                    }
                    Studio.StudioSwitch {
                        checked: !!panel.st.focus_auto
                        onToggled: if (panel.cam) scroller.setControlRequested(panel.cam.id, "focus_auto", checked)
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: !!panel.ctrls.focus
                    spacing: 8
                    Text {
                        text: scroller.tr("camera.image.focus", null, "Focus manuel")
                        font.pixelSize: 12
                        color: scroller.colors.muted
                        Layout.preferredWidth: 150
                        textFormat: Text.PlainText
                    }
                    Studio.StudioSlider {
                        Layout.fillWidth: true
                        from: panel.ctrls.focus ? panel.ctrls.focus.min : 0
                        to: panel.ctrls.focus ? panel.ctrls.focus.max : 100
                        stepSize: panel.ctrls.focus ? Math.max(1, panel.ctrls.focus.step) : 1
                        value: panel.st.focus !== undefined ? panel.st.focus : (panel.ctrls.focus ? panel.ctrls.focus.value : 0)
                        onMoved: if (panel.cam) scroller.setControlRequested(panel.cam.id, "focus", Math.round(value))
                    }
                    Text {
                        text: String(Math.round(panel.st.focus !== undefined ? panel.st.focus : 0))
                        font.pixelSize: 12
                        font.bold: true
                        color: scroller.colors.text
                        Layout.preferredWidth: 52
                        horizontalAlignment: Text.AlignRight
                        textFormat: Text.PlainText
                    }
                }

                // White balance auto + temperature slider
                RowLayout {
                    Layout.fillWidth: true
                    visible: !!panel.ctrls.wb_auto
                    spacing: 8
                    Text {
                        text: scroller.tr("camera.image.wbAuto", null, "Balance des blancs auto")
                        font.pixelSize: 12
                        color: scroller.colors.muted
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                    }
                    Studio.StudioSwitch {
                        checked: !!panel.st.wb_auto
                        onToggled: if (panel.cam) scroller.setControlRequested(panel.cam.id, "wb_auto", checked)
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: !!panel.ctrls.wb_temp
                    spacing: 8
                    Text {
                        text: scroller.tr("camera.image.wbTemp", null, "Température (K)")
                        font.pixelSize: 12
                        color: scroller.colors.muted
                        Layout.preferredWidth: 150
                        textFormat: Text.PlainText
                    }
                    Studio.StudioSlider {
                        Layout.fillWidth: true
                        from: panel.ctrls.wb_temp ? panel.ctrls.wb_temp.min : 2000
                        to: panel.ctrls.wb_temp ? panel.ctrls.wb_temp.max : 10000
                        stepSize: panel.ctrls.wb_temp ? Math.max(1, panel.ctrls.wb_temp.step) : 100
                        value: panel.st.wb_temp !== undefined ? panel.st.wb_temp : (panel.ctrls.wb_temp ? panel.ctrls.wb_temp.value : 4500)
                        onMoved: if (panel.cam) scroller.setControlRequested(panel.cam.id, "wb_temp", Math.round(value))
                    }
                    Text {
                        text: String(Math.round(panel.st.wb_temp !== undefined ? panel.st.wb_temp : 4500)) + " K"
                        font.pixelSize: 12
                        font.bold: true
                        color: scroller.colors.text
                        Layout.preferredWidth: 52
                        horizontalAlignment: Text.AlignRight
                        textFormat: Text.PlainText
                    }
                }

                // Brightness
                RowLayout {
                    Layout.fillWidth: true
                    visible: !!panel.ctrls.brightness
                    spacing: 8
                    Text {
                        text: scroller.tr("camera.image.brightness", null, "Luminosité")
                        font.pixelSize: 12
                        color: scroller.colors.muted
                        Layout.preferredWidth: 150
                        textFormat: Text.PlainText
                    }
                    Studio.StudioSlider {
                        Layout.fillWidth: true
                        from: panel.ctrls.brightness ? panel.ctrls.brightness.min : 0
                        to: panel.ctrls.brightness ? panel.ctrls.brightness.max : 100
                        stepSize: panel.ctrls.brightness ? Math.max(1, panel.ctrls.brightness.step) : 1
                        value: panel.st.brightness !== undefined ? panel.st.brightness : (panel.ctrls.brightness ? panel.ctrls.brightness.value : 0)
                        onMoved: if (panel.cam) scroller.setControlRequested(panel.cam.id, "brightness", Math.round(value))
                    }
                    Text {
                        text: String(Math.round(panel.st.brightness !== undefined ? panel.st.brightness : 0))
                        font.pixelSize: 12
                        font.bold: true
                        color: scroller.colors.text
                        Layout.preferredWidth: 52
                        horizontalAlignment: Text.AlignRight
                        textFormat: Text.PlainText
                    }
                }

                // Contrast
                RowLayout {
                    Layout.fillWidth: true
                    visible: !!panel.ctrls.contrast
                    spacing: 8
                    Text {
                        text: scroller.tr("camera.image.contrast", null, "Contraste")
                        font.pixelSize: 12
                        color: scroller.colors.muted
                        Layout.preferredWidth: 150
                        textFormat: Text.PlainText
                    }
                    Studio.StudioSlider {
                        Layout.fillWidth: true
                        from: panel.ctrls.contrast ? panel.ctrls.contrast.min : 0
                        to: panel.ctrls.contrast ? panel.ctrls.contrast.max : 100
                        stepSize: panel.ctrls.contrast ? Math.max(1, panel.ctrls.contrast.step) : 1
                        value: panel.st.contrast !== undefined ? panel.st.contrast : (panel.ctrls.contrast ? panel.ctrls.contrast.value : 0)
                        onMoved: if (panel.cam) scroller.setControlRequested(panel.cam.id, "contrast", Math.round(value))
                    }
                    Text {
                        text: String(Math.round(panel.st.contrast !== undefined ? panel.st.contrast : 0))
                        font.pixelSize: 12
                        font.bold: true
                        color: scroller.colors.text
                        Layout.preferredWidth: 52
                        horizontalAlignment: Text.AlignRight
                        textFormat: Text.PlainText
                    }
                }

                // Saturation
                RowLayout {
                    Layout.fillWidth: true
                    visible: !!panel.ctrls.saturation
                    spacing: 8
                    Text {
                        text: scroller.tr("camera.image.saturation", null, "Saturation")
                        font.pixelSize: 12
                        color: scroller.colors.muted
                        Layout.preferredWidth: 150
                        textFormat: Text.PlainText
                    }
                    Studio.StudioSlider {
                        Layout.fillWidth: true
                        from: panel.ctrls.saturation ? panel.ctrls.saturation.min : 0
                        to: panel.ctrls.saturation ? panel.ctrls.saturation.max : 100
                        stepSize: panel.ctrls.saturation ? Math.max(1, panel.ctrls.saturation.step) : 1
                        value: panel.st.saturation !== undefined ? panel.st.saturation : (panel.ctrls.saturation ? panel.ctrls.saturation.value : 0)
                        onMoved: if (panel.cam) scroller.setControlRequested(panel.cam.id, "saturation", Math.round(value))
                    }
                    Text {
                        text: String(Math.round(panel.st.saturation !== undefined ? panel.st.saturation : 0))
                        font.pixelSize: 12
                        font.bold: true
                        color: scroller.colors.text
                        Layout.preferredWidth: 52
                        horizontalAlignment: Text.AlignRight
                        textFormat: Text.PlainText
                    }
                }

                // Exposure auto + manual exposure + exposure auto priority + gain
                RowLayout {
                    Layout.fillWidth: true
                    visible: !!panel.ctrls.exposure_auto
                    spacing: 8
                    Text {
                        text: scroller.tr("camera.image.exposureAuto", null, "Exposition automatique")
                        font.pixelSize: 12
                        color: scroller.colors.muted
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                    }
                    Studio.StudioSwitch {
                        checked: !!panel.st.exposure_auto
                        onToggled: if (panel.cam) scroller.setControlRequested(panel.cam.id, "exposure_auto", checked)
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: !!panel.ctrls.exposure
                    spacing: 8
                    Text {
                        text: scroller.tr("camera.image.exposure", null, "Temps d’exposition")
                        font.pixelSize: 12
                        color: scroller.colors.muted
                        Layout.preferredWidth: 150
                        textFormat: Text.PlainText
                    }
                    Studio.StudioSlider {
                        Layout.fillWidth: true
                        from: panel.ctrls.exposure ? panel.ctrls.exposure.min : 1
                        to: panel.ctrls.exposure ? panel.ctrls.exposure.max : 5000
                        stepSize: panel.ctrls.exposure ? Math.max(1, panel.ctrls.exposure.step) : 1
                        value: panel.st.exposure !== undefined ? panel.st.exposure : (panel.ctrls.exposure ? panel.ctrls.exposure.value : 166)
                        onMoved: if (panel.cam) scroller.setControlRequested(panel.cam.id, "exposure", Math.round(value))
                    }
                    Text {
                        text: String(Math.round(panel.st.exposure !== undefined ? panel.st.exposure : 0))
                        font.pixelSize: 12
                        font.bold: true
                        color: scroller.colors.text
                        Layout.preferredWidth: 52
                        horizontalAlignment: Text.AlignRight
                        textFormat: Text.PlainText
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: !!panel.ctrls.exposure_auto_priority
                    spacing: 8
                    Text {
                        text: scroller.tr("camera.image.exposurePriority", null, "Priorité exposition (FPS variable)")
                        font.pixelSize: 12
                        color: scroller.colors.muted
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                    }
                    Studio.StudioSwitch {
                        checked: !!panel.st.exposure_auto_priority
                        onToggled: if (panel.cam) scroller.setControlRequested(panel.cam.id, "exposure_auto_priority", checked)
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: !!panel.ctrls.gain
                    spacing: 8
                    Text {
                        text: scroller.tr("camera.image.gain", null, "Gain (ISO)")
                        font.pixelSize: 12
                        color: scroller.colors.muted
                        Layout.preferredWidth: 150
                        textFormat: Text.PlainText
                    }
                    Studio.StudioSlider {
                        Layout.fillWidth: true
                        from: panel.ctrls.gain ? panel.ctrls.gain.min : 0
                        to: panel.ctrls.gain ? panel.ctrls.gain.max : 100
                        stepSize: panel.ctrls.gain ? Math.max(1, panel.ctrls.gain.step) : 1
                        value: panel.st.gain !== undefined ? panel.st.gain : (panel.ctrls.gain ? panel.ctrls.gain.value : 0)
                        onMoved: if (panel.cam) scroller.setControlRequested(panel.cam.id, "gain", Math.round(value))
                    }
                    Text {
                        text: String(Math.round(panel.st.gain !== undefined ? panel.st.gain : 0))
                        font.pixelSize: 12
                        font.bold: true
                        color: scroller.colors.text
                        Layout.preferredWidth: 52
                        horizontalAlignment: Text.AlignRight
                        textFormat: Text.PlainText
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: !!panel.ctrls.sharpness
                    spacing: 8
                    Text {
                        text: scroller.tr("camera.image.sharpness", null, "Netteté")
                        font.pixelSize: 12
                        color: scroller.colors.muted
                        Layout.preferredWidth: 150
                        textFormat: Text.PlainText
                    }
                    Studio.StudioSlider {
                        Layout.fillWidth: true
                        from: panel.ctrls.sharpness ? panel.ctrls.sharpness.min : 0
                        to: panel.ctrls.sharpness ? panel.ctrls.sharpness.max : 100
                        stepSize: panel.ctrls.sharpness ? Math.max(1, panel.ctrls.sharpness.step) : 1
                        value: panel.st.sharpness !== undefined ? panel.st.sharpness : (panel.ctrls.sharpness ? panel.ctrls.sharpness.value : 0)
                        onMoved: if (panel.cam) scroller.setControlRequested(panel.cam.id, "sharpness", Math.round(value))
                    }
                    Text {
                        text: String(Math.round(panel.st.sharpness !== undefined ? panel.st.sharpness : 0))
                        font.pixelSize: 12
                        font.bold: true
                        color: scroller.colors.text
                        Layout.preferredWidth: 52
                        horizontalAlignment: Text.AlignRight
                        textFormat: Text.PlainText
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: !!panel.ctrls.backlight_compensation
                    spacing: 8
                    Text {
                        text: scroller.tr("camera.image.backlight", null, "Compensation contre-jour")
                        font.pixelSize: 12
                        color: scroller.colors.muted
                        Layout.preferredWidth: 150
                        textFormat: Text.PlainText
                    }
                    Studio.StudioSlider {
                        Layout.fillWidth: true
                        from: panel.ctrls.backlight_compensation ? panel.ctrls.backlight_compensation.min : 0
                        to: panel.ctrls.backlight_compensation ? panel.ctrls.backlight_compensation.max : 1
                        stepSize: panel.ctrls.backlight_compensation ? Math.max(1, panel.ctrls.backlight_compensation.step) : 1
                        value: panel.st.backlight_compensation !== undefined ? panel.st.backlight_compensation : 0
                        onMoved: if (panel.cam) scroller.setControlRequested(panel.cam.id, "backlight_compensation", Math.round(value))
                    }
                    Text {
                        text: String(Math.round(panel.st.backlight_compensation !== undefined ? panel.st.backlight_compensation : 0))
                        font.pixelSize: 12
                        font.bold: true
                        color: scroller.colors.text
                        Layout.preferredWidth: 52
                        horizontalAlignment: Text.AlignRight
                        textFormat: Text.PlainText
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: !!panel.ctrls.power_line_frequency
                    spacing: 8
                    Text {
                        text: scroller.tr("camera.image.antiFlicker", null, "Anti-scintillement")
                        font.pixelSize: 12
                        color: scroller.colors.muted
                        Layout.preferredWidth: 150
                        textFormat: Text.PlainText
                    }
                    Studio.StudioComboBox {
                        Layout.fillWidth: true
                        popupZoom: scroller.zoom
                        model: [
                            scroller.tr("camera.image.flickerOff", null, "Désactivé"),
                            "50 Hz",
                            "60 Hz"
                        ]
                        currentIndex: Math.max(0, Math.min(2, Number(panel.st.power_line_frequency !== undefined ? panel.st.power_line_frequency : 1)))
                        onActivated: idx => { if (panel.cam) scroller.setControlRequested(panel.cam.id, "power_line_frequency", idx) }
                    }
                }
            }
        }

        // 4. Named Presets card
        Design.EdgeSurface {
            Layout.fillWidth: true
            visible: scroller.cameraSubTab === "presets"
            implicitHeight: presetsCol.implicitHeight + 24
            radius: Tokens.cardRadius
            color: scroller.colors.panel
            border.color: scroller.colors.border

            ColumnLayout {
                id: presetsCol
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                Text {
                    text: scroller.tr("camera.presets.title", null, "Presets de position (stockés dans le profil)")
                    font.pixelSize: 14
                    font.bold: true
                    color: scroller.colors.text
                    textFormat: Text.PlainText
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    TextField {
                        id: newPresetName
                        Layout.fillWidth: true
                        implicitHeight: 34
                        font.pixelSize: 13
                        color: scroller.colors.text
                        placeholderTextColor: scroller.colors.muted
                        selectionColor: scroller.colors.accent
                        selectedTextColor: scroller.colors.onAccent
                        selectByMouse: true
                        placeholderText: scroller.tr("camera.presets.namePlaceholder", null, "Nom du preset (ex. Face, Bureau, Plan large)…")
                        background: Studio.StudioControlBackground { owner: newPresetName; ink: scroller.colors; down: false; focused: newPresetName.activeFocus; radius: 8 }
                    }
                    Studio.StudioButton {
                        objectName: "cameraSavePresetBtn"
                        text: scroller.tr("camera.presets.saveCurrent", null, "+ Enregistrer la position")
                        enabled: !!panel.cam
                        onClicked: {
                            if (!panel.cam) return
                            scroller.savePresetRequested(panel.cam.id, newPresetName.text)
                            newPresetName.text = ""
                        }
                    }
                }

                Repeater {
                    model: panel.cam && Array.isArray(panel.cam.presets) ? panel.cam.presets : []
                    delegate: Rectangle {
                        id: presetRow
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: presetInner.implicitHeight + 14
                        radius: 8
                        color: scroller.colors.surface
                        border.width: 1
                        border.color: scroller.colors.border

                        RowLayout {
                            id: presetInner
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 8

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                TextField {
                                    id: presetNameEdit
                                    Layout.fillWidth: true
                                    implicitHeight: 28
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: scroller.colors.text
                                    selectionColor: scroller.colors.accent
                                    selectedTextColor: scroller.colors.onAccent
                                    selectByMouse: true
                                    text: presetRow.modelData.name
                                    background: Studio.StudioControlBackground { owner: presetNameEdit; ink: scroller.colors; down: false; focused: presetNameEdit.activeFocus; radius: 6 }
                                    onEditingFinished: {
                                        if (panel.cam && text.trim() && text.trim() !== presetRow.modelData.name)
                                            scroller.renamePresetRequested(panel.cam.id, presetRow.modelData.id, text.trim())
                                    }
                                }
                                Text {
                                    text: scroller.tr("camera.presets.summary", {
                                        pan: presetRow.modelData.pan,
                                        tilt: presetRow.modelData.tilt,
                                        zoom: presetRow.modelData.zoom
                                    }, "Pan " + presetRow.modelData.pan + " · Tilt " + presetRow.modelData.tilt + " · Zoom " + presetRow.modelData.zoom)
                                        + (presetRow.modelData.tracking ? (" · " + scroller.tr("camera.badge.trackingOn", null, "Suivi IA")) : "")
                                    font.pixelSize: 11
                                    color: scroller.colors.muted
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                            }

                            Studio.StudioButton {
                                text: scroller.tr("camera.presets.recall", null, "Rappeler")
                                enabled: panel.isOnline
                                onClicked: if (panel.cam) scroller.recallPresetRequested(panel.cam.id, presetRow.modelData.id)
                            }
                            Studio.StudioButton {
                                text: scroller.tr("camera.presets.update", null, "Maj")
                                enabled: panel.isOnline
                                onClicked: if (panel.cam) scroller.overwritePresetRequested(panel.cam.id, presetRow.modelData.id)
                            }
                            Studio.StudioButton {
                                text: "✕"
                                onClicked: if (panel.cam) scroller.deletePresetRequested(panel.cam.id, presetRow.modelData.id)
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: !panel.cam || !Array.isArray(panel.cam.presets) || panel.cam.presets.length === 0
                    text: scroller.tr("camera.presets.empty", null, "Aucun preset enregistré. Cadre la caméra puis clique sur « + Enregistrer la position ».")
                    font.pixelSize: 11
                    color: scroller.colors.muted
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                }
            }
        }

        // 5. Dynamic hardware diagnostics (V4L2 controls & UVC XU GUIDs)
        Studio.StudioFold {
            Layout.fillWidth: true
            visible: panel.isOnline && scroller.cameraSubTab === "profile"
            expanded: true
            title: scroller.tr("camera.diag.title", null, "Capacités & diagnostic V4L2 / UVC XU")

            Text {
                Layout.fillWidth: true
                text: {
                    if (!panel.cam) return ""
                    const ctrlNames = Object.keys(panel.ctrls)
                    const stepLbl = scroller.tr("camera.diag.step", null, "pas")
                    const ctrlLines = ctrlNames.map(k => {
                        const c = panel.ctrls[k]
                        return "• " + k + " : " + c.value + " [" + c.min + " .. " + c.max + ", " + stepLbl + " " + c.step + "]"
                    })
                    const unitLbl = scroller.tr("camera.diag.unit", null, "Unité")
                    const xuLines = (panel.cam.xuUnits || []).map(u =>
                        "• " + unitLbl + " " + u.unitId + " : " + u.guid + " (" + u.numControls + " ctrl, bm=" + (u.bmControls || "-") + ")"
                    )
                    return "V4L2 (" + ctrlNames.length + ") :\n"
                        + (ctrlLines.length > 0 ? ctrlLines.join("\n") : ("  " + scroller.tr("camera.diag.noControls", null, "Aucun contrôle exposé")))
                        + "\n\nUVC Extension Units (" + xuLines.length + ", " + scroller.tr("camera.diag.activeUnit", null, "unité active") + " = " + (panel.cam.xuUnitId || 0) + ") :\n"
                        + (xuLines.length > 0 ? xuLines.join("\n") : ("  " + scroller.tr("camera.diag.noXu", null, "Aucune Extension Unit détectée")))
                }
                font.pixelSize: 11
                color: scroller.colors.muted
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
            }
        }
    }
}
