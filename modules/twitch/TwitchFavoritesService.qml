import Quickshell
import Quickshell.Io
import QtQml

// Owned once by ShellRoot; Studio previews never create workers.
// Per-account instances are created lazily by the root service on demand.
TwitchFavoritesState {
    id: service
    script: Quickshell.shellDir + "/backend/native_favorites.py"
    profileScript: Quickshell.shellDir + "/backend/favorite_profiles.py"
    property var _cache: ({ comp: null, map: {} })
    function forAccount(id) {
        if (typeof id !== "string" || !/^[0-9]{1,32}$/.test(id)) return service
        if (accountId === id) return service
        if (Object.prototype.hasOwnProperty.call(_cache.map, id) && _cache.map[id])
            return _cache.map[id]
        if (!_cache.comp)
            _cache.comp = Qt.createComponent(Qt.resolvedUrl("TwitchFavoritesService.qml"))
        if (!_cache.comp || _cache.comp.status !== Component.Ready) return service
        const instance = _cache.comp.createObject(service, { accountId: id, i18n: Qt.binding(() => service.i18n) })
        if (!instance) return service
        _cache.map[id] = instance
        return instance
    }
    function reloadAllForProfile() {
        const keys = Object.keys(_cache.map || ({}))
        for (let i = 0; i < keys.length; ++i) {
            const inst = _cache.map[keys[i]]
            if (inst && typeof inst.destroy === "function") inst.destroy()
        }
        _cache.map = ({})
        loaded = false
        channels = []
        profiles = ({})
        profileStatusValid = false
        if (typeof ensureLoaded === "function") ensureLoaded()
    }
    stateWorker: Process {
        stdout: SplitParser { onRead: line => service.acceptState(line) }
        onExited: (code, status) => service.stateExited(code)
    }
    profileWorker: Process {
        stdout: SplitParser { onRead: line => service.acceptProfiles(line) }
        onExited: (code, status) => service.profilesExited(code)
    }
}
