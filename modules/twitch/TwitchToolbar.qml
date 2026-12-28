import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design/Tokens.js" as Tokens
import "../../design" as Design

Design.EdgeSurface {
    id: toolbar
    required property var page
    property alias chooserControl: chooser
    property alias playControl: playButton
    property alias muteControl: muteButton
    property alias zoomControl: zoomButton
    property alias chatControl: chatButton
    property alias detailsControl: detailsButton
    property alias backgroundArea: toolbarBackground
    readonly property var audio: page.audioController
    readonly property var metrics: Tokens.twitchToolbarLayout(page.width, page.chatPaneWidth, page.toolbarPinned)
    readonly property bool compact: metrics.compact
    width: metrics.width; height: metrics.height; radius: Tokens.toolbarRadius * metrics.scale
    onCompactChanged: if (compact) page.favoritesOpen = false
    readonly property bool movePressed: moveGrip.pressed
    property bool manuallyPositioned: false
    // Explicit docking intent, set only on a completed move.
    property bool chatAnchored: false
    property real manualX: 0
    property real manualY: 0
    readonly property real minX: Math.min(8, Math.max(0, page.width - width))
    readonly property real maxX: Math.max(minX, page.width - width - 8)
    readonly property real maxY: Math.max(0, page.height - height - 8)
    // Map the global strip into this potentially scaled widget's space.
    readonly property real gestureBottom: {
        const widgetScale = page.scale // re-evaluate on scale changes
        return page.navigation ? page.mapFromItem(page.navigation, 0,
            page.navigation.topGestureStripHeight).y : 0
    }
    readonly property real minY: Math.min(maxY, Math.max(8, gestureBottom + 4))
    readonly property real dockY: Tokens.twitchToolbarDockY(gestureBottom, metrics.padding, maxY)
    function clampPosition(value, low, high) {
        return Math.max(low, Math.min(high, value))
    }
    // Use the preserved split even when chat is hidden; docking is only
    // permanent while chat is visible. The position follows splitter changes.
    readonly property real chatLeft: page.width - page.chatPaneWidth
    x: page.toolbarPinned ? chatLeft + (page.chatPaneWidth - width) / 2 : clampPosition(chatAnchored ? chatLeft + (page.chatPaneWidth - width) / 2 : manuallyPositioned ? manualX : (page.videoPaneWidth - width) / 2, minX, maxX)
    y: page.toolbarPinned ? dockY : clampPosition(chatAnchored ? minY : manuallyPositioned ? manualY : minY, minY, maxY)
    function moveTo(px, py) {
        chatAnchored = false
        manualX = clampPosition(px, minX, maxX)
        manualY = clampPosition(py, minY, maxY)
        manuallyPositioned = true
    }
    function canAnchorChat() {
        if (!page.chatVisible || page.chatPaneWidth <= 0 || width <= 0) return false
        const overlap = Math.max(0, Math.min(x + width, page.width) - Math.max(x, chatLeft))
        return y <= minY + 24 && overlap >= 0.60 * Math.min(width, page.chatPaneWidth)
    }
    function finishMove() {
        chatAnchored = canAnchorChat()
    }
    // Menus follow the bar, opening above when the lower space is too short.
    readonly property real menuSpaceAbove: Math.max(0, y - minY - 4)
    readonly property real menuSpaceBelow: Math.max(0, page.height - y - height - 12)
    function menuWidth(desiredWidth) {
        return Math.max(0, Math.min(desiredWidth, page.width - 16))
    }
    function menuX(desiredWidth) {
        return clampPosition(x, Math.min(8, Math.max(0, page.width - menuWidth(desiredWidth))), Math.max(0, page.width - menuWidth(desiredWidth) - 8))
    }
    function openFavorites() {
        page.closeToolbarDetails()
        page.refreshProfiles()
        page.favoritesOpen = !page.favoritesOpen
    }
    function menuAbove(desiredHeight) {
        return menuSpaceBelow < desiredHeight && menuSpaceAbove > menuSpaceBelow
    }
    function menuHeight(desiredHeight) {
        return Math.max(0, Math.min(desiredHeight, menuAbove(desiredHeight) ? menuSpaceAbove : menuSpaceBelow))
    }
    function menuY(desiredHeight) {
        return menuAbove(desiredHeight) ? y - 4 - menuHeight(desiredHeight) : y + height + 4
    }
    z: 7
    visible: opacity > 0
    enabled: page.toolbarShown
    opacity: page.toolbarShown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Tokens.fadeMs; easing.type: Easing.InOutQuad } }
    readonly property color panelTone: page.shade("#192437","panel")
    readonly property color borderTone: page.shade("#40516a","border")
    color: Qt.rgba(panelTone.r, panelTone.g, panelTone.b, Tokens.twitchToolbarBackgroundOpacity(page))
    border.width: Tokens.twitchToolbarBorderWidth(page)
    border.color: Qt.rgba(borderTone.r, borderTone.g, borderTone.b, Tokens.toolbarBorderOpacity)
    function tr(key, params, fallbackText) {
        if (page && typeof page.tr === "function") return page.tr(key, params, fallbackText)
        return typeof fallbackText === "string" ? fallbackText : key
    }
    MouseArea { id: toolbarBackground; anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }
    Row {
        anchors.centerIn: parent; spacing: toolbar.metrics.spacing
        Item {
            width: toolbar.metrics.grip; height: toolbar.metrics.button
            Accessible.name: toolbar.tr("twitch.toolbar.moveAccessible", null, "Déplacer la barre Twitch")
            Rectangle {
                anchors.fill: parent; radius: Tokens.compactRadius
                color: moveGrip.pressed ? page.shade("#334762","border") : "transparent"
            }
            Grid {
                anchors.centerIn: parent; columns: 2; spacing: 3 * toolbar.metrics.scale
                Repeater {
                    model: 6
                    Rectangle { width: 3 * toolbar.metrics.scale; height: width; radius: width / 2; color: page.toolbarPinned ? page.shade("#63e6e2","accent") : page.shade("#9baec8","muted") }
                }
            }
            MouseArea {
                id: moveGrip
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                preventStealing: false // allow the global three-finger Overview gesture
                property point grabOffset: Qt.point(0, 0)
                property bool moved: false
                onPressed: mouse => {
                    moved = false
                    const p = mapToItem(page, mouse.x, mouse.y)
                    grabOffset = Qt.point(p.x - toolbar.x, p.y - toolbar.y)
                }
                onPositionChanged: mouse => {
                    if (!pressed) return
                    const p = mapToItem(page, mouse.x, mouse.y)
                    moved = true
                    toolbar.moveTo(p.x - grabOffset.x, p.y - grabOffset.y)
                }
                onReleased: {
                    if (moved) toolbar.finishMove()
                    moved = false
                }
                // A canceled grab never creates a new dock.
                onCanceled: moved = false
            }
        }
        Button {
            id: chooser
            visible: !toolbar.compact
            width: toolbar.metrics.selector; height: Tokens.iconButtonSize
            enabled: visible && page.canUpdateFavorites && page.channels.length > 0
            padding: 5
            Accessible.name: toolbar.tr("twitch.toolbar.pickFavoriteAccessible", null, "Choisir un favori Twitch")
            text: page.selected ? page.profileName(page.selected) : toolbar.tr("twitch.toolbar.favorites", null, "Favoris")
            onClicked: toolbar.openFavorites()
            contentItem: RowLayout {
                spacing: 6
                ProfileAvatar { page: toolbar.page; channel: page.selected; Layout.preferredWidth: Tokens.selectorAvatarSize; Layout.preferredHeight: Tokens.selectorAvatarSize }
                Text { Layout.fillWidth: true; text: chooser.text; font.pixelSize: Tokens.selectorFont; font.bold: true; color: page.profileOffline(page.selected) ? page.shade("#9baec8","muted") : page.shade("#e2edf9","text"); opacity: page.profileOffline(page.selected) ? Tokens.offlineNameOpacity : 1; textFormat: Text.PlainText; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                Rectangle { width: 7; height: 7; radius: 4; visible: page.profileLive(page.selected); color: Tokens.liveColor }
                Design.EdgeCommandIcon { appearance: page.theme; Layout.preferredWidth: Tokens.iconSizeFor(page.theme,18,24); Layout.preferredHeight: Layout.preferredWidth; source: page.iconSource(page.favoritesOpen ? "chevron-up" : "chevron-down") }
            }
            background: Design.EdgeButtonFace {
                appearance: page.theme
                normalColor: page.shade("#192437","surface")
                filledColor: page.shade("#253248","surface")
                selected: page.favoritesOpen
                selectedColor: normalColor
                strokeWidth: 1
                focused: page.favoritesOpen
                strokeColor: page.favoritesOpen ? page.shade("#63e6e2","accent") : page.shade("#40516a","border")
                outlineColor: page.shade("#40516a","border")
            }
        }
        DeckIconButton { page: toolbar.page; width: toolbar.metrics.button; height: width; id: playButton; text: page.wantPlayback ? toolbar.tr("twitch.toolbar.stop", null, "Arrêter") : toolbar.tr("twitch.toolbar.play", null, "Lecture"); glyph: page.wantPlayback ? "stop" : "play"; selectedMode: page.wantPlayback; enabled: page.wantPlayback || page.selected.length > 0; onClicked: { if (page.wantPlayback) { page.stopPlayback(); page.videoStatus = toolbar.tr("twitch.toolbar.playbackStopped", null, "Lecture arrêtée.") } else page.startPlayback() } }
        DeckIconButton { page: toolbar.page; width: toolbar.metrics.button; height: width; id: muteButton; text: audio.userMuted ? toolbar.tr("twitch.toolbar.unmute", null, "Activer le son") : toolbar.tr("twitch.toolbar.mute", null, "Couper le son"); glyph: audio.userMuted ? "volume-off" : "volume-on"; selectedMode: !audio.userMuted; onClicked: audio.userMuted = !audio.userMuted }
        DeckIconButton { page: toolbar.page; width: toolbar.metrics.button; height: width; id: zoomButton; text: page.zoomed ? toolbar.tr("twitch.toolbar.fitVideo", null, "Image entière") : toolbar.tr("twitch.toolbar.zoomVideo", null, "Zoom vidéo"); glyph: page.zoomed ? "zoom-out" : "zoom-in"; selectedMode: page.zoomed; onClicked: page.zoomed = !page.zoomed }
        DeckIconButton { page: toolbar.page; width: toolbar.metrics.button; height: width;
            id: chatButton
            text: page.chatVisible ? toolbar.tr("twitch.toolbar.hideChat", null, "Masquer le chat") : toolbar.tr("twitch.toolbar.showChat", null, "Afficher le chat")
            glyph: page.chatVisible ? "panel-close" : "panel-open"
            selectedMode: page.chatVisible
            onClicked: page.setChatVisible(!page.chatVisible)
        }
        DeckIconButton { page: toolbar.page; width: toolbar.metrics.button; height: width; id: detailsButton; text: toolbar.tr("twitch.toolbar.settingsAccessible", null, "Réglages et gestion des favoris"); glyph: "more"; selectedMode: page.toolbarDetailsOpen; onClicked: page.toggleToolbarDetails() }
    }
}
