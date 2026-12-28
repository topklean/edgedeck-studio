import QtQuick
import "../../design/Tokens.js" as Tokens
import "../../design" as Design

// Visual only: no worker, draft, media player or global keyboard injection.
Item {
    id: keyboardPanel
    required property var page
    required property var controller
    function tr(key, fallbackText) {
        if (page && typeof page.tr === "function") return page.tr(key, null, fallbackText)
        return fallbackText
    }
    height: Math.max(0, Math.min(Tokens.chatKeyboardHeight, parent ? parent.height * .64 : 0))
    readonly property real keyHeight: Math.max(0, (height - 2 * Tokens.chatKeyboardPadding - 4 * Tokens.chatKeyboardGap) / 5)
    readonly property color panelTone: page.shade("#121c2c","panel")
    enabled: visible
    clip: true
    Design.EdgeSurface {
        anchors.fill: parent
        radius: Tokens.sectionRadius
        color: Qt.rgba(keyboardPanel.panelTone.r, keyboardPanel.panelTone.g, keyboardPanel.panelTone.b, Tokens.chatKeyboardOpacity)
        border.width: 1; border.color: keyboardPanel.page.shade("#40516a","border")
    }
    // Consume unused keyboard space, not the video outside the overlay.
    MouseArea { anchors.fill: parent; onWheel: wheel => { wheel.accepted = true } }
    // Fixed slots: geometry depends only on the panel, never on a label's
    // implicit size. Switching modes updates the keys without recreating rows.
    Item {
        id: keyArea
        anchors.fill: parent; anchors.margins: Tokens.chatKeyboardPadding
        readonly property real gap: Tokens.chatKeyboardGap
        readonly property real stride: keyboardPanel.keyHeight + gap
        Item {
            id: reactionRow
            width: keyArea.width; height: keyboardPanel.keyHeight
            readonly property real hideWidth: Math.min(34, width / 9)
            readonly property real slotWidth: Math.max(0, (width - hideWidth - 8 * keyArea.gap) / 8)
            Repeater {
                model: ["👍", "❤️", "😂", "🔥", "👏", "Kappa", "LUL", "HeyGuys"]
                DeckButton {
                    required property int index
                    required property string modelData
                    page: keyboardPanel.page; faceOpacity: Tokens.chatKeyboardKeyOpacity; objectName: "reaction-" + modelData; text: modelData; focusPolicy: Qt.NoFocus
                    x: index * (reactionRow.slotWidth + keyArea.gap)
                    width: reactionRow.slotWidth; height: keyboardPanel.keyHeight
                    implicitWidth: reactionRow.slotWidth
                    font.pixelSize: Math.max(8, Math.min(15, keyboardPanel.keyHeight * .55, (reactionRow.slotWidth - 8) / Math.max(1, modelData.length * .65)))
                    enabled: keyboardPanel.controller.available && !keyboardPanel.controller.sending
                    onClicked: keyboardPanel.controller.insertReaction(modelData)
                }
            }
            DeckIconButton {
                page: keyboardPanel.page; objectName: "keyboardHide"; glyph: "chevron-down"; text: keyboardPanel.tr("twitch.keyboard.hide", "Masquer le clavier")
                focusPolicy: Qt.NoFocus; x: reactionRow.width - width; width: reactionRow.hideWidth; height: keyboardPanel.keyHeight
                onClicked: keyboardPanel.controller.hideKeyboard()
            }
        }
        Repeater {
            model: 3
            Item {
                id: keyRow
                required property int index
                readonly property string characters: keyboardPanel.controller.symbols
                    ? ["1234567890", "@#€%&*+-=", "!?.,:;/'\""][index]
                    : ["azertyuiop", "qsdfghjklm", "wxcvbnàéèç"][index]
                readonly property real slotWidth: Math.max(0, (width - Math.max(0, characters.length - 1) * keyArea.gap) / Math.max(1, characters.length))
                y: (index + 1) * keyArea.stride
                width: keyArea.width; height: keyboardPanel.keyHeight
                Repeater {
                    model: 10
                    DeckButton {
                        required property int index
                        readonly property string keyValue: keyRow.characters.charAt(index)
                        page: keyboardPanel.page
                        faceOpacity: Tokens.chatKeyboardKeyOpacity
                        objectName: "key-" + keyValue
                        text: keyboardPanel.controller.capitals ? keyValue.toUpperCase() : keyValue
                        focusPolicy: Qt.NoFocus
                        visible: keyValue !== ""
                        x: index * (keyRow.slotWidth + keyArea.gap)
                        width: keyRow.slotWidth; height: keyboardPanel.keyHeight
                        implicitWidth: keyRow.slotWidth
                        font.pixelSize: Math.max(8, Math.min(18, keyboardPanel.keyHeight * .65))
                        enabled: visible && keyboardPanel.controller.available && !keyboardPanel.controller.sending
                        onClicked: keyboardPanel.controller.insertText(text)
                    }
                }
            }
        }
        Item {
            id: actionRow
            y: 4 * keyArea.stride; width: keyArea.width; height: keyboardPanel.keyHeight
            readonly property real sideWidth: Math.min(50, Math.max(0, (width - 3 * keyArea.gap) / 5))
            readonly property real spaceWidth: Math.max(0, width - 3 * sideWidth - 3 * keyArea.gap)
            DeckButton {
                page: keyboardPanel.page; faceOpacity: Tokens.chatKeyboardKeyOpacity; objectName: "keyboardShift"; text: "⇧"; Accessible.name: keyboardPanel.tr("twitch.keyboard.shift", "Majuscules")
                selectedMode: keyboardPanel.controller.capitals; focusPolicy: Qt.NoFocus
                x: 0; width: actionRow.sideWidth; height: keyboardPanel.keyHeight
                enabled: !keyboardPanel.controller.sending; onClicked: keyboardPanel.controller.capitals = !keyboardPanel.controller.capitals
            }
            DeckButton {
                page: keyboardPanel.page; faceOpacity: Tokens.chatKeyboardKeyOpacity; objectName: "keyboardSymbols"; text: keyboardPanel.controller.symbols ? "ABC" : "123"
                selectedMode: keyboardPanel.controller.symbols
                focusPolicy: Qt.NoFocus; x: actionRow.sideWidth + keyArea.gap; width: actionRow.sideWidth; height: keyboardPanel.keyHeight
                enabled: !keyboardPanel.controller.sending; onClicked: keyboardPanel.controller.symbols = !keyboardPanel.controller.symbols
            }
            DeckButton {
                page: keyboardPanel.page; faceOpacity: Tokens.chatKeyboardKeyOpacity; objectName: "keyboardSpace"; text: keyboardPanel.tr("twitch.keyboard.space", "Espace"); focusPolicy: Qt.NoFocus
                x: 2 * (actionRow.sideWidth + keyArea.gap); width: actionRow.spaceWidth; height: keyboardPanel.keyHeight
                enabled: !keyboardPanel.controller.sending; onClicked: keyboardPanel.controller.insertText(" ")
            }
            DeckButton {
                page: keyboardPanel.page; faceOpacity: Tokens.chatKeyboardKeyOpacity; objectName: "keyboardErase"; text: "⌫"; Accessible.name: keyboardPanel.tr("twitch.keyboard.erase", "Effacer")
                focusPolicy: Qt.NoFocus; x: actionRow.width - width; width: actionRow.sideWidth; height: keyboardPanel.keyHeight
                enabled: !keyboardPanel.controller.sending; onClicked: keyboardPanel.controller.erase()
            }
        }
    }
}
