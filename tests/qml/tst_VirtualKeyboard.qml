import QtQuick
import QtTest
import "../../modules/twitch" as Twitch

// No Quickshell, OAuth or backend send: real visual component with fake controller.
Item {
    id: fixture
    width: 900; height: 360
    property var theme: ({name:"EdgeDeck Original", iconColor:"original", iconWeight:"original", iconScale:100, text:"#e2edf9"})
    property int controlHeight: 30
    function shade(original, role) { return original }
    function iconSource(glyph) { return Qt.resolvedUrl("../../pages/icons/" + glyph + ".svg") }
    QtObject {
        id: fake
        property bool available: true
        property bool sending: false
        property bool symbols: false
        property bool capitals: false
        property bool shown: true
        property string typed: ""
        function insertText(text) { typed += text }
        function insertReaction(text) { typed += text + " " }
        function erase() { typed = typed.slice(0, -1) }
        function hideKeyboard() { shown = false }
    }
    Component {
        id: keyboardFactory
        Twitch.VirtualKeyboardOverlay {
            page: fixture; controller: fake
            width: fixture.width * .68
            anchors { left: parent.left; bottom: parent.bottom }
            visible: fake.shown && fake.available
        }
    }
    TestCase {
        name: "VirtualKeyboardRuntime"
        when: windowShown
        property var keyboard
        function init() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError|Non-existent attached object/)
            fake.available=true; fake.sending=false; fake.symbols=false; fake.capitals=false; fake.shown=true; fake.typed=""
            keyboard = createTemporaryObject(keyboardFactory, fixture)
            verify(keyboard !== null)
        }
        function clickKey(name, expectedRow) {
            const key = findChild(keyboard, name)
            verify(key !== null)
            verify(key.visible && key.enabled && key.width > 0 && key.height > 0)
            const center = key.mapToItem(keyboard, key.width / 2, key.height / 2)
            const row = Math.floor(center.y / (keyboard.height / 5))
            compare(row, expectedRow)
            verify(center.x >= 0 && center.x < keyboard.width)
            mouseClick(key)
            return key
        }
        function test_geometry_and_keys() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError|Non-existent attached object/)
            compare(keyboard.width, fixture.width * .68)
            compare(keyboard.y + keyboard.height, fixture.height)
            compare(keyboard.height,162)
            verify(keyboard.keyHeight >= 26)
            verify(keyboard.visible)
            const letter=findChild(keyboard,"key-a")
            verify(letter!==null)
            verify(letter.enabled)
            mouseClick(letter)
            compare(fake.typed,"a")
            mouseClick(findChild(keyboard,"keyboardShift"))
            compare(fake.capitals,true)
            verify(findChild(keyboard,"keyboardShift").selectedMode)
            mouseClick(letter)
            compare(fake.typed,"aA")
            mouseClick(findChild(keyboard,"keyboardSpace"))
            compare(fake.typed,"aA ")
            mouseClick(findChild(keyboard,"keyboardErase"))
            compare(fake.typed,"aA")
            mouseClick(findChild(keyboard,"keyboardSymbols"))
            compare(fake.symbols,true)
            verify(findChild(keyboard,"keyboardSymbols").selectedMode)
            // Same physical slot, updated label/value, no layout polish race.
            verify(findChild(keyboard,"key-1") === letter)
            clickKey("key-1",1)
            compare(fake.typed,"aA1")
            clickKey("key-@",2)
            compare(fake.typed,"aA1@")
            clickKey("key-!",3)
            compare(fake.typed,"aA1@!")
            mouseClick(findChild(keyboard,"keyboardSymbols"))
            compare(fake.symbols,false)
            verify(!findChild(keyboard,"keyboardSymbols").selectedMode)
            verify(findChild(keyboard,"key-a") === letter)
            clickKey("key-a",1)
            compare(fake.typed,"aA1@!A")
            mouseClick(findChild(keyboard,"reaction-Kappa"))
            compare(fake.typed,"aA1@!AKappa ")
        }
        function test_hide_and_unavailable() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            fake.typed="brouillon"
            fake.sending=true
            tryCompare(findChild(keyboard,"key-a"),"enabled",false)
            mouseClick(findChild(keyboard,"keyboardHide"))
            compare(fake.shown,false)
            compare(fake.typed,"brouillon")
            fake.shown=true; fake.sending=false; fake.available=false
            tryCompare(keyboard,"visible",false)
            compare(fake.typed,"brouillon")
        }
    }
}
