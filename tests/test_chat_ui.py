"""Static deployment guards, including installations without Node.js."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]

def source(path):
    return (ROOT / path).read_text(encoding='utf-8')

class ChatUiTest(unittest.TestCase):
    def test_removed_player_popup(self):
        self.assertFalse((ROOT / 'widgets/AudioPlayerControls.qml').exists())
        for path in ('widgets/AudioMixer.qml', 'core/WidgetDrawer.qml', 'widgets/WidgetHost.qml'):
            self.assertNotIn('AudioPlayerControls', source(path))
            self.assertNotIn('playerRouting', source(path))
        self.assertIn('Component.onDestruction:', source('modules/audio/RoutedAudioOutput.qml'))

    def test_compose_uses_one_worker_and_themed_views(self):
        controller = source('modules/twitch/ChatComposer.qml')
        footer = source('modules/twitch/ChatComposerBar.qml')
        keyboard = source('modules/twitch/VirtualKeyboardOverlay.qml')
        self.assertEqual(controller.count('Process {'), 1)
        self.assertIn('expected_user_id: senderId', controller)
        self.assertIn('onAccountRevisionChanged: resetContext()', controller)
        self.assertIn('onAvailableChanged: if (!available) hideKeyboard()', controller)
        self.assertIn('parent: composer.page', controller)
        self.assertIn('width: composer.page.videoPaneWidth', controller)
        self.assertIn('bottom: composer.top', source('modules/twitch/TwitchChat.qml'))
        for view in (footer, keyboard):
            self.assertNotRegex(view, r'\b(?:Popup|Dialog|Process|Button)\s*\{')
            self.assertIn('DeckButton {', view)
        self.assertIn('Tokens.chatKeyboardOpacity', keyboard)
        self.assertIn('readOnly: footer.controller.sending', footer)

    def test_keyboard_geometry_is_independent_of_label_and_mode(self):
        keyboard = source('modules/twitch/VirtualKeyboardOverlay.qml')
        self.assertNotIn('QtQuick.Layouts', keyboard)
        self.assertNotRegex(keyboard, r'\b(?:ColumnLayout|RowLayout|GridLayout)\s*\{')
        self.assertIn('implicitWidth: reactionRow.slotWidth', keyboard)
        self.assertIn('(reactionRow.slotWidth - 8)', keyboard)
        self.assertIn('model: 3', keyboard)
        self.assertIn('model: 10', keyboard)
        self.assertIn('keyRow.characters.charAt(index)', keyboard)
        self.assertIn('visible: keyValue !== ""', keyboard)
        self.assertIn('y: (index + 1) * keyArea.stride', keyboard)
        self.assertIn('x: index * (keyRow.slotWidth + keyArea.gap)', keyboard)
        self.assertIn('onClicked: keyboardPanel.controller.insertText(text)', keyboard)
        test = source('tests/qml/tst_VirtualKeyboard.qml')
        self.assertLess(test.index('failOnWarning('), test.index('createTemporaryObject('))
        self.assertIn('findChild(keyboard,"key-1") === letter', test)
        self.assertIn('clickKey("key-1",1)', test)
        self.assertIn('clickKey("key-@",2)', test)
        self.assertIn('clickKey("key-!",3)', test)

    def test_virtual_erase_utf16_and_keyboard_visibility(self):
        controller = source('modules/twitch/ChatComposer.qml')
        draft = source('modules/twitch/ChatDraft.js')
        self.assertIn('import "ChatDraft.js" as Draft', controller)
        self.assertIn('Draft.erase(draft)', controller)
        self.assertNotIn('Array.from(draft.text.slice', controller)
        self.assertIn('charCodeAt', draft)
        self.assertIn('editor.remove(previousStart(editor.text, pos), pos)', draft)
        self.assertIn('test_unicode_erase_real_editor', source('tests/qml/tst_ChatComposerBar.qml'))
        self.assertIn('keyboardOverlay.visible', controller)
        self.assertIn('composer.keyboardVisible', source('modules/twitch/TwitchChat.qml'))
        self.assertIn('chatPane.keyboardVisible', source('pages/FavoritesPage.qml'))
        shell = source('shell.qml')
        self.assertIn('DeckCanvas {', shell)
        deck_canvas = source('core/DeckCanvas.qml')
        self.assertIn('visible && enabled && !!widgetHost.twitchView', deck_canvas)
        self.assertIn('!canvas.chatKeyboardVisible && canvasRoot.deckStore.globalSettings.showPageIndicator', deck_canvas)
        self.assertIn('selectedMode: keyboardPanel.controller.symbols', source('modules/twitch/VirtualKeyboardOverlay.qml'))

    def test_studio_destination_has_explicit_visual_roles(self):
        route = source('studio/StudioAudioRoute.qml')
        for text in ('contentItem: Text {', 'indicator: Item {', 'delegate: ItemDelegate {',
                     'popup: Popup {', 'panel.editorColors.surface', 'panel.editorColors.panel'):
            self.assertIn(text, route)
        for text in ('popupType: Popup.Item', 'destination.width * panel.menuZoom',
                     'destination.font.pixelSize * panel.menuZoom', 'Tokens.studioAudioOptionHeight * panel.menuZoom',
                     'option.chosen', 'ScrollBar.vertical: ScrollBar'):
            self.assertIn(text, route)
        self.assertIn('popupZoom: propertiesPanel.win.uiScale', source('studio/StudioWidgetProperties.qml'))
        self.assertIn('test_popup_geometry_and_click', source('tests/qml/tst_StudioAudioRoute.qml'))

    def test_twitch_widget_renamed_permanent_expanded_chat_and_full_width_composer(self):
        catalog = source('core/LayoutCatalog.js')
        self.assertIn("{kind:'favorites',name:'Twitch',group:'Twitch',w:64,h:18,mw:44,mh:12,single:true}", catalog)
        self.assertIn("{kind:'twitch_favorites',name:'Favoris Twitch · liste',group:'Twitch',w:18,h:16,mw:10,mh:6}", catalog)
        for kind in ('twitch', 'stream_status', 'chat', 'viewers', 'peak', 'average', 'duration', 'streamtitle'):
            self.assertRegex(catalog, rf"\{{kind:'{kind}',[^}}]*group:'Streaming'")
        self.assertIn("{kind:'obs_scene',name:'Scène OBS',group:'OBS',w:8,h:6,mw:4,mh:4}", catalog)
        self.assertIn("{kind:'obs_source_show',name:'Afficher un objet (source)',group:'OBS',w:8,h:6,mw:4,mh:4}", catalog)
        self.assertIn("{kind:'obs_source_hide',name:'Masquer un objet (source)',group:'OBS',w:8,h:6,mw:4,mh:4}", catalog)
        self.assertIn("{kind:'obs_source',name:'Basculer l’affichage d’un objet (source)',group:'OBS',w:8,h:6,mw:4,mh:4}", catalog)
        self.assertIn("{kind:'obs_filter_show',name:'Afficher un filtre d’un objet',group:'OBS',w:8,h:6,mw:4,mh:4}", catalog)
        self.assertIn("{kind:'obs_filter_hide',name:'Masquer un filtre d’un objet',group:'OBS',w:8,h:6,mw:4,mh:4}", catalog)
        self.assertIn("{kind:'obs_filter_toggle',name:'Basculer l’affichage d’un filtre',group:'OBS',w:8,h:6,mw:4,mh:4}", catalog)
        self.assertIn("{kind:'obs_macro',name:'Macro OBS',group:'OBS',w:8,h:6,mw:4,mh:4}", catalog)
        self.assertIn('L.monitorOptions({monitorUseGlobalDesign:true})', source('core/DashboardStore.qml'))
        self.assertIn('monitorUseGlobalDesign:true', source('core/LayoutValidation.js'))
        self.assertNotIn("Twitch favoris · stream + chat", catalog)

        page = source('pages/FavoritesPage.qml')
        chat = source('modules/twitch/TwitchChat.qml')
        toolbar = source('modules/twitch/TwitchToolbar.qml')
        player = source('modules/twitch/TwitchPlayerView.qml')
        footer = source('modules/twitch/ChatComposerBar.qml')
        tokens = source('design/Tokens.js')

        for text in (page, chat, toolbar, player):
            for token in ('immersive', 'setImmersion', 'immersionButton', 'immersionControl'):
                self.assertNotIn(token, text)

        self.assertIn('readonly property real minChatWidth: Math.min(180, splitSpace * 0.45)', page)
        self.assertIn('radius: 0', player)
        self.assertIn('radius: 0; color: page.shade("#121c2c","panel")', chat)
        self.assertIn('border.width: 0', chat)
        self.assertNotIn('id: chatHeader', chat)
        self.assertIn('id: messagesArea', chat)
        self.assertIn('anchors { top: parent.top; left: parent.left; right: parent.right; bottom: composer.top; margins: 5 }', chat)
        # Composer is a direct full-width child of chatPane, outside messagesArea margins.
        self.assertGreater(chat.index('ChatComposer {'), chat.index('    }\n    ChatComposer {'))
        self.assertIn('anchors { left: parent.left; right: parent.right; bottom: parent.bottom }', chat)
        self.assertIn('radius: 0', footer)
        self.assertIn('border.width: 0', footer)
        self.assertIn('anchors { left: parent.left; right: parent.right; top: parent.top }', footer)
        self.assertNotIn('Réactions = réponses à confirmer', footer)
        self.assertNotIn('/500', footer)
        self.assertIn('Layout.fillWidth: true', footer)
        self.assertEqual(toolbar.count('width: toolbar.metrics.button; height: width'), 5)
        self.assertIn('const grip = 28, commands = 5, selectorMin = 110', tokens)

if __name__ == '__main__':
    unittest.main()
