import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens
import "../design" as Design
import "ObsMacro.js" as ObsMacro

Item {
    id: tile
    required property var theme
    property var i18n: null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    function trn(baseKey, count, params, fallbackOne, fallbackOther) {
        if (i18n && typeof i18n.tn === "function") return i18n.tn(baseKey, count, params, fallbackOne, fallbackOther)
        const p = Object.assign({ count: count }, params || {})
        return tr(baseKey, p, Math.abs(Number(count)) === 1 ? fallbackOne : fallbackOther)
    }
    property string widgetId: ""
    property var obs: ({})
    property bool obsBusy: false
    property var obsMacro: ({})
    property string label: ""
    property string preferencesJson: "{}"
    property string titleVAlign: ""
    property int valueSize: 16
    property bool frameless: false
    property bool preview: false
    signal runRequested(string widgetId, var steps)
    signal cancelRequested()

    readonly property var prefs: JSON.parse(ObsMacro.preferences(preferencesJson))
    readonly property var allSteps: Array.isArray(prefs.steps) ? prefs.steps : []
    readonly property var readySteps: ObsMacro.runnableSteps(allSteps)
    readonly property bool configured: readySteps.length > 0
    readonly property bool needsObsConnection: readySteps.some(s => s.type !== "delay")
    readonly property string iconId: prefs.icon
    readonly property string customImageUrl: ObsMacro.imageUrl(prefs.imagePath)
    readonly property bool hasCustomImage: customImageUrl.length > 0
    readonly property bool showTitle: prefs.showTitle !== false
    readonly property string effectiveVAlign: titleVAlign === "top" || titleVAlign === "center" || titleVAlign === "bottom"
        ? titleVAlign
        : (hasCustomImage && customPhoto.status === Image.Ready ? "bottom" : "center")

    readonly property var sourceData: preview ? ({obs_connected:true}) : (obs || ({}))
    readonly property bool obsConnected: sourceData.obs_connected === true
    readonly property var macroState: preview ? ({running:false, wid:"", stepIndex:-1, totalSteps:0, stepType:"", remainingMs:0, delayTotalMs:0, errorWid:"", error:""}) : (obsMacro || ({}))
    readonly property bool isThisRunning: !preview && macroState.running === true && macroState.wid === widgetId
    readonly property bool obsDisconnected: !preview && !obsConnected && !isThisRunning
    readonly property bool otherRunning: !preview && macroState.running === true && macroState.wid !== widgetId
    readonly property bool isTimerStep: isThisRunning && macroState.stepType === "delay"
    readonly property real timerProgress: isTimerStep && macroState.delayTotalMs > 0
        ? Math.max(0, Math.min(1, 1 - (macroState.remainingMs / macroState.delayTotalMs)))
        : 0
    readonly property bool hasError: !preview && !isThisRunning && macroState.errorWid === widgetId && typeof macroState.error === "string" && macroState.error.length > 0
    readonly property bool obsReady: !needsObsConnection || obsConnected
    readonly property bool canClick: !preview && (isThisRunning || (!otherRunning && !obsBusy && configured && obsReady))
    readonly property bool compact: width < 110 || height < 92

    readonly property string iconRelPath: isTimerStep ? "icons/obs/timer.svg" : ObsMacro.iconFile(iconId)
    readonly property color accentColor: theme.accent
    readonly property color onAccentColor: (0.2126 * accentColor.r + 0.7152 * accentColor.g + 0.0722 * accentColor.b > 0.53 ? "#10151d" : "#ffffff")
    readonly property color contentInk: hasCustomImage ? "#ffffff" : (isThisRunning ? onAccentColor : (obsDisconnected ? theme.muted : ((obsReady && configured) || preview ? theme.text : theme.muted)))
    readonly property color glyphInk: isThisRunning ? onAccentColor : (obsDisconnected ? theme.muted : ((configured && obsReady) || preview ? theme.accent : theme.muted))
    readonly property color subInk: hasCustomImage ? "#e2edf9" : (isThisRunning ? onAccentColor : theme.muted)
    readonly property string displayTitle: label || (preview ? tile.tr("widget.obs.macroDefault", null, "Macro OBS") : (configured ? tile.tr("widget.obs.macroDefault", null, "Macro OBS") : tile.tr("widget.obs.configureMacro", null, "Configurer macro")))
    readonly property string statusText: {
        if (preview) {
            const count = allSteps.length
            return count > 0 ? tile.trn("widget.obs.macroSteps", count, null, "{count} étape", "{count} étapes") : tile.tr("widget.obs.macroSequence", null, "Séquence OBS")
        }
        if (isThisRunning) {
            const idx = (macroState.stepIndex >= 0 ? macroState.stepIndex + 1 : 1) + "/" + Math.max(1, macroState.totalSteps)
            if (isTimerStep) return ObsMacro.formatCountdown(macroState.remainingMs) + " · " + idx
            return tile.tr("widget.obs.macroRunningStep", { step: idx }, "Étape " + idx)
        }
        if (obsDisconnected) return ""
        if (otherRunning) return tile.tr("widget.obs.macroBusy", null, "Occupé")
        if (!configured) return ""
        if (hasError) return tile.tr("widget.obs.macroError", null, "Erreur OBS")
        const n = readySteps.length
        return tile.trn("widget.obs.macroActions", n, null, "{count} action", "{count} actions")
    }
    readonly property int iconPixelSize: Math.round(Tokens.iconSizeFor(theme, Math.max(18, Math.min(54, Math.min(width, height) * (!showTitle ? 0.50 : (compact ? 0.34 : 0.36)))), Math.max(16, Math.min(width, height) * 0.58)))
    readonly property int titleFont: Math.max(11, Math.min(20, Math.round(valueSize * (compact ? 0.60 : 0.70))))
    readonly property int stateFont: Math.max(9, Math.min(13, Math.round(titleFont * 0.74)))

    Button {
        id: keyButton
        objectName: "obsMacroKey"
        anchors.fill: parent
        padding: tile.frameless ? 0 : keyFace.border.width
        focusPolicy: Qt.NoFocus
        enabled: tile.canClick
        opacity: tile.obsDisconnected ? Tokens.obsDisconnectedOpacity : 1.0
        layer.enabled: tile.obsDisconnected
        layer.smooth: true
        layer.effect: MultiEffect {
            saturation: -1.0
            contrast: -0.15
            autoPaddingEnabled: false
        }
        Accessible.name: tile.obsDisconnected
            ? tile.tr("widget.obs.macroOfflineAccessible", { title: tile.displayTitle }, "Macro OBS " + tile.displayTitle + " (OBS déconnecté)")
            : (tile.isThisRunning
                ? tile.tr("widget.obs.macroStopAccessible", { title: tile.displayTitle }, "Arrêter la macro OBS " + tile.displayTitle)
                : (tile.configured ? tile.tr("widget.obs.macroRunAccessible", { title: tile.displayTitle }, "Exécuter la macro OBS " + tile.displayTitle) : tile.tr("widget.obs.macroUnconfigured", null, "Macro OBS non configurée")))
        onClicked: {
            if (tile.isThisRunning) tile.cancelRequested()
            else if (tile.canClick) tile.runRequested(tile.widgetId, tile.readySteps)
        }

        background: Design.EdgeButtonFace {
            id: keyFace
            appearance: tile.theme
            selectedFirst: true
            selected: tile.isThisRunning
            pressed: keyButton.down
            normalColor: Tokens.widgetFill(tile.theme, tile.theme.panel, tile.frameless)
            filledColor: Tokens.widgetFill(tile.theme, tile.theme.surface, tile.frameless)
            selectedColor: tile.theme.accent
            pressedColor: tile.theme.border
            strokeWidth: Tokens.widgetBorder(tile.theme, tile.isThisRunning ? 2 : 1, tile.frameless)
            focused: keyButton.activeFocus
            strokeColor: tile.isThisRunning ? tile.theme.accent : tile.theme.border
            outlineColor: tile.theme.border
            baseRadius: tile.frameless ? Tokens.widgetRadius : Tokens.familyRadius(tile.theme, "widgetShape", Tokens.widgetRadius, width, height)
        }

        contentItem: Design.EdgeRoundedClip {
            id: clippedContent
            radius: Math.max(0, keyFace.radius - keyButton.padding)
            readonly property int cornerInsetX: Math.min(Math.round(width * 0.22), Math.max(0, Math.round(radius * 0.35)))

            Item {
                anchors.fill: parent
                anchors.margins: tile.hasCustomImage ? 0 : (tile.compact ? 6 : 10)
                clip: true
                opacity: (!tile.preview && !tile.obsDisconnected && tile.otherRunning) ? 0.62 : 1.0

                Image {
                    id: customPhoto
                    objectName: "obsMacroCustomImage"
                    visible: tile.hasCustomImage
                    anchors.fill: parent
                    source: tile.customImageUrl
                    sourceSize: Qt.size(512, 512)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                }

                Rectangle {
                    visible: tile.hasCustomImage && customPhoto.status === Image.Ready && (tile.showTitle || tile.isThisRunning)
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: tile.effectiveVAlign === "top" ? parent.top : undefined
                        verticalCenter: tile.effectiveVAlign === "center" ? parent.verticalCenter : undefined
                        bottom: tile.effectiveVAlign === "bottom" ? parent.bottom : undefined
                    }
                    height: Math.min(parent.height, macroCol.implicitHeight + (tile.compact ? 8 : 12))
                    color: "#a6000000"
                }

                // Top-right running indicator dot.
                Rectangle {
                    id: statusDot
                    objectName: "obsMacroStatusDot"
                    anchors {
                        right: parent.right
                        top: parent.top
                        topMargin: tile.hasCustomImage ? 6 : 0
                        rightMargin: Math.max(tile.hasCustomImage ? 6 : 0, clippedContent.cornerInsetX)
                    }
                    width: tile.compact ? 7 : 9
                    height: width
                    radius: width / 2
                    visible: tile.isThisRunning
                    color: tile.hasCustomImage ? tile.theme.accent : tile.onAccentColor
                }

                ColumnLayout {
                    id: macroCol
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: tile.effectiveVAlign === "top" ? parent.top : undefined
                        verticalCenter: tile.effectiveVAlign === "center" ? parent.verticalCenter : undefined
                        bottom: tile.effectiveVAlign === "bottom" ? parent.bottom : undefined
                        leftMargin: Math.max(tile.hasCustomImage ? (tile.compact ? 4 : 6) : 0, Math.round(clippedContent.cornerInsetX * 0.7))
                        rightMargin: Math.max(tile.hasCustomImage ? (tile.compact ? 4 : 6) : 0, Math.round(clippedContent.cornerInsetX * 0.7))
                        topMargin: tile.effectiveVAlign === "top" ? (tile.hasCustomImage ? (tile.compact ? 4 : 6) : 0) : 0
                        bottomMargin: tile.effectiveVAlign === "bottom" ? (tile.isTimerStep ? 8 : (tile.hasCustomImage ? (tile.compact ? 4 : 6) : 0)) : 0
                    }
                    spacing: tile.compact ? 2 : 4

                    Item {
                        visible: tile.iconRelPath.length > 0 && (!tile.hasCustomImage || customPhoto.status !== Image.Ready)
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: tile.iconPixelSize
                        Layout.preferredHeight: tile.iconPixelSize
                        Image {
                            id: macroIcon
                            objectName: "obsMacroIcon"
                            anchors.fill: parent
                            source: tile.iconRelPath ? Qt.resolvedUrl(tile.iconRelPath) : ""
                            sourceSize: Qt.size(64, 64)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                colorization: 1
                                colorizationColor: tile.glyphInk
                                autoPaddingEnabled: false
                            }
                        }
                    }

                    Text {
                        id: macroTitle
                        objectName: "obsMacroTitle"
                        visible: tile.showTitle
                        Layout.fillWidth: true
                        text: tile.displayTitle
                        color: tile.contentInk
                        font.pixelSize: tile.titleFont
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        maximumLineCount: tile.hasCustomImage ? 2 : (tile.iconRelPath.length > 0 ? 2 : 3)
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }

                    Text {
                        id: macroStatus
                        objectName: "obsMacroStatusText"
                        visible: (tile.isThisRunning || (tile.showTitle && !tile.compact)) && tile.statusText.length > 0
                        Layout.fillWidth: true
                        text: tile.statusText
                        color: tile.subInk
                        opacity: tile.isThisRunning ? 0.95 : 0.85
                        font.pixelSize: tile.stateFont
                        font.bold: tile.isThisRunning
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }

                // Live countdown progress bar during a timer/delay step.
                Rectangle {
                    id: progressTrack
                    objectName: "obsMacroProgressTrack"
                    visible: tile.isTimerStep
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                        leftMargin: Math.max(tile.hasCustomImage ? 4 : 0, clippedContent.cornerInsetX)
                        rightMargin: Math.max(tile.hasCustomImage ? 4 : 0, clippedContent.cornerInsetX)
                        bottomMargin: tile.hasCustomImage ? 4 : 0
                    }
                    height: 3
                    radius: 1.5
                    color: tile.hasCustomImage ? "#ffffff" : tile.onAccentColor
                    opacity: 0.28
                }
                Rectangle {
                    id: progressFill
                    objectName: "obsMacroProgressFill"
                    visible: tile.isTimerStep
                    anchors { left: progressTrack.left; top: progressTrack.top; bottom: progressTrack.bottom }
                    width: Math.max(0, Math.round(progressTrack.width * tile.timerProgress))
                    radius: 1.5
                    color: tile.hasCustomImage ? tile.theme.accent : tile.onAccentColor
                    opacity: 0.95
                }
            }
        }
    }

    ObsDisconnectedBadge {
        visible: tile.obsDisconnected
        i18n: tile.i18n
        anchors {
            right: parent.right
            top: parent.top
            topMargin: tile.compact ? 4 : 6
            rightMargin: Math.max(tile.compact ? 4 : 6, Math.min(Math.round(tile.width * 0.2), Math.round(keyFace.radius * 0.35)))
        }
        theme: tile.theme
        compact: tile.compact
        showLabel: !tile.compact && tile.width >= 120
        onImage: tile.hasCustomImage
    }
}
