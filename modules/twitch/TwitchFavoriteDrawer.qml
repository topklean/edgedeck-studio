import QtQuick
import QtQuick.Controls
import "../../design" as Design
import "../../design/Tokens.js" as Tokens

// The host supplies the chat bounds. Only a downward drag from its top edge opens the drawer.
Item {
    id: drawer
    required property var page
    property bool opened: false
    readonly property real edgeHeight: Math.min(36, height)
    readonly property int columns: Math.max(1, Math.floor(width / 78))
    property real distance: 0
    readonly property bool available: page.activePage && page.chatVisible && !page.chatKeyboardVisible
        && !page.favoritesOpen && !page.toolbarDetailsOpen && !(page.navigation && page.navigation.inOverview)
    visible: available
    enabled: available
    clip: true
    onAvailableChanged: if (!available) { opened = false; distance = 0 }
    Keys.onEscapePressed: event => { event.accepted = opened; opened = false }

    // Observe outside presses passively. The original tap or swipe still reaches its target.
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
    Item {
        width: parent.width; height: drawer.edgeHeight
        enabled: !drawer.opened
        DragHandler {
            id: pull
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
    Item {
        id: sheet
        objectName: "favoriteSheet"
        width: drawer.width
        height: drawer.height
        y: drawer.opened ? 0 : drawer.distance - height
        Behavior on y {
            enabled: !pull.active && drawer.available
            NumberAnimation { duration: 155; easing.type: Easing.OutCubic }
        }
        Rectangle {
            anchors.fill: parent
            radius: 0
            color: drawer.page.shade("#121c2c","panel")
            border.color: drawer.page.shade("#453477","border")
            MouseArea { anchors.fill: parent }
            GridView {
                id: grid
                enabled: drawer.opened
                visible: sheet.y > -sheet.height
                anchors.fill: parent; anchors.margins: 4
                clip: true; boundsBehavior: Flickable.StopAtBounds
                cellWidth: Math.max(1, width / drawer.columns)
                cellHeight: 76
                model: drawer.page.orderedChannels
                ScrollIndicator.vertical: ScrollIndicator {}
                delegate: Button {
                    id: tile
                    required property string modelData
                    width: grid.cellWidth; height: grid.cellHeight
                    enabled: drawer.page.canUpdateFavorites
                    padding: 3
                    readonly property bool live: drawer.page.profileLive(modelData)
                    readonly property bool current: modelData === drawer.page.selected
                    text: drawer.page.profileName(modelData)
                    Accessible.name: text + (live
                        ? ((drawer.page && typeof drawer.page.tr === "function") ? drawer.page.tr("twitch.drawer.liveSuffix", null, ", en direct") : ", en direct")
                        : drawer.page.profileOffline(modelData)
                            ? ((drawer.page && typeof drawer.page.tr === "function") ? drawer.page.tr("twitch.drawer.offlineSuffix", null, ", hors ligne") : ", hors ligne")
                            : "")
                    onClicked: {
                        drawer.opened = false
                        drawer.page.updateState("select",modelData)
                    }
                    background: Design.EdgeButtonFace {
                        appearance: drawer.page.theme
                        pressed: tile.down
                        selected: tile.current
                        normalColor: "transparent"
                        selectedColor: drawer.page.shade("#253248","surface")
                        pressedColor: drawer.page.shade("#334762","border")
                        strokeColor: drawer.page.shade("#63e6e2","accent")
                        strokeWidth: tile.visualFocus || tile.current ? 2 : 0
                        focused: tile.visualFocus
                    }
                    contentItem: Item {
                        ProfileAvatar {
                            id: portrait
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 3; width: 44; height: 44
                            page: drawer.page; channel: tile.modelData
                        }
                        Rectangle {
                            anchors.right: portrait.right; anchors.bottom: portrait.bottom
                            visible: tile.live; width: 12; height: 12; radius: 6
                            color: Tokens.liveColor; border.width: 2
                            border.color: drawer.page.shade("#121c2c","panel")
                        }
                        Text {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 3 }
                            text: tile.text; elide: Text.ElideRight; textFormat: Text.PlainText
                            horizontalAlignment: Text.AlignHCenter; font.pixelSize: 12
                            color: drawer.page.shade("#e2edf9","text")
                        }
                    }
                }
            }
            Text {
                anchors.centerIn: parent; visible: grid.count === 0
                text: (drawer.page && typeof drawer.page.tr === "function") ? drawer.page.tr("twitch.drawer.empty", null, "Aucun favori") : "Aucun favori"; color: drawer.page.shade("#e2edf9","text")
            }
        }
    }
}
