import QtQuick

MouseArea {
    id: surface
    property var navigation: null
    property bool ownsGesture: false
    anchors.fill: parent
    enabled: navigation !== null
    acceptedButtons: Qt.LeftButton
    preventStealing: false
    scrollGestureEnabled: false
    function pointInCanvas(mouse) {
        return mapToItem(navigation, mouse.x, mouse.y)
    }
    onPressed: mouse => {
        ownsGesture = navigation.beginSwipe(pointInCanvas(mouse))
        if (!ownsGesture) mouse.accepted = false
    }
    onPositionChanged: mouse => {
        if (ownsGesture && pressed) navigation.moveSwipe(pointInCanvas(mouse))
    }
    onReleased: mouse => {
        if (ownsGesture) {
            navigation.moveSwipe(pointInCanvas(mouse))
            navigation.endSwipe()
        }
        ownsGesture = false
    }
    onCanceled: {
        if (ownsGesture && navigation) navigation.cancelSwipe()
        ownsGesture = false
    }
}
