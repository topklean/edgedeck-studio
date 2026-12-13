import QtQml
import QtMultimedia

// Exactly one AudioOutput per existing MediaPlayer. Keep user mute separate from route loss.
AudioOutput {
    id: output
    required property var route
    property bool userMuted: false
    property var routingService: null
    property string widgetId: ""
    property var volumeWriter: null
    property bool registrationReady: false
    property var registeredService: null
    function syncRegistration() {
        if (!registrationReady) return
        if (registeredService) registeredService.unregisterOutput(output)
        registeredService = routingService
        if (registeredService && widgetId) registeredService.registerOutput(widgetId, output, volumeWriter)
    }
    onWidgetIdChanged: syncRegistration()
    onRoutingServiceChanged: syncRegistration()
    onVolumeWriterChanged: syncRegistration()
    Component.onCompleted: { registrationReady=true; syncRegistration() }
    Component.onDestruction: if (registeredService) registeredService.unregisterOutput(output)
    readonly property bool routeBlocked: !!output.route && output.route.blocked
    muted: output.userMuted || output.routeBlocked
    device: output.route.device
    onRouteBlockedChanged: if (routeBlocked)
        console.warn("[EdgeDeck audio] sortie explicite indisponible; mise en silence du lecteur")
}
