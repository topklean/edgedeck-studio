import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "../widgets/ObsSource.js" as ObsSource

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
    readonly property bool editable: !!win.selected && ObsSource.isSourceKind(win.selected.kind) && win.store.ready
    readonly property string actionMode: editable ? ObsSource.actionModeFor(win.selected.kind) : "toggle"
    readonly property var activeContract: editable ? ObsSource.contractFor(win.selected.kind) : null
    readonly property var prefs: {
        win.store.revision
        return JSON.parse(editable ? ObsSource.effective(win.store, win.selected.wid, win.selected.kind) : ObsSource.preferences("{}"))
    }
    readonly property var obsData: win.service && win.service.obs ? win.service.obs : ({})
    readonly property bool obsConnected: obsData.obs_connected === true
    readonly property var availableScenes: Array.isArray(obsData.scenes) ? obsData.scenes : []
    readonly property var sceneItemsMap: obsData.scene_items && typeof obsData.scene_items === "object" && !Array.isArray(obsData.scene_items) ? obsData.scene_items : ({})
    readonly property var availableItems: panel.prefs.scene && Array.isArray(panel.sceneItemsMap[panel.prefs.scene]) ? panel.sceneItemsMap[panel.prefs.scene] : []
    title: actionMode === "show" ? panel.tr("studio.obs.sourceShowFold", null, "Afficher un objet OBS")
        : actionMode === "hide" ? panel.tr("studio.obs.sourceHideFold", null, "Masquer un objet OBS")
        : panel.tr("studio.obs.sourceToggleFold", null, "Basculer un objet OBS")
    enabled: editable

    function setPreference(key, value) {
        if (!editable || !activeContract || prefs[key] === value) return
        win.store.setPluginSetting(win.selected.wid, activeContract, key, value)
    }

    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.obs.sceneFold", null, "Scène OBS") }
    StudioComboBox {
        id: sceneCombo
        objectName: "obsSourceSceneCombo"
        visible: panel.availableScenes.length > 0
        Layout.fillWidth: true
        popupZoom: panel.win ? panel.win.uiScale : 1
        readonly property var sceneKeys: [""].concat(panel.availableScenes)
        model: [panel.tr("studio.obs.selectScenePrompt", null, "Sélectionner une scène…")].concat(panel.availableScenes)
        Binding {
            target: sceneCombo
            property: "currentIndex"
            value: {
                const idx = sceneCombo.sceneKeys.indexOf(panel.prefs.scene)
                return idx >= 0 ? idx : 0
            }
        }
        onActivated: {
            const chosen = sceneKeys[currentIndex] || ""
            if (chosen.length > 0) panel.setPreference("scene", chosen)
        }
    }

    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.obs.exactSceneName", null, "Nom exact de la scène") }
    TextField {
        id: sceneInput
        objectName: "obsSourceSceneInput"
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

    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.obs.sourceInScene", null, "Objet / source dans la scène") }
    StudioComboBox {
        id: sourceCombo
        objectName: "obsSourceItemCombo"
        Layout.fillWidth: true
        popupZoom: panel.win ? panel.win.uiScale : 1
        readonly property bool hasExtraSaved: panel.prefs.source.length > 0 && !panel.availableItems.some(it => it.name === panel.prefs.source)
        readonly property var itemNames: [""].concat(panel.availableItems.map(it => it.name)).concat(hasExtraSaved ? [panel.prefs.source] : [])
        enabled: panel.editable && itemNames.length > 1
        model: [itemNames.length > 1 ? panel.tr("studio.obs.selectSourcePrompt", null, "Sélectionner un objet…") : (panel.obsConnected ? panel.tr("studio.obs.noSourcesInScene", null, "Aucun objet dans cette scène") : panel.tr("studio.obs.connectToPickSource", null, "Connecter OBS pour choisir un objet"))]
            .concat(panel.availableItems.map(it => it.name + (it.enabled ? panel.tr("studio.obs.visibleSuffix", null, " · Visible") : panel.tr("studio.obs.hiddenSuffix", null, " · Masqué"))))
            .concat(hasExtraSaved ? [panel.prefs.source + (panel.obsConnected ? panel.tr("studio.obs.missingSuffix", null, " · Introuvable") : panel.tr("studio.obs.offlineSuffix", null, " · Hors ligne"))] : [])
        Binding {
            target: sourceCombo
            property: "currentIndex"
            value: {
                const idx = sourceCombo.itemNames.indexOf(panel.prefs.source)
                return idx >= 0 ? idx : 0
            }
        }
        onActivated: {
            const chosen = itemNames[currentIndex] || ""
            if (chosen.length > 0) panel.setPreference("source", chosen)
        }
    }

    StudioSmallText {
        theme: panel.editorColors
        text: !panel.obsConnected
            ? panel.tr("studio.obs.sourceOfflineHint", null, "OBS hors ligne — connecte OBS dans Comptes → OBS Studio pour lister les objets de la scène.")
            : panel.prefs.scene.length === 0
                ? panel.tr("studio.obs.sourcePickSceneFirst", { count: panel.availableScenes.length }, "OBS connecté · choisis d’abord une scène (" + panel.availableScenes.length + " disponible(s)).")
                : panel.tr("studio.obs.sourceDetectedCount", { count: panel.availableItems.length, scene: panel.prefs.scene }, "OBS connecté · " + panel.availableItems.length + " objet(s) détecté(s) dans « " + panel.prefs.scene + " ».")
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
            model: ObsSource.icons
            StudioButton {
                id: iconChoice
                required property var modelData
                readonly property bool chosen: panel.prefs.icon === modelData.id
                readonly property string relPath: ObsSource.iconFile(modelData.id, false)
                readonly property string iconText: panel.tr(modelData.id === "intermission" ? "studio.obs.icon.intermissionOverlay" : ("studio.obs.icon." + modelData.id), null, modelData.label)
                objectName: "obsSourceIconChoice-" + modelData.id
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
        text: panel.actionMode === "show"
            ? panel.tr("studio.obs.sourceShowNote", null, "Un appui affiche cet objet dans la scène OBS sélectionnée, via la connexion persistante.")
            : panel.actionMode === "hide"
                ? panel.tr("studio.obs.sourceHideNote", null, "Un appui masque cet objet dans la scène OBS sélectionnée, via la connexion persistante.")
                : panel.tr("studio.obs.sourceToggleNote", null, "Un appui bascule la visibilité (afficher / masquer) de cet objet dans la scène OBS sélectionnée, via la connexion persistante.")
    }
}
