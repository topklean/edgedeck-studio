import QtQuick

// Registry adapter: no capture or audio writes here.
QtObject {
    id: tap
    property var broker: null
    property var node: null
    property var monitor: null
    property bool wanted: false
    property var grantedNode: null
    property var attachedBroker: null
    property bool completed: false
    function rebind() {
        if (!completed || attachedBroker===broker) return
        if (attachedBroker) attachedBroker.detach(tap)
        grantedNode = null
        attachedBroker = broker
        if (attachedBroker) attachedBroker.attach(tap)
    }
    function changed() { if (completed && attachedBroker) attachedBroker.sync() }
    onBrokerChanged: rebind()
    onNodeChanged: changed()
    onWantedChanged: changed()
    onMonitorChanged: changed()
    Component.onCompleted: { completed=true; rebind() }
    Component.onDestruction: { completed=false; if (attachedBroker) attachedBroker.detach(tap) }
}
