import QtQml

QtObject {
    id: controller
    required property var preferences
    required property bool wheelDebug
    readonly property int zoomPercent: Math.max(75, Math.min(200, preferences.zoomPercent))
    readonly property real uiScale: zoomPercent / 100
    function changeZoom(percent) {
        preferences.zoomPercent = Math.max(75, Math.min(200, percent))
    }
    // Studio-only preference. Exact modifier combinations leave normal scrolling intact.
    readonly property var wheelModifiers: ({
        ctrl: Qt.ControlModifier,
        shift: Qt.ShiftModifier,
        alt: Qt.AltModifier,
        meta: Qt.MetaModifier,
        ctrlShift: Qt.ControlModifier | Qt.ShiftModifier,
        ctrlAlt: Qt.ControlModifier | Qt.AltModifier,
        disabled: Qt.NoModifier
    })
    function validZoomModifier(value) {
        return typeof value === "string" && Object.prototype.hasOwnProperty.call(wheelModifiers, value)
    }
    readonly property string zoomModifier: validZoomModifier(preferences.zoomWheelModifier) ? preferences.zoomWheelModifier : "ctrl"
    readonly property int wheelModifierMask: Qt.ControlModifier | Qt.ShiftModifier | Qt.AltModifier | Qt.MetaModifier
    property real wheelRemainder: 0
    onZoomModifierChanged: wheelRemainder = 0
    readonly property Timer idleTimer: Timer {
        id: wheelIdle
        interval: 650
        repeat: false
        onTriggered: controller.wheelRemainder = 0
    }
    function wheelZoomDelta(modifiers, angleX, angleY, pixelX, pixelY) {
        if (zoomModifier === "disabled") return 0
        // Read modifiers from the delivered event, not from a device filter.
        const mods = Number(modifiers) & wheelModifierMask
        if (mods !== Number(wheelModifiers[zoomModifier])) return 0
        // Shift may remap vertical wheel motion to the horizontal axis.
        const shift = zoomModifier === "shift" || zoomModifier === "ctrlShift"
        if (angleY !== 0) return angleY
        if (shift && angleX !== 0) return angleX
        // Smooth-scroll devices can report pixels instead of angle units.
        if (pixelY !== 0) return pixelY * 3
        if (shift && pixelX !== 0) return pixelX * 3
        return 0
    }
    function changeZoomModifier(value) {
        if (validZoomModifier(value)) preferences.zoomWheelModifier = value
    }
    function zoomByWheel(delta) {
        if (zoomModifier === "disabled" || !Number.isFinite(delta) || delta === 0) return
        // High-resolution wheels can send fractions of a standard 120-unit notch.
        if (wheelRemainder * delta < 0) wheelRemainder = 0
        wheelRemainder += delta
        const steps = Math.trunc(wheelRemainder / 120)
        if (steps === 0) return
        wheelRemainder -= steps * 120
        changeZoom(zoomPercent + steps * 10)
        if (zoomPercent === 75 || zoomPercent === 200) wheelRemainder = 0
    }
    function handleWheel(event) {
        const delta = controller.wheelZoomDelta(event.modifiers,
                                         event.angleDelta.x, event.angleDelta.y,
                                         event.pixelDelta.x, event.pixelDelta.y)
        const handled = Number.isFinite(delta) && delta !== 0
        event.accepted = handled
        if (handled) {
            wheelIdle.restart()
            controller.zoomByWheel(delta)
        } else {
            wheelIdle.stop()
            controller.wheelRemainder = 0
        }
        if (controller.wheelDebug) {
            console.log("[EdgeDeck wheel] mods=" + Number(event.modifiers)
                + " expected=" + controller.wheelModifiers[controller.zoomModifier]
                + " angle=" + event.angleDelta.x + "," + event.angleDelta.y
                + " pixel=" + event.pixelDelta.x + "," + event.pixelDelta.y
                + " handled=" + handled + " zoom=" + controller.zoomPercent
                + " remainder=" + controller.wheelRemainder)
        }
    }
}
