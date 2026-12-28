import QtQuick
import QtQuick.Layouts
import "StudioPalette.js" as StudioPalette

// Passive examples for navigation/overview/editor zoom, not a second dashboard.
Rectangle {
    id: demo
    readonly property var editorColors: StudioPalette.forItem(demo)
    required property var theme
    required property var settings
    required property string category
    required property int zoom
    property var i18n: null
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    function tr(key, params, fallbackText) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    color:demo.editorColors.panel; radius:8; border.color:demo.editorColors.border
    ColumnLayout {
        anchors.fill:parent; anchors.margins:12; spacing:12
        Text { text:demo.tr("studio.behaviorPreview.heading", null, "APERÇU DU COMPORTEMENT"); color:demo.editorColors.muted; font.pixelSize:11; font.bold:true }
        Rectangle {
            Layout.fillWidth:true; Layout.preferredHeight:170; radius:6
            color:demo.category==="studio"?demo.editorColors.bg:demo.theme.bg
            clip:true
            Row {
                id: pagesSample
                visible:demo.category!=="studio"; anchors.centerIn:parent; spacing:5
                Repeater {
                    model:[1, 2, 3]
                    Rectangle {
                        required property int index
                        required property int modelData
                        width:Math.max(1,(pagesSample.parent.width-26)/3); height:demo.category==="overview"?92:72
                        radius:5; color:demo.theme.panel
                        border.color:index===1?demo.theme.accent:demo.theme.border
                        Text { anchors.horizontalCenter:parent.horizontalCenter; y:8; text:demo.tr("studio.behaviorPreview.pageSample", { n: modelData }, "Page " + modelData); color:demo.theme.text; font.pixelSize:11 }
                        Row {
                            anchors.centerIn:parent; anchors.verticalCenterOffset:8; spacing:3
                            Repeater { model:3; Rectangle { width:Math.max(1,(pagesSample.parent.width-80)/12); height:22; radius:3; color:demo.theme.surface } }
                        }
                    }
                }
            }
            Rectangle {
                visible:demo.category==="navigation"; anchors.top:parent.top; anchors.left:parent.left; anchors.right:parent.right
                height:Math.max(demo.settings.overlayWidget!=="off"?18:0,demo.settings.gestureStripHeight)/2; color:demo.theme.accent; opacity:.5
            }
            Row {
                visible:demo.category==="navigation" && demo.settings.showPageIndicator
                anchors.bottom:parent.bottom; anchors.horizontalCenter:parent.horizontalCenter; anchors.bottomMargin:12; spacing:5
                Repeater { model:3; Rectangle { required property int index; width:6; height:6; radius:3; color:index===1?demo.theme.accent:demo.theme.muted } }
            }
            Text {
                visible:demo.category==="overview" && demo.settings.showOverviewButton
                anchors.right:parent.right; anchors.top:parent.top; anchors.margins:10
                text:"▦"; color:demo.theme.accent; font.pixelSize:19
            }
            Column {
                visible:demo.category==="studio"; anchors.centerIn:parent; spacing:9
                Text { text:"Studio · "+demo.zoom+" %"; color:demo.editorColors.text; font.pixelSize:Math.round(15*demo.zoom/100); font.bold:true }
                Rectangle { width:Math.min(demo.width-30,110*demo.zoom/100); height:Math.round(26*demo.zoom/100); radius:5; color:demo.editorColors.surface; border.color:demo.editorColors.border }
            }
        }
        Text {
            Layout.fillWidth:true; wrapMode:Text.WordWrap; color:demo.editorColors.text; font.pixelSize:14
            text:demo.category==="navigation"
                ? demo.tr("studio.behaviorPreview.navSummary", {
                      mode: demo.settings.wrapPages
                          ? demo.tr("studio.behaviorPreview.wrapOn", null, "Navigation circulaire")
                          : demo.tr("studio.behaviorPreview.wrapOff", null, "Arrêt aux extrémités"),
                      threshold: demo.settings.swipeThreshold
                  }, (demo.settings.wrapPages?"Navigation circulaire":"Arrêt aux extrémités") + " · seuil " + demo.settings.swipeThreshold + " %")
                : demo.category==="overview"
                  ? (demo.settings.overviewGesture
                      ? demo.tr("studio.behaviorPreview.overviewOn", null, "Geste à trois doigts actif")
                      : demo.tr("studio.behaviorPreview.overviewOff", null, "Geste à trois doigts désactivé"))
                  : demo.tr("studio.behaviorPreview.studioZoom", { zoom: demo.zoom }, "Zoom de l’éditeur : " + demo.zoom + " %")
        }
        Text {
            Layout.fillWidth:true; wrapMode:Text.WordWrap; color:demo.editorColors.muted; font.pixelSize:12
            text:demo.category==="navigation"
                ? demo.tr("studio.behaviorPreview.navNote", null, "Illustration de la bande supérieure et des indicateurs de pages. Aucun changement de page réel.")
                : demo.category==="overview"
                  ? demo.tr("studio.behaviorPreview.overviewNote", null, "Illustration de la vue d’ensemble et du bouton d’accès. Les gestes réels restent ceux du dashboard.")
                  : demo.tr("studio.behaviorPreview.studioNote", null, "Le zoom s’applique uniquement à Studio, pas aux dimensions du dashboard.")
        }
        Item { Layout.fillHeight:true }
    }
}
