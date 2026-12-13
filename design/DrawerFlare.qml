import QtQuick
import "Tokens.js" as Tokens

// Decorative only: top shoulders turn outward and meet the screen edge.
Canvas {
    id: face
    required property var theme
    property real flare: 14
    property bool showBorder: true
    onShowBorderChanged: requestPaint()
    enabled: false
    onThemeChanged: requestPaint()
    onFlareChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    onAvailableChanged: if (available) requestPaint()
    onPaint: {
        let c = getContext("2d")
        c.clearRect(0,0,width,height)
        if (width <= 0 || height <= 0) return
        const r = Math.min(flare, width/4, height/4)
        function contour(inset) {
            const l = r+inset, right = width-r-inset, b = height-inset
            const corner = Math.max(0, Math.min(Tokens.drawerRadius-inset,(right-l)/2,(b-r)/2))
            c.beginPath()
            c.moveTo(inset,0)
            c.quadraticCurveTo(l,0,l,r)
            c.lineTo(l,b-corner)
            c.quadraticCurveTo(l,b,l+corner,b)
            c.lineTo(right-corner,b)
            c.quadraticCurveTo(right,b,right,b-corner)
            c.lineTo(right,r)
            c.quadraticCurveTo(right,0,width-inset,0)
        }
        contour(0)
        c.fillStyle = theme.panel; c.fill()
        if (!showBorder) return
        c.lineWidth = Tokens.drawerRim; c.strokeStyle = Qt.darker(theme.border,1.4); c.stroke()
        contour(Tokens.drawerRim)
        c.lineWidth = Tokens.borderWidth; c.strokeStyle = Qt.lighter(theme.border,1.26); c.stroke()
    }
}
