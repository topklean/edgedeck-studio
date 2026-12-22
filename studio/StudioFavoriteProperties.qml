import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../core/LayoutOptions.js" as Options

StudioFold {
    id: panel
    required property var win
    readonly property bool editable: !!win.selected && win.selected.kind === "twitch_favorites" && win.store.ready
    readonly property var prefs: {
        win.store.revision
        return JSON.parse(Options.favoritePreferences(win.selected && win.selected.kind === "twitch_favorites" ? win.selected.favoritePrefs : "{}"))
    }
    title: "Favoris Twitch — présentation"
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
    StudioFieldLabel { theme: panel.editorColors; text: "Taille du texte : " + panel.prefs.fontSize + " px" }
    RowLayout {
        Layout.fillWidth: true
        StudioButton { Layout.fillWidth: true; text: "−"; enabled: panel.editable && panel.prefs.fontSize > 12; onClicked: panel.setPreference("fontSize", panel.prefs.fontSize - 1) }
        StudioButton { Layout.fillWidth: true; text: "+"; enabled: panel.editable && panel.prefs.fontSize < 32; onClicked: panel.setPreference("fontSize", panel.prefs.fontSize + 1) }
    }
    StudioFieldLabel { theme: panel.editorColors; text: "Affichage" }
    PreferenceChoice { preference: "mode"; values: ["list", "grid"]; model: ["Liste", "Grille"] }
    StudioFieldLabel { theme: panel.editorColors; text: "Classement" }
    PreferenceChoice { preference: "sort"; values: ["manual", "name", "audience", "live"]; model: ["Manuel", "Alphabétique", "Audience", "Direct"] }
    StudioFieldLabel { theme: panel.editorColors; text: "Filtre de statut" }
    PreferenceChoice { preference: "filter"; values: ["all", "live", "offline", "unknown"]; model: ["Tous", "Direct", "Hors ligne", "Inconnu"] }
    StudioFieldLabel { theme: panel.editorColors; text: "Recherche" }
    TextField {
        id: searchField
        objectName: "favoritePreference-search"
        Layout.fillWidth: true
        placeholderText: "Chaîne ou groupe"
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
    StudioButton { Layout.fillWidth: true; text: "Effacer la recherche"; enabled: panel.editable && panel.prefs.search.length > 0; onClicked: panel.setPreference("search", "") }
    StudioButton { Layout.fillWidth: true; text: "Déplier tous les groupes"; enabled: panel.editable && panel.prefs.collapsed.length > 0; onClicked: panel.setPreference("collapsed", []) }
    StudioSmallText { theme: panel.editorColors; text: "Réglages propres à ce widget. Les directs restent prioritaires en consultation. L'ordre manuel strict est utilisé en édition." }
    StudioButton { Layout.fillWidth: true; text: "Gérer les favoris Twitch…"; onClicked: panel.win.openFavoriteManager() }
}
