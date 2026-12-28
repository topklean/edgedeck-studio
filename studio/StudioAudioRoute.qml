import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import "../design/Tokens.js" as Tokens

StudioFold {
    id: panel
    required property var routing
    required property string widgetId
    required property bool canEdit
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
    // Popup.Item lives in the window overlay, outside the scaled Studio canvas.
    property real popupZoom: 1
    readonly property real menuZoom: Math.max(.75, Math.min(2, popupZoom))
    title: panel.tr("studio.audioRoute.fold", null, "Sortie audio")
    expanded: true
    readonly property var route: widgetId && routing ? routing.routeFor(widgetId) : null
    readonly property var choices: {
        void panel.activeLocale
        return widgetId && routing ? routing.outputChoices(widgetId) : []
    }
    readonly property string selectedId: route ? route.requestedId : ""
    property string errorMessage: ""
    onWidgetIdChanged: errorMessage = ""
    StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.audioRoute.destination", null, "Destination du lecteur") }
    ComboBox {
        id: destination
        objectName: "audioDestination"
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        enabled: panel.canEdit && !!panel.widgetId && !!panel.routing
        model: panel.choices
        textRole: "label"
        valueRole: "id"
        currentValue: panel.selectedId
        implicitHeight: 34
        font.pixelSize: Tokens.studioAudioOptionFont
        leftPadding: 9; rightPadding: 30
        contentItem: Text {
            text: destination.displayText; font: destination.font
            color: destination.enabled ? panel.editorColors.text : panel.editorColors.disabled
            textFormat: Text.PlainText; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
        }
        indicator: Item {
            width: 14; height: 14
            x: destination.width - width - 9; y: (destination.height - height) / 2
            rotation: destination.popup.visible ? 180 : 0
            Rectangle { x: 2; y: 6; width: 7; height: 1.5; radius: 1; rotation: 45; color: panel.editorColors.muted }
            Rectangle { x: 6; y: 6; width: 7; height: 1.5; radius: 1; rotation: -45; color: panel.editorColors.muted }
        }
        background: StudioControlBackground {
            owner: destination
            ink: panel.editorColors
            focused: destination.activeFocus || destination.popup.visible
        }
        delegate: ItemDelegate {
            id: option
            required property int index
            objectName: "audioOption-" + index
            width: Math.max(0, menu.availableWidth - menu.scrollWidth)
            implicitHeight: menu.rowHeight
            height: implicitHeight
            padding: Math.round(9 * panel.menuZoom)
            font.pixelSize: Math.round(destination.font.pixelSize * panel.menuZoom)
            text: panel.choices[index] ? panel.choices[index].label : ""
            highlighted: destination.highlightedIndex === index
            readonly property bool chosen: destination.currentIndex === index
            contentItem: Item {
                Text {
                    anchors { left: parent.left; right: checkmark.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
                    text: option.text; font: option.font; textFormat: Text.PlainText
                    color: option.chosen || option.highlighted ? panel.editorColors.accentText : panel.editorColors.text
                    elide: Text.ElideRight
                }
                Text {
                    id: checkmark
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: option.chosen ? "✓" : ""
                    font: option.font; color: panel.editorColors.accentText
                }
            }
            background: Rectangle {
                radius: 4; color: option.chosen || option.highlighted ? panel.editorColors.selected : option.down ? panel.editorColors.bg : panel.editorColors.panel
            }
        }
        popup: Popup {
            id: menu
            objectName: "audioDestinationMenu"
            popupType: Popup.Item
            readonly property real rowHeight: Math.round(Tokens.studioAudioOptionHeight * panel.menuZoom)
            readonly property real scrollWidth: Math.round(10 * panel.menuZoom)
            readonly property var hostWindow: destination.Window.window
            // Dimensions are in unscaled overlay coordinates; Qt maps the anchor.
            margins: 6
            padding: 2
            y: destination.height - 1
            width: Math.max(0, Math.min(destination.width * panel.menuZoom, hostWindow ? hostWindow.width - 2 * margins : destination.width * panel.menuZoom))
            height: Math.max(0, Math.min(rowHeight * Math.min(destination.count, Tokens.studioAudioMaxRows) + 2 * padding,
                                      hostWindow ? hostWindow.height - 2 * margins : rowHeight * Tokens.studioAudioMaxRows + 2 * padding))
            contentItem: ListView {
                id: optionsView
                objectName: "audioDestinationOptions"
                clip: true
                model: destination.delegateModel
                currentIndex: destination.highlightedIndex
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {
                    width: menu.scrollWidth
                    policy: ScrollBar.AsNeeded
                    minimumSize: .12
                    contentItem: Rectangle { implicitWidth: menu.scrollWidth; radius: 3; color: panel.editorColors.muted }
                    background: Rectangle { radius: 3; color: panel.editorColors.surface }
                }
            }
            background: Rectangle { radius: 6; color: panel.editorColors.panel; border.color: panel.editorColors.border }
        }
        onActivated: index => {
            if (index < 0 || index >= panel.choices.length || !panel.canEdit) return
            const result = JSON.parse(panel.routing.setRoute("widget:" + panel.widgetId, panel.choices[index].id))
            panel.errorMessage = result.ok ? "" : panel.tr("studio.audioRoute.rejected", { error: result.error }, "Affectation refusée : " + result.error)
            if (!result.ok) destination.currentValue = Qt.binding(() => panel.selectedId)
        }
    }
    StudioSmallText {
        theme: panel.editorColors
        text: !panel.route ? "" : panel.route.blocked ? panel.tr("studio.audioRoute.blocked", null, "Destination indisponible : lecteur mis en silence.")
              : panel.route.state === "unavailable" ? panel.tr("studio.audioRoute.unavailable", null, "Aucune sortie audio disponible.")
              : panel.tr("studio.audioRoute.qtOutput", { name: (panel.route.device && panel.route.device.description) || panel.tr("studio.audioRoute.systemDefault", null, "Défaut système") }, "Sortie Qt : " + ((panel.route.device && panel.route.device.description) || "Défaut système"))
    }
    StudioSmallText { theme: panel.editorColors; visible: !panel.canEdit; text: panel.tr("studio.audioRoute.suspended", null, "Configuration non disponible : modification suspendue.") }
    StudioSmallText { theme: panel.editorColors; visible: panel.errorMessage !== ""; text: panel.errorMessage }
    StudioSmallText { theme: panel.editorColors; text: panel.tr("studio.audioRoute.note", null, "Affectation enregistrée par widget. Les bus existants ne sont pas modifiés.") }
}
