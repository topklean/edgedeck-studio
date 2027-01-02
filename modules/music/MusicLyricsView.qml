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
        manualScrollCooldown.restart()
    }

    function syncScrollToActive(immediate) {
        if (userScrolling) return
        if (parsed.synced && activeIndex >= 0 && syncedList.count > activeIndex) {
            if (immediate) syncedList.positionViewAtIndex(activeIndex, ListView.Center)
            else syncedList.currentIndex = activeIndex
        } else if (parsed.hasLyrics && !parsed.synced && plainFlick.contentHeight > plainFlick.height) {
            const maxY = Math.max(0, plainFlick.contentHeight - plainFlick.height)
            plainFlick.contentY = Math.round(maxY * Math.max(0, Math.min(1, host.progressRatio)))
        }
    }

    Connections {
        target: lyricsRoot.host
        function onPositionMsChanged() {
            lyricsRoot._lastAnchorPosMs = lyricsRoot.host.positionMs
            lyricsRoot._lastAnchorWallMs = Date.now()
            lyricsRoot.smoothPosMs = lyricsRoot.host.positionMs
            if (lyricsRoot.parsed.hasLyrics && !lyricsRoot.parsed.synced && !lyricsRoot.userScrolling) {
                lyricsRoot.syncScrollToActive(false)
            }
        }
    }

    Timer {
        interval: 30
        repeat: true
        running: lyricsRoot.visible && !lyricsRoot.host.preview && lyricsRoot.host.isPlaying && lyricsRoot.parsed.synced
        onTriggered: {
            const elapsed = Math.max(0, Math.min(500, Date.now() - lyricsRoot._lastAnchorWallMs))
            lyricsRoot.smoothPosMs = lyricsRoot._lastAnchorPosMs + elapsed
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
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            opacity: (!lyricsRoot.parsed.hasLyrics || lyricsRoot.editDrawerOpen || host.chromeActive) ? 1.0 : 0.72
            Behavior on opacity { NumberAnimation { duration: 200 } }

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

            // SYNCED LYRICS / WORD-BY-WORD KARAOKE LISTVIEW
            ListView {
                id: syncedList
                anchors.fill: parent
                visible: lyricsRoot.parsed.hasLyrics && lyricsRoot.parsed.synced
                model: lyricsRoot.parsed.lines
                currentIndex: lyricsRoot.activeIndex
                spacing: lyricsRoot.karaokeMode ? 14 : 8
                topMargin: Math.round(height * 0.34)
                bottomMargin: Math.round(height * 0.38)
                boundsBehavior: Flickable.StopAtBounds
                highlightRangeMode: lyricsRoot.userScrolling ? ListView.NoHighlightRange : ListView.StrictlyEnforceRange
                preferredHighlightBegin: Math.round(height * 0.36)
                preferredHighlightEnd: Math.round(height * 0.56)
                highlightMoveDuration: 320
                onMovementStarted: lyricsRoot.markUserScroll()
                onCountChanged: Qt.callLater(function() { lyricsRoot.syncScrollToActive(true) })

                delegate: Item {
                    id: lineRow
                    required property int index
                    required property var modelData
                    width: syncedList.width
                    readonly property bool isCurrent: index === lyricsRoot.activeIndex
                    readonly property bool isPast: lyricsRoot.activeIndex >= 0 && index < lyricsRoot.activeIndex
                    readonly property bool isEmptyBeat: !modelData.text || modelData.text.length === 0
                    readonly property int baseFontPx: lyricsRoot.karaokeMode ? (isCurrent ? 30 : 19) : (isCurrent ? 20 : 14)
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
                    implicitHeight: isEmptyBeat ? 16 : (lineTextItem.implicitHeight + (lyricsRoot.karaokeMode ? 20 : 12))
                    height: implicitHeight

                    // Subtle instrumental beat dots for empty timed lines
                    Text {
                        visible: lineRow.isEmptyBeat && lineRow.isCurrent
                        anchors.centerIn: parent
                        text: "•  •  •"
                        color: host.theme.accent
                        font.pixelSize: lyricsRoot.karaokeMode ? 20 : 14
                        opacity: 0.85
                    }

                    // Active line karaoke stage card + smooth 60 Hz bottom sweep bar
                    Rectangle {
                        visible: lineRow.isCurrent && !lineRow.isEmptyBeat
                        anchors.fill: parent
                        anchors.leftMargin: lyricsRoot.karaokeMode ? 6 : 0
                        anchors.rightMargin: lyricsRoot.karaokeMode ? 6 : 0
                        radius: 12
                        color: Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, lyricsRoot.karaokeMode ? 0.16 : 0.12)
                        border.width: 1
                        border.color: Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.42)
                        clip: true

                        Rectangle {
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            height: lyricsRoot.karaokeMode ? 3 : 2
                            width: Math.round(parent.width * lyricsRoot.activeProgress)
                            color: host.theme.accent
                            opacity: 0.92
                        }
                    }

                    // Word-by-word RichText when active (works across wrapped multi-line lyrics!), PlainText otherwise
                    Text {
                        id: lineTextItem
                        visible: !lineRow.isEmptyBeat
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: lyricsRoot.karaokeMode ? 16 : 8
                        anchors.rightMargin: lyricsRoot.karaokeMode ? 16 : 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: lineRow.isCurrent ? lineRow.activeWordHtml : lineRow.modelData.text
                        textFormat: lineRow.isCurrent ? Text.RichText : Text.PlainText
                        horizontalAlignment: lyricsRoot.karaokeMode ? Text.AlignHCenter : Text.AlignLeft
                        wrapMode: Text.WordWrap
                        font.pixelSize: lineRow.baseFontPx
                        font.bold: lineRow.isCurrent
                        color: host.theme.text
                        opacity: lineRow.isCurrent ? 1.0 : (lineRow.isPast ? 0.34 : 0.56)
                        Behavior on opacity { NumberAnimation { duration: 180 } }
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

            // PLAIN UNSYNCED LYRICS FALLBACK (with gentle proportional auto-scroll)
            Flickable {
                id: plainFlick
                anchors.fill: parent
                visible: lyricsRoot.parsed.hasLyrics && !lyricsRoot.parsed.synced
                clip: true
                contentWidth: width
                contentHeight: plainCol.implicitHeight + 48
                boundsBehavior: Flickable.StopAtBounds
                onMovementStarted: lyricsRoot.markUserScroll()

                Behavior on contentY {
                    enabled: !lyricsRoot.userScrolling && lyricsRoot.host.isPlaying
                    NumberAnimation { duration: 350; easing.type: Easing.OutQuad }
                }

                ColumnLayout {
                    id: plainCol
                    width: plainFlick.width
                    spacing: lyricsRoot.karaokeMode ? 10 : 6
                    Repeater {
                        model: lyricsRoot.parsed.plainLines
                        Rectangle {
                            required property int index
                            required property string modelData
                            readonly property bool isEstActive: index === lyricsRoot.plainEstimatedIndex && modelData.trim().length > 0
                            Layout.fillWidth: true
                            implicitHeight: plainTxt.implicitHeight + (isEstActive ? 12 : 4)
                            radius: 10
                            color: isEstActive ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.14) : "transparent"
                            border.width: isEstActive ? 1 : 0
                            border.color: Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.35)
                            Text {
                                id: plainTxt
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.length > 0 ? modelData : " "
                                horizontalAlignment: lyricsRoot.karaokeMode ? Text.AlignHCenter : Text.AlignLeft
                                wrapMode: Text.WordWrap
                                font.pixelSize: lyricsRoot.karaokeMode ? (parent.isEstActive ? 24 : 18) : (parent.isEstActive ? 17 : 14)
                                font.bold: parent.isEstActive
                                color: parent.isEstActive ? host.theme.accent : host.theme.text
                                opacity: parent.isEstActive ? 1.0 : 0.68
                                textFormat: Text.PlainText
                            }
                        }
                    }
                }
            }
        }
    }
}
