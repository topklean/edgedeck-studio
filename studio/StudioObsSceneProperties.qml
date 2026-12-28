import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "../widgets/ObsScene.js" as ObsScene

StudioFold {
    id: panel
    required property var win
    readonly property var i18n: (win && win.i18n) ? win.i18n : ((win && win.service && win.service.i18n) ? win.service.i18n : null)
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    readonly property bool editable: !!win.selected && win.selected.kind === "obs_scene" && win.store.ready
    readonly property var prefs: {
        win.store.revision
        return JSON.parse(editable ? ObsScene.effective(win.store, win.selected.wid) : ObsScene.preferences("{}"))
    }
    readonly property var obsData: win.service && win.service.obs ? win.service.obs : ({})
    readonly property bool obsConnected: obsData.obs_connected === true
    readonly property var availableScenes: Array.isArray(obsData.scenes) ? obsData.scenes : []
    title: panel.tr("studio.obs.sceneFold", null, "Scène OBS")
    enabled: editable

    function setPreference(key, value) {
        if (!editable || prefs[key] === value) return
        win.store.setPluginSetting(win.selected.wid, ObsScene.contract, key, value)
    }

    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.obs.detectedScenes", null, "Scènes détectées dans OBS") }
    GridLayout {
        visible: panel.availableScenes.length > 0
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 6
        rowSpacing: 6
        Repeater {
            model: panel.availableScenes
            StudioButton {
                required property string modelData
                objectName: "obsSceneDetectChoice"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: modelData
                highlighted: panel.prefs.scene === modelData
                Accessible.name: panel.tr("studio.obs.selectSceneAccessible", { name: modelData }, "Sélectionner la scène OBS " + modelData)
                onClicked: panel.setPreference("scene", modelData)
            }
        }
    }

    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.obs.exactSceneName", null, "Nom exact de la scène") }
    TextField {
        id: sceneInput
        objectName: "obsSceneInput"
        Layout.fillWidth: true
        placeholderText: panel.tr("studio.obs.scenePlaceholder", null, "Ex. Jeu, Discussion, Pause…")
        maximumLength: 256
        font.pixelSize: 14
        property string editingWid: ""
        property bool dirty: false
        function restore() { text = panel.prefs.scene; dirty = false }
        Component.onCompleted: restore()
        Connections { target: panel; function onPrefsChanged() { if (!sceneInput.dirty) sceneInput.restore() } }
        Connections { target: panel.win.store; function onSelectedWidgetChanged() { sceneInput.restore() } }
        onTextEdited: { editingWid = panel.win.selected ? panel.win.selected.wid : ""; dirty = true }
        onEditingFinished: {
            if (dirty && panel.editable && panel.win.selected.wid === editingWid)
                panel.setPreference("scene", text.trim())
            restore()
        }
        Keys.onEscapePressed: restore()
        background: StudioControlBackground { owner: sceneInput; ink: panel.editorColors; down: false; focused: sceneInput.activeFocus; radius: 4 }
        color: panel.editorColors.text
        placeholderTextColor: panel.editorColors.muted
        selectionColor: panel.editorColors.accent
        selectedTextColor: panel.editorColors.onAccent
    }

    StudioSmallText {
        theme: panel.editorColors
        text: panel.obsConnected
            ? panel.tr("studio.obs.connectedScenesCount", { count: panel.availableScenes.length }, "OBS connecté · " + panel.availableScenes.length + " scène(s) disponible(s).")
            : panel.tr("studio.obs.offlineSceneHint", null, "OBS hors ligne — tu peux saisir le nom exact ou connecter OBS dans Comptes → OBS Studio.")
    }

    StudioObsAppearance {
        win: panel.win
        editable: panel.editable
        imagePath: panel.prefs.imagePath || ""
        onImagePathCommitted: path => panel.setPreference("imagePath", path)
    }

    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.obs.streamDeckIcon", null, "Icône Stream Deck") }
    GridLayout {
        Layout.fillWidth: true
        columns: 3
        columnSpacing: 6
        rowSpacing: 6
        Repeater {
            model: ObsScene.icons
            StudioButton {
                id: iconChoice
                required property var modelData
                readonly property bool chosen: panel.prefs.icon === modelData.id
                readonly property string relPath: ObsScene.iconFile(modelData.id)
                readonly property string iconText: panel.tr(modelData.id === "alert" ? "studio.obs.icon.alertSpecial" : ("studio.obs.icon." + modelData.id), null, modelData.label)
                objectName: "obsSceneIconChoice-" + modelData.id
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredHeight: 54
                highlighted: chosen
                text: iconText
                Accessible.name: panel.tr("studio.obs.iconAccessible", { label: iconText }, "Icône " + iconText) + (chosen ? panel.tr("studio.obs.iconSelectedSuffix", null, " — sélectionnée") : "")
                onClicked: panel.setPreference("icon", modelData.id)
                contentItem: ColumnLayout {
                    spacing: 3
                    Item {
                        visible: iconChoice.relPath.length > 0
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 20
                        Layout.preferredHeight: 20
                        Image {
                            anchors.fill: parent
                            source: iconChoice.relPath ? Qt.resolvedUrl("../widgets/" + iconChoice.relPath) : ""
                            sourceSize: Qt.size(32, 32)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                colorization: 1
                                colorizationColor: iconChoice.chosen ? panel.editorColors.accentText : panel.editorColors.text
                                autoPaddingEnabled: false
                            }
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: iconChoice.iconText
                        color: iconChoice.chosen ? panel.editorColors.accentText : panel.editorColors.text
                        font.pixelSize: 11
                        font.bold: iconChoice.chosen
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }
            }
        }
    }
    StudioSmallText {
        theme: panel.editorColors
        text: panel.tr("studio.obs.sceneNote", null, "Ajoute autant de widgets Scène OBS que nécessaire. Un appui sur une scène déjà active ne renvoie aucune commande à OBS.")
    }
}
