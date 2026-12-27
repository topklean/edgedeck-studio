import QtQml

QtObject {
    id: requirements
    required property var store
    property var extraStores: []
    property int extraRevision: 0

    // Read revision even if the list length and current page don't change.
    function needs(kinds) {
        store.revision
        extraRevision
        for (const kind of kinds) {
            if (store.has(kind)) return true
            if (Array.isArray(extraStores)) {
                for (let i = 0; i < extraStores.length; ++i) {
                    const s = extraStores[i]
                    if (s && typeof s.has === "function" && s.has(kind)) return true
                }
            }
        }
        return false
    }

    readonly property bool needsSystem: {
        store.revision
        extraRevision
        const all = [store].concat(Array.isArray(extraStores) ? extraStores : [])
        for (let k = 0; k < all.length; ++k) {
            const s = all[k]
            if (!s || !s.widgets) continue
            for (let i = 0; i < s.widgets.count; ++i) {
                const kind = s.widgets.get(i).kind
                if (kind === "system" || s.isMonitor(kind) || s.isSummary(kind))
                    return true
            }
        }
        return false
    }
    readonly property bool needsMedia: needs(["media_previous", "media_play", "media_next", "media_controls", "media_info"])
    readonly property bool needsTwitch: needs(["twitch", "viewers", "peak", "average", "duration", "streamtitle"])
    readonly property bool needsObs: needs(["stream_status", "obs_scene", "obs_scene_grid", "obs_source", "obs_source_show", "obs_source_hide", "obs_filter_show", "obs_filter_hide", "obs_filter_toggle", "obs_macro"])
    readonly property bool needsChat: needs(["twitch", "chat", "favorites"])
}
