import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../widgets/MusicPlayer.js" as MusicLogic

// Top-down playlist management drawer (pull-down gesture & lazy sheet content).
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
                color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.92)
                border.width: 1
                border.color: Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.12)
                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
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
                            btnSize: 26
                            activeState: host.creatingPlaylist
                            glyph: "plus"; glyphSize: 14
                            glyphColor: host.creatingPlaylist ? host.theme.accent : host.theme.text
                            tip: host.tr("music.newPlaylistTip", null, "Nouvelle playlist (.m3u8)")
                            onClicked: {
                                host.creatingPlaylist = !host.creatingPlaylist
                                host.confirmDeleteId = ""
                                if (host.creatingPlaylist) newPlaylistInput.forceActiveFocus()
                            }
                        }

                        MusicPlayerBtn {
                            theme: host.theme
                            preview: host.preview
                            btnSize: 26
                            glyph: "refresh"; glyphSize: 14
                            tip: host.tr("music.refreshLibraryTip", null, "Actualiser la bibliothèque")
                            onClicked: host.refreshLibrary()
                        }

                        MusicPlayerBtn {
                            theme: host.theme
                            preview: host.preview
                            btnSize: 26
                            glyph: "up"; glyphSize: 14
                            glyphColor: host.theme.text
                            tip: host.tr("music.closeDrawerTip", null, "Fermer le tiroir")
                            onClicked: drawer.opened = false
                        }
                    }

                    // Inline new playlist form (.m3u8) inside drawer
                    RowLayout {
                        visible: host.creatingPlaylist
                        Layout.fillWidth: true
                        spacing: 5
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: 4
                            color: host.theme.surface
                            border.width: 1
                            border.color: newPlaylistInput.activeFocus ? host.theme.accent : host.theme.border
                            TextInput {
                                id: newPlaylistInput
                                anchors.fill: parent
                                anchors.leftMargin: 7; anchors.rightMargin: 7
                                verticalAlignment: TextInput.AlignVCenter
                                color: host.theme.text
                                font.pixelSize: 12
                                clip: true
                                maximumLength: 80
                                Keys.onReturnPressed: createPlBtn.clicked()
                                Keys.onEscapePressed: { text = ""; host.creatingPlaylist = false }
                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: TextInput.AlignVCenter
                                    text: host.tr("music.newPlaylistPlaceholder", null, "Nom de la playlist (.m3u8)…")
                                    color: host.theme.muted
                                    font.pixelSize: 12
                                    visible: !newPlaylistInput.text
                                    textFormat: Text.PlainText
                                }
                            }
                        }
                        MusicPlayerBtn {
                            id: createPlBtn
                            theme: host.theme
                            preview: host.preview
                            btnSize: 28
                            implicitWidth: 46
                            primary: true
                            caption: "OK"
                            captionSize: 11
                            tip: host.tr("music.createPlaylistTip", null, "Créer la playlist")
                            onClicked: {
                                const name = newPlaylistInput.text.trim()
                                if (name.length > 0) {
                                    host.createPlaylistAction(name)
                                    newPlaylistInput.text = ""
                                    host.creatingPlaylist = false
                                }
                            }
                        }
                    }

                    // Scrollable playlists list inside drawer
                    ListView {
                        id: drawerPlaylistList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 4
                        boundsBehavior: Flickable.StopAtBounds
                        model: host.playlists
                        ScrollBar.vertical: ScrollBar {
                            id: drawerPlVBar
                            readonly property bool canScroll: size > 0 && size < 0.999
                            visible: canScroll
                            width: 5
                            padding: 0
                            policy: ScrollBar.AsNeeded
                            contentItem: Rectangle {
                                implicitWidth: 4; implicitHeight: 24; radius: 2
                                color: drawerPlVBar.pressed ? host.theme.accent : host.theme.muted
                                opacity: drawerPlVBar.pressed ? 0.68 : 0.34
                            }
                            background: Item {}
                        }
                        delegate: Rectangle {
                            id: plItem
                            required property var modelData
                            readonly property bool active: modelData.id === host.currentPlaylistId
                            readonly property bool isManaged: modelData.kind === "managed"
                            readonly property bool isFavorites: !!modelData.isFavorites
                            readonly property bool confirmingDelete: host.confirmDeleteId === modelData.id
                            readonly property bool isRenaming: host.renamingPlaylistId === modelData.id
                            width: Math.max(0, drawerPlaylistList.width - 9)
                            height: 46
                            radius: 5
                            color: active
                                ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.18)
                                : plItemMouse.containsMouse ? host.theme.surface : Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.52)
                            border.width: 1
                            border.color: (active || isRenaming) ? host.theme.accent : "transparent"

                            MouseArea {
                                id: plItemMouse
                                anchors.fill: parent
                                enabled: !plItem.isRenaming
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    host.selectPlaylist(plItem.modelData.id)
                                    drawer.opened = false
                                }
                            }

                            // Inline rename mode
                            RowLayout {
                                visible: plItem.isRenaming
                                anchors.fill: parent
                                anchors.leftMargin: 7; anchors.rightMargin: 6
                                spacing: 4

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 26
                                    radius: 4
                                    color: host.theme.panel
                                    border.width: 1
                                    border.color: host.theme.accent
                                    TextInput {
                                        id: renamePlInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 6; anchors.rightMargin: 6
                                        verticalAlignment: TextInput.AlignVCenter
                                        color: host.theme.text
                                        font.pixelSize: 12
                                        clip: true
                                        maximumLength: 80
                                        text: plItem.modelData.name
                                        Keys.onReturnPressed: host.commitRenamePlaylist(plItem.modelData.id, text)
                                        Keys.onEscapePressed: host.renamingPlaylistId = ""
                                        onVisibleChanged: if (visible) { text = plItem.modelData.name; forceActiveFocus(); selectAll() }
                                    }
                                }

                                MusicPlayerBtn {
                                    theme: host.theme
                                    preview: host.preview
                                    btnSize: 25
                                    primary: true
                                    glyph: "check"; glyphSize: 13
                                    tip: host.tr("music.confirmRenameTip", null, "Valider le renommage")
                                    onClicked: host.commitRenamePlaylist(plItem.modelData.id, renamePlInput.text)
                                }
                                MusicPlayerBtn {
                                    theme: host.theme
                                    preview: host.preview
                                    btnSize: 25
                                    glyph: "close"; glyphSize: 13
                                    tip: host.tr("music.cancel", null, "Annuler")
                                    onClicked: host.renamingPlaylistId = ""
                                }
                            }

                            // Standard playlist card row
                            RowLayout {
                                visible: !plItem.isRenaming
                                anchors.fill: parent
                                anchors.leftMargin: 8; anchors.rightMargin: 6
                                spacing: 4

                                MusicIconGlyph {
                                    width: 17; height: 17
                                    name: plItem.isFavorites
                                        ? "heartFilled"
                                        : (plItem.modelData.isSmart ? MusicLogic.smartPlaylistIcon(plItem.modelData.smartKind || "") : "playlist")
                                    ink: (plItem.active || plItem.isFavorites || plItem.modelData.isSmart) ? host.theme.accent : host.theme.muted
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    Text {
                                        Layout.fillWidth: true
                                        text: plItem.modelData.name
                                        color: plItem.active ? host.theme.accent : host.theme.text
                                        font.pixelSize: 12
                                        font.bold: plItem.active
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: MusicLogic.formatPlaylistMeta(plItem.modelData.count, plItem.modelData.totalDuration, plItem.modelData.format || "")
                                        color: host.theme.muted
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                }

                                MusicPlayerBtn {
                                    theme: host.theme
                                    preview: host.preview
                                    visible: plItem.isManaged && !plItem.confirmingDelete
                                    btnSize: 32
                                    glyph: "addTracks"; glyphSize: 17; glyphColor: host.theme.accent
                                    tip: host.tr("music.addTracksToPlaylistTip", null, "Ajouter des pistes à cette playlist")
                                    onClicked: host.openBuiltInTrackPickerFor(plItem.modelData.id)
                                }

                                MusicPlayerBtn {
                                    theme: host.theme
                                    preview: host.preview
                                    visible: plItem.isManaged && !plItem.isFavorites && !plItem.confirmingDelete
                                    btnSize: 32
                                    glyph: "edit"; glyphSize: 17
                                    tip: host.tr("music.renamePlaylistTip", null, "Renommer la playlist")
                                    onClicked: {
                                        host.confirmDeleteId = ""
                                        host.renamingPlaylistId = plItem.modelData.id
                                    }
                                }

                                MusicPlayerBtn {
                                    theme: host.theme
                                    preview: host.preview
                                    visible: !plItem.confirmingDelete
                                    btnSize: 32
                                    glyph: "copy"; glyphSize: 17
                                    tip: host.tr("music.duplicatePlaylistTip", null, "Dupliquer en playlist .m3u8")
                                    onClicked: host.duplicatePlaylistAction(plItem.modelData.id)
                                }

                                MusicPlayerBtn {
                                    theme: host.theme
                                    preview: host.preview
                                    visible: plItem.isManaged
                                    btnSize: 32
                                    implicitWidth: plItem.confirmingDelete ? 68 : 32
                                    danger: plItem.confirmingDelete
                                    glyph: plItem.confirmingDelete ? "" : "trash"
                                    glyphSize: 17
                                    caption: plItem.confirmingDelete ? host.tr("music.deleteConfirmCaption", null, "Suppr. ?") : ""
                                    captionSize: 10
                                    tip: plItem.confirmingDelete
                                        ? host.tr("music.deleteConfirmTip", null, "Cliquer pour supprimer la playlist")
                                        : host.tr("music.deletePlaylistTip", null, "Supprimer la playlist")
                                    onClicked: {
                                        if (plItem.confirmingDelete) {
                                            host.deleteManagedPlaylist(plItem.modelData.id)
                                        } else {
                                            host.renamingPlaylistId = ""
                                            host.confirmDeleteId = plItem.modelData.id
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Bottom close pull bar
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 10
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
