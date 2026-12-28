import Quickshell
import Quickshell.Io
import QtQml

// Owned once by ShellRoot; Studio previews never create workers.
// Per-account instances are created lazily by the root service on demand.
TwitchFavoritesState {
    id: service
    script: Quickshell.shellDir + "/backend/native_favorites.py"
    profileScript: Quickshell.shellDir + "/backend/favorite_profiles.py"
    property var accountServices: ({})
    property var serviceComponent: null
    function forAccount(id) {
        if (typeof id !== "string" || !/^[0-9]{1,32}$/.test(id)) return service
        if (accountId === id) return service
        if (Object.prototype.hasOwnProperty.call(accountServices, id) && accountServices[id])
            return accountServices[id]
        if (!serviceComponent)
            serviceComponent = Qt.createComponent(Qt.resolvedUrl("TwitchFavoritesService.qml"))
        if (!serviceComponent || serviceComponent.status !== Component.Ready) return service
        const instance = serviceComponent.createObject(service, { accountId: id, i18n: Qt.binding(() => service.i18n) })
        if (!instance) return service
        accountServices[id] = instance
        return instance
    }
    function reloadAllForProfile() {
        const keys = Object.keys(accountServices || ({}))
        for (let i = 0; i < keys.length; ++i) {
            const inst = accountServices[keys[i]]
            if (inst && typeof inst.destroy === "function") inst.destroy()
        }
        accountServices = ({})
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
