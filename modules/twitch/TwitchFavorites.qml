import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design/Tokens.js" as Tokens

Rectangle {
    id: favoritesMenu
    required property var page
    readonly property var toolbar: page.toolbarItem
    readonly property var stateProc: page.stateWorker
    readonly property real desiredHeight: favoritesList.count * Tokens.favoriteRowHeight + 6
    x: toolbar.menuX(340); y: toolbar.menuY(desiredHeight)
    width: toolbar.menuWidth(340)
    height: toolbar.menuHeight(desiredHeight)
    z: 8
    visible: page.toolbarShown && page.favoritesOpen
    color: page.shade("#111b2b","panel"); border.color: page.shade("#63e6e2","accent"); radius: Tokens.menuRadius; clip: true
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }
    ListView {
        id: favoritesList
        anchors.fill: parent; anchors.margins: 3
        model: page.orderedChannels
        property string keyboardTarget: ""
        keyNavigationEnabled: false
        Keys.onPressed: event => {
            if (!visible || !activeFocus || page.chatKeyboardVisible || event.modifiers !== Qt.NoModifier || !count) return
            if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                event.accepted = true
                const index = page.orderedChannels.indexOf(keyboardTarget)
                const step = event.key === Qt.Key_Up ? -1 : 1
                const next = index < 0 ? (step > 0 ? 0 : count - 1) : (index + step + count) % count
                keyboardTarget = page.orderedChannels[next]
                positionViewAtIndex(next, ListView.Contain)
            } else if (event.key === Qt.Key_Delete && keyboardTarget) {
                event.accepted = true
                if (!event.isAutoRepeat && !page.chatKeyboardVisible) {
                    const channel = keyboardTarget
                    keyboardTarget = ""
                    page.requestFavoriteRemoval(channel)
                }
            }
        }
        onVisibleChanged: {
            keyboardTarget = ""
            if (visible) Qt.callLater(function() {
                if (!favoritesList.visible) return
                favoritesList.forceActiveFocus()
                const index = page.orderedChannels.indexOf(page.selected)
                if (index >= 0 && index < favoritesList.count)
                    favoritesList.positionViewAtIndex(index, ListView.Contain)
            })
        }
        clip: true; spacing: 0; boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        delegate: ItemDelegate {
            id: favoriteRow
            required property string modelData
            readonly property bool offline: page.profileOffline(modelData)
            width: favoritesList.width; height: Tokens.favoriteRowHeight
            enabled: !stateProc.running
            padding: Tokens.favoriteSpacing; highlighted: modelData === page.selected
            text: page.profileName(modelData)
            onClicked: {
                page.favoritesOpen = false
                page.updateState("select", modelData)
            }
            contentItem: RowLayout {
                spacing: Tokens.favoriteSpacing
                ProfileAvatar { page: favoritesMenu.page; channel: favoriteRow.modelData; Layout.preferredWidth: Tokens.favoriteAvatarSize; Layout.preferredHeight: Tokens.favoriteAvatarSize }
                Text { Layout.fillWidth: true; text: favoriteRow.text; textFormat: Text.PlainText; font.pixelSize: Tokens.favoriteFont; font.bold: true; color: favoriteRow.offline ? page.shade("#9baec8","muted") : page.shade("#e2edf9","text"); opacity: favoriteRow.offline ? Tokens.offlineNameOpacity : 1; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                Text { text: favoriteRow.highlighted ? "✓" : ""; font.pixelSize: 15; color: page.shade("#63e6e2","accent"); Layout.rightMargin: 8 }
            }
            background: Rectangle {
                border.width: favoritesList.keyboardTarget === favoriteRow.modelData ? 2 : 0
                border.color: page.shade("#63e6e2","accent")
                radius: Tokens.compactRadius; color: favoriteRow.highlighted ? page.shade("#274652","border") : favoriteRow.down ? page.shade("#253248","surface") : page.shade("#111b2b","panel") }
        }
    }
}
