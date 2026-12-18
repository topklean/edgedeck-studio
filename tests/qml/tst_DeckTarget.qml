import QtQuick
import QtTest
import "../../core/DeckTarget.js" as Targets

TestCase {
    name: "DeckTarget"
    QtObject {
        id: output
        property string name: "DP-3"
        property int width: 2560
        property int height: 720
    }
    property var screens: []
    readonly property var deck: Targets.resolveDeck("primary", "DP-3", screens)

    function test_native_properties() {
        failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
        compare(deck.status, "missing")
        screens = [output]
        compare(deck.status, "resolved")
        const previous = deck
        compare(previous.target.capabilities.width, 2560)
        compare(previous.target.capabilities.touch, null)
        output.width = 1280
        compare(deck.target.capabilities.width, 1280)
        compare(previous.target.capabilities.width, 2560)
        screens = [output, {name:"DP-3"}]
        compare(deck.status, "ambiguous")
        compare(deck.target, null)
        output.name = "DP-2"
        compare(deck.status, "resolved")
        compare(deck.target.capabilities.width, null)
        screens = []
        compare(deck.target, null)
        compare(deck.id, "primary")
    }
}
