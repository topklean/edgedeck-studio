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
    color:demo.editorColors.panel; radius:8; border.color:demo.editorColors.border
    ColumnLayout {
        anchors.fill:parent; anchors.margins:12; spacing:12
        Text { text:"APERÇU DU COMPORTEMENT"; color:demo.editorColors.muted; font.pixelSize:11; font.bold:true }
        Rectangle {
            Layout.fillWidth:true; Layout.preferredHeight:170; radius:6
            color:demo.category==="studio"?demo.editorColors.bg:demo.theme.bg
            clip:true
            Row {
                id: pagesSample
                visible:demo.category!=="studio"; anchors.centerIn:parent; spacing:5
                Repeater {
                    model:["Page 1","Page 2","Page 3"]
                    Rectangle {
                        required property int index
                        required property string modelData
                        width:Math.max(1,(pagesSample.parent.width-26)/3); height:demo.category==="overview"?92:72
                        radius:5; color:demo.theme.panel
                        border.color:index===1?demo.theme.accent:demo.theme.border
                        Text { anchors.horizontalCenter:parent.horizontalCenter; y:8; text:modelData; color:demo.theme.text; font.pixelSize:11 }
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
            text:demo.category==="navigation" ? (demo.settings.wrapPages?"Navigation circulaire":"Arrêt aux extrémités") + " · seuil " + demo.settings.swipeThreshold + " %" : demo.category==="overview" ? (demo.settings.overviewGesture?"Geste à trois doigts actif":"Geste à trois doigts désactivé") : "Zoom de l’éditeur : " + demo.zoom + " %"
        }
        Text {
            Layout.fillWidth:true; wrapMode:Text.WordWrap; color:demo.editorColors.muted; font.pixelSize:12
            text:demo.category==="navigation"?"Illustration de la bande supérieure et des indicateurs de pages. Aucun changement de page réel.":demo.category==="overview"?"Illustration de la vue d’ensemble et du bouton d’accès. Les gestes réels restent ceux du dashboard.":"Le zoom s’applique uniquement à Studio, pas aux dimensions du dashboard."
        }
        Item { Layout.fillHeight:true }
    }
}
