'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.resolve(__dirname, '..');
const read = f => fs.readFileSync(path.join(root, f), 'utf8');

let count = 0;
function ok(v, m) { assert.ok(v, m); count++; }

// 1. Header brand + profile selector (left), centered nav buttons, harmonized controlHeight.
const header = read('studio/StudioHeader.qml');
for (const token of [
    'objectName: "studioHeaderBrand"',
    'source: Qt.resolvedUrl("../assets/tray.svg")',
    'objectName: "studioProfileSelector"',
    'objectName: "studioProfileMenu"',
    'readonly property bool compactProfileSelector: studioHeader.width < 1050 || win.uiScale > 1.5',
    'objectName: "profileMenuItem_" + modelData.id',
    'objectName: "profileMenuCreateAction"',
    'objectName: "profileMenuCloneAction"',
    'objectName: "profileMenuManageAction"',
    'studioHeader.profileManager.switchProfile(profRowBtn.modelData.id)',
    'readonly property int controlHeight:',
    'Math.round((studioHeader.width - desiredW) / 2)'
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
    'studioThemeScope: editorTheme',
    'function openProfileCreate()',
    'function openProfileClone(sourceId)',
    'function openProfileManage()'
]) ok(win.includes(token), 'StudioWindow profile dialog wiring: ' + token);
for (const popupFile of ['studio/StudioProfileDialog.qml', 'studio/StudioProfileTransferDialog.qml', 'studio/StudioPageIconDialog.qml']) {
    const popupSrc = read(popupFile);
    ok(popupSrc.includes('property var studioThemeScope: null'), popupFile + ' exposes studioThemeScope');
    ok(popupSrc.includes('readonly property var studioThemeScope: dlg.studioThemeScope'), popupFile + ' propagates studioThemeScope into Popup contentItem');
    ok(popupSrc.includes('studioThemeScope ? studioThemeScope.colors : StudioPalette.forItem(dlg)'), popupFile + ' resolves live editorColors from studioThemeScope');
}
for (const scaledPopup of ['studio/StudioProfileDialog.qml', 'studio/StudioProfileTransferDialog.qml']) {
    const popupSrc = read(scaledPopup);
    ok(popupSrc.includes('readonly property real uiScale:'), scaledPopup + ' computes uiScale from popupZoom');
    ok(popupSrc.includes('scale: dlg.uiScale'), scaledPopup + ' applies general interface uiScale ratio');
    ok(popupSrc.includes('transformOrigin: Item.TopLeft'), scaledPopup + ' uses TopLeft transformOrigin for scaled content');
}
ok(dlg.includes('objectName: "profileCreateScroll"'), 'StudioProfileDialog wraps create form in ScrollView');
ok(dlg.includes('objectName: "profileCloneScroll"'), 'StudioProfileDialog wraps clone form in ScrollView so footer buttons cannot overflow');
ok(dlg.indexOf('objectName: "profileCloneScroll"') < dlg.indexOf('objectName: "profileCloneConfirmButton"'), 'StudioProfileDialog pins clone confirm button after ScrollView');
ok(!/StudioFieldLabel\s*\{(?![^}]*theme\s*:)/.test(dlg), 'StudioProfileDialog passes required theme prop to every StudioFieldLabel');
ok(header.includes('readonly property real menuScale:'), 'StudioHeader profileMenu scales with win.uiScale');
ok(header.includes('font.pixelSize: Math.max(13, Math.round(14 * win.uiScale))'), 'StudioHeader profileSelector label scales with win.uiScale');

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
const profileSvg = read('studio/icons/actions/profile.svg');
ok(profileSvg.includes('<circle') && !profileSvg.includes('<rect'), 'profile.svg uses a user silhouette icon');
ok(fs.existsSync(path.join(root, 'studio/StudioProfileAvatar.qml')), 'StudioProfileAvatar component exists');
const avatarQml = read('studio/StudioProfileAvatar.qml');
ok(!/font\.pixelSize\s*:\s*\d+\.\d+/.test(avatarQml), 'StudioProfileAvatar has integer font.pixelSize only');
ok(header.includes('StudioProfileAvatar {'), 'StudioHeader uses StudioProfileAvatar');
ok(dlg.includes('component ProfileAvatarPicker: Rectangle') && dlg.includes('objectName: "profileCreateAvatarPicker"'), 'StudioProfileDialog exposes ProfileAvatarPicker');
const pmQml = read('core/ProfileManager.qml');
ok(pmQml.includes('function setProfileAvatar(') && pmQml.includes('function pickAvatarPhoto('), 'ProfileManager exposes setProfileAvatar and pickAvatarPhoto');
ok(fs.existsSync(path.join(root, 'backend/profile_paths.py')), 'backend/profile_paths.py exists');
ok(fs.existsSync(path.join(root, 'backend/profiles.py')), 'backend/profiles.py exists');

// 5. Lot B (T1): profile transfer dialog, header entry and page/widget shortcuts.
ok(header.includes('objectName: "profileMenuTransferAction"'), 'StudioHeader transfer menu action');
const transferDlg = read('studio/StudioProfileTransferDialog.qml');
for (const token of [
    'objectName: "studioProfileTransferDialog"',
    'function openTransfer(preset)',
    'function executeTransfer()',
    'objectName: "transferModeCopyButton"',
    'objectName: "transferModeMoveButton"',
    'objectName: "transferSourceCombo"',
    'objectName: "transferTargetCombo"',
    'objectName: "transferTargetPageCombo"',
    'objectName: "transferExecuteButton"',
    'profileManager.transferElements('
]) ok(transferDlg.includes(token), 'StudioProfileTransferDialog wiring: ' + token);

ok(!/font\.pixelSize\s*:\s*\d+\.\d+/.test(transferDlg), 'StudioProfileTransferDialog has integer font.pixelSize only');
ok(!/\banchors\s*\{[^{}]*\}\s*;/.test(transferDlg), 'StudioProfileTransferDialog has no invalid grouped anchors separator');

const pageList = read('studio/StudioPageList.qml');
ok(pageList.includes('objectName: "pageRowTransfer_" + pageRow.pid'), 'StudioPageList T1 transfer shortcut');
ok(pageList.includes('win.openProfileTransfer({ section: "pages", pages: [pid] })'), 'StudioPageList pre-selects page for transfer');

const propsPanel = read('studio/StudioWidgetProperties.qml');
ok(propsPanel.includes('objectName: "transferWidgetButton"'), 'StudioWidgetProperties T1 transfer shortcut');
ok(propsPanel.includes('win.openProfileTransfer({ section: "widgets", widgets: win.selectedIds.slice() })'), 'StudioWidgetProperties pre-selects widgets for transfer');

ok(win.includes('StudioProfileTransferDialog {') && win.includes('function openProfileTransfer(preset)'), 'StudioWindow hosts transfer dialog');
ok(shell.includes('function applyActiveProfileMutation('), 'shell.qml reloads active profile on mutation');
ok(fs.existsSync(path.join(root, 'studio/icons/actions/transfer.svg')), 'transfer.svg icon exists');
ok(fs.existsSync(path.join(root, 'backend/profile_transfer.py')), 'backend/profile_transfer.py exists');

console.log(`${count} assertions config profiles (Lot A + Lot B T1: M1 migration, H2 selector, B1 hot-switch, clone, copy/move transfer) PASS`);
