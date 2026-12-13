import QtQml
import "StudioPalette.js" as Palette

QtObject {
    id: context
    required property var store
    required property var preferences
    property real zoom: 1
    readonly property var choices: Palette.choices(store.themes)
    readonly property bool following: preferences.followDashboardTheme
    readonly property int independentIndex: Math.max(0, choices.findIndex(c => c.id === preferences.themeId))
    readonly property int effectiveIndex: following
        ? Math.max(0, choices.findIndex(c => c.name === store.themes[store.themeIndex].name))
        : independentIndex
    readonly property var colors: Palette.resolve(choices[effectiveIndex].palette)

    function choose(index) {
        if (!following && Number.isInteger(index) && index >= 0 && index < choices.length)
            preferences.themeId = choices[index].id
    }
    function follow(enabled) { preferences.followDashboardTheme = enabled }
    function reset() {
        preferences.themeId = "studio-minimal"
        follow(false)
    }
}
