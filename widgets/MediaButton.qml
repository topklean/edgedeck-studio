import QtQuick
import "../core/Swipe.js" as SwipeLogic
import "../design/Tokens.js" as Tokens
import "../design" as Design

Rectangle {
    id: control
    required property var media
    required property var theme
    property var i18n: null
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    function tr(key, fallbackText) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, null, fallbackText)
        return fallbackText
    }
    property string action: "toggle"
    property var navigation: null
    property bool preview: false
    property bool frameless: false
    property bool artworkEnabled: action === "toggle"
    readonly property bool available: media ? media.can(action) : false
    readonly property bool playing: !!(media && media.player && media.player.isPlaying)
    readonly property bool hasPicture: artwork.status === Image.Ready || appIcon.status === Image.Ready
    color: gesture.pressed && gesture.axis === 0 ? theme.surface : (control.hasPicture || control.frameless ? theme.panel : Tokens.buttonFill(theme, theme.panel, theme.surface))
    border.color: available ? theme.accent : theme.border
    border.width: frameless ? 0 : 1
    radius: control.hasPicture || control.frameless ? Tokens.buttonRadius : Tokens.buttonRadiusFor(theme, Tokens.buttonRadius, width, height)
    clip: true
    Design.EdgeRoundedClip {
        anchors.fill: parent
        anchors.margins: control.frameless ? 0 : 3
        radius: Math.max(0, control.radius - (control.frameless ? 0 : 3))
        Image {
            id: artwork
            anchors.fill: parent
            source: control.artworkEnabled && control.media ? control.media.artwork : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
            sourceSize: Qt.size(512,512)
            visible: status === Image.Ready
        }
        Image {
            id: appIcon
            anchors.centerIn: parent
            width: Math.min(parent.width,parent.height)*0.75
            height: width
            source: control.artworkEnabled && artwork.status !== Image.Ready && control.media ? control.media.appIcon : ""
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            smooth: true
            visible: artwork.status !== Image.Ready && status === Image.Ready
        }
    }
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width,parent.height)*0.58
        height: width
        radius: width/2
        visible: control.hasPicture
        color: "#a6000000"
    }
    Canvas {
        id: glyph
        anchors.centerIn: parent
        width: Tokens.iconSizeFor(control.theme, Math.max(12, Math.min(parent.width,parent.height)*(control.hasPicture?0.34:0.52)), Math.min(parent.width,parent.height)*(control.hasPicture?0.58:1))
        height: width
        readonly property color ink: control.hasPicture ? "white" : control.available ? Tokens.iconInk(control.theme, control.theme.accent) : control.theme.muted
        readonly property string symbol: control.action === "toggle" ? (control.playing ? "pause" : "play") : control.action
        onInkChanged: requestPaint()
        onSymbolChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            let c = getContext("2d")
            c.clearRect(0,0,width,height)
            c.save(); c.scale(width/24,height/24); c.fillStyle = ink
            function triangle(a,b) { c.beginPath();c.moveTo(a,3);c.lineTo(b,12);c.lineTo(a,21);c.closePath();c.fill() }
            if (symbol === "pause") {c.fillRect(5,3,5,18);c.fillRect(14,3,5,18)}
            else if (symbol === "previous") {triangle(19,5);c.fillRect(3,3,3,18)}
            else if (symbol === "next") {triangle(5,19);c.fillRect(18,3,3,18)}
            else {triangle(6,21)}
            c.restore()
        }
    }
    Accessible.role: Accessible.Button
    Accessible.name: action === "next" ? tr("widget.media.next", "Suivant")
        : action === "previous" ? tr("widget.media.previous", "Précédent")
        : playing ? tr("widget.media.pause", "Pause")
        : tr("widget.media.play", "Lecture")
    Accessible.onPressAction: if (!preview && media && media.player) media.act(action, media.player.dbusName)
    MouseArea {
        id: gesture
        anchors.fill: parent
        enabled: !control.preview
        acceptedButtons: Qt.LeftButton
        preventStealing: false
        scrollGestureEnabled: false
        cursorShape: control.available ? Qt.PointingHandCursor : Qt.ArrowCursor
        property point origin
        property int axis: 0
        property bool ownsSwipe: false
        property string pressedPlayer: ""
        function mapped(mouse) { return mapToItem(control.navigation || gesture,mouse.x,mouse.y) }
        function update(mouse) {
            const p = mapped(mouse)
            const old = axis
            axis = SwipeLogic.lockedAxis(axis,p.x-origin.x,p.y-origin.y)
            if (old === 0 && axis === 1 && control.navigation) ownsSwipe = control.navigation.beginSwipe(origin)
            if (ownsSwipe && control.navigation) control.navigation.moveSwipe(p)
        }
        onPressed: mouse => {
            origin = mapped(mouse); axis = 0; ownsSwipe = false
            pressedPlayer = control.media && control.media.player ? control.media.player.dbusName : ""
        }
        onPositionChanged: mouse => { if (pressed) update(mouse) }
        onReleased: mouse => {
            update(mouse)
            const swipe = ownsSwipe
            const tap = axis === 0 && mouse.x >= 0 && mouse.x <= width && mouse.y >= 0 && mouse.y <= height
            ownsSwipe = false; axis = 0
            if (swipe && control.navigation) control.navigation.endSwipe()
            else if (tap && pressedPlayer && control.media) control.media.act(control.action,pressedPlayer)
        }
        onCanceled: {
            const swipe = ownsSwipe
            ownsSwipe = false; axis = 0
            if (swipe && control.navigation) control.navigation.cancelSwipe()
        }
        Component.onDestruction: if (ownsSwipe && control.navigation) control.navigation.cancelSwipe()
    }
}
