import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens

// Lightweight read-only mirror preview for full-page media widgets ("favorites" Twitch player
// and "video") in Studio: reflects live Deck metadata without ever creating a second audio/video
// player, video surface, audio sink or network stream.
Rectangle {
    id: mirror
    required property var theme
    required property string kind
    property var service: null
    property var i18n: null
    property string label: ""
    property string path: ""
    property string twitchAccountId: ""

    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    readonly property bool isTwitch: kind === "favorites"
    readonly property var resolvedFavorites: {
        if (!isTwitch || !service) return null
        if (service.twitchAccount) service.twitchAccount.revision
        return typeof service.favoritesForAccount === "function"
            ? service.favoritesForAccount(twitchAccountId)
            : service.twitchFavorites
    }
    readonly property var resolvedStream: {
        if (!isTwitch || !service) return ({})
        if (service.twitchAccount) service.twitchAccount.revision
        return typeof service.streamForAccount === "function"
            ? service.streamForAccount(twitchAccountId)
            : (service.stream || ({}))
    }
    readonly property var channelsList: resolvedFavorites && Array.isArray(resolvedFavorites.channels) ? resolvedFavorites.channels : []
    readonly property int liveChannelCount: {
        let n = 0
        for (let i = 0; i < channelsList.length; ++i)
            if (channelsList[i] && channelsList[i].live) n++
        return n
    }
    readonly property string activeChannel: isTwitch
        ? String((service && service.chatChannel) || (resolvedStream && resolvedStream.channel) || "")
        : ""
    readonly property string videoTarget: {
        if (isTwitch) return ""
        const raw = (path && path.length > 0) ? path : (service && service.videosDir ? String(service.videosDir) : "")
        if (!raw) return ""
        const parts = raw.replace(/\/+$/, "").split("/")
        return parts[parts.length - 1] || raw
    }

    color: Tokens.widgetFill(theme, theme.panel, false)
    border.width: Tokens.widgetBorder(theme, 1, false)
    border.color: theme.border
    radius: Tokens.familyRadius(theme, "widgetShape", Tokens.widgetRadius, width, height)
    clip: true

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                Layout.preferredWidth: 34
                Layout.preferredHeight: 34
                radius: 9
                color: mirror.isTwitch ? "#9146ff" : mirror.theme.accent
                Image {
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    source: mirror.isTwitch
                        ? Qt.resolvedUrl("icons/brands/twitch.svg")
                        : Qt.resolvedUrl("icons/pages/video.svg")
                    sourceSize: Qt.size(36, 36)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        colorization: 1
                        colorizationColor: "#ffffff"
                        autoPaddingEnabled: false
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    Layout.fillWidth: true
                    text: mirror.label || (mirror.isTwitch
                        ? mirror.tr("studio.preview.twitchMirrorTitle", null, "Twitch · Lecteur Deck")
                        : mirror.tr("studio.preview.videoMirrorTitle", null, "Vidéo · Lecteur Deck"))
                    color: mirror.theme.text
                    font.pixelSize: 16
                    font.bold: true
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
                Text {
                    Layout.fillWidth: true
                    text: mirror.isTwitch
                        ? (mirror.activeChannel
                            ? mirror.tr("studio.preview.twitchActiveChannel", { channel: mirror.activeChannel }, "Chaîne active : " + mirror.activeChannel)
                            : mirror.tr("studio.preview.twitchFavoritesSummary", { total: mirror.channelsList.length, live: mirror.liveChannelCount }, mirror.channelsList.length + " favori(s) · " + mirror.liveChannelCount + " en direct"))
                        : (mirror.videoTarget
                            ? mirror.tr("studio.preview.videoSource", { target: mirror.videoTarget }, "Source : " + mirror.videoTarget)
                            : mirror.tr("studio.preview.videoEmpty", null, "Aucun dossier vidéo configuré"))
                    color: mirror.theme.muted
                    font.pixelSize: 13
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }

            Rectangle {
                implicitWidth: badgeText.implicitWidth + 16
                implicitHeight: 24
                radius: 12
                color: mirror.isTwitch && mirror.liveChannelCount > 0 ? "#24193d" : mirror.theme.bg
                border.width: 1
                border.color: mirror.isTwitch && mirror.liveChannelCount > 0 ? mirror.theme.accent : mirror.theme.border
                Text {
                    id: badgeText
                    anchors.centerIn: parent
                    text: mirror.tr("studio.preview.deckMirrorBadge", null, "Miroir Deck")
                    color: mirror.isTwitch && mirror.liveChannelCount > 0 ? mirror.theme.accent : mirror.theme.muted
                    font.pixelSize: 11
                    font.bold: true
                    textFormat: Text.PlainText
                }
            }
        }

        // Subtle live stream title or channel pills preview when space permits
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: mirror.height >= 120
            radius: 8
            color: mirror.theme.bg
            border.width: 1
            border.color: mirror.theme.border
            opacity: 0.92

            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width - 28
                spacing: 6

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: mirror.isTwitch && mirror.resolvedStream && mirror.resolvedStream.title
                        ? String(mirror.resolvedStream.title)
                        : mirror.tr("studio.preview.noDuplicatePlayer", null, "Aperçu synchronisé sans dupliquer le lecteur audio/vidéo du Deck")
                    color: mirror.theme.text
                    opacity: 0.80
                    font.pixelSize: 13
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }

                Text {
                    Layout.fillWidth: true
                    visible: mirror.isTwitch && mirror.resolvedStream && !!mirror.resolvedStream.category
                    horizontalAlignment: Text.AlignHCenter
                    text: mirror.resolvedStream && mirror.resolvedStream.category ? String(mirror.resolvedStream.category) : ""
                    color: mirror.theme.accent
                    font.pixelSize: 12
                    font.bold: true
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }
        }
    }
}
