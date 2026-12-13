import QtQuick
import "Swipe.js" as SwipeLogic

// One pointer, exclusive axis chosen before any action. Coordinates are stable
// even while the header itself moves with the drawer.
MouseArea {
    id: gesture
    required property var controller
    required property var navigation
    property bool closing: false
    property bool horizontalAllowed: false
    property bool openOnCenterTap: false
    property int axis: 0
    property bool tracking: false
    property bool ownsSwipe: false
    property point origin
    acceptedButtons: Qt.LeftButton
    preventStealing: false
    scrollGestureEnabled: false
    function mapped(mouse) { return mapToItem(navigation, mouse.x, mouse.y) }
    function beginGesture(point) {
        origin=point;axis=0;ownsSwipe=false;tracking=true
    }
    function moveGesture(point) {
        if(!tracking)return
        const dx=point.x-origin.x,dy=point.y-origin.y
        if(axis===0){
            axis=SwipeLogic.lockedAxis(axis,dx,dy)
            if(axis===1 && horizontalAllowed)ownsSwipe=navigation.beginSwipe(origin)
            if(axis===-1)controller.beginDrag(closing)
        }
        if(axis===1 && ownsSwipe)navigation.moveSwipe(point)
        else if(axis===-1)controller.moveDrag(dy)
    }
    function finishGesture(point) {
        if(!tracking)return
        moveGesture(point)
        const a=axis,swipe=ownsSwipe
        tracking=false;axis=0;ownsSwipe=false
        if(swipe)navigation.endSwipe()
        else if(a===-1)controller.finishDrag(point.y-origin.y)
        else if(a===0 && openOnCenterTap && Math.abs(origin.x-navigation.width/2)<=36)controller.setOpened(true)
    }
    function cancelGesture() {
        const a=axis,swipe=ownsSwipe
        tracking=false;axis=0;ownsSwipe=false
        if(swipe)navigation.cancelSwipe()
        if(a===-1)controller.cancelDrag()
    }
    onPressed: mouse => beginGesture(mapped(mouse))
    onPositionChanged: mouse => { if(pressed)moveGesture(mapped(mouse)) }
    onReleased: mouse => finishGesture(mapped(mouse))
    onCanceled: cancelGesture()
    onEnabledChanged: if(!enabled && tracking)cancelGesture()
    Component.onDestruction: if(tracking)cancelGesture()
}
