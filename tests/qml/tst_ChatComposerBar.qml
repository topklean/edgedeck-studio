import QtQuick
import QtTest
import "../../modules/twitch" as Twitch
import "../../modules/twitch/ChatDraft.js" as Draft

// The actual footer, without loading Quickshell or the send worker.
Item {
    id: fixture
    width: 380; height: 360
    property var theme: ({name:"EdgeDeck Original", iconColor:"original", iconWeight:"original", iconScale:100, text:"#e2edf9"})
    property int controlHeight: 30
    function shade(original, role) { return original }
    function iconSource(glyph) { return Qt.resolvedUrl("../../pages/icons/" + glyph + ".svg") }
    QtObject {
        id: fake
        property bool available: true
        property bool sending: false
        property bool keyboard: false
        property string replyId: ""
        property string replySender: "Parent"
        property string replyBody: "Message"
        property string senderLogin: "test-user"
        property string senderId: available ? "123" : ""
        property string channel: "test-channel"
        property string feedback: ""
        readonly property int count: bar.editor ? Array.from(bar.editor.text).length : 0
        readonly property bool validDraft: count > 0 && count <= 500 && bar.editor.text.trim().length > 0
        property int sends: 0
        function erase() { Draft.erase(bar.editor) }
        function clearReply() { replyId = "" }
        function hideKeyboard() { keyboard = false; bar.editor.focus = false }
        function submit() { if (available && !sending && validDraft) sends++ }
    }
    Twitch.ChatComposerBar {
        id: bar
        page: fixture; controller: fake
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
    }
    TestCase {
        name: "ChatComposerBarRuntime"
        when: windowShown
        function init() {
            fake.available=true; fake.sending=false; fake.keyboard=false; fake.replyId=""; fake.sends=0
            bar.editor.text=""; fake.hideKeyboard()
        }
        function test_footer_and_explicit_send() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError|Non-existent attached object/)
            compare(bar.y + bar.height, fixture.height)
            verify(bar.height > 0 && bar.height < fixture.height / 2)
            const send=findChild(bar,"chatSend")
            verify(send!==null)
            verify(!send.enabled)
            bar.editor.text="Bonjour"
            tryCompare(send,"enabled",true)
            compare(fake.sends,0)
            mouseClick(send)
            compare(fake.sends,1)
            fake.sending=true
            tryCompare(send,"enabled",false)
            tryCompare(bar.editor,"readOnly",true)
        }
        function test_unicode_erase_real_editor() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            for (const emoji of ["👍", "❤️", "😂", "🔥", "👏", "👍🏽", "👩‍💻", "🇫🇷", "1️⃣", "e\u0301"]) {
                bar.editor.text = "x" + emoji + " y"
                bar.editor.cursorPosition = bar.editor.text.length - 1
                fake.erase()
                compare(bar.editor.text, "x" + emoji + "y")
                fake.erase()
                compare(bar.editor.text, "xy")
                compare(bar.editor.cursorPosition, 1)
            }
            bar.editor.text = "a👍b"
            bar.editor.select(1, 3)
            fake.erase()
            compare(bar.editor.text, "ab")
            bar.editor.cursorPosition = 0
            fake.erase()
            compare(bar.editor.text, "ab")
        }
        function test_keyboard_reply_and_read_only() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            bar.editor.text="brouillon"
            const toggle=findChild(bar,"chatKeyboardToggle")
            mouseClick(toggle)
            compare(fake.keyboard,true)
            mouseClick(toggle)
            compare(fake.keyboard,false)
            compare(bar.editor.text,"brouillon")
            fake.replyId="id"
            const cancel=findChild(bar,"chatCancelReply")
            tryCompare(cancel,"visible",true)
            mouseClick(cancel)
            compare(fake.replyId,"")
            fake.available=false
            tryCompare(bar.editor,"visible",false)
            compare(bar.editor.text,"brouillon")
            compare(fake.sends,0)
        }
    }
}
