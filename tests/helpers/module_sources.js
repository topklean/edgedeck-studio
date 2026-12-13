'use strict';
// Static checks follow the actual, explicitly instantiated module files.
// This helper is not a QML loader. Runtime assembly is checked separately.
const fs = require('node:fs');
const path = require('node:path');
const root = path.join(__dirname, '../..');
const read = f => fs.readFileSync(path.join(root, f), 'utf8');
const twitchFiles = Object.freeze([
    'pages/FavoritesPage.qml',
    'modules/twitch/TwitchFavoritesController.qml',
    'modules/twitch/TwitchFavoritesState.qml',
    'modules/twitch/TwitchFavoritesService.qml',
    'modules/twitch/TwitchPlaybackController.qml',
    'modules/twitch/TwitchPlayerView.qml',
    'modules/twitch/TwitchToolbar.qml',
    'modules/twitch/TwitchSettings.qml',
    'modules/twitch/TwitchFavorites.qml',
    'modules/twitch/TwitchChatController.qml',
    'modules/twitch/TwitchChat.qml',
    'modules/twitch/TwitchFavoriteDrawer.qml',
    'modules/twitch/TwitchStats.qml',
    'modules/twitch/ChatComposer.qml',
    'modules/twitch/ChatComposerBar.qml',
    'modules/twitch/VirtualKeyboardOverlay.qml',
    'modules/twitch/ProfileAvatar.qml',
    'modules/twitch/DeckButton.qml',
    'modules/twitch/DeckIconButton.qml'
]);
const twitchSources = () => twitchFiles.map(read).join('\n');
module.exports = { read, twitchFiles, twitchSources };
