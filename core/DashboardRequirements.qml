import QtQml

QtObject {
    id: requirements
    required property var store

    // Read revision even if the list length and current page don't change.
    function needs(kinds) {
        store.revision
        for (const kind of kinds)
            if (store.has(kind)) return true
        return false
    }

    readonly property bool needsSystem: {
        store.revision
        for (let i = 0; i < store.widgets.count; ++i) {
            const kind = store.widgets.get(i).kind
            if (kind === "system" || store.isMonitor(kind) || store.isSummary(kind))
                return true
        }
        return false
    }
    readonly property bool needsMedia: needs(["media_previous", "media_play", "media_next", "media_controls", "media_info"])
    readonly property bool needsTwitch: needs(["twitch", "viewers", "peak", "average", "duration", "streamtitle"])
    readonly property bool needsObs: needs(["stream_status", "obs_scene", "obs_scene_grid", "obs_source", "obs_source_show", "obs_source_hide", "obs_filter_show", "obs_filter_hide", "obs_filter_toggle", "obs_macro"])
    readonly property bool needsChat: needs(["twitch", "chat", "favorites"])
}
