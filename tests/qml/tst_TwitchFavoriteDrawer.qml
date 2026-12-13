import QtQuick
import QtTest
import "../../modules/twitch" as Twitch

Item {
    id: scene
    width: 720; height: 360
    property int outsideCount: 0
    QtObject {
        id: host
        property bool activePage: true
        property bool chatVisible: true
        property bool chatKeyboardVisible: false
        property bool favoritesOpen: false
        property bool toolbarDetailsOpen: false
        property var navigation: null
        property var theme: null
        property var stateWorker: ({running:false})
        property string selected: ""
        property var orderedChannels: ["first","second","third"]
        function profileAvatar(name) { return "" }
        function profileName(name) { return name }
        function profileOffline(name) { return name === "third" }
        function profileLive(name) { return name === "first" }
        function shade(color,role) { return color }
        function updateState(action,channel) { if (action==="select") selected=channel }
    }
    MouseArea { anchors.fill: parent; onPressed: scene.outsideCount++ }
    Twitch.TwitchFavoriteDrawer {
        id: drawer; page: host
        x: 320; width: 400; height: 320
    }
    TestCase {
        name: "TwitchFavoriteDrawer"
        when: windowShown
        function test_chatEdge() {
            const sheet = findChild(drawer, "favoriteSheet")
            verify(!!sheet)
            mouseDrag(scene,120,20,0,100)
            compare(scene.outsideCount,1)
            verify(!drawer.opened)
            mouseClick(scene,650,12)
            mouseDrag(scene,510,90,0,100)
            mouseDrag(scene,460,12,100,0)
            verify(!drawer.opened)
            mouseDrag(scene,500,12,0,105)
            tryCompare(drawer,"opened",true)
            tryCompare(sheet,"y",0)
            compare(sheet.height,drawer.height)
            mouseClick(scene,440,40)
            compare(host.selected,"second")
            verify(!drawer.opened)
            tryCompare(sheet,"y",-drawer.height)
            mouseDrag(scene,650,15,0,120)
            tryCompare(sheet,"y",0)
            const before = scene.outsideCount
            mouseClick(scene,115,190)
            tryCompare(drawer,"opened",false)
            compare(scene.outsideCount,before+1)
            tryCompare(sheet,"y",-drawer.height)
            mouseDrag(scene,650,12,0,95)
            tryCompare(drawer,"opened",true)
            host.chatVisible=false
            verify(!drawer.opened)
            verify(!drawer.visible)
        }
    }
}
