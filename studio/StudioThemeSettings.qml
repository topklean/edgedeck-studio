import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens

ColumnLayout {
    id: screenSettings
    required property var controller
    property var i18n: null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    readonly property var ink: controller.colors
    readonly property var store: controller.store
    readonly property real popupZoom: Math.max(.75, Math.min(2, controller.zoom))
    spacing: 10

    component Heading: Text {
        Layout.fillWidth: true
        font.pixelSize: 17
        font.bold: true
        color: screenSettings.ink.text
    }
    component Description: Text {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        font.pixelSize: 13
        color: screenSettings.ink.muted
    }
    component Samples: RowLayout {
        required property var tones
        id: row
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: ["bg","panel","surface","accent","text"]
            Rectangle {
                required property string modelData
                Layout.preferredWidth: 1
                Layout.fillWidth: true
                Layout.preferredHeight: 18
                radius: 4
                color: row.tones[modelData]
                border.color: screenSettings.ink.border
            }
        }
    }
    component Picker: ComboBox {
        id: picker
        Layout.fillWidth: true
        Layout.preferredHeight: Tokens.studioTrackRowHeight
        font.pixelSize: 15
        leftPadding: 12
        rightPadding: 34
        palette.window: screenSettings.ink.panel
        palette.text: screenSettings.ink.text
        palette.highlight: screenSettings.ink.accent
        palette.highlightedText: screenSettings.ink.onAccent
        contentItem: Text {
            text: picker.displayText
            color: picker.enabled ? screenSettings.ink.text : screenSettings.ink.disabled
            font: picker.font
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        background: StudioControlBackground {
            owner: picker
            ink: screenSettings.ink
            radius: Tokens.buttonRadius
            focused: picker.activeFocus || picker.popup.visible
        }
        indicator: Text {
            x: picker.width - width - 12
            anchors.verticalCenter: parent.verticalCenter
            text: picker.popup.visible ? "⌃" : "⌄"
            color: screenSettings.ink.text
            font.pixelSize: 18
        }
        delegate: ItemDelegate {
            id: option
            required property int index
            required property string modelData
            width: ListView.view ? ListView.view.width : picker.width
            height: Math.round(Tokens.studioTrackRowHeight * screenSettings.popupZoom)
            highlighted: picker.highlightedIndex === index
            text: modelData
            contentItem: Text {
                text: (option.index === picker.currentIndex ? "✓  " : "    ") + option.text
                font.pixelSize: Math.round(picker.font.pixelSize * screenSettings.popupZoom)
                elide: Text.ElideRight
                color: option.highlighted ? screenSettings.ink.accentText : screenSettings.ink.text
                verticalAlignment: Text.AlignVCenter
            }
            background: Rectangle {
                color: option.highlighted ? screenSettings.ink.selected : screenSettings.ink.panel
            }
        }
        popup: Popup {
            y: picker.height + 2
            // Popup.Item lives outside the scaled Studio viewport.
            popupType: Popup.Item
            readonly property var host: picker.Window.window
            width: Math.max(0, Math.min(picker.width * screenSettings.popupZoom, host ? host.width - 2*margins : picker.width))
            padding: 3
            margins: 8
            height: Math.max(0, Math.min(Math.min(picker.count,7) * Math.round(Tokens.studioTrackRowHeight * screenSettings.popupZoom) + 2 * padding,
                                      host ? host.height - 2*margins : 320))
            contentItem: ListView {
                clip: true
                implicitHeight: contentHeight
                model: picker.delegateModel
                currentIndex: picker.highlightedIndex
                ScrollBar.vertical: ScrollBar {}
            }
            background: Rectangle {
                radius: Tokens.buttonRadius
                color: screenSettings.ink.panel
                border.color: screenSettings.ink.border
            }
        }
    }

    Heading { text: screenSettings.tr("studio.themes.dashboardHeading", null, "Dashboard · Pages et widgets") }
    Description { text: screenSettings.tr("studio.themes.dashboardDetail", null, "Ce thème s’applique à l’écran, au tiroir et aux aperçus de Studio.") }
    Picker {
        objectName: "dashboardThemePicker"
        Accessible.name: screenSettings.tr("studio.themes.dashboardPickerAccessible", null, "Thème du dashboard")
        model: screenSettings.store.themes.map(t => t.name)
        currentIndex: screenSettings.store.themeIndex
        enabled: screenSettings.store.ready
        onActivated: index => screenSettings.store.setTheme(index)
    }
    Samples { tones: screenSettings.store.theme }
    StudioButton {
        Layout.fillWidth: true
        text: screenSettings.tr("studio.themes.resetDashboard", null, "Rétablir EdgeDeck Original")
        enabled: screenSettings.store.ready && screenSettings.store.themeIndex !== 0
        onClicked: screenSettings.store.setTheme(0)
    }
    Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: 6
        Layout.bottomMargin: 6
        implicitHeight: 1
        color: screenSettings.ink.border
    }
    Heading { text: screenSettings.tr("studio.themes.studioHeading", null, "Interface Studio") }
    StudioSwitch {
        objectName: "followDashboardTheme"
        text: screenSettings.tr("studio.themes.followDashboard", null, "Synchroniser avec le thème du dashboard")
        checked: screenSettings.controller.following
        onToggled: screenSettings.controller.follow(checked)
    }
    Picker {
        objectName: "studioThemePicker"
        Accessible.name: screenSettings.tr("studio.themes.studioPickerAccessible", null, "Thème de Studio")
        model: screenSettings.controller.choices.map(t => t.name)
        currentIndex: screenSettings.controller.effectiveIndex
        enabled: !screenSettings.controller.following
        onActivated: index => screenSettings.controller.choose(index)
    }
    Samples { tones: screenSettings.ink }
    Description {
        text: screenSettings.controller.following
            ? screenSettings.tr("studio.themes.followingDetail", { name: screenSettings.controller.choices[screenSettings.controller.independentIndex].name }, "Désactive la synchronisation pour retrouver " + screenSettings.controller.choices[screenSettings.controller.independentIndex].name + ".")
            : screenSettings.tr("studio.themes.independentDetail", null, "Seuls les menus, les contrôles et les dialogues de Studio changent.")
    }
    StudioButton {
        Layout.fillWidth: true
        text: screenSettings.tr("studio.themes.resetStudio", null, "Rétablir Studio Minimal")
        enabled: screenSettings.controller.following || screenSettings.controller.independentIndex !== 0
        onClicked: screenSettings.controller.reset()
    }
}
