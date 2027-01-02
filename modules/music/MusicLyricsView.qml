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

    Connections {
        target: lyricsRoot.host
        function onPositionMsChanged() {
            lyricsRoot._lastAnchorPosMs = lyricsRoot.host.positionMs
            lyricsRoot._lastAnchorWallMs = Date.now()
            lyricsRoot.smoothPosMs = lyricsRoot.host.positionMs
        }
    }

    Timer {
        interval: 24
        repeat: true
        running: lyricsRoot.visible && !lyricsRoot.host.preview && lyricsRoot.host.isPlaying && lyricsRoot.parsed.synced
        onTriggered: {
            const elapsed = Math.max(0, Math.min(450, Date.now() - lyricsRoot._lastAnchorWallMs))
            lyricsRoot.smoothPosMs = lyricsRoot._lastAnchorPosMs + elapsed
        }
    }

    readonly property int activeIndex: parsed.synced
        ? LyricsParser.activeLineIndex(parsed.lines, smoothPosMs, effectiveOffsetMs)
        : -1
    readonly property real activeProgress: (parsed.synced && activeIndex >= 0)
        ? LyricsParser.lineProgress(parsed.lines, activeIndex, smoothPosMs, effectiveOffsetMs, host.durationMs)
        : 0

    onActiveIndexChanged: {
        if (activeIndex >= 0 && syncedList.count > activeIndex && !syncedList.dragging && !syncedList.flicking) {
            syncedList.positionViewAtIndex(activeIndex, ListView.Center)
        }
    }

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
            opacity: (!lyricsRoot.parsed.hasLyrics || lyricsRoot.editDrawerOpen || host.chromeActive) ? 1.0 : 0.25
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
                    text: lyricsRoot.sourceBadgeText()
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

            // Online LRCLIB fetch button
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

            // SYNCED LYRICS / KARAOKE LISTVIEW
            ListView {
                id: syncedList
                anchors.fill: parent
                visible: lyricsRoot.parsed.hasLyrics && lyricsRoot.parsed.synced
                model: lyricsRoot.parsed.lines
                spacing: lyricsRoot.karaokeMode ? 14 : 8
                topMargin: Math.round(height * 0.34)
                bottomMargin: Math.round(height * 0.38)
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 280

                delegate: Item {
                    id: lineRow
                    required property int index
                    required property var modelData
                    width: syncedList.width
                    readonly property bool isCurrent: index === lyricsRoot.activeIndex
                    readonly property bool isPast: lyricsRoot.activeIndex >= 0 && index < lyricsRoot.activeIndex
                    readonly property bool isEmptyBeat: !modelData.text || modelData.text.length === 0
                    readonly property int baseFontPx: lyricsRoot.karaokeMode ? (isCurrent ? 28 : 19) : (isCurrent ? 19 : 14)
                    implicitHeight: isEmptyBeat ? 14 : (lineTextItem.implicitHeight + (lyricsRoot.karaokeMode ? 10 : 6))
                    height: implicitHeight

                    // Subtle instrumental beat dots for empty timed lines
                    Text {
                        visible: lineRow.isEmptyBeat && lineRow.isCurrent
                        anchors.centerIn: parent
                        text: "•  •  •"
                        color: host.theme.accent
                        font.pixelSize: lyricsRoot.karaokeMode ? 18 : 14
                        opacity: 0.78
                    }

                    // Base text (unhighlighted / past / future)
                    Item {
                        visible: !lineRow.isEmptyBeat
                        anchors.horizontalCenter: lyricsRoot.karaokeMode ? parent.horizontalCenter : undefined
                        anchors.left: lyricsRoot.karaokeMode ? undefined : parent.left
                        anchors.right: lyricsRoot.karaokeMode ? undefined : parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: lyricsRoot.karaokeMode ? Math.min(parent.width, Math.ceil(lineTextItem.implicitWidth) + 8) : parent.width
                        height: lineTextItem.implicitHeight

                        Text {
                            id: lineTextItem
                            width: parent.width
                            text: lineRow.modelData.text
                            horizontalAlignment: lyricsRoot.karaokeMode ? Text.AlignHCenter : Text.AlignLeft
                            wrapMode: Text.WordWrap
                            font.pixelSize: lineRow.baseFontPx
                            font.bold: lineRow.isCurrent
                            color: lineRow.isCurrent
                                ? Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.42)
                                : host.theme.text
                            opacity: lineRow.isCurrent ? 1.0 : (lineRow.isPast ? 0.34 : 0.56)
                            textFormat: Text.PlainText
                            Behavior on opacity { NumberAnimation { duration: 180 } }
                        }

                        // Progressive Karaoke Highlight Sweep overlay (clipped horizontally by progress 0..1)
                        Item {
                            visible: lineRow.isCurrent
                            clip: true
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: Math.round(parent.width * lyricsRoot.activeProgress)

                            Text {
                                width: lineTextItem.width
                                text: lineRow.modelData.text
                                horizontalAlignment: lyricsRoot.karaokeMode ? Text.AlignHCenter : Text.AlignLeft
                                wrapMode: Text.WordWrap
                                font.pixelSize: lineRow.baseFontPx
                                font.bold: true
                                color: host.theme.accent
                                textFormat: Text.PlainText
                            }
                        }
                    }

                    // Tap any line to seek directly to that lyric timestamp!
                    MouseArea {
                        anchors.fill: parent
                        enabled: !host.preview && !lineRow.isEmptyBeat
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            host.wakeChrome()
                            const targetMs = Math.max(0, lineRow.modelData.timeMs - lyricsRoot.effectiveOffsetMs)
                            host.seek(targetMs)
                        }
                    }
                }
            }

            // PLAIN UNSYNCED LYRICS FALLBACK
            ScrollView {
                anchors.fill: parent
                visible: lyricsRoot.parsed.hasLyrics && !lyricsRoot.parsed.synced
                clip: true
                contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                ColumnLayout {
                    width: parent.width
                    spacing: lyricsRoot.karaokeMode ? 10 : 6
                    Repeater {
                        model: lyricsRoot.parsed.plainLines
                        Text {
                            required property string modelData
                            Layout.fillWidth: true
                            text: modelData.length > 0 ? modelData : " "
                            horizontalAlignment: lyricsRoot.karaokeMode ? Text.AlignHCenter : Text.AlignLeft
                            wrapMode: Text.WordWrap
                            font.pixelSize: lyricsRoot.karaokeMode ? 19 : 14
                            color: host.theme.text
                            opacity: 0.90
                            textFormat: Text.PlainText
                        }
                    }
                }
            }
        }
    }
}
