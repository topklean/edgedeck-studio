import Quickshell
import Quickshell.Io

// Owned once by ShellRoot; Studio previews never create workers.
TwitchFavoritesState {
    id: service
    script: Quickshell.shellDir + "/backend/native_favorites.py"
    profileScript: Quickshell.shellDir + "/backend/favorite_profiles.py"
    stateWorker: Process {
        stdout: SplitParser { onRead: line => service.acceptState(line) }
        onExited: (code, status) => service.stateExited(code)
    }
    profileWorker: Process {
        stdout: SplitParser { onRead: line => service.acceptProfiles(line) }
        onExited: (code, status) => service.profilesExited(code)
    }
}
