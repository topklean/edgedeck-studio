pragma Singleton
import QtQml

QtObject {
    readonly property int Stopped: 0
    readonly property int Playing: 1
    readonly property int Paused: 2
}
