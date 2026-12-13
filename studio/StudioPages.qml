import QtQuick
import "StudioPalette.js" as StudioPalette
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: editorPage
    readonly property var editorColors: StudioPalette.forItem(editorPage)
    required property var win
    required property real viewportHeight
    signal deletePageRequested()
    signal resetRequested()
    spacing:10
    RowLayout {
        Layout.fillWidth:true
        Text { text:"Pages et widgets"; font.pixelSize:24; font.bold:true; color:editorPage.editorColors.text }
        Item { Layout.fillWidth:true }
        Text { text:"Édition en direct"; color:editorPage.editorColors.muted; font.pixelSize:13 }
        StudioButton { text:"Gérer les favoris Twitch"; onClicked:win.openFavoriteManager() }
        StudioButton { text:"Enregistrer"; onClicked:win.store.save() }
    }
    SplitView {
        Layout.fillWidth:true; Layout.fillHeight:true
        orientation:Qt.Horizontal
        handle: Rectangle { implicitWidth:6; color:SplitHandle.pressed || SplitHandle.hovered ? editorPage.editorColors.accent : editorPage.editorColors.bg }
        StudioPageList {
            win: editorPage.win; onDeletePageRequested: editorPage.deletePageRequested()
            SplitView.preferredWidth:200; SplitView.minimumWidth:180; SplitView.maximumWidth:300
        }
        StudioCanvasCatalog {
            win: editorPage.win; viewportHeight: editorPage.viewportHeight
            SplitView.fillWidth:true; SplitView.minimumWidth:400
        }
        StudioWidgetProperties {
            win: editorPage.win
            SplitView.preferredWidth:320; SplitView.minimumWidth:280; SplitView.maximumWidth:450
        }
    }
    RowLayout {
        Layout.fillWidth:true; visible:!win.store.ready
        Item { Layout.fillWidth:true }
        StudioButton { visible:!win.store.ready; text:"Réinitialiser la configuration"; onClicked:editorPage.resetRequested() }
    }
}
