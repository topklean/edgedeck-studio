pragma Singleton
import QtQml

QtObject {
    readonly property var nodes: ({ values: [] })
    readonly property var defaultAudioSink: null
    readonly property var defaultAudioSource: null
}
