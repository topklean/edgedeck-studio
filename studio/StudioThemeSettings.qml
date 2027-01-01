import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens

ColumnLayout {
    id: screenSettings
    required property var controller
    property var fileBrowser: null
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
    readonly property int dashboardThemeIndex: (store && typeof store.effectiveThemeIndex === "number") ? store.effectiveThemeIndex : (store ? store.themeIndex : 0)
    readonly property var customThemesList: (store && Array.isArray(store.customThemes)) ? store.customThemes : []
    readonly property real popupZoom: Math.max(.75, Math.min(2, controller.zoom))
    property string pendingDeleteId: ""
    property bool applyStylePresetOnSwitch: false
    spacing: 10

    function formatThemeLabel(item) {
        if (!item) return ""
        const base = item.name || ""
        return item.custom
            ? base + " · " + tr("studio.themes.customBadge", null, "Personnalisé")
            : base
    }

    function openImportDialog() {
        if (!fileBrowser || typeof fileBrowser.open !== "function" || !store || typeof store.importCustomThemeFile !== "function") return
        fileBrowser.open({
            target: "studio",
            mode: "file",
            title: tr("studio.themes.importDialogTitle", null, "Importer un thème JSON"),
            contextKey: "theme_json",
            extensions: [".json"],
            thumbnails: false
        }, function(paths) {
            if (Array.isArray(paths) && paths.length > 0 && paths[0]) {
                store.importCustomThemeFile(paths[0])
            }
        })
    }

    function openExportDialog(themeObj) {
        if (!themeObj || !fileBrowser || typeof fileBrowser.open !== "function" || !store || typeof store.exportThemeToFile !== "function") return
        const slug = (themeObj.id || "theme").replace(/[^a-z0-9_-]+/gi, "-")
        fileBrowser.open({
            target: "studio",
            mode: "folder",
            title: tr("studio.themes.exportDialogTitle", null, "Choisir le dossier d’export du thème"),
            contextKey: "theme_export_dir",
            thumbnails: false
        }, function(paths) {
            if (Array.isArray(paths) && paths.length > 0 && paths[0]) {
                const dir = String(paths[0]).replace(/\/+$/, "")
                store.exportThemeToFile(themeObj, dir + "/" + slug + ".json")
            }
        })
    }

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
        font.pixelSize: 14
        leftPadding: 12
        rightPadding: 34
        hoverEnabled: true
        contentItem: Text {
            text: picker.displayText
            color: picker.enabled ? screenSettings.ink.text : screenSettings.ink.disabled
            font: picker.font
            textFormat: Text.PlainText
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        background: StudioControlBackground {
            owner: picker
            ink: screenSettings.ink
            radius: Tokens.buttonRadius
            focused: picker.activeFocus || picker.popup.visible
        }
        indicator: Item {
            width: 14
            height: 14
            x: picker.width - width - 10
            y: (picker.height - height) / 2
            rotation: picker.popup.visible ? 180 : 0
            readonly property color arrowInk: !picker.enabled ? screenSettings.ink.disabled
                : (picker.popup.visible || picker.hovered) ? screenSettings.ink.text : screenSettings.ink.muted
            Rectangle { x: 2; y: 6; width: 7; height: 1.5; radius: 1; rotation: 45; color: parent.arrowInk }
            Rectangle { x: 6; y: 6; width: 7; height: 1.5; radius: 1; rotation: -45; color: parent.arrowInk }
        }
        delegate: ItemDelegate {
            id: option
            required property int index
            required property string modelData
            width: Math.max(0, pickerPopup.availableWidth - pickerPopup.scrollWidth)
            height: Math.round(Tokens.studioTrackRowHeight * screenSettings.popupZoom)
            padding: Math.round(10 * screenSettings.popupZoom)
            hoverEnabled: true
            highlighted: picker.highlightedIndex === index
            readonly property bool chosen: option.index === picker.currentIndex
            text: modelData
            contentItem: Item {
                Text {
                    anchors { left: parent.left; right: checkGlyph.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    text: option.text
                    font.pixelSize: Math.round(picker.font.pixelSize * screenSettings.popupZoom)
                    font.bold: option.chosen
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: option.chosen ? screenSettings.ink.accentText : screenSettings.ink.text
                }
                Text {
                    id: checkGlyph
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: option.chosen ? "✓" : ""
                    font.pixelSize: Math.round(picker.font.pixelSize * screenSettings.popupZoom)
                    font.bold: true
                    color: screenSettings.ink.accentText
                }
            }
            background: Rectangle {
                radius: 6
                color: option.chosen ? screenSettings.ink.selected
                    : option.down ? screenSettings.ink.pressed
                    : (option.hovered || option.highlighted) ? screenSettings.ink.hover
                    : "transparent"
                border.width: option.chosen ? 1 : 0
                border.color: screenSettings.ink.accent
            }
        }
        popup: Popup {
            id: pickerPopup
            y: picker.height + 2
            // Popup.Item lives outside the scaled Studio viewport.
            popupType: Popup.Item
            readonly property real rowHeight: Math.round(Tokens.studioTrackRowHeight * screenSettings.popupZoom)
            readonly property real scrollWidth: Math.round(8 * screenSettings.popupZoom)
            readonly property var host: picker.Window.window
            width: Math.max(0, Math.min(picker.width * screenSettings.popupZoom, host ? host.width - 2*margins : picker.width))
            padding: 4
            margins: 8
            height: Math.max(0, Math.min(Math.min(picker.count,7) * rowHeight + Math.max(0, Math.min(picker.count,7) - 1) * 2 + 2 * padding,
                                      host ? host.height - 2*margins : 320))
            contentItem: ListView {
                clip: true
                spacing: 2
                implicitHeight: contentHeight
                model: picker.delegateModel
                currentIndex: picker.highlightedIndex
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {
                    width: pickerPopup.scrollWidth
                    policy: ScrollBar.AsNeeded
                    minimumSize: .14
                    contentItem: Rectangle { implicitWidth: pickerPopup.scrollWidth; radius: 3; color: screenSettings.ink.muted; opacity: 0.65 }
                    background: Rectangle { radius: 3; color: "transparent" }
                }
            }
            background: Rectangle {
                radius: Tokens.buttonRadius
                color: screenSettings.ink.panel
                border.width: 1
                border.color: screenSettings.ink.accent
            }
        }
    }

    Heading { text: screenSettings.tr("studio.themes.dashboardHeading", null, "Dashboard · Pages et widgets") }
    Description { text: screenSettings.tr("studio.themes.dashboardDetail", null, "Ce thème s’applique à l’écran, au tiroir et aux aperçus de Studio.") }
    Picker {
        objectName: "dashboardThemePicker"
        Accessible.name: screenSettings.tr("studio.themes.dashboardPickerAccessible", null, "Thème du dashboard")
        model: screenSettings.store.themes.map(t => screenSettings.formatThemeLabel(t))
        currentIndex: screenSettings.dashboardThemeIndex
        enabled: screenSettings.store.ready
        onActivated: index => screenSettings.store.setTheme(index, screenSettings.applyStylePresetOnSwitch)
    }
    Samples { tones: screenSettings.store.theme }
    StudioSwitch {
        objectName: "applyThemeStylePresetSwitch"
        text: screenSettings.tr("studio.themes.applyStylePreset", null, "Appliquer aussi le style du thème (s’il en propose un)")
        checked: screenSettings.applyStylePresetOnSwitch
        onToggled: screenSettings.applyStylePresetOnSwitch = checked
    }
    StudioButton {
        Layout.fillWidth: true
        text: screenSettings.tr("studio.themes.resetDashboard", null, "Rétablir EdgeDeck Original")
        enabled: screenSettings.store.ready && screenSettings.dashboardThemeIndex !== 0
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
        model: screenSettings.controller.choices.map(t => screenSettings.formatThemeLabel(t))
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
    Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: 6
        Layout.bottomMargin: 6
        implicitHeight: 1
        color: screenSettings.ink.border
    }
    Heading { text: screenSettings.tr("studio.themes.customHeading", null, "Thèmes personnalisés (JSON)") }
    Description { text: screenSettings.tr("studio.themes.customDetail", null, "Créez, importez ou exportez vos propres thèmes au format JSON. Ils sont disponibles dans le Dashboard et dans Studio.") }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        StudioButton {
            objectName: "createCustomThemeBtn"
            Layout.fillWidth: true
            text: screenSettings.tr("studio.themes.createFromActive", null, "Créer / Dupliquer")
            enabled: screenSettings.store.ready
            onClicked: themeEditorDialog.openCreate(screenSettings.store.theme)
        }
        StudioButton {
            objectName: "importCustomThemeBtn"
            Layout.fillWidth: true
            text: screenSettings.tr("studio.themes.importJson", null, "Importer (.json)")
            enabled: screenSettings.store.ready && !!screenSettings.fileBrowser
            onClicked: screenSettings.openImportDialog()
        }
        StudioButton {
            objectName: "exportActiveThemeBtn"
            Layout.fillWidth: true
            text: screenSettings.tr("studio.themes.exportActive", null, "Exporter (.json)")
            enabled: screenSettings.store.ready && !!screenSettings.fileBrowser
            onClicked: screenSettings.openExportDialog(screenSettings.store.theme)
        }
    }
    Text {
        Layout.fillWidth: true
        visible: !!(screenSettings.store && screenSettings.store.customThemeStatus)
        text: (screenSettings.store && screenSettings.store.customThemeStatus) ? String(screenSettings.store.customThemeStatus) : ""
        font.pixelSize: 12
        wrapMode: Text.WordWrap
        color: (screenSettings.store && screenSettings.store.customThemeError)
            ? screenSettings.ink.danger
            : screenSettings.ink.accentText
    }
    Description {
        visible: screenSettings.customThemesList.length === 0
        text: screenSettings.tr("studio.themes.customEmpty", null, "Aucun thème personnalisé enregistré pour le moment.")
    }
    Repeater {
        model: screenSettings.customThemesList
        Rectangle {
            id: customRow
            required property var modelData
            Layout.fillWidth: true
            implicitHeight: rowContent.implicitHeight + 16
            radius: Tokens.buttonRadius
            color: screenSettings.ink.surface
            border.width: 1
            border.color: (screenSettings.store && screenSettings.store.theme && screenSettings.store.theme.id === modelData.id)
                ? screenSettings.ink.accent
                : screenSettings.ink.border

            ColumnLayout {
                id: rowContent
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        Layout.fillWidth: true
                        text: customRow.modelData.name
                        font.pixelSize: 14
                        font.bold: true
                        color: screenSettings.ink.text
                        elide: Text.ElideRight
                    }
                    Row {
                        spacing: 3
                        Repeater {
                            model: ["bg", "panel", "accent", "text"]
                            Rectangle {
                                required property string modelData
                                width: 14
                                height: 14
                                radius: 3
                                color: customRow.modelData[modelData]
                                border.width: 1
                                border.color: screenSettings.ink.border
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    StudioButton {
                        text: screenSettings.tr("studio.themes.apply", null, "Appliquer")
                        enabled: screenSettings.store.ready
                        onClicked: screenSettings.store.setThemeById(customRow.modelData.id, screenSettings.applyStylePresetOnSwitch)
                    }
                    StudioButton {
                        text: screenSettings.tr("studio.themes.edit", null, "Modifier")
                        enabled: screenSettings.store.ready
                        onClicked: themeEditorDialog.openEdit(customRow.modelData)
                    }
                    StudioButton {
                        text: screenSettings.tr("studio.themes.export", null, "Exporter")
                        enabled: screenSettings.store.ready && !!screenSettings.fileBrowser
                        onClicked: screenSettings.openExportDialog(customRow.modelData)
                    }
                    Item { Layout.fillWidth: true }
                    StudioButton {
                        text: screenSettings.pendingDeleteId === customRow.modelData.id
                            ? screenSettings.tr("studio.themes.confirmDelete", null, "Confirmer")
                            : screenSettings.tr("studio.themes.delete", null, "Supprimer")
                        highlighted: screenSettings.pendingDeleteId === customRow.modelData.id
                        enabled: screenSettings.store.ready
                        onClicked: {
                            const needConfirm = !(screenSettings.store && screenSettings.store.globalSettings && screenSettings.store.globalSettings.confirmDeletion === false)
                            if (needConfirm && screenSettings.pendingDeleteId !== customRow.modelData.id) {
                                screenSettings.pendingDeleteId = customRow.modelData.id
                                return
                            }
                            screenSettings.pendingDeleteId = ""
                            screenSettings.store.deleteCustomTheme(customRow.modelData.id)
                        }
                    }
                }
            }
        }
    }

    StudioThemeEditorDialog {
        id: themeEditorDialog
        studioThemeScope: screenSettings.controller
        popupZoom: screenSettings.popupZoom
        store: screenSettings.store
        i18n: screenSettings.i18n
    }
}
