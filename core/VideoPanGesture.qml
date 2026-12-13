import QtQuick
import "Swipe.js" as SwipeLogic
import "VideoPan.js" as Pan

// Stable viewport surface: never move this item with the video.
MouseArea {
    id: gesture
    property var navigation: null
    property real xLimit: 0
    property real yLimit: 0
    property real offsetX: 0
    property real offsetY: 0
    property point origin: Qt.point(0, 0)
    property point previous: Qt.point(0, 0)
    property int axis: 0
    property string mode: "pending"
    property bool ownsSwipe: false
    property bool tracking: false
    property bool pinching: false
    property bool tapCandidate: false
    signal tapped()
    onPinchingChanged: if (pinching) finishGesture(true)
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton
    preventStealing: false // allow the global three-finger Overview gesture
    scrollGestureEnabled: false
    onXLimitChanged: offsetX = Pan.clamp(offsetX, xLimit)
    onYLimitChanged: offsetY = Pan.clamp(offsetY, yLimit)
    onEnabledChanged: if (!enabled) finishGesture(true)

    function mapped(mouse) {
        return mapToItem(navigation || gesture, mouse.x, mouse.y)
    }
    function reset() {
        finishGesture(true)
        offsetX = 0
        offsetY = 0
    }
    function updateGesture(mouse) {
        if (!tracking) return
        const p = mapped(mouse)
        if (axis === 0) {
            axis = SwipeLogic.lockedAxis(axis, p.x - origin.x, p.y - origin.y)
            if (axis === 0) return
            mode = Pan.action(axis, xLimit, yLimit)
            if (mode === "swipe" && navigation) ownsSwipe = navigation.beginSwipe(origin)
        }
        // Pan in local units (the widget can itself be scaled). Use incremental
        // movement so reversing at a boundary responds immediately.
        if (mode === "panX") offsetX = Pan.clamp(offsetX + mouse.x - previous.x, xLimit)
        else if (mode === "panY") offsetY = Pan.clamp(offsetY + mouse.y - previous.y, yLimit)
        else if (mode === "swipe" && ownsSwipe && navigation) navigation.moveSwipe(p)
        previous = Qt.point(mouse.x, mouse.y)
    }
    function finishGesture(canceled) {
        const swipe = ownsSwipe
        ownsSwipe = false
        tracking = false
        tapCandidate = false
        axis = 0
        mode = "pending"
        if (swipe && navigation) {
            if (canceled) navigation.cancelSwipe()
            else navigation.endSwipe()
        }
    }
    function releaseGesture(mouse) {
        updateGesture(mouse)
        const wasTap = tracking && tapCandidate && axis === 0 && !pinching
        finishGesture(false)
        if (wasTap) tapped()
    }
    onPressed: mouse => {
        if (pinching) { mouse.accepted = false; return }
        tracking = true
        tapCandidate = true
        origin = mapped(mouse)
        previous = Qt.point(mouse.x, mouse.y)
        axis = 0
        mode = "pending"
        ownsSwipe = false
    }
    onPositionChanged: mouse => { if (pressed) updateGesture(mouse) }
    onPressAndHold: tapCandidate = false
    onReleased: mouse => releaseGesture(mouse)
    onCanceled: finishGesture(true)
}
