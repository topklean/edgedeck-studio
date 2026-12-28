import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtMultimedia
import "../../core"
import "../../core/VideoPan.js" as Pan
import "../../design/Tokens.js" as Tokens

Rectangle {
    id: playerPane
    required property var page
    property alias output: video
    property alias panGesture: videoPan
    property alias pinchHandler: videoPinch
    anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
    // Resize the existing VideoOutput, without replacing the player or source.
    width: page.videoPaneWidth
    radius: 0
    color: page.shade("#070a10","black"); clip: true
    // Expand the output to the full cover rectangle, then clip at the pane.
    // sourceRect uses display aspect (including pixel aspect correction).
    readonly property bool videoReady: page.wantPlayback && page.videoStatus.length === 0
        && Pan.validGeometry(width, height, video.sourceRect.width, video.sourceRect.height)
    property bool pinchSession: false
    onVideoReadyChanged: if (!videoReady) page.resetVideoPan()
    readonly property var panGeometry: Pan.geometry(width, height, video.sourceRect.width, video.sourceRect.height,
        page.zoomed && videoReady, videoReady ? page.pinchFactor : 0)
    VideoOutput {
        id: video
        width: playerPane.panGeometry.width
        height: playerPane.panGeometry.height
        x: (playerPane.width - width) / 2 + Pan.clamp(videoPan.offsetX, playerPane.panGeometry.xLimit)
        y: (playerPane.height - height) / 2 + Pan.clamp(videoPan.offsetY, playerPane.panGeometry.yLimit)
        fillMode: page.zoomed ? VideoOutput.PreserveAspectCrop : VideoOutput.PreserveAspectFit
    }
    Text {
        anchors.centerIn: parent; width: Math.max(0, parent.width - 32)
        visible: page.videoStatus.length > 0
        text: page.videoStatus; color: page.shade("#e2edf9","text"); font.pixelSize: 14
        horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; textFormat: Text.PlainText
    }
    SwipeSurface { navigation: page.navigation; enabled: !videoPan.enabled && page.navigation !== null }
    VideoPanGesture {
        id: videoPan
        navigation: page.navigation
        xLimit: playerPane.videoReady ? playerPane.panGeometry.xLimit : 0
        yLimit: playerPane.videoReady ? playerPane.panGeometry.yLimit : 0
        // The same stable surface handles swipe even at full image, so
        // a pinch can cancel a pending one-finger action without handoff.
        enabled: page.activePage
        pinching: videoPinch.active
        onTapped: page.videoTapped()
    }
    PinchHandler {
        id: videoPinch
        enabled: page.activePage && playerPane.videoReady
        target: null
        acceptedDevices: PointerDevice.TouchScreen
        minimumPointCount: 2
        maximumPointCount: 2
        rotationAxis.enabled: false
        xAxis.enabled: false
        yAxis.enabled: false
        // Take over the one-finger MouseArea, but never steal back from
        // the global three-finger handler. Allow Overview to take over.
        grabPermissions: PointerHandler.CanTakeOverFromItems
            | PointerHandler.ApprovesTakeOverByHandlersOfDifferentType
            | PointerHandler.ApprovesCancellation
        onActiveChanged: {
            playerPane.pinchSession = active
            if (active) {
                videoPan.finishGesture(true)
                persistentScale = 1
            }
        }
        onScaleChanged: delta => {
            if (active) page.applyPinch(delta, centroid.position)
        }
    }
    DeckIconButton {
        id: gear
        page: playerPane.page
        anchors { right: parent.right; bottom: parent.bottom; margins: 10 }
        width: Math.max(44, Tokens.iconButtonSize); height: width
        text: (page && typeof page.tr === "function") ? page.tr("twitch.stats.button", null, "Statistiques vidéo") : "Statistiques vidéo"; glyph: "stats"; selectedMode: true
        visible: stats.allowed && page.toolbarShown && !page.toolbarDetailsOpen && !page.favoritesOpen && !stats.visible
        onClicked: stats.open()
    }
    TwitchStats { id: stats; page: playerPane.page; video: playerPane.output; pane: playerPane }
}
