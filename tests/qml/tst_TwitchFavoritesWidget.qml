import QtQuick
import QtTest
import "../../widgets"
import "../../modules/twitch" as Twitch
import "../../core/LayoutCatalog.js" as Catalog
import "../../studio/StudioPalette.js" as Palette

Item {
    id: scene
    width: 720; height: 480
    Component {
        id: stateComponent
        Twitch.TwitchFavoritesState {
            script: "favorites.py"; profileScript: "profiles.py"
            stateWorker: QtObject {
                property bool running: false
                property var command: []
                property int starts: 0
                onRunningChanged: if (running) starts++
            }
            profileWorker: QtObject {
                property bool running: false
                property var command: []
                property int starts: 0
                onRunningChanged: if (running) starts++
            }
        }
    }
    QtObject {
        id: navFixture
        property int plays: 0
        function playFavorite(channel) { plays++; return true }
    }
    Component {
        id: widgetComponent
        TwitchFavoritesWidget {
            width: 300; height: 200
            theme: Catalog.themes[2]
            navigation: navFixture
            onPreferencesRequested: value => preferencesJson = value
        }
    }
    TestCase {
        name: "TwitchFavoritesWidgetRuntime"
        when: windowShown
        function test_themed_settings_geometry() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            const state = createTemporaryObject(stateComponent, scene)
            const widget = createTemporaryObject(widgetComponent, scene, {favorites:state, activePage:true, width:180, height:120, theme:Catalog.themes[2]})
            verify(!!widget)
            const menu = findChild(widget, "favoriteSettings")
            verify(!!menu)
            menu.open()
            tryCompare(menu, "opened", true)
            verify(menu.width > widget.width)
            verify(menu.width <= menu.parent.width - 32)
            verify(menu.height <= menu.parent.height - 32)
            verify(Qt.colorEqual(menu.background.color, widget.theme.panel))
            const field = findChild(menu.contentItem, "favoriteSearch")
            const mode = findChild(menu.contentItem, "favoriteMode")
            const scroll = findChild(menu.contentItem, "favoriteSettingsScroll")
            const close = findChild(menu.contentItem, "favoriteSettingsClose")
            verify(!!field && !!mode && !!scroll && !!close)
            tryCompare(field, "height", 56)
            compare(field.font.pixelSize, 18)
            verify(Qt.colorEqual(field.background.color, widget.theme.surface))
            verify(Qt.colorEqual(mode.background.color, widget.theme.surface))
            compare(close.font.pixelSize, 18)
            verify(close.y >= scroll.y + scroll.height)
            scroll.contentY = Math.max(0, mode.y - 20)
            mode.popup.open()
            tryCompare(mode.popup, "opened", true)
            verify(Qt.colorEqual(mode.popup.background.color, widget.theme.panel))
            const options = mode.popup.contentItem
            tryVerify(() => !!options.itemAtIndex(1))
            compare(options.itemAtIndex(1).height, 56)
            mouseClick(options.itemAtIndex(1))
            tryVerify(() => widget.prefs.mode === "grid")
            tryCompare(mode.popup, "visible", false)
            widget.theme = Catalog.themes[7]
            verify(Qt.colorEqual(menu.background.color, widget.theme.panel))
            verify(Qt.colorEqual(field.color, widget.theme.text))
            widget.editing = true
            tryVerify(() => scroll.contentHeight > scroll.height)
            verify(close.y >= scroll.y + scroll.height)
            mouseClick(close)
            tryCompare(menu, "visible", false)
            menu.open()
            tryCompare(menu, "opened", true)
            widget.activePage = false
            tryCompare(menu, "visible", false)
        }
        function test_groups_and_preferences() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            const state = createTemporaryObject(stateComponent, scene)
            const first = createTemporaryObject(widgetComponent, scene, {favorites:state, activePage:true})
            const second = createTemporaryObject(widgetComponent, scene, {favorites:state, activePage:true})
            state.acceptState('{"ok":true,"channels":["alice","bob"],"selected":"alice","groups":[{"id":"ungrouped","name":"Non classés"},{"id":"g","name":"Gaming"}],"favorites":[{"login":"alice","groupId":"g"},{"login":"bob","groupId":"ungrouped"}]}')
            state.stateWorker.running = false; state.stateExited(0)
            compare(state.groups.length, 2)
            first.preferencesJson = '{"mode":"grid","sort":"manual","collapsed":["g"],"fontSize":28}'
            compare(first.nameFont,28); compare(second.nameFont,14)
            verify(first.rowHeight > second.rowHeight)
            compare(first.prefs.mode,"grid"); compare(second.prefs.mode,"list")
            first.editing = true; first.toggle("alice"); compare(first.chosen.length,1)
            verify(first.canDrag)
            verify(first.mutate("move_many", {group:"ungrouped",logins:first.chosen,before:null}))
            compare(state.stateWorker.command[3],"move_many")
            verify(!second.mutate("group_delete",{group:"g"}))
            state.acceptState('{"ok":true,"channels":["bob","alice"],"selected":"alice","groups":[{"id":"ungrouped","name":"Non classés"},{"id":"g","name":"Gaming"}],"favorites":[{"login":"bob","groupId":"ungrouped"},{"login":"alice","groupId":"ungrouped"}]}')
            state.stateWorker.running=false; state.stateExited(0)
            compare(state.favoriteRows[1].groupId,"ungrouped"); compare(first.chosen.length,0)
            first.destroy()
            tryVerify(() => state.activeClients.length === 1)
            second.destroy()
            tryVerify(() => state.activeClients.length === 0)
            verify(!state.profileTimer.running)
        }
        function test_studio_management_without_collecting() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            const state = createTemporaryObject(stateComponent, scene)
            const manager = createTemporaryObject(widgetComponent, scene, {favorites:state, managementMode:true, activePage:true, theme:Palette.fallback})
            verify(!!manager)
            verify(manager.editing)
            compare(state.activeClients.length, 0)
            verify(!state.stateWorker.running)
            state.ensureLoaded()
            verify(state.stateWorker.running)
            state.acceptState('{"ok":true,"channels":["alice"],"selected":"alice"}')
            state.stateWorker.running = false; state.stateExited(0)
            verify(manager.canEdit)
            verify(!state.profileWorker.running)
            verify(!manager.play("alice"))
            verify(manager.mutate("group_create", {name:"Studio"}))
            compare(state.stateWorker.command[3],"group_create")
            manager.activePage = false
            verify(!manager.canEdit)
            compare(state.activeClients.length, 0)
            compare(state.requester, null)
            manager.destroy()
            tryCompare(state, "requester", null)
        }
        function test_service_replacement() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            const a = createTemporaryObject(stateComponent, scene)
            const b = createTemporaryObject(stateComponent, scene)
            const list = createTemporaryObject(widgetComponent, scene, {favorites:a, activePage:true})
            compare(a.activeClients.length, 1)
            list.favorites = null
            compare(a.activeClients.length, 0)
            verify(!list.canEdit)
            verify(!list.play("alice"))
            verify(!list.mutate("group_create", {name:"Missing"}))
            list.favorites = b
            compare(b.activeClients.length, 1)
            compare(b.stateWorker.starts, 1)
            list.favorites = a
            compare(b.activeClients.length, 0)
            compare(a.activeClients.length, 1)
            compare(a.stateWorker.starts, 1)
            list.destroy()
            tryVerify(() => a.activeClients.length === 0)
        }
        function test_passive_and_shared() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            const state = createTemporaryObject(stateComponent, scene)
            const preview = createTemporaryObject(widgetComponent, scene, {favorites:state, preview:true, activePage:true})
            verify(!!preview)
            compare(state.activeClients.length, 0)
            verify(!state.stateWorker.running)
            const first = createTemporaryObject(widgetComponent, scene, {favorites:state, activePage:true})
            compare(state.activeClients.length, 1)
            verify(state.profileTimer.running)
            const second = createTemporaryObject(widgetComponent, scene, {favorites:state, activePage:true})
            verify(!!first && !!second)
            compare(state.stateWorker.starts, 1)
            compare(state.activeClients.length, 2)
            verify(state.stateWorker.running)
            state.acceptState('{"ok":true,"channels":["alice","bob"],"selected":"alice"}')
            state.stateWorker.running = false; state.stateExited(0)
            tryVerify(() => state.profileWorker.running)
            state.acceptProfiles('{"ok":true,"profiles":{"alice":{"live":true},"bob":{"live":false}}}')
            state.profileWorker.running = false; state.profilesExited(0)
            compare(navFixture.plays, 0)
            verify(!preview.play("alice")); verify(!first.play("bob"))
            verify(first.play("alice")); compare(navFixture.plays, 1)
            verify(!preview.mutate("group_create", {name:"Preview"}))
            preview.destroy()
            wait(0)
            compare(state.activeClients.length, 2)
            compare(state.profileWorker.starts, 1)
            verify(first.mutate("group_create", {name:"Active"}))
            verify(state.requester === first)
            first.activePage = false
            compare(state.activeClients.length, 1)
            compare(state.requester, null)
            verify(state.profileTimer.running)
            second.activePage = false
            compare(state.activeClients.length, 0)
            verify(!state.profileTimer.running)
            state.refreshProfiles(true)
            compare(state.profileWorker.starts, 1)
            compare(state.stateWorker.starts, 2)
        }
    }
}
