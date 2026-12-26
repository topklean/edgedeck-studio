'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.resolve(__dirname, '..');
const read = f => fs.readFileSync(path.join(root, f), 'utf8');

let count = 0;
function ok(v, m) { assert.ok(v, m); count++; }

// 1. Header profile selector (H2) replaces hardcoded "EdgeDeck Studio" brand.
const header = read('studio/StudioHeader.qml');
ok(!header.includes('text:"EdgeDeck Studio"'), 'hardcoded EdgeDeck Studio label replaced by active profile');
for (const token of [
    'objectName: "studioProfileSelector"',
    'objectName: "studioProfileMenu"',
    'readonly property bool compactProfileSelector: studioHeader.width < 1050 || win.uiScale > 1.5',
    'objectName: "profileMenuItem_" + modelData.id',
    'objectName: "profileMenuCreateAction"',
    'objectName: "profileMenuCloneAction"',
    'objectName: "profileMenuManageAction"',
    'studioHeader.profileManager.switchProfile(profRowBtn.modelData.id)',
    'left: profileSelector.right; topMargin: 2; bottomMargin: 1; leftMargin: 4'
]) ok(header.includes(token), 'StudioHeader wiring: ' + token);

// 2. Profile management dialog (create, selective clone, rename, delete).
const dlg = read('studio/StudioProfileDialog.qml');
for (const token of [
    'objectName: "studioProfileDialog"',
    'function openCreate()',
    'function openClone(sourceId)',
    'function openManage()',
    'objectName: "profileCloneIncludeLayout"',
    'objectName: "profileCloneIncludeTwitch"',
    'objectName: "profileCloneIncludeObs"',
    'objectName: "profileCloneIncludePlaylists"',
    'dlg.profileManager.createProfile(',
    'dlg.profileManager.cloneProfile(',
    'dlg.profileManager.renameProfile(',
    'dlg.profileManager.deleteProfile('
]) ok(dlg.includes(token), 'StudioProfileDialog wiring: ' + token);

// 3. Shell & core hot-switch wiring (B1 + M1).
const shell = read('shell.qml');
for (const token of [
    'property alias profiles: profileManager',
    'ProfileManager {',
    'function applyActivatedProfile(',
    'dashboard.reloadFromPath(dashboardPath)',
    'twitchFavoritesService.reloadAllForProfile()',
    'collectors.restartProfileCollectors()',
    'dashboard.notifyMusicLibraryChanged()'
]) ok(shell.includes(token), 'shell.qml profile wiring: ' + token);

const store = read('core/DashboardStore.qml');
ok(store.includes('function reloadFromPath(newPath)'), 'DashboardStore reloadFromPath');
ok(store.includes('disk.waitForJob()'), 'DashboardStore waits synchronously for FileView reload on profile switch');
ok(store.includes('function flushToDisk()'), 'DashboardStore flushes pending disk writes before clone/switch');
ok(store.includes('property var _historyByPath: ({})'), 'DashboardStore preserves Undo/Redo history per profile path');
ok(store.includes('function forgetHistoryForPath(path)'), 'DashboardStore purges history for deleted profiles');
ok(store.includes('Component.onCompleted: if (configPath) load()'), 'DashboardStore waits for active profile path when empty');

const prefs = read('studio/StudioPreferences.qml');
ok(prefs.includes('if (!path || typeof path !== "string") return ""'), 'StudioPreferences handles empty initial configPath safely');

const collectors = read('core/DashboardCollectors.qml');
ok(collectors.includes('function restartProfileCollectors()'), 'DashboardCollectors restartProfileCollectors');

const favs = read('modules/twitch/TwitchFavoritesService.qml');
ok(favs.includes('function reloadAllForProfile()'), 'TwitchFavoritesService reloadAllForProfile');

const win = read('studio/StudioWindow.qml');
for (const token of [
    'StudioProfileDialog {',
    'function openProfileCreate()',
    'function openProfileClone(sourceId)',
    'function openProfileManage()'
]) ok(win.includes(token), 'StudioWindow profile dialog wiring: ' + token);

// 4. Qt 6 integer font.pixelSize & anchors syntax hygiene on all modified/new QML files.
for (const f of [
    'core/ProfileManager.qml',
    'studio/StudioHeader.qml',
    'studio/StudioProfileDialog.qml',
    'studio/StudioWindow.qml'
]) {
    const src = read(f);
    ok(!/font\.pixelSize\s*:\s*\d+\.\d+/.test(src), f + ' has integer font.pixelSize only');
    ok(!/\banchors\s*\{[^{}]*\}\s*;/.test(src), f + ' has no invalid grouped anchors separator');
}

ok(fs.existsSync(path.join(root, 'studio/icons/actions/profile.svg')), 'profile.svg icon exists');
ok(fs.existsSync(path.join(root, 'backend/profile_paths.py')), 'backend/profile_paths.py exists');
ok(fs.existsSync(path.join(root, 'backend/profiles.py')), 'backend/profiles.py exists');

console.log(`${count} assertions config profiles (Lot A: M1 migration, H2 header selector, B1 hot-switch, clone/manage) PASS`);
