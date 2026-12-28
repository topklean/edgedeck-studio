import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../widgets/ObsSceneGrid.js" as ObsSceneGrid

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
    title: panel.tr("studio.obs.sceneGridFold", null, "Matrice de scènes OBS")
    enabled: editable

    function setPreference(key, value) {
        if (!editable || prefs[key] === value) return
        win.store.setPluginSetting(win.selected.wid, ObsSceneGrid.contract, key, value)
    }

    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.obs.layout", null, "Disposition") }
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
        text: panel.tr("studio.obs.columns", null, "Nombre de colonnes")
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
        text: panel.tr("studio.obs.showHeader", null, "Afficher l'en-tête")
        checked: panel.prefs.showHeader !== false
        onToggled: panel.setPreference("showHeader", checked)
    }

    StudioSwitch {
        objectName: "obsSceneGridShowBadges"
        text: panel.tr("studio.obs.showBadges", null, "Badges Programme / Preview")
        checked: panel.prefs.showStatusBadges !== false
        onToggled: panel.setPreference("showStatusBadges", checked)
    }

    StudioSwitch {
        objectName: "obsSceneGridCompact"
        text: panel.tr("studio.obs.compactMode", null, "Mode compact")
        checked: panel.prefs.compact === true
        onToggled: panel.setPreference("compact", checked)
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        StudioFieldLabel {
            Layout.fillWidth: true
            theme: panel.editorColors
            text: panel.tr("studio.obs.visibleScenes", null, "Scènes affichées")
        }
        StudioButton {
            objectName: "obsSceneGridShowAll"
            visible: panel.hiddenScenes.length > 0
            text: panel.tr("studio.obs.showAll", null, "Tout afficher")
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
                Accessible.name: isVisibleScene
                    ? panel.tr("studio.obs.hideSceneAccessible", { name: modelData }, "Masquer la scène " + modelData)
                    : panel.tr("studio.obs.showSceneAccessible", { name: modelData }, "Afficher la scène " + modelData)
                onClicked: panel.setPreference("hiddenScenesJson", ObsSceneGrid.toggleHiddenScene(panel.prefs.hiddenScenesJson, modelData))
            }
        }
    }

    StudioSmallText {
        theme: panel.editorColors
        text: panel.obsConnected
            ? panel.tr("studio.obs.gridConnectedNote", { visible: panel.visibleScenes.length, total: panel.availableScenes.length }, "OBS connecté · " + panel.visibleScenes.length + " / " + panel.availableScenes.length + " scène(s) affichée(s). Un clic bascule la scène Programme (PGM) ; le Mode Studio surligne la scène Preview (PRV).")
            : (panel.hiddenScenes.length > 0
                ? panel.tr("studio.obs.gridOfflineHiddenNote", { hidden: panel.hiddenScenes.length }, "OBS hors ligne · " + panel.hiddenScenes.length + " scène(s) masquée(s) mémorisée(s). Connecte OBS dans Comptes → OBS Studio pour voir la liste complète.")
                : panel.tr("studio.obs.gridOfflineNote", null, "OBS hors ligne — les scènes de la collection active apparaîtront automatiquement dès la connexion à OBS Studio."))
    }
}
