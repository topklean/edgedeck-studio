import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../widgets/ObsSceneGrid.js" as ObsSceneGrid

StudioFold {
    id: panel
    required property var win
    readonly property bool editable: !!win.selected && win.selected.kind === "obs_scene_grid" && win.store.ready
    readonly property var prefs: {
        win.store.revision
        return JSON.parse(editable ? ObsSceneGrid.effective(win.store, win.selected.wid) : ObsSceneGrid.preferences("{}"))
    }
    readonly property var obsData: win.service && win.service.obs ? win.service.obs : ({})
    readonly property bool obsConnected: obsData.obs_connected === true
    readonly property var availableScenes: Array.isArray(obsData.scenes) ? obsData.scenes : []
    readonly property var hiddenScenes: ObsSceneGrid.parseHiddenScenes(prefs.hiddenScenesJson)
    readonly property var visibleScenes: ObsSceneGrid.filterVisibleScenes(availableScenes, prefs.hiddenScenesJson)
    title: "Matrice de scènes OBS"
    enabled: editable

    function setPreference(key, value) {
        if (!editable || prefs[key] === value) return
        win.store.setPluginSetting(win.selected.wid, ObsSceneGrid.contract, key, value)
    }

    StudioFieldLabel { theme: panel.editorColors; text: "Disposition" }
    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: ObsSceneGrid.layoutModes
            StudioButton {
                required property var modelData
                objectName: "obsSceneGridMode-" + modelData.id
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: modelData.label
                highlighted: panel.prefs.layoutMode === modelData.id
                onClicked: panel.setPreference("layoutMode", modelData.id)
            }
        }
    }

    StudioFieldLabel {
        visible: panel.prefs.layoutMode === "grid"
        theme: panel.editorColors
        text: "Nombre de colonnes"
    }
    StudioComboBox {
        id: columnsCombo
        objectName: "obsSceneGridColumns"
        visible: panel.prefs.layoutMode === "grid"
        Layout.fillWidth: true
        popupZoom: panel.win ? panel.win.uiScale : 1
        model: ObsSceneGrid.columnChoices.map(c => c.label)
        Binding {
            target: columnsCombo
            property: "currentIndex"
            value: {
                const idx = ObsSceneGrid.columnChoices.findIndex(c => c.value === panel.prefs.columns)
                return idx >= 0 ? idx : 0
            }
        }
        onActivated: {
            const choice = ObsSceneGrid.columnChoices[currentIndex]
            if (choice) panel.setPreference("columns", choice.value)
        }
    }

    StudioSwitch {
        objectName: "obsSceneGridShowHeader"
        text: "Afficher l'en-tête"
        checked: panel.prefs.showHeader !== false
        onToggled: panel.setPreference("showHeader", checked)
    }

    StudioSwitch {
        objectName: "obsSceneGridShowBadges"
        text: "Badges Programme / Preview"
        checked: panel.prefs.showStatusBadges !== false
        onToggled: panel.setPreference("showStatusBadges", checked)
    }

    StudioSwitch {
        objectName: "obsSceneGridCompact"
        text: "Mode compact"
        checked: panel.prefs.compact === true
        onToggled: panel.setPreference("compact", checked)
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        StudioFieldLabel {
            Layout.fillWidth: true
            theme: panel.editorColors
            text: "Scènes affichées"
        }
        StudioButton {
            objectName: "obsSceneGridShowAll"
            visible: panel.hiddenScenes.length > 0
            text: "Tout afficher"
            onClicked: panel.setPreference("hiddenScenesJson", "[]")
        }
    }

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
                readonly property bool isVisibleScene: panel.hiddenScenes.indexOf(modelData) < 0
                objectName: "obsSceneGridToggleScene"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: (isVisibleScene ? "✓ " : "✕ ") + modelData
                highlighted: isVisibleScene
                Accessible.name: (isVisibleScene ? "Masquer la scène " : "Afficher la scène ") + modelData
                onClicked: panel.setPreference("hiddenScenesJson", ObsSceneGrid.toggleHiddenScene(panel.prefs.hiddenScenesJson, modelData))
            }
        }
    }

    StudioSmallText {
        theme: panel.editorColors
        text: panel.obsConnected
            ? ("OBS connecté · " + panel.visibleScenes.length + " / " + panel.availableScenes.length + " scène(s) affichée(s). Un clic bascule la scène Programme (PGM) ; le Mode Studio surligne la scène Preview (PRV).")
            : (panel.hiddenScenes.length > 0
                ? ("OBS hors ligne · " + panel.hiddenScenes.length + " scène(s) masquée(s) mémorisée(s). Connecte OBS dans Comptes → OBS Studio pour voir la liste complète.")
                : "OBS hors ligne — les scènes de la collection active apparaîtront automatiquement dès la connexion à OBS Studio.")
    }
}
