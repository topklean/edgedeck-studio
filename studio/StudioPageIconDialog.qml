import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "StudioPalette.js" as StudioPalette
import "PageIconLogic.js" as IconLogic

Popup {
    id: dlg
    objectName: "pageIconPickerDialog"
    property var studioThemeScope: null
    property real popupZoom: 1
    readonly property real uiScale: Math.max(0.75, Math.min(2.0, Number.isFinite(popupZoom) ? popupZoom : 1))
    readonly property var editorColors: studioThemeScope ? studioThemeScope.colors : StudioPalette.forItem(dlg)
    required property var store
    property var iconThemes: null
    property var i18n: null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    function trn(baseKey, count, params, fallbackOne, fallbackOther) {
        if (i18n && typeof i18n.tn === "function") return i18n.tn(baseKey, count, params, fallbackOne, fallbackOther)
        const p = Object.assign({ count: count }, params || {})
        return tr(baseKey, p, Math.abs(Number(count)) === 1 ? fallbackOne : fallbackOther)
    }

    property string targetPid: ""
    property string searchQuery: ""
    property string selectedCategory: "all"

    signal manageThemesRequested()

    parent: Overlay.overlay
    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    width: Math.min(Math.round(620 * uiScale), Math.max(420, (Overlay.overlay ? Overlay.overlay.width : 620) - 48))
    height: Math.min(Math.round(540 * uiScale), Math.max(380, (Overlay.overlay ? Overlay.overlay.height : 540) - 48))
    padding: 0

    readonly property var targetPage: {
        if (!store || !targetPid) return null
        store.revision
        const idx = store.pageIndex ? store.pageIndex(targetPid) : -1
        return idx >= 0 ? store.pages.get(idx) : null
    }
    readonly property string targetPageName: targetPage ? targetPage.name : ""
    readonly property string currentIconKey: targetPage && targetPage.icon ? String(targetPage.icon) : ""
    readonly property var activeThemeObj: iconThemes ? iconThemes.activeTheme : null
    readonly property var categoriesList: iconThemes && iconThemes.categories ? iconThemes.categories : [{id: "all", label: dlg.tr("studio.pageIcons.allCategories", null, "Toutes")}]
    readonly property var availableIcons: {
        if (!iconThemes) return []
        iconThemes.revision
        if (store) store.revision
        return iconThemes.pickerIcons()
    }
    readonly property var filteredIcons: IconLogic.filterIcons(availableIcons, selectedCategory, searchQuery)

    function openForPage(pid) {
        if (!pid) return
        targetPid = pid
        searchQuery = ""
        selectedCategory = "all"
        if (iconThemes && !iconThemes.loaded) iconThemes.refresh()
        open()
        Qt.callLater(function() { searchInput.forceActiveFocus() })
    }

    function applyIcon(iconKey) {
        if (store && store.setPageIcon && targetPid) {
            store.setPageIcon(iconKey, targetPid)
        }
        close()
    }

    Overlay.modal: Rectangle {
        color: "#80000000"
    }

    background: Rectangle {
        radius: Math.max(10, Math.round(12 * dlg.uiScale))
        color: dlg.editorColors.panel
        border.width: 1
        border.color: dlg.editorColors.accent
    }

    contentItem: Item {
        id: iconDlgHost
        clip: true

        ColumnLayout {
            readonly property var studioThemeScope: dlg.studioThemeScope
            x: 0; y: 0
            transformOrigin: Item.TopLeft
            width: Math.max(1, iconDlgHost.width / dlg.uiScale)
            height: Math.max(1, iconDlgHost.height / dlg.uiScale)
            scale: dlg.uiScale
            spacing: 0

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 16
                spacing: 12

        // Header (draggable)
        Item {
            Layout.fillWidth: true
            implicitHeight: pageIconHeaderRow.implicitHeight
            StudioDialogDragHandle {
                anchors.fill: parent
                dialog: dlg
            }
            RowLayout {
                id: pageIconHeaderRow
                anchors.fill: parent
                spacing: 10
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        Layout.fillWidth: true
                        text: dlg.tr("studio.pageIcons.pickerTitle", { name: dlg.targetPageName || dlg.tr("studio.pageIcons.defaultPageName", null, "Page") }, "Icône de la page « " + (dlg.targetPageName || "Page") + " »")
                        color: dlg.editorColors.text
                        font.pixelSize: 17
                        font.bold: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    Text {
                        Layout.fillWidth: true
                        text: dlg.tr("studio.pageIcons.pickerSubtitle", {
                            theme: dlg.activeThemeObj ? dlg.activeThemeObj.name : "EdgeDeck Minimal",
                            icons: dlg.trn("studio.pageIcons.iconCount", dlg.filteredIcons.length, null, "{count} icône", "{count} icônes")
                        }, "Thème actif : " + (dlg.activeThemeObj ? dlg.activeThemeObj.name : "EdgeDeck Minimal") + " · " + dlg.filteredIcons.length + " icône" + (dlg.filteredIcons.length > 1 ? "s" : ""))
                        color: dlg.editorColors.muted
                        font.pixelSize: 12
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }
                StudioButton {
                    objectName: "pageIconPickerManageThemesButton"
                    text: dlg.tr("studio.pageIcons.manageThemes", null, "Thèmes d’icônes…")
                    onClicked: {
                        dlg.close()
                        dlg.manageThemesRequested()
                    }
                }
            }
        }

        // Search input
        TextField {
            id: searchInput
            objectName: "pageIconPickerSearch"
            Layout.fillWidth: true
            implicitHeight: 34
            placeholderText: dlg.tr("studio.pageIcons.searchPlaceholder", null, "Rechercher une icône (ex. musique, stream, audio, jeu…)")
            placeholderTextColor: dlg.editorColors.muted
            color: dlg.editorColors.text
            selectionColor: dlg.editorColors.accent
            selectedTextColor: dlg.editorColors.onAccent
            font.pixelSize: 13
            text: dlg.searchQuery
            selectByMouse: true
            leftPadding: 10
            rightPadding: 10
            onTextChanged: dlg.searchQuery = text
            background: Rectangle {
                radius: 6
                color: dlg.editorColors.bg
                border.width: 1
                border.color: searchInput.activeFocus ? dlg.editorColors.accent : dlg.editorColors.border
            }
        }

        // Category pills
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: dlg.categoriesList
                delegate: Button {
                    id: catPill
                    required property var modelData
                    readonly property bool chosen: dlg.selectedCategory === modelData.id
                    objectName: "pageIconCat_" + modelData.id
                    implicitHeight: 26
                    leftPadding: 10
                    rightPadding: 10
                    hoverEnabled: true
                    focusPolicy: Qt.NoFocus
                    text: dlg.tr("pageIcons.cat." + modelData.id, null, modelData.label)
                    onClicked: dlg.selectedCategory = modelData.id
                    background: Rectangle {
                        radius: 13
                        color: catPill.chosen ? dlg.editorColors.accent
                            : catPill.hovered ? dlg.editorColors.hover : dlg.editorColors.surface
                        border.width: catPill.chosen ? 0 : 1
                        border.color: dlg.editorColors.border
                    }
                    contentItem: Text {
                        text: catPill.text
                        color: catPill.chosen ? dlg.editorColors.onAccent : dlg.editorColors.text
                        font.pixelSize: 12
                        font.bold: catPill.chosen
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        textFormat: Text.PlainText
                    }
                }
            }
        }

        // Icon grid
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 8
            color: dlg.editorColors.bg
            border.width: 1
            border.color: dlg.editorColors.border

            ScrollView {
                id: gridScroll
                anchors.fill: parent
                anchors.margins: 8
                clip: true
                contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                ScrollBar.vertical: ScrollBar {
                    id: gridBar
                    objectName: "pageIconPickerScrollBar"
                    readonly property bool canScroll: size > 0 && size < 0.999
                    property bool scrollingRecent: false
                    readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed)
                    parent: gridScroll
                    x: gridScroll.width - width
                    y: gridScroll.topPadding
                    height: gridScroll.availableHeight
                    z: 5
                    visible: canScroll
                    padding: 0
                    policy: ScrollBar.AsNeeded
                    width: 5
                    minimumSize: 0.14
                    Timer {
                        id: gridBarHideTimer
                        interval: 450
                        repeat: false
                        onTriggered: gridBar.scrollingRecent = false
                    }
                    onPositionChanged: {
                        if (canScroll) {
                            scrollingRecent = true
                            gridBarHideTimer.restart()
                        }
                    }
                    contentItem: Rectangle {
                        implicitWidth: 5
                        implicitHeight: 24
                        radius: 2
                        color: gridBar.pressed ? dlg.editorColors.accent : dlg.editorColors.muted
                        opacity: !gridBar.shown ? 0.0 : gridBar.pressed ? 0.68 : gridBar.hovered ? 0.50 : 0.30
                        Behavior on opacity { NumberAnimation { duration: gridBar.shown ? 110 : 240; easing.type: Easing.OutCubic } }
                    }
                    background: Item {}
                }

                Flow {
                    width: Math.max(0, gridScroll.availableWidth - (gridBar.canScroll ? 10 : 0))
                    spacing: 8

                    Repeater {
                        model: dlg.filteredIcons
                        delegate: Button {
                            id: iconChoice
                            required property var modelData
                            readonly property bool chosen: dlg.currentIconKey === modelData.key
                            readonly property string iconText: dlg.tr("pageIcons.icon." + modelData.key, null, modelData.label)
                            objectName: "pageIconChoice_" + modelData.key
                            width: 102
                            height: 76
                            padding: 6
                            hoverEnabled: true
                            focusPolicy: Qt.NoFocus
                            Accessible.name: iconText
                            onClicked: dlg.applyIcon(modelData.key)

                            background: Rectangle {
                                radius: 7
                                color: iconChoice.chosen ? dlg.editorColors.selected
                                    : iconChoice.down ? dlg.editorColors.pressed
                                    : iconChoice.hovered ? dlg.editorColors.hover : dlg.editorColors.surface
                                border.width: iconChoice.chosen ? 2 : 1
                                border.color: iconChoice.chosen || iconChoice.hovered ? dlg.editorColors.accent : dlg.editorColors.border
                            }

                            contentItem: ColumnLayout {
                                spacing: 5
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    Image {
                                        anchors.centerIn: parent
                                        width: 26
                                        height: 26
                                        source: iconChoice.modelData.source
                                        sourceSize: Qt.size(52, 52)
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        layer.enabled: visible && !!iconChoice.modelData.monochrome
                                        layer.effect: MultiEffect {
                                            colorization: 1
                                            colorizationColor: iconChoice.chosen ? dlg.editorColors.accentText : dlg.editorColors.text
                                            autoPaddingEnabled: false
                                        }
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: iconChoice.iconText
                                    color: iconChoice.chosen ? dlg.editorColors.accentText : dlg.editorColors.text
                                    font.pixelSize: 11
                                    font.bold: iconChoice.chosen
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                            }
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: dlg.filteredIcons.length === 0
                text: dlg.tr("studio.pageIcons.noResults", null, "Aucune icône ne correspond à cette recherche.")
                color: dlg.editorColors.muted
                font.pixelSize: 13
                textFormat: Text.PlainText
            }
        }

        // Footer actions
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            StudioButton {
                objectName: "pageIconPickerClearButton"
                text: dlg.tr("studio.pageIcons.clearIcon", null, "Retirer l’icône")
                enabled: dlg.currentIconKey.length > 0 && dlg.store && dlg.store.ready
                onClicked: dlg.applyIcon("")
            }
            Item { Layout.fillWidth: true }
            StudioButton {
                objectName: "pageIconPickerCloseButton"
                text: dlg.tr("studio.pageIcons.close", null, "Fermer")
                onClicked: dlg.close()
            }
        }
            }
        }
    }
}
