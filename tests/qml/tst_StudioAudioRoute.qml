import QtQuick
import QtQuick.Controls
import QtTest
import "../../studio" as Studio
import "../../modules/audio/AudioRouting.js" as Routing

Item {
    width: 400
    height: 360
    QtObject {
        id: fixture
        property var outputs: [{id:"a",description:"Media",isDefault:true}, {id:"b",description:"Music",isDefault:false}]
        property var requests: ({"widget:tw":"text:a", "widget:vid":"text:b"})
        property bool writable: true
        property int writes: 0
        function routeFor(wid) {
            return Routing.resolve(outputs,outputs[0],Routing.requestFor(requests,wid))
        }
        function outputChoices(wid) {
            return Routing.outputChoices(outputs,Routing.requestFor(requests,wid))
        }
        function setRoute(target,id) {
            if(!writable || (id && !Routing.findOutput(outputs,id)))return JSON.stringify({ok:false,error:"test-refusal"})
            const next=Object.assign({},requests)
            next[target]=id
            requests=next
            writes++
            return JSON.stringify({ok:true})
        }
    }
    Studio.StudioAudioRoute {
        id: panel
        transformOrigin: Item.TopLeft
        width: 330
        routing: fixture
        widgetId: "tw"
        canEdit: true
    }
    TestCase {
        name: "StudioAudioRouteRuntime"
        when: windowShown
        function init() {
            panel.scale=1; panel.width=330; panel.popupZoom=1
            fixture.outputs=[{id:"a",description:"Media",isDefault:true},{id:"b",description:"Music",isDefault:false}]
            fixture.requests=({"widget:tw":"text:a", "widget:vid":"text:b"})
            fixture.writable=true
            fixture.writes=0
            panel.widgetId="tw"
            panel.canEdit=true
            panel.errorMessage=""
        }
        function test_selection_and_model_refresh() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            const combo=findChild(panel,"audioDestination")
            verify(combo!==null)
            tryCompare(combo,"currentValue","text:a")
            // Exercise the real onActivated handler, no hardware or real user input.
            combo.activated(combo.indexOfValue("text:b"))
            tryCompare(combo,"currentValue","text:b")
            compare(fixture.requests["widget:tw"],"text:b")
            compare(fixture.requests["widget:vid"],"text:b")
            compare(fixture.writes,1)
            // Model order changes; same ID must still be selected.
            fixture.outputs=[fixture.outputs[1],fixture.outputs[0]]
            tryCompare(combo,"currentValue","text:b")
            panel.widgetId="vid"
            tryCompare(combo,"currentValue","text:b")
            combo.activated(combo.indexOfValue(""))
            tryCompare(combo,"currentValue","")
            compare(fixture.requests["widget:tw"],"text:b")
            compare(fixture.requests["widget:vid"],"")
        }
        function test_popup_geometry_and_click() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            const combo=findChild(panel,"audioDestination")
            verify(combo!==null)
            panel.width=210
            panel.scale=1.5
            panel.popupZoom=1.5
            combo.popup.open()
            tryCompare(combo.popup,"opened",true)
            compare(combo.popup.rowHeight,66)
            // The test runner's actual window may be narrower than this Item.
            // Wait for layout and popup positioning, then enforce the full
            // scaled width unless the documented window cap requires less.
            verify(!!combo.popup.hostWindow)
            tryVerify(function() {
                const targetWidth = Math.max(0, Math.min(combo.width * 1.5,
                    combo.popup.hostWindow.width - 2 * combo.popup.margins))
                return targetWidth > 0 && Math.abs(combo.popup.width - targetWidth) <= 1
            }, 2000, "Popup width: actual=" + combo.popup.width +
                ", scaled field=" + combo.width * 1.5 +
                ", window=" + combo.popup.hostWindow.width + ", margins=" + combo.popup.margins)
            verify(combo.popup.width > 0)
            verify(combo.popup.width <= combo.popup.hostWindow.width - 2 * combo.popup.margins + 1)
            const options=combo.popup.contentItem
            const target=combo.indexOfValue("text:b")
            options.positionViewAtIndex(target,ListView.Contain)
            tryVerify(function(){
                const item = options.itemAtIndex(target)
                if (!item) return false
                const center = item.mapToItem(options, item.width / 2, item.height / 2)
                return center.x >= 0 && center.x < options.width && center.y >= 0 && center.y < options.height
            }, 2000, "Target option must be visible and clickable")
            const delegate=options.itemAtIndex(target)
            compare(delegate.height,66)
            compare(delegate.font.pixelSize,Math.round(combo.font.pixelSize*1.5))
            mouseClick(delegate)
            tryCompare(combo,"currentValue","text:b")
            compare(fixture.requests["widget:tw"],"text:b")
            compare(fixture.writes,1)
            tryCompare(combo.popup,"visible",false)
        }
        function test_missing_and_refused() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            const combo=findChild(panel,"audioDestination")
            fixture.outputs=[{id:"b",description:"Music",isDefault:true}]
            tryVerify(function(){return panel.route.blocked})
            tryCompare(combo,"currentValue","text:a")
            verify(combo.currentText.indexOf("Indisponible")>=0)
            fixture.writable=false
            combo.activated(combo.indexOfValue("text:b"))
            tryCompare(combo,"currentValue","text:a")
            verify(panel.errorMessage.indexOf("test-refusal")>=0)
            compare(fixture.requests["widget:tw"],"text:a")
            panel.canEdit=false
            tryCompare(combo,"enabled",false)
            fixture.outputs=[{id:"a",description:"Media",isDefault:false},{id:"b",description:"Music",isDefault:true}]
            tryVerify(function(){return !panel.route.blocked})
            tryCompare(combo,"currentValue","text:a")
        }
    }
}
