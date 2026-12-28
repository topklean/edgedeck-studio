import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtMultimedia
import "../../design/Tokens.js" as Tokens

Rectangle {
    id: toolbarDetails
    required property var page
    function tr(key, params, fallbackText) {
        if (page && typeof page.tr === "function") return page.tr(key, params, fallbackText)
        return typeof fallbackText === "string" ? fallbackText : key
    }
    property alias loginField: login
    property alias qualityControl: qualityBox
    property alias volumeControl: volume
    readonly property var toolbar: page.toolbarItem
    readonly property var audio: page.audioController
    readonly property var player: page.mediaController
    readonly property var audioPrefs: page.volumePreferences
    readonly property real desiredHeight: settingsLayout.implicitHeight + 16
    x: toolbar.menuX(340); y: toolbar.menuY(desiredHeight); z: 8
    width: toolbar.menuWidth(340)
    height: toolbar.menuHeight(desiredHeight)
    clip: true
    radius: Tokens.settingsRadius; color: page.shade("#121c2c","panel"); border.color: page.shade("#40516a","border")
    visible: page.toolbarShown && page.toolbarDetailsOpen
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }
    Flickable {
        id: settingsScroll
        anchors.fill: parent; anchors.margins: 8
        contentWidth: width; contentHeight: settingsLayout.implicitHeight
        flickableDirection: Flickable.VerticalFlick; boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height && !volume.pressed && !login.activeFocus
        clip: true
        ColumnLayout {
            id: settingsLayout
            width: settingsScroll.width
            spacing: 5
            DeckButton {
                page: toolbarDetails.page
                visible: toolbar.compact
                Layout.fillWidth: true
                text: toolbarDetails.tr("twitch.settings.pickFavorite", null, "Choisir un favori")
                enabled: page.canUpdateFavorites && page.channels.length > 0
                onClicked: toolbar.openFavorites()
            }
            RowLayout {
                Layout.fillWidth: true; spacing: page.gap
                TextField {
                    id: login; enabled: !page.favoritesOpen; Layout.fillWidth: true; Layout.minimumWidth: 40; Layout.preferredHeight: page.controlHeight
                    placeholderText: toolbarDetails.tr("twitch.settings.loginPlaceholder", null, "Pseudo ou URL Twitch"); selectByMouse: true; maximumLength: 120
                    font.pixelSize: 12; color: page.shade("#e2edf9","text"); placeholderTextColor: page.shade("#9baec8","muted")
                    background: Rectangle { radius: Tokens.compactRadius; color: page.shade("#192437","surface"); border.color: login.activeFocus ? page.shade("#63e6e2","accent") : page.shade("#40516a","border") }
                    onAccepted: { if (text.trim()) { page.updateState("add", text); focus = false } }
                }
                DeckButton { page: toolbarDetails.page; text: toolbarDetails.tr("twitch.settings.add", null, "+ Ajouter"); enabled: !page.favoritesOpen && login.text.trim().length > 0 && page.canUpdateFavorites; onClicked: { page.updateState("add", login.text); login.focus = false } }
            }
            DeckButton {
                page: toolbarDetails.page; Layout.fillWidth: true
                readonly property var importAccount: page.resolvedAccount !== undefined ? page.resolvedAccount : (page.twitchAccount ? page.twitchAccount.info : null)
                text: !page.favoritesAvailable ? toolbarDetails.tr("twitch.settings.favoritesUnavailable", null, "Favoris indisponibles") : !page.canUpdateFavorites ? toolbarDetails.tr("twitch.settings.favoritesBusy", null, "Favoris : opération en cours") : toolbarDetails.tr("twitch.settings.importFollows", null, "Importer les chaînes suivies")
                enabled: !page.favoritesOpen && page.canUpdateFavorites && !!page.twitchAccount &&
                    !page.twitchAccount.busy && !page.twitchAccount.changing &&
                    !!importAccount && importAccount.connected === true && importAccount.follows === true
                onClicked: if (importAccount && importAccount.user_id) page.updateState("import", importAccount.user_id)
            }
            Text {
                Layout.fillWidth: true; wrapMode: Text.WordWrap; font.pixelSize: 11
                color: page.shade("#9baec8","muted")
                readonly property var importAccount: page.resolvedAccount !== undefined ? page.resolvedAccount : (page.twitchAccount ? page.twitchAccount.info : null)
                visible: !importAccount || importAccount.follows !== true
                text: toolbarDetails.tr("twitch.settings.importHint", null, "Import : autoriser les suivis dans Studio → Comptes.")
            }
            RowLayout {
                Layout.fillWidth: true; spacing: page.gap
                DeckButton { page: toolbarDetails.page; text: toolbarDetails.tr("twitch.settings.remove", null, "Retirer"); enabled: !page.favoritesOpen && page.selected.length > 0 && page.canUpdateFavorites; onClicked: page.requestFavoriteRemoval(page.selected)
                    Keys.onPressed: event => {
                        if (event.key !== Qt.Key_Delete || event.modifiers !== Qt.NoModifier) return
                        event.accepted = true
                        if (!event.isAutoRepeat && !page.chatKeyboardVisible && activeFocus)
                            page.requestFavoriteRemoval(page.selected)
                    } }
                DeckButton { page: toolbarDetails.page; text: toolbarDetails.tr("twitch.settings.web", null, "Web"); enabled: !page.favoritesOpen && page.selected.length > 0; onClicked: Qt.openUrlExternally("https://www.twitch.tv/" + page.selected) }
                Item { Layout.fillWidth: true }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: page.gap
                Text { text: toolbarDetails.tr("twitch.settings.quality", null, "Qualité"); font.pixelSize: 12; color: page.shade("#9baec8","muted") }
                ComboBox { id: qualityBox; Layout.preferredWidth: 77; Layout.preferredHeight: page.controlHeight; font.pixelSize: 12; model: ["360p", "480p", "720p", "1080p", "Auto"]; currentIndex: 4; onActivated: { page.quality = currentText === "Auto" ? "best" : currentText; if (page.wantPlayback) page.startPlayback(true) } }
                DeckIconButton { page: toolbarDetails.page; Layout.preferredWidth: 40; text: toolbarDetails.tr("twitch.settings.lightMode", null, "Mode allégé"); glyph: "light"; selectedMode: page.light; onClicked: page.light = !page.light }
                Item { Layout.fillWidth: true }
            }
            RowLayout {
                visible: !page.favoritesOpen
                Layout.fillWidth: true; spacing: page.gap
                Text { text: toolbarDetails.tr("twitch.settings.volume", null, "Volume"); color: page.shade("#9baec8","muted"); font.pixelSize: 11 }
                Slider {
                    id: volume
                    Layout.fillWidth: true; Layout.minimumWidth: 36; Layout.preferredHeight: 22
                    from: 0; to: 1; value: audio.volume
                    onMoved: {
                        page.saveVolume(value)
                        if (!pressed) audioPrefs.sync()
                    }
                    onPressedChanged: if (!pressed) audioPrefs.sync()
                }
                Text { text: Math.round(audio.volume * 100) + "%"; color: page.shade("#9baec8","muted"); font.pixelSize: 11 }
            }
            Text {
                Layout.fillWidth: true; visible: !page.favoritesOpen && (!page.light || page.notice.indexOf("Import") === 0)
                text: page.notice + " • " + (player.playbackState === MediaPlayer.PlayingState ? page.actualQuality : toolbarDetails.tr("twitch.settings.stopped", null, "Arrêt"))
                color: page.shade("#9baec8","muted"); font.pixelSize: 11; elide: Text.ElideRight; textFormat: Text.PlainText
            }
        }
    }
}
