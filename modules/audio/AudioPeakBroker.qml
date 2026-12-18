import QtQuick


// Existing and new peak consumers arbitrate one enabled monitor per node.
QtObject {
    id: broker
    property var taps: []
    property int revision: 0
    Component.onDestruction: {
        for (const tap of taps) if (tap) tap.grantedNode = null
    }
    function attach(tap) {
        if (!tap || taps.includes(tap)) return
        taps = taps.concat([tap])
        sync()
    }
    function detach(tap) {
        if (!tap) return
        tap.grantedNode = null
        taps = taps.filter(t=>t && t!==tap)
        sync()
    }
    function sync() {
        const seen = new Set(), winners = []
        for (const tap of taps) if (tap && tap.wanted && tap.node && tap.monitor && !seen.has(tap.node)) { seen.add(tap.node); winners.push(tap) }
        for (const tap of taps) if (tap && tap.grantedNode && (!winners.includes(tap) || tap.grantedNode!==tap.node)) tap.grantedNode = null
        for (const tap of winners) if (tap.grantedNode!==tap.node) tap.grantedNode = tap.node
        revision++
    }
    function monitorFor(node) {
        revision
        if (!node) return null
        for (const tap of taps) if (tap && tap.wanted && tap.node===node && tap.grantedNode===node) return tap.monitor
        return null
    }
}
