import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "LyricsParser.js" as LyricsParser

// Synchronized Lyrics & Visual Karaoke view (Lots 1 + 2 + 3).
// Loaded lazily via Loader in MusicNowPlayingView when host.lyricsMode !== "off".
Item {
    id: lyricsRoot
    required property var host
    readonly property bool karaokeMode: host.lyricsMode === "karaoke"
    readonly property var parsed: host.lyricsParsed || ({ hasLyrics: false, synced: false, hasWordTiming: false, fileOffsetMs: 0, lines: [], plainLines: [] })
    readonly property int effectiveOffsetMs: (host.lyricsOffsetMs || 0) + (parsed.fileOffsetMs || 0)

    // Smooth 60 Hz interpolated playhead for silky karaoke sweep between MediaPlayer ticks
    property real smoothPosMs: host.positionMs
    property real _lastAnchorPosMs: host.positionMs
    property double _lastAnchorWallMs: Date.now()
    property bool editDrawerOpen: false
    property bool userScrolling: false

    Timer {
        id: manualScrollCooldown
        interval: 4000
        repeat: false
        onTriggered: {
            lyricsRoot.userScrolling = false
            lyricsRoot.syncScrollToActive(true)
        }
    }

    function markUserScroll() {
        userScrolling = true
        host.wakeChrome()
        manualScrollCooldown.restart()
    }

    readonly property bool toolbarVisible: !lyricsRoot.karaokeMode
        || !lyricsRoot.parsed.hasLyrics
        || lyricsRoot.editDrawerOpen
        || host.chromeActive

    function _computeTeleprompterY() {
        if (!parsed.synced || !syncedFlick || syncedFlick.height <= 0) return 0
        const maxY = Math.max(0, syncedFlick.contentHeight - syncedFlick.height)
        if (maxY <= 0) return 0
        const count = syncedRepeater.count
        if (count <= 0) return 0
        const idx = activeIndex
        const targetIdx = idx < 0 ? 0 : Math.min(idx, count - 1)
        const curItem = syncedRepeater.itemAt(targetIdx)
        if (!curItem) return 0
        // Keep the currently sung line anchored cleanly at the vertical center,
        // and glide smoothly only when advancing to the next line.
        const curCenter = syncedCol.y + curItem.y + curItem.height * 0.5
        return Math.max(0, Math.min(maxY, curCenter - syncedFlick.height * 0.50))
    }

    function syncScrollToActive(immediate) {
        if (userScrolling) return
        if (parsed.synced && syncedRepeater.count > 0) {
            const targetY = _computeTeleprompterY()
            if (immediate || Math.abs(targetY - syncedFlick.contentY) > syncedFlick.height * 0.9) {
                syncedFlick.contentY = targetY
            } else {
                syncedFlick.contentY = syncedFlick.contentY + (targetY - syncedFlick.contentY) * 0.14
            }
        } else if (parsed.hasLyrics && !parsed.synced && plainFlick.contentHeight > plainFlick.height) {
            const maxY = Math.max(0, plainFlick.contentHeight - plainFlick.height)
            const targetY = maxY * Math.max(0, Math.min(1, host.progressRatio))
            if (immediate) plainFlick.contentY = targetY
            else plainFlick.contentY = plainFlick.contentY + (targetY - plainFlick.contentY) * 0.10
        }
    }

    Connections {
        target: lyricsRoot.host
        function onPositionMsChanged() {
            lyricsRoot._lastAnchorPosMs = lyricsRoot.host.positionMs
            lyricsRoot._lastAnchorWallMs = Date.now()
            lyricsRoot.smoothPosMs = lyricsRoot.host.positionMs
        }
    }

    // 60 Hz continuous teleprompter & word-by-word playhead driver
    Timer {
        interval: 16
        repeat: true
        running: lyricsRoot.visible && !lyricsRoot.host.preview && lyricsRoot.parsed.hasLyrics
        onTriggered: {
            if (lyricsRoot.host.isPlaying && lyricsRoot.parsed.synced) {
                const elapsed = Math.max(0, Math.min(500, Date.now() - lyricsRoot._lastAnchorWallMs))
                lyricsRoot.smoothPosMs = lyricsRoot._lastAnchorPosMs + elapsed
            }
            if (!lyricsRoot.userScrolling) {
                lyricsRoot.syncScrollToActive(false)
            }
        }
    }

    readonly property int activeIndex: parsed.synced
        ? LyricsParser.activeLineIndex(parsed.lines, smoothPosMs, effectiveOffsetMs)
        : -1
    readonly property real activeProgress: (parsed.synced && activeIndex >= 0)
        ? LyricsParser.lineProgress(parsed.lines, activeIndex, smoothPosMs, effectiveOffsetMs, host.durationMs)
        : 0
    readonly property string upcomingCssColor: "rgba(" + Math.round(host.textCol.r * 255) + "," + Math.round(host.textCol.g * 255) + "," + Math.round(host.textCol.b * 255) + ",0.36)"
    readonly property string activeWordBgCssColor: "rgba(" + Math.round(host.accentCol.r * 255) + "," + Math.round(host.accentCol.g * 255) + "," + Math.round(host.accentCol.b * 255) + ",0.34)"
    readonly property int plainEstimatedIndex: (!parsed.synced && parsed.plainLines && parsed.plainLines.length > 0)
        ? Math.max(0, Math.min(parsed.plainLines.length - 1, Math.floor(host.progressRatio * parsed.plainLines.length)))
        : -1

    onActiveIndexChanged: syncScrollToActive(false)
    onParsedChanged: Qt.callLater(function() { lyricsRoot.syncScrollToActive(true) })
    onVisibleChanged: if (visible) Qt.callLater(function() { lyricsRoot.syncScrollToActive(true) })
    Component.onCompleted: Qt.callLater(function() { lyricsRoot.syncScrollToActive(true) })

    function sourceBadgeText() {
        const s = host.lyricsSource || ""
        if (s === "lrc-file") return host.tr("music.lyrics.srcLrc", null, "LRC local")
        if (s === "embedded-tag") return host.tr("music.lyrics.srcTag", null, "Tag audio")
        if (s === "lrclib") return "LRCLIB"
        if (s === "imported") return host.tr("music.lyrics.srcImported", null, "Importé")
        if (s === "manual") return host.tr("music.lyrics.srcManual", null, "Manuel")
        return ""
    }

    // Wake auto-hidden karaoke chrome on any touch or pointer hover without blocking scroll/tap
    HoverHandler {
        enabled: !host.preview && lyricsRoot.karaokeMode
        onPointChanged: host.wakeChrome()
    }
    TapHandler {
        enabled: !host.preview && lyricsRoot.karaokeMode
        gesturePolicy: TapHandler.ReleaseWithinBounds
        onTapped: host.wakeChrome()
    }

    // Subtle glass backdrop plate for high readability over animated music backdrops
    Rectangle {
        anchors.fill: parent
        radius: lyricsRoot.karaokeMode ? 0 : 14
        color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, lyricsRoot.karaokeMode ? 0.56 : 0.44)
        border.width: lyricsRoot.karaokeMode ? 0 : 1
        border.color: Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.12)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: lyricsRoot.karaokeMode ? 24 : 12
        anchors.rightMargin: lyricsRoot.karaokeMode ? 24 : 12
        anchors.topMargin: lyricsRoot.karaokeMode ? 12 : 8
        anchors.bottomMargin: host.compactHeight ? 58 : 68
        spacing: 8

        // Top compact toolbar (source badge, mode toggle, vocal cut, sync offset, actions)
        // Completely hidden in Karaoke mode at rest; reappears immediately on any screen interaction.
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            opacity: lyricsRoot.toolbarVisible ? 1.0 : 0.0
            enabled: lyricsRoot.toolbarVisible
            Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

            // Source pill
            Rectangle {
                visible: lyricsRoot.sourceBadgeText().length > 0
                implicitWidth: srcTxt.implicitWidth + 14
                implicitHeight: 24
                radius: 12
                color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.78)
                border.width: 1
                border.color: Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.45)
                Text {
                    id: srcTxt
                    anchors.centerIn: parent
                    text: lyricsRoot.sourceBadgeText() + (lyricsRoot.parsed.hasLyrics && !lyricsRoot.parsed.synced ? (" · " + host.tr("music.lyrics.unsyncedBadge", null, "Non synchronisées")) : "")
                    color: host.theme.accent
                    font.pixelSize: 11
                    font.bold: true
                    textFormat: Text.PlainText
                }
            }

            // Karaoke / Panel mode switch
            Rectangle {
                implicitWidth: modeTxt.implicitWidth + 16
                implicitHeight: 26
                radius: 13
                color: lyricsRoot.karaokeMode
                    ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.28)
                    : Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.72)
                border.width: 1
                border.color: lyricsRoot.karaokeMode ? host.theme.accent : Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.55)
                Text {
                    id: modeTxt
                    anchors.centerIn: parent
                    text: lyricsRoot.karaokeMode
                        ? host.tr("music.lyrics.modePanel", null, "Vue panneau")
                        : host.tr("music.lyrics.modeKaraoke", null, "Karaoké")
                    color: lyricsRoot.karaokeMode ? host.theme.accent : host.theme.text
                    font.pixelSize: 11
                    font.bold: true
                    textFormat: Text.PlainText
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !host.preview
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        host.wakeChrome()
                        host.setLyricsMode(lyricsRoot.karaokeMode ? "panel" : "karaoke")
                    }
                }
            }

            // Lot 3: Vocal-cut audio karaoke toggle pill
            Rectangle {
                visible: !host.preview && !!host.currentTrack
                implicitWidth: vocalRow.implicitWidth + 16
                implicitHeight: 26
                radius: 13
                color: host.vocalCutEnabled
                    ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.32)
                    : Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.72)
                border.width: 1
                border.color: host.vocalCutEnabled ? host.theme.accent : Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.55)
                RowLayout {
                    id: vocalRow
                    anchors.centerIn: parent
                    spacing: 5
                    MusicIconGlyph {
                        Layout.preferredWidth: 13; Layout.preferredHeight: 13
                        name: "mic"
                        ink: host.vocalCutEnabled ? host.theme.accent : host.theme.text
                    }
                    Text {
                        text: host.vocalCutPreparing
                            ? host.tr("music.karaoke.preparingShort", null, "Préparation…")
                            : (host.vocalCutEnabled
                                ? host.tr("music.karaoke.vocalCutActive", null, "Voix coupée")
                                : host.tr("music.karaoke.vocalCutBtn", null, "Couper voix"))
                        color: host.vocalCutEnabled ? host.theme.accent : host.theme.text
                        font.pixelSize: 11
                        font.bold: true
                        textFormat: Text.PlainText
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !host.preview && !host.vocalCutPreparing
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        host.wakeChrome()
                        host.toggleVocalCut()
                    }
                }
            }

            // Sync offset controls (-0.1s / offset / +0.1s) when synced
            Row {
                visible: !host.preview && lyricsRoot.parsed.synced
                spacing: 3
                Rectangle {
                    width: 24; height: 24; radius: 12
                    color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.72)
                    border.width: 1; border.color: Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.45)
                    Text { anchors.centerIn: parent; text: "−"; color: host.theme.text; font.pixelSize: 13; font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { host.wakeChrome(); host.adjustLyricsOffset(-100) } }
                }
                Rectangle {
                    width: Math.max(46, offTxt.implicitWidth + 10); height: 24; radius: 12
                    color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.55)
                    border.width: 1; border.color: Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.35)
                    Text {
                        id: offTxt
                        anchors.centerIn: parent
                        text: LyricsParser.formatOffset(host.lyricsOffsetMs)
                        color: host.lyricsOffsetMs !== 0 ? host.theme.accent : host.theme.muted
                        font.pixelSize: 10; font.bold: true; textFormat: Text.PlainText
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { host.wakeChrome(); host.resetLyricsOffset() } }
                }
                Rectangle {
                    width: 24; height: 24; radius: 12
                    color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.72)
                    border.width: 1; border.color: Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.45)
                    Text { anchors.centerIn: parent; text: "+"; color: host.theme.text; font.pixelSize: 13; font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { host.wakeChrome(); host.adjustLyricsOffset(100) } }
                }
            }

            Item { Layout.fillWidth: true }

            // Online LRCLIB fetch button (current track)
            Rectangle {
                visible: !host.preview && !!host.currentTrack
                implicitWidth: onlineTxt.implicitWidth + 14; implicitHeight: 24; radius: 12
                color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.72)
                border.width: 1; border.color: Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.45)
                Text {
                    id: onlineTxt
                    anchors.centerIn: parent
                    text: host.lyricsLoading ? "…" : "LRCLIB"
                    color: host.theme.text; font.pixelSize: 10; font.bold: true; textFormat: Text.PlainText
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !host.lyricsLoading
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { host.wakeChrome(); host.fetchLyricsOnline() }
                }
            }

            // Batch album lyrics download button (saves entire album to music-lyrics.sqlite)
            Rectangle {
                visible: !host.preview && !!host.currentTrack
                implicitWidth: albumFetchTxt.implicitWidth + 14; implicitHeight: 24; radius: 12
                color: host.lyricsAlbumFetching
                    ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.28)
                    : Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.72)
                border.width: 1
                border.color: host.lyricsAlbumFetching ? host.theme.accent : Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.45)
                Text {
                    id: albumFetchTxt
                    anchors.centerIn: parent
                    text: host.lyricsAlbumFetching
                        ? host.tr("music.lyrics.albumBtnLoading", null, "Album…")
                        : host.tr("music.lyrics.albumBtn", null, "Album")
                    color: host.lyricsAlbumFetching ? host.theme.accent : host.theme.text
                    font.pixelSize: 10; font.bold: true; textFormat: Text.PlainText
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !host.lyricsAlbumFetching
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { host.wakeChrome(); host.fetchAlbumLyrics() }
                }
            }

            // Import .lrc file button
            Rectangle {
                visible: !host.preview && !!host.currentTrack
                implicitWidth: impTxt.implicitWidth + 14; implicitHeight: 24; radius: 12
                color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.72)
                border.width: 1; border.color: Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.45)
                Text {
                    id: impTxt
                    anchors.centerIn: parent
                    text: ".lrc"
                    color: host.theme.text; font.pixelSize: 10; font.bold: true; textFormat: Text.PlainText
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { host.wakeChrome(); host.openImportLyricsDialog() }
                }
            }

            // Manual edit / paste button
            Rectangle {
                visible: !host.preview && !!host.currentTrack
                width: 26; height: 24; radius: 12
                color: lyricsRoot.editDrawerOpen
                    ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.30)
                    : Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.72)
                border.width: 1; border.color: lyricsRoot.editDrawerOpen ? host.theme.accent : Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.45)
                MusicIconGlyph { anchors.centerIn: parent; width: 13; height: 13; name: "edit"; ink: lyricsRoot.editDrawerOpen ? host.theme.accent : host.theme.text }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        host.wakeChrome()
                        lyricsRoot.editDrawerOpen = !lyricsRoot.editDrawerOpen
                        if (lyricsRoot.editDrawerOpen) {
                            manualLyricsEdit.text = host.lyricsSyncedRaw || host.lyricsPlainRaw || ""
                        }
                    }
                }
            }

            // Close lyrics button
            Rectangle {
                width: 26; height: 24; radius: 12
                color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.72)
                border.width: 1; border.color: Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.45)
                MusicIconGlyph { anchors.centerIn: parent; width: 12; height: 12; name: "close"; ink: host.theme.text }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { host.wakeChrome(); host.setLyricsMode("off") }
                }
            }
        }

        // Optional manual paste/edit panel (Lot 2)
        Rectangle {
            visible: lyricsRoot.editDrawerOpen
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 10
            color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.90)
            border.width: 1
            border.color: host.theme.accent

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: host.tr("music.lyrics.manualEditHint", null, "Collez des paroles (texte brut ou format .lrc [mm:ss.xx]) — stocké en cache local sans modifier le fichier audio.")
                    color: host.theme.muted
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                    textFormat: Text.PlainText
                }

                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    TextArea {
                        id: manualLyricsEdit
                        color: host.theme.text
                        font.pixelSize: 13
                        wrapMode: TextEdit.Wrap
                        selectByMouse: true
                        background: Rectangle {
                            radius: 8
                            color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.78)
                            border.width: 1
                            border.color: host.theme.border
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Rectangle {
                        implicitWidth: clrBtnTxt.implicitWidth + 18; implicitHeight: 30; radius: 8
                        color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.78)
                        border.width: 1; border.color: host.theme.border
                        Text { id: clrBtnTxt; anchors.centerIn: parent; text: host.tr("music.lyrics.clearCache", null, "Réinitialiser"); color: host.theme.muted; font.pixelSize: 12; font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { host.clearLyricsForCurrentTrack(); lyricsRoot.editDrawerOpen = false } }
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        implicitWidth: canBtnTxt.implicitWidth + 18; implicitHeight: 30; radius: 8
                        color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.78)
                        border.width: 1; border.color: host.theme.border
                        Text { id: canBtnTxt; anchors.centerIn: parent; text: host.tr("studio.themes.cancel", null, "Annuler"); color: host.theme.text; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: lyricsRoot.editDrawerOpen = false }
                    }
                    Rectangle {
                        implicitWidth: savBtnTxt.implicitWidth + 20; implicitHeight: 30; radius: 8
                        color: host.theme.accent
                        Text { id: savBtnTxt; anchors.centerIn: parent; text: host.tr("studio.themes.save", null, "Enregistrer"); color: host.theme.bg; font.pixelSize: 12; font.bold: true }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                host.saveManualLyrics(manualLyricsEdit.text)
                                lyricsRoot.editDrawerOpen = false
                            }
                        }
                    }
                }
            }
        }

        // MAIN CONTENT AREA
        Item {
            visible: !lyricsRoot.editDrawerOpen
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            // Loading state
            Text {
                anchors.centerIn: parent
                visible: host.lyricsLoading && !lyricsRoot.parsed.hasLyrics
                text: host.tr("music.lyrics.loading", null, "Recherche des paroles…")
                color: host.theme.muted
                font.pixelSize: lyricsRoot.karaokeMode ? 18 : 14
                textFormat: Text.PlainText
            }

            // Empty state with 1-tap actions
            ColumnLayout {
                anchors.centerIn: parent
                width: Math.min(parent.width - 24, 380)
                visible: !host.lyricsLoading && !lyricsRoot.parsed.hasLyrics
                spacing: 10

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: host.tr("music.lyrics.emptyTitle", null, "Aucune parole pour cette piste")
                    color: host.theme.text
                    font.pixelSize: lyricsRoot.karaokeMode ? 19 : 15
                    font.bold: true
                    wrapMode: Text.WordWrap
                    textFormat: Text.PlainText
                }
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: host.tr("music.lyrics.emptyHint", null, "Placez un fichier .lrc à côté de la piste, recherchez sur LRCLIB ou importez un fichier local.")
                    color: host.theme.muted
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                    textFormat: Text.PlainText
                }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    visible: !host.preview && !!host.currentTrack
                    spacing: 8
                    Rectangle {
                        implicitWidth: emptyFetchTxt.implicitWidth + 20; implicitHeight: 34; radius: 17
                        color: host.theme.accent
                        Text { id: emptyFetchTxt; anchors.centerIn: parent; text: host.tr("music.lyrics.searchOnlineBtn", null, "Rechercher (LRCLIB)"); color: host.theme.bg; font.pixelSize: 12; font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: host.fetchLyricsOnline() }
                    }
                    Rectangle {
                        implicitWidth: emptyImpTxt.implicitWidth + 18; implicitHeight: 34; radius: 17
                        color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.85)
                        border.width: 1; border.color: host.theme.border
                        Text { id: emptyImpTxt; anchors.centerIn: parent; text: host.tr("music.lyrics.importLrcBtn", null, "Importer .lrc"); color: host.theme.text; font.pixelSize: 12; font.bold: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: host.openImportLyricsDialog() }
                    }
                }
            }

            // SYNCED LYRICS / CONTINUOUS TELEPROMPTER KARAOKE VIEW (zero layout jumps!)
            Flickable {
                id: syncedFlick
                anchors.fill: parent
                visible: lyricsRoot.parsed.hasLyrics && lyricsRoot.parsed.synced
                clip: true
                contentWidth: width
                contentHeight: syncedCol.implicitHeight + Math.round(height * 0.92)
                boundsBehavior: Flickable.StopAtBounds
                onMovementStarted: lyricsRoot.markUserScroll()

                Column {
                    id: syncedCol
                    x: 0
                    y: Math.round(syncedFlick.height * 0.44)
                    width: syncedFlick.width
                    spacing: lyricsRoot.karaokeMode ? 18 : 10

                    Repeater {
                        id: syncedRepeater
                        model: lyricsRoot.parsed.lines
                        onCountChanged: Qt.callLater(function() { lyricsRoot.syncScrollToActive(true) })

                        delegate: Item {
                            id: lineRow
                            required property int index
                            required property var modelData
                            width: syncedCol.width
                            readonly property bool isCurrent: index === lyricsRoot.activeIndex
                            readonly property bool isPast: lyricsRoot.activeIndex >= 0 && index < lyricsRoot.activeIndex
                            readonly property bool isEmptyBeat: !modelData.text || modelData.text.length === 0
                            // Constant font size & layout height per mode -> ZERO height jumps or re-wrapping!
                            readonly property int steadyFontPx: lyricsRoot.karaokeMode ? 23 : 15
                            readonly property string activeWordHtml: isCurrent && !isEmptyBeat
                                ? LyricsParser.renderKaraokeLineHtml(
                                    modelData,
                                    lyricsRoot.smoothPosMs,
                                    lyricsRoot.effectiveOffsetMs,
                                    host.theme.accent,
                                    host.theme.text,
                                    lyricsRoot.upcomingCssColor,
                                    lyricsRoot.activeWordBgCssColor
                                )
                                : ""
                            implicitHeight: isEmptyBeat ? 20 : (measureTextItem.implicitHeight + (lyricsRoot.karaokeMode ? 22 : 14))
                            height: implicitHeight

                            // Hidden plain-text measurer with fixed bold metrics so height NEVER changes on active switch
                            Text {
                                id: measureTextItem
                                visible: false
                                width: Math.max(40, parent.width - (lyricsRoot.karaokeMode ? 48 : 24))
                                text: lineRow.isEmptyBeat ? " " : lineRow.modelData.text
                                textFormat: Text.PlainText
                                wrapMode: Text.WordWrap
                                font.pixelSize: lineRow.steadyFontPx
                                font.bold: true
                            }

                            // GPU-only visual prominence container (scale never alters layout y/height!)
                            Item {
                                anchors.fill: parent
                                transformOrigin: lyricsRoot.karaokeMode ? Item.Center : Item.Left
                                scale: lineRow.isCurrent ? 1.07 : 0.96
                                Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                                // Subtle instrumental beat dots for empty timed lines
                                Text {
                                    visible: lineRow.isEmptyBeat && lineRow.isCurrent
                                    anchors.centerIn: parent
                                    text: "•  •  •"
                                    color: host.theme.accent
                                    font.pixelSize: lyricsRoot.karaokeMode ? 20 : 14
                                    opacity: 0.88
                                }

                                // Active line karaoke stage card + smooth 60 Hz bottom sweep bar
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.leftMargin: lyricsRoot.karaokeMode ? 12 : 2
                                    anchors.rightMargin: lyricsRoot.karaokeMode ? 12 : 2
                                    radius: 12
                                    color: Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, lyricsRoot.karaokeMode ? 0.16 : 0.12)
                                    border.width: 1
                                    border.color: Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.42)
                                    opacity: (lineRow.isCurrent && !lineRow.isEmptyBeat) ? 1.0 : 0.0
                                    Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                    clip: true

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.bottom: parent.bottom
                                        height: lyricsRoot.karaokeMode ? 3 : 2
                                        width: lineRow.isCurrent ? Math.round(parent.width * lyricsRoot.activeProgress) : 0
                                        color: host.theme.accent
                                        opacity: 0.92
                                    }
                                }

                                // Word-by-word RichText when active, PlainText otherwise
                                Text {
                                    id: lineTextItem
                                    visible: !lineRow.isEmptyBeat
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.leftMargin: lyricsRoot.karaokeMode ? 24 : 12
                                    anchors.rightMargin: lyricsRoot.karaokeMode ? 24 : 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: lineRow.isCurrent ? lineRow.activeWordHtml : lineRow.modelData.text
                                    textFormat: lineRow.isCurrent ? Text.RichText : Text.PlainText
                                    horizontalAlignment: lyricsRoot.karaokeMode ? Text.AlignHCenter : Text.AlignLeft
                                    wrapMode: Text.WordWrap
                                    font.pixelSize: lineRow.steadyFontPx
                                    font.bold: true
                                    color: host.theme.text
                                    opacity: lineRow.isCurrent ? 1.0 : (lineRow.isPast ? 0.30 : 0.54)
                                    Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                }
                            }

                            // Tap any line to seek directly to that lyric timestamp!
                            MouseArea {
                                anchors.fill: parent
                                enabled: !host.preview && !lineRow.isEmptyBeat
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    host.wakeChrome()
                                    lyricsRoot.userScrolling = false
                                    const targetMs = Math.max(0, lineRow.modelData.timeMs - lyricsRoot.effectiveOffsetMs)
                                    host.seek(targetMs)
                                }
                            }
                        }
                    }
                }
            }

            // Soft teleprompter edge vignette (top & bottom fade)
            Rectangle {
                visible: lyricsRoot.parsed.hasLyrics
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: lyricsRoot.karaokeMode ? 44 : 26
                z: 4
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.72) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
            Rectangle {
                visible: lyricsRoot.parsed.hasLyrics
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: lyricsRoot.karaokeMode ? 48 : 28
                z: 4
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 1.0; color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.78) }
                }
            }

            // PLAIN UNSYNCED LYRICS FALLBACK (continuous proportional teleprompter scroll)
            Flickable {
                id: plainFlick
                anchors.fill: parent
                visible: lyricsRoot.parsed.hasLyrics && !lyricsRoot.parsed.synced
                clip: true
                contentWidth: width
                contentHeight: plainCol.implicitHeight + Math.round(height * 0.84)
                boundsBehavior: Flickable.StopAtBounds
                onMovementStarted: lyricsRoot.markUserScroll()

                Column {
                    id: plainCol
                    x: 0
                    y: Math.round(plainFlick.height * 0.36)
                    width: plainFlick.width
                    spacing: lyricsRoot.karaokeMode ? 12 : 8
                    Repeater {
                        model: lyricsRoot.parsed.plainLines
                        Rectangle {
                            required property int index
                            required property string modelData
                            readonly property bool isEstActive: index === lyricsRoot.plainEstimatedIndex && modelData.trim().length > 0
                            width: plainCol.width
                            implicitHeight: plainTxt.implicitHeight + 14
                            height: implicitHeight
                            radius: 10
                            color: isEstActive ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.14) : "transparent"
                            border.width: isEstActive ? 1 : 0
                            border.color: Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.35)
                            Text {
                                id: plainTxt
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 16
                                anchors.rightMargin: 16
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.length > 0 ? modelData : " "
                                horizontalAlignment: lyricsRoot.karaokeMode ? Text.AlignHCenter : Text.AlignLeft
                                wrapMode: Text.WordWrap
                                font.pixelSize: lyricsRoot.karaokeMode ? 21 : 15
                                font.bold: true
                                color: parent.isEstActive ? host.theme.accent : host.theme.text
                                opacity: parent.isEstActive ? 1.0 : 0.62
                                Behavior on opacity { NumberAnimation { duration: 240 } }
                                textFormat: Text.PlainText
                            }
                        }
                    }
                }
            }
        }
    }
}
