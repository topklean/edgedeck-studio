import QtQuick
import QtTest
import "../../studio" as Studio

Item {
    width: 400; height: 700
    QtObject {
        id: host
        property int opened: 0
        readonly property var selected: { store.revision; return store.widget(store.selectedWidget) }
        function openFavoriteManager() { opened++ }
        property var store: QtObject {
            property bool ready: true
            property int revision: 0
            property string selectedWidget: "a"
            property var rows: ({a:{wid:"a",kind:"twitch_favorites",favoritePrefs:'{"sort":"manual","collapsed":["g"]}'},b:{wid:"b",kind:"twitch_favorites",favoritePrefs:'{}'},c:{wid:"c",kind:"video"}})
            function widget(id) { return rows[id] || null }
            function setOption(id,key,value) {
                const next = Object.assign({},rows)
                next[id] = Object.assign({},next[id]); next[id][key] = value
                rows = next; revision++
            }
        }
    }
    Studio.StudioFavoriteProperties { id: panel; width: parent.width; win: host }
    TestCase {
        name: "StudioFavoritePropertiesRuntime"
        when: windowShown
        function test_independent_preferences() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            const sort = findChild(panel,"favoritePreference-sort")
            verify(!!sort)
            tryCompare(sort,"currentIndex",0)
            sort.activated(2)
            tryCompare(sort,"currentIndex",2)
            compare(JSON.parse(host.store.rows.a.favoritePrefs).sort,"audience")
            const revision = host.store.revision
            sort.activated(-1)
            sort.activated(4)
            compare(host.store.revision,revision)
            panel.setPreference("fontSize",29)
            compare(JSON.parse(host.store.rows.a.favoritePrefs).fontSize,29)
            compare(JSON.parse(host.store.rows.a.favoritePrefs).collapsed[0],"g")
            host.store.selectedWidget = "b"
            tryCompare(sort,"currentIndex",3)
            compare(panel.prefs.fontSize,14)
            panel.setPreference("mode","grid")
            compare(JSON.parse(host.store.rows.a.favoritePrefs).sort,"audience")
            compare(JSON.parse(host.store.rows.b.favoritePrefs).mode,"grid")
            host.store.selectedWidget = "c"
            verify(!panel.editable)
            panel.setPreference("fontSize",30)
            verify(host.store.rows.c.favoritePrefs === undefined)
        }
    }
}
