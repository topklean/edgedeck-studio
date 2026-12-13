import QtQuick
import "StudioPalette.js" as StudioPalette
import QtQuick.Controls
import QtQuick.Layouts

StudioSection {
    id: listPanel
    readonly property var editorColors: StudioPalette.forItem(listPanel)
    required property var win
    theme: listPanel.editorColors
    signal deletePageRequested()

    function createPage(monitoring) {
        const previous = win.store.currentPage
        if (monitoring) win.store.addMonitoringPreset()
        else win.store.addPage()
        if (win.store.currentPage === previous) return
        pageList.positionViewAtEnd()
        win.restoreSelectionFocus()
    }

    Layout.preferredWidth:210; Layout.fillHeight:true
    ColumnLayout {
        anchors.fill:parent; anchors.margins:9; spacing:6
        StudioHeading { theme: listPanel.editorColors; text:"PAGES" }
        ListView {
            id:pageList; Layout.fillWidth:true; Layout.fillHeight:true; Layout.minimumHeight:0; Layout.preferredHeight:160; clip:true; model:win.store.pages; spacing:4
            delegate: StudioNavButton {
                required property string pid; required property string name
                width:pageList.width; height:40; text:name; selected:pid===win.store.currentPage
                onClicked: {
                    win.store.choosePage(pid)
                    win.store.selectedWidget = ""
                    forceActiveFocus()
                }
                Keys.onPressed: event => {
                    if (activeFocus && selected && !win.store.selectedWidget)
                        win.deleteKey(event, "page", pid)
                }
            }
            ScrollBar.vertical: ScrollBar {}
        }
        StudioButton { Layout.fillWidth:true; objectName:"newPageButton"; text:"+ Nouvelle page"; onClicked:listPanel.createPage(false) }
        StudioFieldLabel { theme:listPanel.editorColors; text:"Nom de la page" }
        TextField { id:pageTitle; Layout.fillWidth:true; placeholderText:"Nom de la page"; text:win.pageName(); onEditingFinished:win.store.renamePage(text) }
        RowLayout {
            Layout.fillWidth:true
            StudioButton { text:"↑"; Layout.fillWidth:true; onClicked:win.store.movePage(-1) }
            StudioButton { text:"↓"; Layout.fillWidth:true; onClicked:win.store.movePage(1) }
            StudioButton { text:"Suppr."; enabled:win.store.pages.count>1; onClicked:listPanel.deletePageRequested()
                Keys.onPressed: event => win.deleteKey(event, "page", win.store.currentPage) }
        }
        StudioButton { Layout.fillWidth:true; objectName:"monitoringPageButton"; text:"+ Exemple Monitoring"; enabled:win.store.ready; onClicked:listPanel.createPage(true) }
        StudioSmallText { theme: listPanel.editorColors; text:"Ajoute une page de monitoring sans remplacer les autres." }
        StudioSmallText { theme: listPanel.editorColors; text:"Swipe horizontal sur l’EDGE. Dans le mixeur : horizontal = page, vertical = volume." }
    }
}
