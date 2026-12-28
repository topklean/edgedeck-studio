'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.resolve(__dirname, '..');
const read = f => fs.readFileSync(path.join(root, f), 'utf8');
const L = require('./helpers/layout')();

function loadLibrary(file) {
    const ctx = vm.createContext({});
    const src = read(file).replace(/^\.pragma library\s*/m, '');
    vm.runInContext(src, ctx);
    return ctx;
}

const Logic = loadLibrary('studio/PageIconLogic.js');

let count = 0;
function ok(v, m) { assert.ok(v, m); count++; }
function eq(a, b, m) { assert.equal(a, b, m); count++; }
function deep(a, b, m) { assert.deepEqual(a, b, m); count++; }

// 1. Schema 1 normalization for page icons and pageIconTheme.
eq(L.pageIcon(undefined), '', 'missing page icon normalizes to empty string');
eq(L.pageIcon(''), '', 'empty page icon');
eq(L.pageIcon('  Music  '), 'music', 'trimmed lowercase page icon');
eq(L.pageIcon('custom_pack-01'), 'custom_pack-01', 'valid custom icon key');
eq(L.pageIcon('../evil'), '', 'path traversal rejected');
eq(L.pageIcon('bad space'), '', 'spaces rejected');
eq(L.pageIcon(123), '', 'non-string rejected');

eq(L.pageIconTheme(undefined), 'builtin', 'missing pageIconTheme defaults to builtin');
eq(L.pageIconTheme('openclipart-classic'), 'openclipart-classic', 'valid remote theme id');
eq(L.pageIconTheme('local-my_pack'), 'local-my_pack', 'valid local theme id');
eq(L.pageIconTheme('../bad'), 'builtin', 'invalid theme id falls back to builtin');
eq(L.globalDefaults.pageIconTheme, 'builtin', 'globalDefaults.pageIconTheme');
eq(L.globalOption('pageIconTheme', 'openclipart-classic'), 'openclipart-classic', 'globalOption accepts valid theme id');
eq(L.globalOption('pageIconTheme', 'bad/theme'), 'builtin', 'globalOption rejects unsafe theme id');

// Backward compatibility with legacy dashboard.json lacking icon and pageIconTheme.
const legacy = {
    schemaVersion: 1,
    themeIndex: 0,
    globalSettings: {},
    currentPage: 'page-1',
    pages: [{ pid: 'page-1', name: 'Accueil' }, { pid: 'page-2', name: 'Musique', icon: 'music' }],
    widgets: []
};
const validated = L.validate(legacy);
eq(validated.pages[0].icon, '', 'legacy page without icon gets empty string');
eq(validated.pages[1].icon, 'music', 'page with valid icon preserves it');
eq(validated.globalSettings.pageIconTheme, 'builtin', 'legacy globalSettings gets builtin pageIconTheme');

const preset = L.withMonitoringPreset(L.defaultConfig(), 'mon-1');
eq(preset.pages[1].icon, 'monitoring', 'monitoring preset page gets monitoring icon');

// 2. Pure resolution logic (active theme, fallback to builtin, monochrome flag, filtering).
const mockThemes = [
    {
        id: 'builtin',
        name: 'EdgeDeck Minimal',
        installed: true,
        monochrome: true,
        icons: [
            { key: 'home', label: 'Accueil', category: 'general', keywords: ['maison'], path: '/repo/studio/icons/pages/home.svg', previewPath: '/repo/studio/icons/pages/home.svg' },
            { key: 'music', label: 'Musique', category: 'audio', keywords: ['note', 'son'], path: '/repo/studio/icons/pages/music.svg', previewPath: '/repo/studio/icons/pages/music.svg' },
            { key: 'settings', label: 'Réglages', category: 'productivity', keywords: ['outils'], path: '/repo/studio/icons/pages/settings.svg', previewPath: '/repo/studio/icons/pages/settings.svg' }
        ]
    },
    {
        id: 'openclipart-classic',
        name: 'Openclipart Classic',
        installed: true,
        monochrome: false,
        icons: [
            { key: 'music', label: 'Musique', category: 'audio', keywords: ['note'], path: '/home/u/.local/share/edgedeck-studio/icon-themes/openclipart-classic/icons/music.svg', previewPath: '/home/u/.local/share/edgedeck-studio/icon-themes/openclipart-classic/icons/music.svg' }
        ]
    },
    {
        id: 'uninstalled-pack',
        name: 'Not Installed',
        installed: false,
        monochrome: false,
        icons: [
            { key: 'home', label: 'Accueil', category: 'general', keywords: [], path: '', previewPath: '/cache/home.svg' }
        ]
    }
];

eq(Logic.toFileUrl('/tmp/a b/icon.svg'), 'file:///tmp/a%20b/icon.svg', 'toFileUrl encodes spaces');
eq(Logic.activeTheme(mockThemes, 'openclipart-classic').id, 'openclipart-classic', 'active installed theme selected');
eq(Logic.activeTheme(mockThemes, 'uninstalled-pack').id, 'builtin', 'uninstalled theme falls back to builtin');
eq(Logic.activeTheme(mockThemes, 'missing').id, 'builtin', 'missing theme falls back to builtin');

const resColor = Logic.resolvePageIcon(mockThemes, 'openclipart-classic', 'music');
eq(resColor.found, true, 'music found in openclipart-classic');
eq(resColor.monochrome, false, 'openclipart-classic preserves original colors (4A)');
eq(resColor.fallback, false, 'not a fallback');

const resFallback = Logic.resolvePageIcon(mockThemes, 'openclipart-classic', 'home');
eq(resFallback.found, true, 'missing key falls back to builtin');
eq(resFallback.monochrome, true, 'fallback icon uses builtin monochrome flag');
eq(resFallback.fallback, true, 'fallback flag set');

const resEmpty = Logic.resolvePageIcon(mockThemes, 'builtin', '');
eq(resEmpty.found, false, 'empty icon key resolves to not found');

eq(Logic.iconPreviewSource(mockThemes[2].icons[0]), 'file:///cache/home.svg', 'preview uses cached path when not installed');

const pickerList = Logic.activeIconsForPicker(mockThemes, 'openclipart-classic');
eq(pickerList.length, 3, 'picker merges active theme icons with builtin fallback keys');
eq(pickerList[0].key, 'music', 'active theme icon comes first');
eq(pickerList[0].monochrome, false, 'active theme monochrome preserved');
eq(pickerList[1].fallback, true, 'builtin fallback keys marked');

eq(Logic.filterIcons(pickerList, 'audio', '').length, 1, 'category filter audio');
eq(Logic.filterIcons(pickerList, 'all', 'reglages').length, 1, 'accent-insensitive search finds Réglages');
eq(Logic.filterIcons(pickerList, 'all', 'note').length, 1, 'keyword search finds Musique');
eq(Logic.filterIcons(pickerList, 'general', 'note').length, 0, 'combined category and query filter');

// 3. Static QML wiring & Qt 6 integer font.pixelSize checks.
const qmlFiles = [
    'studio/StudioIconThemes.qml',
    'studio/StudioIconThemeSettings.qml',
    'studio/StudioPageIconDialog.qml',
    'studio/StudioPageList.qml',
    'studio/GlobalSettings.qml',
    'studio/StudioWindow.qml'
];
for (const file of qmlFiles) {
    const src = read(file);
    ok(!/font\.pixelSize\s*:\s*\d+\.\d+/.test(src), file + ' has integer font.pixelSize only');
    ok(!/\banchors\s*\{[^{}]*\}\s*;/.test(src), file + ' has no invalid grouped anchors separator');
}

const pageListQml = read('studio/StudioPageList.qml');
for (const token of [
    'objectName: "pageRightClick_" + pageRow.pid',
    'acceptedButtons: Qt.RightButton',
    'objectName: "pageRowIconVisual_" + pageRow.pid',
    'objectName: "pageRowIcon_" + pageRow.pid',
    'iconFile: "page-icon.svg"',
    'listPanel.openIconPicker(pageRow.pid)',
    'pageRailBtn.hasCustomIcon ? pageRailBtn.resolvedIcon.source : Qt.resolvedUrl("icons/actions/page.svg")'
]) ok(pageListQml.includes(token), 'StudioPageList wiring: ' + token);

const storeQml = read('core/DashboardStore.qml');
ok(storeQml.includes('function setPageIcon(iconKey, id)'), 'DashboardStore exposes setPageIcon');
ok(storeQml.includes('icon: L.pageIcon(srcPage.icon)'), 'DashboardStore duplicates page icon');

const winQml = read('studio/StudioWindow.qml');
for (const token of [
    'StudioIconThemes { id: pageIconThemes; store: win.globalStore; i18n: win.i18n }',
    'StudioPageIconDialog {',
    'function openPageIconPicker(pid)',
    'function openIconThemesSettings()'
]) ok(winQml.includes(token), 'StudioWindow wiring: ' + token);

ok(fs.existsSync(path.join(root, 'studio/icons/actions/page-icon.svg')), 'page-icon.svg exists');
ok(fs.existsSync(path.join(root, 'backend/icon_theme_catalog.json')), 'icon_theme_catalog.json exists');

console.log(`${count} assertions page icons, themes, schema 1, Openclipart & Studio wiring PASS`);
