import QtQuick
import QtTest
import "../../studio" as Studio

Item {
    id: fixture
    width: 400; height: 360
    property bool selected: false
    property int changes: 0
    property bool writable: true
    Studio.StudioTrackCheckBox {
        id: row
        width: 180; height: implicitHeight
        text: "Sortie · Media"
        checked: fixture.selected
        enabled: fixture.writable
        transformOrigin: Item.TopLeft
        onToggled: {
            fixture.selected = checked
            fixture.changes++
        }
    }
    TestCase {
        name: "StudioTrackCheckBoxRuntime"
        when: windowShown
        function init() {
            fixture.selected = false; fixture.changes = 0; fixture.writable = true
            row.scale = 1
        }
        function test_zoom_and_full_row_click() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            compare(row.font.pixelSize, 15)
            compare(row.indicator.width, 24)
            compare(row.indicator.height, 24)
            verify(row.height >= 44)
            for (const zoom of [.75, 1, 1.25, 1.5, 2]) {
                row.scale = zoom
                const a = row.mapToItem(fixture, 0, 0)
                const b = row.mapToItem(fixture, row.width, row.height)
                verify(Math.abs(b.y - a.y - row.height * zoom) < 1)
                const previous = fixture.changes
                mouseClick(row, row.width - 10, row.height / 2)
                compare(fixture.changes, previous + 1)
                compare(row.checked, fixture.selected)
                mouseClick(row, 20, row.height / 2)
                compare(fixture.changes, previous + 2)
                compare(row.checked, false)
            }
        }
        function test_keyboard_disabled_and_model_refresh() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            row.forceActiveFocus()
            keyClick(Qt.Key_Space)
            compare(fixture.selected, true)
            compare(fixture.changes, 1)
            fixture.selected = false
            tryCompare(row, "checked", false)
            compare(fixture.changes, 1)
            fixture.writable = false
            mouseClick(row)
            compare(fixture.changes, 1)
            compare(row.checked, false)
        }
    }
}
