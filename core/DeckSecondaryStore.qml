import QtQuick

// Per-display DashboardStore loader used ONLY when a parallel Deck displays
// a display layout different from the one currently edited in Studio.
Item {
    id: host
    visible: false
    property bool active: false
    property bool allowEmptyPages: true
    property string configPath: ""
    property int syncRevision: 0
    readonly property var store: active ? storeLoader.item : null

    Loader {
        id: storeLoader
        active: host.active && host.configPath.length > 0
        source: "DashboardStore.qml"
        onLoaded: {
            if (item && host.configPath) {
                item.allowEmptyPages = host.allowEmptyPages
                item.reloadFromPath(host.configPath)
            }
        }
    }

    onConfigPathChanged: {
        if (active && storeLoader.item && configPath) {
            storeLoader.item.allowEmptyPages = allowEmptyPages
            storeLoader.item.reloadFromPath(configPath)
        }
    }
    onSyncRevisionChanged: {
        if (active && storeLoader.item && configPath) {
            storeLoader.item.allowEmptyPages = allowEmptyPages
            storeLoader.item.reloadFromPath(configPath)
        }
    }
}
