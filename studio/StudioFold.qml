import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "StudioPalette.js" as StudioPalette

ColumnLayout {
    id: section
    readonly property var editorColors: StudioPalette.forItem(section)
    property string title: ""
    property bool expanded: true
    default property alias fields: body.data
    property var foldController: null
    property var foldI18n: null
    function _findFoldController(item) {
        for (let p = item ? item.parent : null; p; p = p.parent)
            if (p.inspectorFoldController) return p.inspectorFoldController
        return null
    }
    function _findI18n(item) {
        for (let p = item; p; p = p.parent) {
            if (p.i18n && typeof p.i18n.t === "function") return p.i18n
            if (p.win && p.win.i18n && typeof p.win.i18n.t === "function") return p.win.i18n
        }
        return null
    }
    function _foldTr(key, fallbackText) {
        const svc = foldI18n
        if (svc && typeof svc.t === "function") return svc.t(key, null, fallbackText)
        return fallbackText
    }
    Component.onCompleted: { foldController = _findFoldController(section); foldI18n = _findI18n(section) }
    onParentChanged: { foldController = _findFoldController(section); foldI18n = _findI18n(section) }
    Connections {
        target: section.foldController
        enabled: !!section.foldController
        function onExpandAllRequested() { if (section.visible) section.expanded = true }
        function onCollapseAllRequested() { if (section.visible) section.expanded = false }
        function onSectionOpened(source) {
            if (section.visible && source !== section) section.expanded = false
        }
        function onSingleOpenEnforced(token) {
            if (section.visible && section.expanded) {
                if (!token.kept) token.kept = true
                else section.expanded = false
            }
        }
    }
    Layout.fillWidth: true
    Layout.topMargin: 2
    spacing: 0

    Rectangle {
        id: foldCard
        Layout.fillWidth: true
        implicitHeight: foldCardCol.implicitHeight
        radius: 10
        color: section.editorColors.bg
        border.width: 1
        border.color: section.expanded ? section.editorColors.border : section.editorColors.border

        ColumnLayout {
            id: foldCardCol
            anchors { left: parent.left; right: parent.right; top: parent.top }
            spacing: 0

            Button {
                id: disclosure
                objectName: "foldHeaderButton"
                Layout.fillWidth: true
                implicitHeight: 36
                leftPadding: 14
                rightPadding: 10
                topPadding: 0
                bottomPadding: 0
                hoverEnabled: true
                text: section.title
                Accessible.name: section.title + (section.expanded
                    ? section._foldTr("studio.fold.collapseSuffix", " — replier")
                    : section._foldTr("studio.fold.expandSuffix", " — déplier"))
                onClicked: {
                    const opening = !section.expanded
                    section.expanded = opening
                    if (opening && section.foldController)
                        section.foldController.notifyOpened(section)
                }

                contentItem: RowLayout {
                    spacing: 6
                    Text {
                        Layout.fillWidth: true
                        text: section.title
                        font.pixelSize: 12
                        font.bold: true
                        font.letterSpacing: 0.45
                        font.capitalization: Font.AllUppercase
                        color: !disclosure.enabled ? section.editorColors.disabled
                            : section.expanded ? section.editorColors.accentText
                            : section.editorColors.text
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    Text {
                        objectName: "foldChevron"
                        text: "›"
                        color: section.expanded ? section.editorColors.accentText : section.editorColors.muted
                        font.pixelSize: 16
                        font.bold: true
                        Layout.preferredWidth: 14
                        Layout.preferredHeight: 14
                        Layout.alignment: Qt.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        rotation: section.expanded ? 90 : 0
                        Behavior on rotation { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                    }
                }

                background: Rectangle {
                    radius: 9
                    color: StudioPalette.controlFill(section.editorColors, disclosure.enabled, disclosure.down, section.expanded, disclosure.hovered, false)
                    border.width: disclosure.enabled && disclosure.visualFocus ? 2 : 0
                    border.color: disclosure.enabled && disclosure.visualFocus ? section.editorColors.focus : section.editorColors.border
                    Behavior on color { ColorAnimation { duration: 110 } }

                    Rectangle {
                        id: foldAccentBar
                        objectName: "foldAccentBar"
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 5 }
                        width: 3
                        height: Math.max(8, parent.height - 14)
                        radius: 1.5
                        color: section.editorColors.accent
                        opacity: section.expanded ? 1.0 : 0.0
                        visible: opacity > 0.01
                        Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    }
                }
            }

            Rectangle {
                visible: section.expanded
                Layout.fillWidth: true
                height: 1
                color: section.editorColors.border
                opacity: 0.55
            }

            RowLayout {
                id: bodyRow
                Layout.fillWidth: true
                Layout.leftMargin: 8
                Layout.rightMargin: 10
                Layout.topMargin: 8
                Layout.bottomMargin: 10
                visible: section.expanded
                spacing: 8

                Rectangle {
                    id: verticalGuide
                    objectName: "foldVerticalGuide"
                    Layout.preferredWidth: 2
                    Layout.minimumWidth: 2
                    Layout.maximumWidth: 2
                    Layout.fillHeight: true
                    Layout.topMargin: 2
                    Layout.bottomMargin: 2
                    radius: 1
                    color: section.editorColors.accent
                    opacity: 0.30
                }

                ColumnLayout {
                    id: body
                    Layout.fillWidth: true
                    spacing: 7
                }
            }
        }
    }
}
