import QtQuick
import QtQuick.Layouts

// Top-down playlist management drawer for narrow screens (< 580px):
// pull-down gesture & lazy sheet content sharing MusicPlaylistListContent.
Item {
    id: drawer
    required property var host
    required property bool paneVisible

    z: 10
    property bool opened: false
    readonly property real edgeHeight: Math.min(36, height)
    property real distance: 0
    readonly property bool available: !host.preview && host.activePage && paneVisible
        && !(host.navigation && host.navigation.inOverview)
    visible: available
    enabled: available
    clip: true
    onOpenedChanged: if (!opened) {
        host.confirmDeleteId = ""
        host.renamingPlaylistId = ""
        host.creatingPlaylist = false
    }
    onAvailableChanged: if (!available) { opened = false; distance = 0 }
    Keys.onEscapePressed: event => { event.accepted = opened; opened = false }

    // Close passively when tapping/clicking outside the drawer
    Item {
        parent: drawer.Window.window ? drawer.Window.window.contentItem : null
        anchors.fill: parent
        z: 10000
        visible: drawer.opened && drawer.available
        PointHandler {
            onActiveChanged: if (active) {
                const p = drawer.mapFromItem(parent, point.position.x, point.position.y)
                if (p.x < 0 || p.y < 0 || p.x >= drawer.width || p.y >= drawer.height)
                    drawer.opened = false
            }
        }
    }

    // Top-edge downward drag trigger over the track list
    Item {
        width: parent.width
        height: drawer.edgeHeight
        enabled: !drawer.opened
        DragHandler {
            id: playlistPull
            target: null
            xAxis.enabled: false
            yAxis.minimum: 0
            grabPermissions: PointerHandler.CanTakeOverFromItems | PointerHandler.ApprovesCancellation
            onActiveTranslationChanged: {
                if (active) drawer.distance = Math.max(0, Math.min(drawer.height, activeTranslation.y))
            }
            onCanceled: drawer.distance = 0
            onActiveChanged: if (!active) {
                if (drawer.available && drawer.distance >= Math.min(38, drawer.height / 4))
                    drawer.opened = true
                drawer.distance = 0
            }
        }
    }

    // Sliding sheet containing all playlists and playlist management controls (lazy content Loader)
    Item {
        id: playlistSheet
        objectName: "musicPlaylistSheet"
        width: drawer.width
        height: drawer.height
        y: drawer.opened ? 0 : drawer.distance - height
        Behavior on y {
            enabled: !playlistPull.active && drawer.available
            NumberAnimation { duration: 155; easing.type: Easing.OutCubic }
        }

        Loader {
            anchors.fill: parent
            active: drawer.available && (drawer.opened || drawer.distance > 0 || playlistSheet.y > -playlistSheet.height)
            sourceComponent: Rectangle {
                radius: 12
                color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.94)
                border.width: 1
                border.color: Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.14)
                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6
                    visible: playlistSheet.y > -playlistSheet.height
                    enabled: drawer.opened

                    // Drawer management toolbar
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Text {
                            Layout.fillWidth: true
                            text: host.tr("music.playlistsHeading", { count: host.playlists.length }, "PLAYLISTS · " + host.playlists.length)
                            color: host.theme.accent
                            font.pixelSize: 12
                            font.bold: true
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }

                        MusicPlayerBtn {
                            theme: host.theme
                            preview: host.preview
                            btnSize: 28
                            activeState: host.creatingPlaylist
                            glyph: "plus"; glyphSize: 14
                            glyphColor: host.creatingPlaylist ? host.theme.accent : host.theme.text
                            tip: host.tr("music.newPlaylistTip", null, "Nouvelle playlist (.m3u8)")
                            onClicked: {
                                host.creatingPlaylist = !host.creatingPlaylist
                                host.confirmDeleteId = ""
                                if (host.creatingPlaylist) drawerListContent.focusNewPlaylistInput()
                            }
                        }

                        MusicPlayerBtn {
                            theme: host.theme
                            preview: host.preview
                            btnSize: 28
                            glyph: "refresh"; glyphSize: 14
                            tip: host.tr("music.refreshLibraryTip", null, "Actualiser la bibliothèque")
                            onClicked: host.refreshLibrary()
                        }

                        MusicPlayerBtn {
                            theme: host.theme
                            preview: host.preview
                            btnSize: 28
                            glyph: "up"; glyphSize: 14
                            glyphColor: host.theme.text
                            tip: host.tr("music.closeDrawerTip", null, "Fermer le tiroir")
                            onClicked: drawer.opened = false
                        }
                    }

                    // Shared playlist creation form & scrollable list
                    MusicPlaylistListContent {
                        id: drawerListContent
                        host: drawer.host
                        compact: false
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        onPlaylistPicked: drawer.opened = false
                    }

                    // Bottom close pull bar
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 12
                        Rectangle {
                            anchors.centerIn: parent
                            width: 36; height: 3; radius: 2
                            color: host.theme.muted
                            opacity: 0.45
                        }
                        DragHandler {
                            target: null
                            xAxis.enabled: false
                            yAxis.maximum: 0
                            onActiveChanged: if (!active && activeTranslation.y <= -18) drawer.opened = false
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: drawer.opened = false
                        }
                    }
                }
            }
        }
    }
}
