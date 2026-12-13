'use strict';
// Static geometry regression: read dimensions from the actual QML, not a mock.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {read} = require('./helpers/module_sources');
const source = require('./helpers/design_tokens').expandDesign(read('modules/twitch/TwitchToolbar.qml') + '\n' + read('modules/twitch/TwitchFavorites.qml'));
function section(start, end) {
    const a = source.indexOf(start), b = source.indexOf(end, a + start.length);
    assert.ok(a >= 0 && b > a, start);
    return source.slice(a, b);
}
const chooser = section('id: chooser', 'id: playButton');
const row = section('id: favoriteRow', 'radius: 4; color: favoriteRow.highlighted');
function number(block, pattern) {
    const match = block.match(pattern);
    assert.ok(match, String(pattern));
    return Number(match[1]);
}
const mainHeight = number(chooser, /height: (\d+)/);
const rowHeight = number(row, /width: favoritesList\.width; height: (\d+)/);
const mainAvatar = number(chooser, /ProfileAvatar \{[^\n]*Layout\.preferredWidth: (\d+)/);
const rowAvatar = number(row, /ProfileAvatar \{[^\n]*Layout\.preferredWidth: (\d+)/);
const rowAvatarHeight = number(row, /ProfileAvatar \{[^\n]*Layout\.preferredHeight: (\d+)/);
const mainFont = number(chooser, /text: chooser\.text; font\.pixelSize: (\d+)/);
const rowFont = number(row, /text: favoriteRow\.text;[^\n]*font\.pixelSize: (\d+)/);
const padding = number(row, /padding: (\d+)/);
assert.equal(mainHeight, 40);
assert.equal(mainAvatar, 30);
assert.equal(mainFont, 18);
assert.ok(rowHeight < mainHeight && rowHeight >= 0.85 * mainHeight, 'compact but still easy to tap');
assert.ok(rowAvatar < mainAvatar);
assert.equal(rowAvatar, rowAvatarHeight);
assert.ok(rowAvatarHeight + 2 * padding <= rowHeight, 'avatar fits within padding');
assert.ok(rowFont < mainFont && rowFont >= 15);
assert.ok(rowFont < rowHeight - 2 * padding);
assert.ok(row.includes('width: favoritesList.width'));
assert.ok(row.includes('page.updateState("select", modelData)'));
assert.ok(row.includes('elide: Text.ElideRight'));
assert.ok(row.includes('opacity: favoriteRow.offline ? 0.65 : 1'));
console.log('Favorite geometry: compact rows, unchanged chooser, selection and offline wiring OK (static QML)');
