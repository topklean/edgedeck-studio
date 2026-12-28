import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "../widgets/ObsFilter.js" as ObsFilter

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
    readonly property bool editable: !!win.selected && ObsFilter.isFilterKind(win.selected.kind) && win.store.ready
    readonly property string actionMode: editable ? ObsFilter.actionModeFor(win.selected.kind) : "toggle"
    readonly property var activeContract: editable ? ObsFilter.contractFor(win.selected.kind) : null
    readonly property var prefs: {
        win.store.revision
        return JSON.parse(editable ? ObsFilter.effective(win.store, win.selected.wid, win.selected.kind) : ObsFilter.preferences("{}"))
    }
    readonly property var obsData: win.service && win.service.obs ? win.service.obs : ({})
    readonly property bool obsConnected: obsData.obs_connected === true
    readonly property var sourceFiltersMap: obsData.source_filters && typeof obsData.source_filters === "object" && !Array.isArray(obsData.source_filters) ? obsData.source_filters : ({})
    readonly property var availableSources: ObsFilter.listSources(obsData)
    readonly property var availableFilters: panel.prefs.source && Array.isArray(panel.sourceFiltersMap[panel.prefs.source]) ? panel.sourceFiltersMap[panel.prefs.source] : []
    title: actionMode === "show" ? panel.tr("studio.obs.filterShowFold", null, "Afficher un filtre OBS")
        : actionMode === "hide" ? panel.tr("studio.obs.filterHideFold", null, "Masquer un filtre OBS")
        : panel.tr("studio.obs.filterToggleFold", null, "Basculer un filtre OBS")
    enabled: editable

    function setPreference(key, value) {
        if (!editable || !activeContract || prefs[key] === value) return
        win.store.setPluginSetting(win.selected.wid, activeContract, key, value)
    }

    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.obs.sourceObs", null, "Objet / source OBS") }
    StudioComboBox {
        id: sourceCombo
        objectName: "obsFilterSourceCombo"
        visible: panel.availableSources.length > 0
        Layout.fillWidth: true
        popupZoom: panel.win ? panel.win.uiScale : 1
        readonly property bool hasExtraSaved: panel.prefs.source.length > 0 && !panel.availableSources.some(s => s.name === panel.prefs.source)
        readonly property var sourceNames: [""].concat(panel.availableSources.map(s => s.name)).concat(hasExtraSaved ? [panel.prefs.source] : [])
        model: [panel.tr("studio.obs.selectSourcePrompt", null, "Sélectionner un objet…")]
            .concat(panel.availableSources.map(s => s.filterCount > 0 ? s.name + panel.tr("studio.obs.filtersCountSuffix", { count: s.filterCount }, " · " + s.filterCount + " filtre(s)") : s.name))
            .concat(hasExtraSaved ? [panel.prefs.source + (panel.obsConnected ? panel.tr("studio.obs.missingSuffix", null, " · Introuvable") : panel.tr("studio.obs.offlineSuffix", null, " · Hors ligne"))] : [])
        Binding {
            target: sourceCombo
            property: "currentIndex"
            value: {
                const idx = sourceCombo.sourceNames.indexOf(panel.prefs.source)
                return idx >= 0 ? idx : 0
            }
        }
        onActivated: {
            const chosen = sourceNames[currentIndex] || ""
            if (chosen.length > 0) panel.setPreference("source", chosen)
        }
    }

    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.obs.exactSourceName", null, "Nom exact de l’objet") }
    TextField {
        id: sourceInput
        objectName: "obsFilterSourceInput"
        Layout.fillWidth: true
        placeholderText: panel.tr("studio.obs.sourcePlaceholder", null, "Ex. Webcam, Micro, Jeu…")
        maximumLength: 256
        font.pixelSize: 14
        property string editingWid: ""
        property bool dirty: false
        function restore() { text = panel.prefs.source; dirty = false }
        Component.onCompleted: restore()
        Connections { target: panel; function onPrefsChanged() { if (!sourceInput.dirty) sourceInput.restore() } }
        Connections { target: panel.win.store; function onSelectedWidgetChanged() { sourceInput.restore() } }
        onTextEdited: { editingWid = panel.win.selected ? panel.win.selected.wid : ""; dirty = true }
        onEditingFinished: {
            if (dirty && panel.editable && panel.win.selected.wid === editingWid)
                panel.setPreference("source", text.trim())
            restore()
        }
        Keys.onEscapePressed: restore()
        background: StudioControlBackground { owner: sourceInput; ink: panel.editorColors; down: false; focused: sourceInput.activeFocus; radius: 4 }
        color: panel.editorColors.text
        placeholderTextColor: panel.editorColors.muted
        selectionColor: panel.editorColors.accent
        selectedTextColor: panel.editorColors.onAccent
    }

    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.obs.filterOfSource", null, "Filtre de l’objet") }
    StudioComboBox {
        id: filterCombo
        objectName: "obsFilterItemCombo"
        Layout.fillWidth: true
        popupZoom: panel.win ? panel.win.uiScale : 1
        readonly property bool hasExtraSaved: panel.prefs.filter.length > 0 && !panel.availableFilters.some(f => f.name === panel.prefs.filter)
        readonly property var filterNames: [""].concat(panel.availableFilters.map(f => f.name)).concat(hasExtraSaved ? [panel.prefs.filter] : [])
        enabled: panel.editable && filterNames.length > 1
        model: [filterNames.length > 1 ? panel.tr("studio.obs.selectFilterPrompt", null, "Sélectionner un filtre…") : (panel.obsConnected ? panel.tr("studio.obs.noFiltersOnSource", null, "Aucun filtre sur cet objet") : panel.tr("studio.obs.connectToPickFilter", null, "Connecter OBS pour choisir un filtre"))]
            .concat(panel.availableFilters.map(f => f.name + (f.enabled ? panel.tr("studio.obs.activeSuffix", null, " · Actif") : panel.tr("studio.obs.hiddenSuffix", null, " · Masqué"))))
            .concat(hasExtraSaved ? [panel.prefs.filter + (panel.obsConnected ? panel.tr("studio.obs.missingSuffix", null, " · Introuvable") : panel.tr("studio.obs.offlineSuffix", null, " · Hors ligne"))] : [])
        Binding {
            target: filterCombo
            property: "currentIndex"
            value: {
                const idx = filterCombo.filterNames.indexOf(panel.prefs.filter)
                return idx >= 0 ? idx : 0
            }
        }
        onActivated: {
            const chosen = filterNames[currentIndex] || ""
            if (chosen.length > 0) panel.setPreference("filter", chosen)
        }
    }

    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.obs.exactFilterName", null, "Nom exact du filtre") }
    TextField {
        id: filterInput
        objectName: "obsFilterNameInput"
        Layout.fillWidth: true
        placeholderText: panel.tr("studio.obs.filterPlaceholder", null, "Ex. Flou, Chroma Key, Suppression bruit…")
        maximumLength: 256
        font.pixelSize: 14
        property string editingWid: ""
        property bool dirty: false
        function restore() { text = panel.prefs.filter; dirty = false }
        Component.onCompleted: restore()
        Connections { target: panel; function onPrefsChanged() { if (!filterInput.dirty) filterInput.restore() } }
        Connections { target: panel.win.store; function onSelectedWidgetChanged() { filterInput.restore() } }
        onTextEdited: { editingWid = panel.win.selected ? panel.win.selected.wid : ""; dirty = true }
        onEditingFinished: {
            if (dirty && panel.editable && panel.win.selected.wid === editingWid)
                panel.setPreference("filter", text.trim())
            restore()
        }
        Keys.onEscapePressed: restore()
        background: StudioControlBackground { owner: filterInput; ink: panel.editorColors; down: false; focused: filterInput.activeFocus; radius: 4 }
        color: panel.editorColors.text
        placeholderTextColor: panel.editorColors.muted
        selectionColor: panel.editorColors.accent
        selectedTextColor: panel.editorColors.onAccent
    }

    StudioSmallText {
        theme: panel.editorColors
        text: !panel.obsConnected
            ? panel.tr("studio.obs.filterOfflineHint", null, "OBS hors ligne — connecte OBS dans Comptes → OBS Studio pour lister les filtres disponibles.")
            : panel.prefs.source.length === 0
                ? panel.tr("studio.obs.filterPickSourceFirst", { count: panel.availableSources.length }, "OBS connecté · choisis d’abord un objet OBS (" + panel.availableSources.length + " détecté(s)).")
                : panel.tr("studio.obs.filterDetectedCount", { count: panel.availableFilters.length, source: panel.prefs.source }, "OBS connecté · " + panel.availableFilters.length + " filtre(s) détecté(s) sur « " + panel.prefs.source + " ».")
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
            model: ObsFilter.icons
            StudioButton {
                id: iconChoice
                required property var modelData
                readonly property bool chosen: panel.prefs.icon === modelData.id
                readonly property string relPath: ObsFilter.iconFile(modelData.id, panel.actionMode === "hide")
                readonly property string iconText: panel.tr(modelData.id === "intermission" ? "studio.obs.icon.intermissionOverlay" : ("studio.obs.icon." + modelData.id), null, modelData.label)
                objectName: "obsFilterIconChoice-" + modelData.id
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
            ? panel.tr("studio.obs.filterShowNote", null, "Un appui active (affiche) ce filtre sur l’objet OBS sélectionné, via la connexion persistante.")
            : panel.actionMode === "hide"
                ? panel.tr("studio.obs.filterHideNote", null, "Un appui désactive (masque) ce filtre sur l’objet OBS sélectionné, via la connexion persistante.")
                : panel.tr("studio.obs.filterToggleNote", null, "Un appui bascule l’activation (afficher / masquer) de ce filtre sur l’objet OBS sélectionné, via la connexion persistante.")
    }
}
