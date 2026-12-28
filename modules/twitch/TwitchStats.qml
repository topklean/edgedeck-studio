import QtQuick
import QtQuick.Controls
import "../../design/Tokens.js" as Tokens

Popup {
    id: stats
    required property var page
    required property var video
    required property Item pane
    parent: pane
    property real preferredX: -1
    property real preferredY: -1
    // Qt reparents popup content to the window overlay. Positions stay in
    // pane coordinates, but dimensions are in window pixels.
    // The dashboard canvas and the widget have independent uniform scales.
    // Read each binding so a screen resize also updates the drag limits.
    function sceneScale(item) {
        let factor = 1
        for (let node = item; node; node = node.parent)
            factor *= node.scale
        return Math.max(0.01, factor)
    }
    readonly property real viewScale: sceneScale(pane)
    readonly property real sizeScale: Math.min(viewScale, Number(page.scale) || 1)
    readonly property real limitX: Math.max(0, pane.width - width / viewScale)
    readonly property real limitY: Math.max(0, pane.height - height / viewScale)
    x: preferredX < 0 ? limitX / 2 : Math.min(limitX, preferredX)
    y: preferredY < 0 ? limitY / 2 : Math.min(limitY, preferredY)
    width: Math.min(544, Math.max(0, pane.width * sizeScale - 12))
    height: Math.min(636, Math.max(0, pane.height * sizeScale * 0.80))
    function place(px, py) {
        preferredX = Math.max(0, Math.min(limitX, px))
        preferredY = Math.max(0, Math.min(limitY, py))
    }
    padding: 10
    focus: true
    modal: false
    closePolicy: Popup.CloseOnEscape
    readonly property color tone: page.shade("#070a10","bg")
    readonly property color ink: page.shade("#e2edf9","text")
    readonly property color accent: page.shade("#63e6e2","accent")
    readonly property bool allowed: page.activePage && !(page.navigation && page.navigation.inOverview)
        && !page.chatKeyboardVisible && page.twitchToolbarEnabled
    onAllowedChanged: if (!allowed) close()
    background: Rectangle {
        color: Qt.rgba(stats.tone.r,stats.tone.g,stats.tone.b,0.78)
        radius: Tokens.menuRadius
        border.color: stats.page.shade("#40516a","border")
    }
    property int frames: 0
    property double sampleStart: 0
    property var rows: []
    readonly property double sourceStamp: page.sourceStarted
    readonly property string activeLocale: page && page.i18n ? page.i18n.effectiveLocale : ""
    onActiveLocaleChanged: if (visible) reset()
    function reset() {
        frames = 0
        sampleStart = Date.now()
        rows = page.playbackController.statistics(pane, pane.Window.window, sampleStart, -1, page.i18n)
    }
    onSourceStampChanged: if (visible) reset()
    onAboutToShow: { reset(); list.positionViewAtBeginning() }
    onClosed: rows = []
    Connections {
        target: stats.visible && stats.sourceStamp ? stats.video.videoSink : null
        function onVideoFrameChanged() { stats.frames++ }
    }
    Timer {
        interval: 1000; repeat: true; running: stats.visible
        onTriggered: {
            const now = Date.now()
            const elapsed = now - stats.sampleStart
            stats.rows = stats.page.playbackController.statistics(stats.pane, stats.pane.Window.window, now, elapsed > 0 ? stats.frames*1000/elapsed : -1, stats.page.i18n)
            stats.frames = 0
            stats.sampleStart = now
        }
    }
    contentItem: Item {
        clip: true
        MouseArea {
            id: titleDrag
            anchors { left: parent.left; right: dismiss.left; top: parent.top }
            height: dismiss.height + header.height
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property point grabOffset
            onPressed: mouse => {
                const p = mapToItem(stats.pane,mouse.x,mouse.y)
                grabOffset = Qt.point(p.x - stats.x,p.y - stats.y)
            }
            onPositionChanged: mouse => {
                if (!pressed) return
                const p = mapToItem(stats.pane,mouse.x,mouse.y)
                stats.place(p.x - grabOffset.x, p.y - grabOffset.y)
            }
        }
        Text {
            anchors.left: parent.left; anchors.right: dismiss.left
            anchors.verticalCenter: dismiss.verticalCenter
            text: (stats.page && typeof stats.page.tr === "function") ? stats.page.tr("twitch.stats.title", null, "⠿  Statistiques vidéo") : "⠿  Statistiques vidéo"; font.bold: true; font.pixelSize: 23
            color: stats.ink; elide: Text.ElideRight
        }
        DeckButton {
            id: dismiss; page: stats.page
            anchors.right: parent.right; height: 44; font.pixelSize: 18
            text: (stats.page && typeof stats.page.tr === "function") ? stats.page.tr("twitch.stats.close", null, "Fermer") : "Fermer"; onClicked: stats.close()
        }
        Row {
            id: header; anchors.top: dismiss.bottom; width: parent.width; height: 30
            Repeater {
                model: [
                    (stats.page && typeof stats.page.tr === "function") ? stats.page.tr("twitch.stats.colName", null, "Nom") : "Nom",
                    (stats.page && typeof stats.page.tr === "function") ? stats.page.tr("twitch.stats.colValue", null, "Valeur") : "Valeur"
                ]
                Text {
                    required property string modelData
                    required property int index
                    width: header.width * (index ? 0.44 : 0.56)
                    text: modelData; color: stats.accent; font.bold: true; font.pixelSize: 19
                }
            }
        }
        ListView {
            id: list
            anchors { top: header.bottom; bottom: parent.bottom; left: parent.left; right: parent.right }
            clip: true; boundsBehavior: Flickable.StopAtBounds
            // Horizontal starts move the panel. Vertical starts scroll the list.
            DragHandler {
                id: bodyDrag
                target: null
                yAxis.enabled: false
                property point origin
                onActiveChanged: if (active) origin = Qt.point(stats.x, stats.y)
                onCentroidChanged: if (active) {
                    const p = centroid.scenePosition
                    const start = centroid.scenePressPosition
                    stats.place(origin.x + (p.x-start.x)/stats.viewScale,
                                origin.y + (p.y-start.y)/stats.viewScale)
                }
            }
            model: stats.rows.length
            ScrollIndicator.vertical: ScrollIndicator {}
            delegate: Rectangle {
                id: line
                required property int index
                readonly property var pair: stats.rows[index] || ["",""]
                width: list.width; height: Math.max(23, Math.max(keyText.implicitHeight,valueText.implicitHeight)+6)
                color: index % 2 ? Qt.rgba(stats.ink.r, stats.ink.g, stats.ink.b, 0.065) : "transparent"
                Text {
                    id: keyText; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width*0.56-6; text: line.pair[0]
                    wrapMode: Text.Wrap; textFormat: Text.PlainText
                    color: stats.ink; font.pixelSize: 18
                }
                Text {
                    id: valueText; anchors.verticalCenter: parent.verticalCenter
                    x: parent.width*0.56; width: parent.width*0.44-6
                    text: line.pair[1]; textFormat: Text.PlainText; wrapMode: Text.Wrap
                    color: stats.ink; font.pixelSize: 18; font.bold: true
                }
            }
            footer: Text {
                width: list.width; wrapMode: Text.Wrap; color: stats.ink; font.pixelSize: 17
                text: (stats.page && typeof stats.page.tr === "function") ? stats.page.tr("twitch.stats.footer", null, "n/d = donnée non disponible. Dimensions de rendu et de fenêtre en pixels logiques. FPS mesurées à l’entrée vidéo Qt.") : "n/d = donnée non disponible. Dimensions de rendu et de fenêtre en pixels logiques. FPS mesurées à l’entrée vidéo Qt."
            }
        }
    }
}
