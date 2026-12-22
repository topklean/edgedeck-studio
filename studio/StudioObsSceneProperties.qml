import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "../widgets/ObsScene.js" as ObsScene

StudioFold {
    id: panel
    required property var win
    readonly property bool editable: !!win.selected && win.selected.kind === "obs_scene" && win.store.ready
    readonly property var prefs: {
        win.store.revision
        return JSON.parse(editable ? ObsScene.effective(win.store, win.selected.wid) : ObsScene.preferences("{}"))
    }
    readonly property var obsData: win.service && win.service.obs ? win.service.obs : ({})
    readonly property bool obsConnected: obsData.obs_connected === true
    readonly property var availableScenes: Array.isArray(obsData.scenes) ? obsData.scenes : []
    title: "Scène OBS"
    enabled: editable

    function setPreference(key, value) {
        if (!editable || prefs[key] === value) return
        win.store.setPluginSetting(win.selected.wid, ObsScene.contract, key, value)
    }

    StudioFieldLabel { theme: panel.editorColors; text: "Scènes détectées dans OBS" }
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
                Accessible.name: "Sélectionner la scène OBS " + modelData
                onClicked: panel.setPreference("scene", modelData)
            }
        }
    }

    StudioFieldLabel { theme: panel.editorColors; text: "Nom exact de la scène" }
    TextField {
        id: sceneInput
        objectName: "obsSceneInput"
        Layout.fillWidth: true
        placeholderText: "Ex. Jeu, Discussion, Pause…"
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
            ? "OBS connecté · " + panel.availableScenes.length + " scène(s) disponible(s)."
            : "OBS hors ligne — tu peux saisir le nom exact ou connecter OBS dans Comptes → OBS Studio."
    }

    StudioObsAppearance {
        win: panel.win
        editable: panel.editable
        showTitle: panel.prefs.showTitle !== false
        imagePath: panel.prefs.imagePath || ""
        onShowTitleToggled: value => panel.setPreference("showTitle", value)
        onImagePathCommitted: path => panel.setPreference("imagePath", path)
    }

    StudioFieldLabel { theme: panel.editorColors; text: "Icône Stream Deck" }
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
                objectName: "obsSceneIconChoice-" + modelData.id
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredHeight: 54
                highlighted: chosen
                text: modelData.label
                Accessible.name: "Icône " + modelData.label + (chosen ? " — sélectionnée" : "")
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
                        text: iconChoice.modelData.label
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
        text: "Ajoute autant de widgets Scène OBS que nécessaire. Un appui sur une scène déjà active ne renvoie aucune commande à OBS."
    }
}
