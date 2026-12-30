import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../studio" as StudioUi

// Extracted Studio inspector section for opt-in online music enrichment (covers, genres, AcoustID).
StudioUi.StudioFold {
    id: enrichFold
    required property var panel

    title: panel.tr("studio.music.enrichFold", null, "Enrichissement en ligne (jaquettes & styles)")
    expanded: false
    Layout.fillWidth: true

    StudioUi.StudioSmallText {
        theme: panel.editorColors
        text: panel.tr("studio.music.enrichIntro", null, "Optionnel (désactivé par défaut). Les jaquettes, genres et identifications sont stockés uniquement dans SQLite et le cache local : tes fichiers audio ne sont jamais modifiés.")
    }

    StudioUi.StudioSwitch {
        id: enrichEnabledSwitch
        text: panel.tr("studio.music.enrichEnableSwitch", null, "Activer l’enrichissement en ligne pour ce profil")
        enabled: panel.editable
        checked: !!panel.enrichConfig.enabled
        onToggled: panel.saveEnrichConfigPatch({ enabled: checked }, checked ? panel.tr("studio.music.enrichEnabledMsg", null, "Enrichissement en ligne activé.") : panel.tr("studio.music.enrichDisabledMsg", null, "Enrichissement en ligne désactivé."))
    }

    // Live enrichment stats + progress card (S1 style)
    Rectangle {
        id: studioEnrichCard
        Layout.fillWidth: true
        implicitHeight: enrichCardCol.implicitHeight + 14
        radius: 6
        color: panel.musicEnriching
            ? Qt.rgba(panel.editorColors.accent.r, panel.editorColors.accent.g, panel.editorColors.accent.b, 0.10)
            : panel.editorColors.surface
        border.width: 1
        border.color: panel.musicEnriching ? panel.editorColors.accent : panel.editorColors.border

        ColumnLayout {
            id: enrichCardCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 7
            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Rectangle {
                    visible: panel.musicEnriching
                    width: 7; height: 7; radius: 4
                    color: panel.editorColors.accent
                    SequentialAnimation on opacity {
                        running: panel.musicEnriching
                        loops: Animation.Infinite
                        NumberAnimation { from: 1.0; to: 0.25; duration: 600 }
                        NumberAnimation { from: 0.25; to: 1.0; duration: 600 }
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: panel.musicEnriching
                        ? (panel.musicSvc ? panel.musicSvc.indexStatusText : panel.tr("studio.music.enriching", null, "Enrichissement…"))
                        : panel.tr("studio.music.enrichStats", {
                            covers: panel.enrichStats.missingCoverAlbums || 0,
                            genres: panel.enrichStats.missingGenreAlbums || 0,
                            enriched: panel.enrichStats.enrichedTracks || 0
                        }, (panel.enrichStats.missingCoverAlbums || 0) + " album(s) sans jaquette · "
                           + (panel.enrichStats.missingGenreAlbums || 0) + " sans genre · "
                           + (panel.enrichStats.enrichedTracks || 0) + " piste(s) enrichies")
                    color: panel.musicEnriching ? panel.editorColors.accent : panel.editorColors.text
                    font.pixelSize: 11
                    font.bold: panel.musicEnriching
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                }
                StudioUi.StudioButton {
                    id: studioEnrichNowBtn
                    visible: !panel.musicEnriching
                    text: panel.tr("studio.music.enrichNow", null, "Enrichir")
                    enabled: panel.editable && !!panel.musicSvc && !!panel.enrichConfig.enabled && !panel.musicIndexing
                    onClicked: if (panel.musicSvc) panel.musicSvc.startBatchEnrich(200, false)
                }
                StudioUi.StudioButton {
                    id: studioStopEnrichBtn
                    visible: panel.musicEnriching
                    text: panel.tr("studio.music.stop", null, "Stop")
                    enabled: !!panel.musicSvc
                    onClicked: if (panel.musicSvc) panel.musicSvc.cancelEnrich()
                }
            }

            Item {
                visible: panel.musicEnriching
                Layout.fillWidth: true
                Layout.preferredHeight: 5
                clip: true
                Rectangle {
                    anchors.fill: parent
                    radius: 3
                    color: panel.editorColors.border
                }
                Rectangle {
                    id: studioEnrichFill
                    height: parent.height
                    radius: 3
                    readonly property int pct: panel.musicSvc ? panel.musicSvc.enrichPercent : -1
                    width: pct >= 0 ? Math.max(8, parent.width * (pct / 100.0)) : Math.max(36, parent.width * 0.26)
                    x: pct >= 0 ? 0 : indetEnrichX
                    color: panel.editorColors.accent
                    property real indetEnrichX: 0
                    SequentialAnimation on indetEnrichX {
                        running: panel.musicEnriching && studioEnrichFill.pct < 0
                        loops: Animation.Infinite
                        NumberAnimation { from: -studioEnrichFill.width; to: studioEnrichFill.parent.width; duration: 1100; easing.type: Easing.InOutQuad }
                    }
                    Behavior on width { enabled: studioEnrichFill.pct >= 0; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                }
            }

            Text {
                visible: panel.musicEnriching && !!(panel.musicSvc && panel.musicSvc.enrichCurrentItem)
                Layout.fillWidth: true
                text: panel.tr("studio.music.albumPrefix", { name: panel.musicSvc ? panel.musicSvc.enrichCurrentItem : "" }, "Album : " + (panel.musicSvc ? panel.musicSvc.enrichCurrentItem : ""))
                color: panel.editorColors.muted
                font.pixelSize: 10
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
        }
    }

    StudioUi.StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.music.enrichDataHeading", null, "Données à compléter") }
    StudioUi.StudioSwitch {
        text: panel.tr("studio.music.fetchCovers", null, "Télécharger les jaquettes manquantes (cache local)")
        enabled: panel.editable
        checked: panel.enrichConfig.fetchCovers !== false
        onToggled: panel.saveEnrichConfigPatch({ fetchCovers: checked })
    }
    StudioUi.StudioSwitch {
        text: panel.tr("studio.music.fetchGenres", null, "Récupérer les genres / styles musicaux")
        enabled: panel.editable
        checked: panel.enrichConfig.fetchGenre !== false
        onToggled: panel.saveEnrichConfigPatch({ fetchGenre: checked })
    }
    StudioUi.StudioSwitch {
        text: panel.tr("studio.music.onlyMissing", null, "Ne jamais écraser les tags/jaquettes locaux existants")
        enabled: panel.editable
        checked: panel.enrichConfig.onlyMissing !== false
        onToggled: panel.saveEnrichConfigPatch({ onlyMissing: checked })
    }

    StudioUi.StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.music.publicSourcesHeading", null, "Sources publiques (sans clé API)") }
    StudioUi.StudioSwitch {
        text: panel.tr("studio.music.srcMusicBrainz", null, "MusicBrainz + Cover Art Archive (1 req/s, open source)")
        enabled: panel.editable
        checked: panel.enrichConfig.useMusicBrainz !== false
        onToggled: panel.saveEnrichConfigPatch({ useMusicBrainz: checked })
    }
    StudioUi.StudioSwitch {
        text: panel.tr("studio.music.srcDeezer", null, "Deezer (jaquettes & genres, 50 req/5 s)")
        enabled: panel.editable
        checked: panel.enrichConfig.useDeezer !== false
        onToggled: panel.saveEnrichConfigPatch({ useDeezer: checked })
    }
    StudioUi.StudioSwitch {
        text: panel.tr("studio.music.srcItunes", null, "iTunes Search (jaquettes HD & genre, ~20 req/min)")
        enabled: panel.editable
        checked: panel.enrichConfig.useItunes !== false
        onToggled: panel.saveEnrichConfigPatch({ useItunes: checked })
    }
    StudioUi.StudioSwitch {
        text: panel.tr("studio.music.srcWikimedia", null, "Wikipedia / Wikimedia (jaquettes d’albums & BO en repli)")
        enabled: panel.editable
        checked: panel.enrichConfig.useWikimedia !== false
        onToggled: panel.saveEnrichConfigPatch({ useWikimedia: checked })
    }

    StudioUi.StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.music.advancedSourcesHeading", null, "Sources avancées (clés optionnelles en chmod 0600)") }
    StudioUi.StudioSwitch {
        text: panel.tr("studio.music.srcDiscogs", null, "Discogs (styles très précis : Synthwave, Post-Rock…)")
        enabled: panel.editable
        checked: !!panel.enrichConfig.useDiscogs
        onToggled: panel.saveEnrichConfigPatch({ useDiscogs: checked })
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        TextField {
            id: discogsTokenInput
            Layout.fillWidth: true
            implicitHeight: 30
            echoMode: TextInput.Password
            color: panel.editorColors.text
            placeholderTextColor: panel.editorColors.muted
            font.pixelSize: 11
            placeholderText: panel.enrichConfig.hasDiscogsToken ? panel.tr("studio.music.discogsSavedPlaceholder", null, "Token Discogs configuré (0600) — saisir pour remplacer") : panel.tr("studio.music.discogsPlaceholder", null, "Token personnel Discogs (optionnel)…")
            maximumLength: 256
            background: StudioUi.StudioControlBackground {
                owner: discogsTokenInput
                ink: panel.editorColors
                down: false
                focused: discogsTokenInput.activeFocus
                radius: 4
            }
        }
        StudioUi.StudioButton {
            text: panel.tr("studio.music.save", null, "Sauver")
            enabled: panel.editable && discogsTokenInput.text.trim().length > 0
            onClicked: {
                panel.saveEnrichConfigPatch({ discogsToken: discogsTokenInput.text.trim() }, panel.tr("studio.music.discogsSavedMsg", null, "Token Discogs enregistré (chmod 0600)."))
                discogsTokenInput.text = ""
            }
        }
        StudioUi.StudioButton {
            visible: !!panel.enrichConfig.hasDiscogsToken
            text: panel.tr("studio.music.clear", null, "Effacer")
            enabled: panel.editable
            onClicked: panel.saveEnrichConfigPatch({ clearDiscogsToken: true }, panel.tr("studio.music.discogsClearedMsg", null, "Token Discogs supprimé."))
        }
    }

    StudioUi.StudioSwitch {
        text: panel.tr("studio.music.srcAcoustid", { status: panel.enrichConfig.fpcalcAvailable ? panel.tr("studio.music.fpcalcFound", null, "fpcalc détecté") : panel.tr("studio.music.fpcalcMissing", null, "fpcalc absent") }, "Empreinte audio AcoustID / Chromaprint (" + (panel.enrichConfig.fpcalcAvailable ? "fpcalc détecté" : "fpcalc absent") + ")")
        enabled: panel.editable
        checked: !!panel.enrichConfig.useAcoustid
        onToggled: panel.saveEnrichConfigPatch({ useAcoustid: checked })
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        TextField {
            id: acoustidKeyInput
            Layout.fillWidth: true
            implicitHeight: 30
            echoMode: TextInput.Password
            color: panel.editorColors.text
            placeholderTextColor: panel.editorColors.muted
            font.pixelSize: 11
            placeholderText: panel.enrichConfig.hasAcoustidKey ? panel.tr("studio.music.acoustidSavedPlaceholder", null, "Clé AcoustID configurée (0600) — saisir pour remplacer") : panel.tr("studio.music.acoustidPlaceholder", null, "Clé API AcoustID gratuite (optionnelle)…")
            maximumLength: 256
            background: StudioUi.StudioControlBackground {
                owner: acoustidKeyInput
                ink: panel.editorColors
                down: false
                focused: acoustidKeyInput.activeFocus
                radius: 4
            }
        }
        StudioUi.StudioButton {
            text: panel.tr("studio.music.save", null, "Sauver")
            enabled: panel.editable && acoustidKeyInput.text.trim().length > 0
            onClicked: {
                panel.saveEnrichConfigPatch({ acoustidApiKey: acoustidKeyInput.text.trim() }, panel.tr("studio.music.acoustidSavedMsg", null, "Clé AcoustID enregistrée (chmod 0600)."))
                acoustidKeyInput.text = ""
            }
        }
        StudioUi.StudioButton {
            visible: !!panel.enrichConfig.hasAcoustidKey
            text: panel.tr("studio.music.clear", null, "Effacer")
            enabled: panel.editable
            onClicked: panel.saveEnrichConfigPatch({ clearAcoustidKey: true }, panel.tr("studio.music.acoustidClearedMsg", null, "Clé AcoustID supprimée."))
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        StudioUi.StudioButton {
            Layout.fillWidth: true
            text: panel.tr("studio.music.clearFailureCache", { count: panel.enrichStats.cachedFailures || 0 }, "Vider cache d’échecs (" + (panel.enrichStats.cachedFailures || 0) + ")")
            enabled: panel.editable && !panel.musicEnriching && (panel.enrichStats.cachedFailures || 0) > 0
            onClicked: panel.resetEnrichCacheAction()
        }
    }

    StudioUi.StudioSmallText {
        visible: panel.enrichMessage.length > 0
        theme: panel.editorColors
        text: panel.enrichMessage
    }
}
