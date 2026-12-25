import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Templates as T
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens

Rectangle {
    id: studioHeader
    required property var win
    required property var colors
    readonly property alias currentIndex: studioTabs.currentIndex
    property var contributions: []
    readonly property string currentId: studioTabs.currentItem ? studioTabs.currentItem.tabId : "pages"
    signal pagesClicked()

    component StudioTab: T.TabButton {
        id: tab
        required property string tabId
        objectName: "studioTab_" + tabId
        required property var header
        readonly property var win: header.win
        readonly property var colors: header.colors
        hoverEnabled: true
        font.pixelSize: Math.min(Math.round(Tokens.studioHeadingFont * win.uiScale), Math.max(11, Math.floor((tab.width - 16) / (tab.text.length * 0.56))))
        font.bold: checked
        // Do not let the platform style inset the visible tab background.
        topInset: 0
        bottomInset: 0
        leftInset: 0
        rightInset: 0
        padding: 0
        leftPadding: 8
        rightPadding: 8
        topPadding: 0
        bottomPadding: Math.max(1, Math.round(3 * win.uiScale))
        contentItem: Text {
            textFormat: Text.PlainText
            text: tab.text
            font: tab.font
            color: tab.checked ? colors.accentText : tab.hovered ? colors.text : colors.muted
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        background: Rectangle {
            // Explicit geometry: no style-dependent background size or inset.
            anchors.fill: tab
            color: tab.checked ? colors.selected : tab.hovered ? colors.hover : "transparent"
            topLeftRadius: Math.max(Tokens.studioTabMinRadius, Math.round(Tokens.studioTabRadius * win.uiScale))
            topRightRadius: topLeftRadius
            bottomLeftRadius: 0
            bottomRightRadius: 0
            antialiasing: true
            border.width: tab.visualFocus ? 2 : 0
            border.color: tab.visualFocus ? colors.focus : colors.border
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: Math.max(1, Math.round(3 * win.uiScale))
                color: colors.accent
                visible: tab.checked
            }
        }
    }
    anchors { top: parent.top; left: parent.left; right: parent.right }
    height: Math.max(Math.round(40 * win.uiScale), headerActions.implicitHeight + 4) + 2
    color: colors.panel
    Rectangle {
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
        height: 1
        color: colors.border
    }
    Row {
        id: studioBrand
        anchors { left:parent.left; verticalCenter:parent.verticalCenter; leftMargin:14 }
        visible:studioHeader.width >= 1250 && win.uiScale <= 1.5
        spacing:8
        Rectangle {
            width:26; height:26; radius:6; color:colors.accent
            Rectangle { anchors.centerIn:parent; width:15; height:13; radius:2; color:"transparent"; border.color:colors.bg; border.width:2 }
            Rectangle { x:10; y:8; width:2; height:10; color:colors.bg }
        }
        Text { text:"EdgeDeck Studio"; color:colors.text; font.bold:true; font.pixelSize:15; anchors.verticalCenter:parent.verticalCenter }
    }
    // Fixed client-area gap, independent of the content zoom.
    T.TabBar {
        id: studioTabs
        anchors { top: parent.top; bottom: parent.bottom; left: studioBrand.visible ? studioBrand.right : parent.left; topMargin: 2; bottomMargin: 1; leftMargin: 4 }
        width: Math.max(0, Math.min(Math.round(680 * win.uiScale + extraSpace), headerActions.x - x - 12))
        position: T.TabBar.Header
        currentIndex: 0
        padding: 0
        contentHeight: availableHeight
        topInset: 0
        bottomInset: 0
        leftInset: 0
        rightInset: 0
        spacing: 4
        readonly property int extraWidth: Math.round(160 * win.uiScale)
        readonly property real extraSpace: studioHeader.contributions.length * (extraWidth + spacing)
        readonly property real tabSpace: Math.max(0, width - 3 * spacing - Math.min(extraSpace, width * 0.25))
        background: Rectangle { color: "transparent" }
        // Supply the view ourselves rather than inherit a platform style.
        contentItem: ListView {
            anchors.fill: studioTabs
            model: studioTabs.contentModel
            currentIndex: studioTabs.currentIndex
            spacing: studioTabs.spacing
            orientation: ListView.Horizontal
            interactive: contentWidth > width
            clip: true
            boundsBehavior: Flickable.StopAtBounds
        }
        StudioTab {
            header: studioHeader
            tabId: "pages"
            text: "Pages et widgets"
            onClicked: studioHeader.pagesClicked()
            width: Math.floor(studioTabs.tabSpace * 0.32)
            height: studioTabs.height
        }
        StudioTab {
            header: studioHeader
            tabId: "global"
            text: "Réglages globaux"
            width: Math.floor(studioTabs.tabSpace * 0.32)
            height: studioTabs.height
        }
        StudioTab {
            header: studioHeader
            tabId: "drawer"
            text: "Tiroir"
            width: Math.floor(studioTabs.tabSpace * 0.16)
            height: studioTabs.height
        }
        StudioTab {
            header: studioHeader
            tabId: "accounts"
            text: "Comptes"
            width: Math.max(0, studioTabs.tabSpace - 2 * Math.floor(studioTabs.tabSpace * 0.32) - Math.floor(studioTabs.tabSpace * 0.16))
            height: studioTabs.height
        }
        Repeater {
            model: studioHeader.contributions
            delegate: StudioTab {
                required property var modelData
                header: studioHeader
                tabId: modelData.id
                text: modelData.title
                width: studioTabs.extraWidth
                height: studioTabs.height
            }
        }
    }
    RowLayout {
        id: headerActions
        anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 10 }
        width: implicitWidth
        height: implicitHeight
        spacing: 8
        Button {
            id: hideTrayBtn
            objectName: "hideToTrayButton"
            width: 30
            height: 30
            implicitWidth: 30
            implicitHeight: 30
            padding: 0
            hoverEnabled: true
            Accessible.name: "Masquer dans le tray"
            onClicked: win.hideRequested()
            background: StudioControlBackground {
                owner: hideTrayBtn
                ink: studioHeader.colors
                flat: true
            }
            contentItem: Item {
                Image {
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    source: Qt.resolvedUrl("icons/actions/minimize-tray.svg")
                    sourceSize: Qt.size(32, 32)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        colorization: 1
                        colorizationColor: (hideTrayBtn.hovered || hideTrayBtn.down)
                            ? studioHeader.colors.accent
                            : studioHeader.colors.text
                        autoPaddingEnabled: false
                    }
                }
            }
            ToolTip {
                id: hideTrayTip
                visible: hideTrayBtn.hovered
                delay: 300
                text: "Masquer dans le tray"
                background: Rectangle {
                    color: studioHeader.colors.panel
                    border.width: 1
                    border.color: studioHeader.colors.border
                    radius: 5
                }
                contentItem: Text {
                    text: hideTrayTip.text
                    color: studioHeader.colors.text
                    font.pixelSize: 11
                    textFormat: Text.PlainText
                }
            }
        }
    }
}
