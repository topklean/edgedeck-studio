import QtQuick
import QtQuick.Layouts
import "../../design" as Design
import "../../widgets/MusicPlayer.js" as MusicLogic

// Lazy-loaded track context menu overlay (instantiated only while a track menu is open).
Rectangle {
    id: trackContextMenu
    required property var host

    radius: 12
    color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.97)
    border.width: 1
    border.color: host.theme.accent
    MouseArea { anchors.fill: parent }

    readonly property bool ctxFav: MusicLogic.isFavoriteTrack(host.favoritesMap, host.contextTrack)

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 5

        // Track header + technical summary
        RowLayout {
            Layout.fillWidth: true
            spacing: 7
            Rectangle {
                Layout.preferredWidth: 36; Layout.preferredHeight: 36; radius: 5
                color: host.theme.surface; clip: true
                Design.EdgeRoundedClip {
                    anchors.fill: parent; radius: 5
                    Image {
                        id: ctxCoverImg
                        anchors.fill: parent
                        source: (host.contextTrack && host.contextTrack.coverUrl) ? host.contextTrack.coverUrl : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true; smooth: true; mipmap: true; cache: true; sourceSize: Qt.size(160, 160)
                        visible: status === Image.Ready
                    }
                }
                MusicIconGlyph {
                    visible: ctxCoverImg.status !== Image.Ready
                    anchors.centerIn: parent; width: 16; height: 16; name: "playlist"; ink: host.theme.accent
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                    Layout.fillWidth: true
                    text: host.contextTrack ? (host.contextTrack.title || host.contextTrack.fileName || host.tr("music.defaultTrack", null, "Piste")) : ""
                    color: host.theme.text
                    font.pixelSize: 13; font.bold: true
                    elide: Text.ElideRight; textFormat: Text.PlainText
                }
                Text {
                    Layout.fillWidth: true
                    text: host.contextTrack
                        ? ([host.contextTrack.artist || "", host.contextTrack.album || ""].filter(Boolean).join(" · ") || MusicLogic.folderBaseName(MusicLogic.parentFolderPath(host.contextTrack.path || "")))
                        : ""
                    color: host.theme.muted
                    font.pixelSize: 11
                    elide: Text.ElideRight; textFormat: Text.PlainText
                }
                Text {
                    visible: text.length > 0
                    Layout.fillWidth: true
                    text: MusicLogic.trackTechnicalSummary(host.contextTrack)
                    color: host.theme.accent
                    font.pixelSize: 11; font.bold: true
                    elide: Text.ElideRight; textFormat: Text.PlainText
                }
            }
            MusicPlayerBtn {
                theme: host.theme
                preview: host.preview
                btnSize: 32
                tip: host.tr("music.close", null, "Fermer")
                onClicked: host.closeTrackMenu()
                contentItem: Item {
                    MusicIconGlyph { anchors.centerIn: parent; width: 15; height: 15; name: "close"; ink: host.theme.muted }
                }
            }
        }

        // Scrollable touch action buttons
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: width
            contentHeight: ctxActionsCol.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: ctxActionsCol
                width: parent.width
                spacing: 4

                component CtxActionRow: Rectangle {
                    id: crow
                    required property string iconName
                    required property string label
                    property bool danger: false
                    property bool accentInk: false
                    signal triggered()
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    radius: 8
                    color: crowArea.containsMouse
                        ? (danger ? Qt.rgba(0.94, 0.47, 0.47, 0.20) : Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.16))
                        : host.theme.surface
                    border.width: 1
                    border.color: crowArea.containsMouse ? (danger ? "#ef7777" : host.theme.accent) : host.theme.border
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10; anchors.rightMargin: 10
                        spacing: 8
                        MusicIconGlyph {
                            width: 16; height: 16
                            name: crow.iconName
                            ink: crow.danger ? "#ef7777" : (crow.accentInk ? host.theme.accent : host.theme.text)
                        }
                        Text {
                            Layout.fillWidth: true
                            text: crow.label
                            color: crow.danger ? "#ef7777" : host.theme.text
                            font.pixelSize: 12
                            font.bold: crow.accentInk || crow.danger
                            elide: Text.ElideRight; textFormat: Text.PlainText
                        }
                    }
                    MouseArea {
                        id: crowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: crow.triggered()
                    }
                }

                CtxActionRow {
                    iconName: "play"; label: host.tr("music.ctxPlayNow", null, "Lire maintenant"); accentInk: true
                    onTriggered: {
                        const tr = host.contextTrack; const idx = host.contextTrackIndex
                        host.closeTrackMenu()
                        if (host.activeGroup && Array.isArray(host.activeGroup.tracks) && tr && tr.path) {
                            const gIdx = host.activeGroup.tracks.findIndex(t => t && t.path === tr.path)
                            if (gIdx >= 0) {
                                host.playGroupTracks(host.activeGroup.tracks, gIdx)
                                return
                            }
                        }
                        if (!host.activeGroup && idx >= 0 && idx < host.tracksListCount) host.playIndex(idx, true)
                        else if (tr) host.playQueuedTrack(tr, true)
                    }
                }
                CtxActionRow {
                    iconName: "queue"; label: host.tr("music.ctxPlayNext", null, "Jouer juste après (tête de file)")
                    onTriggered: { const tr = host.contextTrack; host.closeTrackMenu(); host.enqueueTrackNext(tr) }
                }
                CtxActionRow {
                    iconName: "plus"; label: host.tr("music.ctxAddToQueue", null, "Ajouter à la file « À suivre »")
                    onTriggered: { const tr = host.contextTrack; host.closeTrackMenu(); host.enqueueTrackLast(tr) }
                }
                CtxActionRow {
                    iconName: trackContextMenu.ctxFav ? "heartFilled" : "heart"
                    label: trackContextMenu.ctxFav
                        ? host.tr("music.removeFavorite", null, "Retirer des Favoris")
                        : host.tr("music.addFavorite", null, "Ajouter aux Favoris")
                    accentInk: trackContextMenu.ctxFav
                    onTriggered: { const tr = host.contextTrack; host.closeTrackMenu(); if (tr && tr.path) host.toggleFavoriteTrack(tr.path) }
                }
                CtxActionRow {
                    iconName: "addTracks"; label: host.tr("music.ctxAddToPlaylist", null, "Ajouter à une playlist…")
                    onTriggered: {
                        const tr = host.contextTrack
                        host.closeTrackMenu()
                        if (tr && tr.path) host.requestAddTracks([tr.path], tr.title || tr.fileName || host.tr("music.ctxOneTrack", null, "1 piste"))
                    }
                }
                CtxActionRow {
                    visible: !!(host.contextTrack && host.contextTrack.album)
                    iconName: "grid"; label: host.tr("music.ctxViewAlbum", { album: host.contextTrack ? (host.contextTrack.album || "") : "" }, "Voir l’album « " + (host.contextTrack ? (host.contextTrack.album || "") : "") + " »")
                    onTriggered: host.jumpToTrackGroup(host.contextTrack, "albums")
                }
                CtxActionRow {
                    visible: !!(host.contextTrack && (host.contextTrack.albumArtist || host.contextTrack.artist))
                    iconName: "artist"; label: host.tr("music.ctxViewArtist", { artist: host.contextTrack ? (host.contextTrack.albumArtist || host.contextTrack.artist || "") : "" }, "Voir l’artiste « " + (host.contextTrack ? (host.contextTrack.albumArtist || host.contextTrack.artist || "") : "") + " »")
                    onTriggered: host.jumpToTrackGroup(host.contextTrack, "artists")
                }
                CtxActionRow {
                    visible: !!(host.contextTrack && host.contextTrack.path)
                    iconName: "folder"; label: host.tr("music.ctxViewFolder", null, "Voir le dossier")
                    onTriggered: host.jumpToTrackGroup(host.contextTrack, "folders")
                }
                CtxActionRow {
                    visible: !!(host.contextTrack && host.contextTrack.path)
                    iconName: "backdrop"; label: host.tr("music.ctxChangeCover", null, "Changer la jaquette…")
                    onTriggered: if (host.contextTrack && host.contextTrack.path) host.openCoverPickerForTrack(host.contextTrack.path)
                }
                CtxActionRow {
                    visible: !!(host.contextTrack && host.contextTrack.path)
                    iconName: "spark"; label: host.tr("music.ctxEnrichOnline", null, "Rechercher jaquette & genre en ligne")
                    onTriggered: if (host.contextTrack && host.contextTrack.path) host.enrichTrackAction(host.contextTrack.path, false)
                }
                CtxActionRow {
                    visible: !!(host.contextTrack && host.contextTrack.path)
                    iconName: "eq"; label: host.tr("music.ctxAcoustid", null, "Identifier par empreinte audio (AcoustID)")
                    onTriggered: if (host.contextTrack && host.contextTrack.path) host.enrichTrackAction(host.contextTrack.path, true)
                }
                CtxActionRow {
                    visible: !!(host.contextTrack && host.contextTrack.path && MusicLogic.parentFolderPath(host.contextTrack.path))
                    iconName: "eyeOff"; label: host.tr("music.ctxHideFolder", null, "Masquer ce dossier (sans supprimer)")
                    onTriggered: {
                        const dir = MusicLogic.parentFolderPath(host.contextTrack.path)
                        host.excludeFolderAction(dir)
                    }
                }
                CtxActionRow {
                    visible: host.currentPlaylistEditable && host.contextTrackIndex >= 0
                    iconName: "trash"; label: host.tr("music.ctxRemoveFromPlaylist", null, "Retirer de cette playlist"); danger: true
                    onTriggered: {
                        const idx = host.contextTrackIndex
                        host.closeTrackMenu()
                        host.removeTrackFromCurrent(idx)
                    }
                }
            }
        }
    }
}
