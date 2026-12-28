import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../core/LayoutOptions.js" as Options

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
    readonly property bool editable: !!win.selected && win.selected.kind === "twitch_favorites" && win.store.ready
    readonly property var prefs: {
        win.store.revision
        return JSON.parse(Options.favoritePreferences(win.selected && win.selected.kind === "twitch_favorites" ? win.selected.favoritePrefs : "{}"))
    }
    title: panel.tr("studio.favoriteProps.fold", null, "Favoris Twitch — présentation")
    enabled: editable
    function setPreference(key, value) {
        if (!editable) return
        const wid = win.selected.wid
        const current = win.store.widget(wid)
        if (!current || current.kind !== "twitch_favorites") return
        const next = JSON.parse(Options.favoritePreferences(current.favoritePrefs))
        next[key] = value
        win.store.setOption(wid, "favoritePrefs", Options.favoritePreferences(JSON.stringify(next)))
    }
    component PreferenceChoice: StudioComboBox {
        id: choice
        objectName: "favoritePreference-" + preference
        required property string preference
        required property var values
        popupZoom: panel.win && Number.isFinite(panel.win.uiScale) ? panel.win.uiScale : 1
        Layout.fillWidth: true
        Binding { target: choice; property: "currentIndex"; value: Math.max(0, choice.values.indexOf(panel.prefs[choice.preference])) }
        onActivated: index => {
            if (index >= 0 && index < values.length) panel.setPreference(preference, values[index])
        }
    }
    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.favoriteProps.fontSize", { size: panel.prefs.fontSize }, "Taille du texte : " + panel.prefs.fontSize + " px") }
    RowLayout {
        Layout.fillWidth: true
        StudioButton { Layout.fillWidth: true; text: "−"; enabled: panel.editable && panel.prefs.fontSize > 12; onClicked: panel.setPreference("fontSize", panel.prefs.fontSize - 1) }
        StudioButton { Layout.fillWidth: true; text: "+"; enabled: panel.editable && panel.prefs.fontSize < 32; onClicked: panel.setPreference("fontSize", panel.prefs.fontSize + 1) }
    }
    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.favoriteProps.layout", null, "Affichage") }
    PreferenceChoice { preference: "mode"; values: ["list", "grid"]; model: [panel.tr("studio.favoriteProps.modeList", null, "Liste"), panel.tr("studio.favoriteProps.modeGrid", null, "Grille")] }
    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.favoriteProps.sort", null, "Classement") }
    PreferenceChoice { preference: "sort"; values: ["manual", "name", "audience", "live"]; model: [panel.tr("studio.favoriteProps.sortManual", null, "Manuel"), panel.tr("studio.favoriteProps.sortName", null, "Alphabétique"), panel.tr("studio.favoriteProps.sortAudience", null, "Audience"), panel.tr("studio.favoriteProps.sortLive", null, "Direct")] }
    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.favoriteProps.filter", null, "Filtre de statut") }
    PreferenceChoice { preference: "filter"; values: ["all", "live", "offline", "unknown"]; model: [panel.tr("studio.favoriteProps.filterAll", null, "Tous"), panel.tr("studio.favoriteProps.filterLive", null, "Direct"), panel.tr("studio.favoriteProps.filterOffline", null, "Hors ligne"), panel.tr("studio.favoriteProps.filterUnknown", null, "Inconnu")] }
    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.favoriteProps.search", null, "Recherche") }
    TextField {
        id: searchField
        objectName: "favoritePreference-search"
        Layout.fillWidth: true
        placeholderText: panel.tr("studio.favoriteProps.searchPlaceholder", null, "Chaîne ou groupe")
        maximumLength: 120
        font.pixelSize: 15
        property string editingWid: ""
        property bool dirty: false
        function restore() { text = panel.prefs.search; dirty = false }
        Component.onCompleted: restore()
        Connections { target: panel; function onPrefsChanged() { if (!searchField.dirty) searchField.restore() } }
        Connections { target: panel.win.store; function onSelectedWidgetChanged() { searchField.restore() } }
        onTextEdited: { editingWid = panel.win.selected ? panel.win.selected.wid : ""; dirty = true }
        onEditingFinished: {
            if (dirty && panel.editable && panel.win.selected.wid === editingWid) panel.setPreference("search", text)
            restore()
        }
        Keys.onEscapePressed: restore()
        background: StudioControlBackground { owner: searchField; ink: panel.editorColors; down: false; focused: searchField.activeFocus; radius: 4 }
        color: panel.editorColors.text
        placeholderTextColor: panel.editorColors.muted
        selectionColor: panel.editorColors.accent
        selectedTextColor: panel.editorColors.onAccent
    }
    StudioButton { Layout.fillWidth: true; text: panel.tr("studio.favoriteProps.clearSearch", null, "Effacer la recherche"); enabled: panel.editable && panel.prefs.search.length > 0; onClicked: panel.setPreference("search", "") }
    StudioButton { Layout.fillWidth: true; text: panel.tr("studio.favoriteProps.expandGroups", null, "Déplier tous les groupes"); enabled: panel.editable && panel.prefs.collapsed.length > 0; onClicked: panel.setPreference("collapsed", []) }
    StudioSmallText { theme: panel.editorColors; text: panel.tr("studio.favoriteProps.note", null, "Réglages propres à ce widget. Les directs restent prioritaires en consultation. L'ordre manuel strict est utilisé en édition. Les favoris sont gérés au niveau du compte Twitch affilié (Comptes → Twitch).") }
}
