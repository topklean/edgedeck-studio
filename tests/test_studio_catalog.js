'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.join(__dirname, '..');
const read = p => fs.readFileSync(path.join(root, p), 'utf8');
function loadJs(p) {
    const ctx = vm.createContext({});
    vm.runInContext(read(p).replace(/^\.pragma library\s*/m, ''), ctx);
    return ctx;
}

const LayoutCatalog = loadJs('core/LayoutCatalog.js');
const StudioCatalog = loadJs('studio/StudioCatalog.js');
const catalog = LayoutCatalog.catalog;

let count = 0;
function ok(v, msg) { assert.ok(v, msg); count++; }
function eq(a, b, msg) { assert.equal(JSON.stringify(a), JSON.stringify(b), msg); count++; }

// 1. Rail entries cover 100% of catalog items without loss or duplication.
const rail = StudioCatalog.buildRailEntries(catalog, '');
eq(rail.all.count, catalog.length, 'all count matches catalog length');
eq(rail.all.matchCount, catalog.length, 'all matchCount with empty search');
eq(rail.creationCount + rail.monitoringCount, catalog.length, 'creation + monitoring = total');
ok(rail.creation.length === 7, '7 creation groups');
ok(rail.monitoring.length === 8, '8 monitoring groups (Synthèse + 7 hardware/system)');
eq(rail.creation.map(r => r.id), ['Twitch', 'Streaming', 'OBS', 'Caméra', 'Audio', 'Multimédia', 'Utilitaires'], 'creation order');
eq(rail.monitoring.map(r => r.id), ['summary', 'CPU', 'RAM', 'GPU', 'Stockage', 'Réseau', 'Matériel', 'Linux'], 'monitoring order');

const summaryRow = rail.monitoring.find(r => r.id === 'summary');
eq(summaryRow.count, 4, 'Synthèse merges Système (1) + Monitoring (3)');

// Every icon referenced by the rail exists on disk.
for (const entry of rail.flat) {
    ok(entry.icon && entry.icon.length > 0, 'rail icon path: ' + entry.id);
    ok(fs.existsSync(path.join(root, 'studio', entry.icon)), 'rail icon file exists: ' + entry.icon);
}

// 2. All sections in "Tout" preserve creation-first order and include every widget once.
const allSections = StudioCatalog.buildSections(catalog, '', '');
eq(allSections[0].id, 'Twitch', 'creation widgets appear before monitoring');
const seenKinds = [];
for (const sec of allSections) {
    for (const item of sec.items) seenKinds.push(item.kind);
}
eq(seenKinds.length, catalog.length, 'no widget missing or duplicated in sections');
eq(new Set(seenKinds).size, catalog.length, 'unique widget kinds');

// 3. Single category selection and merged "summary" ordering.
const summarySections = StudioCatalog.buildSections(catalog, 'summary', '');
eq(summarySections.length, 1, 'summary yields 1 section');
eq(summarySections[0].items.length, 4, 'summary has 4 widgets');
eq(summarySections[0].items[0].kind, 'system', 'Monitoring complet appears first in Synthèse');

const obsSections = StudioCatalog.buildSections(catalog, 'OBS', '');
eq(obsSections.map(s => s.id), ['obs_scenes', 'obs_sources', 'obs_tools'], 'OBS splits native widgets into subgroups');
eq(obsSections.reduce((sum, s) => sum + s.items.length, 0), 9, 'OBS subgroups cover all 9 native widgets');
ok(obsSections.every(s => s.isSubgroup === true && fs.existsSync(path.join(root, 'studio', s.icon))), 'OBS subgroup icons exist on disk');

// Full Deck OBS catalog (native + obs_actions plugin) splits into all 5 subgroups in exact order.
const obsPluginJson = JSON.parse(read('plugins/obs_actions/plugin.json'));
const deckCatalogWithObs = catalog.filter(s => s.kind !== 'obs_macro').concat(
    obsPluginJson.actions
        .filter(a => Array.isArray(a.targets) && a.targets.indexOf('deck') >= 0)
        .map(a => ({ kind: 'plugin_action::' + a.id, name: a.name, group: 'OBS', w: 10, h: 6, mw: 5, mh: 4 }))
);
const fullObsSections = StudioCatalog.buildSections(deckCatalogWithObs, 'OBS', '');
eq(fullObsSections.map(s => s.id), ['obs_scenes', 'obs_sources', 'obs_broadcast', 'obs_audio', 'obs_tools'], 'OBS displays all 5 subgroups in logical order');
eq(fullObsSections.map(s => s.count), [5, 6, 7, 3, 4], 'OBS subgroup counts match 5/6/7/3/4 (25 total)');
const allWithObs = StudioCatalog.buildSections(deckCatalogWithObs, '', '');
const obsInAll = allWithObs.find(s => s.id === 'OBS');
ok(obsInAll && obsInAll.items.length === 25 && !obsInAll.isSubgroup, 'In Tout view OBS stays 1 ordered section');
eq(obsInAll.items[0].kind, 'obs_scene', 'OBS in Tout view starts with Scenes subgroup');

// 4. Accent-insensitive and multi-term search (name, group, style, unit).
const tempRail = StudioCatalog.buildRailEntries(catalog, 'temperature');
ok(tempRail.all.matchCount >= 7, 'accent-insensitive search for temperature');
const cpuGauge = StudioCatalog.buildSections(catalog, '', 'jauge cpu');
eq(cpuGauge.length, 1, 'jauge cpu matches 1 section');
eq(cpuGauge[0].items.map(i => i.kind), ['temp'], 'jauge cpu finds Température CPU');
const obsFilter = StudioCatalog.buildSections(catalog, '', 'obs filtre');
eq(obsFilter.length, 1, 'obs filtre matches OBS');
eq(obsFilter[0].items.length, 3, 'obs filtre matches 3 filter widgets');

// 5. Unknown future group is preserved automatically in creation block.
const extended = catalog.concat([{ kind: 'future_widget', name: 'Widget Futur', group: 'Cloud', w: 12, h: 6, mw: 6, mh: 4 }]);
const extRail = StudioCatalog.buildRailEntries(extended, '');
ok(extRail.creation.some(r => r.id === 'Cloud' && r.count === 1), 'future group preserved');

// 6. Widget metadata descriptions (subtitles, badges, brand icons, tooltips).
const tempSpec = catalog.find(c => c.kind === 'temp');
const tempDescFiltered = StudioCatalog.describeWidget(tempSpec, true);
const tempDescAll = StudioCatalog.describeWidget(tempSpec, false);
eq(tempDescFiltered.subtitle, 'Jauge · °C', 'filtered subtitle uses style + unit');
eq(tempDescAll.subtitle, 'CPU · Jauge', 'global subtitle uses group + style');
eq(tempDescFiltered.tagText, '14×8', 'size tag');

const groupFrameDesc = StudioCatalog.describeWidget(catalog.find(c => c.kind === 'group_frame'), true);
eq(groupFrameDesc.tagText, 'Fond', 'backdrop tag');
eq(groupFrameDesc.isBackdrop, true, 'isBackdrop flag');

const twitchFullDesc = StudioCatalog.describeWidget(catalog.find(c => c.kind === 'favorites'), true);
eq(twitchFullDesc.tagText, 'Plein', 'full-page tag');
eq(twitchFullDesc.isFullPage, true, 'isFullPage flag');
eq(twitchFullDesc.isSingle, true, 'isSingle flag');
eq(twitchFullDesc.isBrand, true, 'brand icon detected');
eq(twitchFullDesc.iconPath, 'icons/brands/twitch.svg', 'twitch brand icon');

for (const spec of catalog) {
    const d = StudioCatalog.describeWidget(spec, false);
    ok(d.iconPath && fs.existsSync(path.join(root, 'studio', d.iconPath)), 'widget icon exists: ' + spec.kind);
    ok(d.tooltip.includes(spec.name), 'tooltip contains name: ' + spec.kind);
}

// 7. Ratio clamping for vertical SplitView (Option C).
eq(StudioCatalog.clampCanvasRatio(undefined), 0.43, 'default ratio');
eq(StudioCatalog.clampCanvasRatio(0.05), 0.22, 'min ratio clamp');
eq(StudioCatalog.clampCanvasRatio(0.95), 0.75, 'max ratio clamp');
eq(StudioCatalog.clampCanvasRatio(0.55), 0.55, 'valid ratio preserved');

// 8. Static QML wiring for Widget Gallery modal + full-space canvas + configurable sensors.
const canvasQml = read('studio/StudioCanvasCatalog.qml');
const galleryQml = read('studio/StudioWidgetGalleryDialog.qml');
const monitorPropsQml = read('studio/MonitorProperties.qml');
const storeQml = read('core/DashboardStore.qml');
const prefsQml = read('studio/StudioPreferences.qml');
const winQml = read('studio/StudioWindow.qml');

for (const token of [
    'import "StudioCatalog.js" as CatalogLogic',
    'objectName: "canvasPreviewSlot"',
    'objectName: "canvasAddWidgetButton"',
    'objectName: "canvasEmptyPageOverlay"',
    'StudioWidgetGalleryDialog {',
    'sequence: "Ctrl+K"',
    'width: innerW + 16',
    'height: innerH + 16',
    'active: win.pagesTab && block.visible && block.graphical && win.visible'
]) ok(canvasQml.includes(token), 'StudioCanvasCatalog wiring: ' + token);

for (const token of [
    'objectName: "studioWidgetGalleryDialog"',
    'objectName: "gallerySearchField"',
    'objectName: "galleryAllProbesToggle"',
    'CatalogLogic.buildGalleryCategories',
    'CatalogLogic.buildGallerySections',
    'CatalogLogic.widgetPreviewImage',
    'Overlay.overlay',
    'scale: dlg.uiZoom',
    'objectName: "galleryHeaderDragArea"',
    'Qt.ShiftModifier'
]) ok(galleryQml.includes(token), 'StudioWidgetGalleryDialog wiring: ' + token);

// Verify every catalog widget resolves to an existing PNG preview in studio/previews/.
for (const spec of catalog) {
    const rel = StudioCatalog.widgetPreviewImage(spec);
    ok(rel.startsWith('previews/') && rel.endsWith('.png'), 'valid preview path for ' + spec.kind);
    ok(fs.existsSync(path.join(root, 'studio', rel)), 'preview PNG exists on disk for ' + spec.kind + ': ' + rel);
}

for (const token of [
    'objectName: "monitorFamilyCombo"',
    'objectName: "monitorMetricCombo"',
    'store.setWidgetKind(',
    'CatalogLogic.monitorValueType'
]) ok(monitorPropsQml.includes(token), 'MonitorProperties metric switch wiring: ' + token);
ok(!monitorPropsQml.includes('keyName:"monitorHideTitle"'), 'MonitorProperties has no duplicate hideTitle switch');
eq(StudioCatalog.monitorValueType(catalog.find(c => c.kind === 'top_cpu')), 'table', 'top_cpu is table');
eq(StudioCatalog.monitorValueType(catalog.find(c => c.kind === 'cpu_cores')), 'bars', 'cpu_cores is bars');
eq(StudioCatalog.monitorValueType(catalog.find(c => c.kind === 'hostname')), 'text', 'hostname is text');
eq(StudioCatalog.monitorValueType(catalog.find(c => c.kind === 'net_state')), 'status', 'net_state is status');
eq(StudioCatalog.monitorValueType(catalog.find(c => c.kind === 'cpu')), 'numeric', 'cpu is numeric');
eq(StudioCatalog.monitorValueType(catalog.find(c => c.kind === 'monitor_network')), 'summary', 'monitor_network is summary');
const winCaps = { platform: 'windows', metrics: { packages_updates: 'unsupported_os', psi_cpu: 'unsupported_os', cpu: 'supported' } };
ok(StudioCatalog.isKindUnsupportedOnOs('packages_updates', winCaps), 'packages_updates unsupported on windows');
ok(!StudioCatalog.isKindUnsupportedOnOs('cpu', winCaps), 'cpu supported on windows');
const winFiltered = StudioCatalog.filterCatalogByCapabilities(catalog, winCaps);
ok(!winFiltered.some(c => c.kind === 'packages_updates'), 'filterCatalogByCapabilities hides unsupported_os kinds');
ok(winFiltered.some(c => c.kind === 'cpu'), 'filterCatalogByCapabilities keeps supported kinds');
ok(storeQml.includes('function setWidgetKind('), 'DashboardStore exposes setWidgetKind');

// Gallery consolidation assertions: 6 clean categories, 7 monitoring sensors, full search across all 94 probes.
const galleryCats = StudioCatalog.buildGalleryCategories(catalog, '');
eq(galleryCats.length, 6, '6 consolidated gallery categories');
eq(galleryCats[0].id, 'essentials', 'Essentials is default first category');
const monSections = StudioCatalog.buildGallerySections(catalog, 'monitoring', '', false);
eq(monSections.length, 2, 'Monitoring consolidated into sensors + summaries');
eq(monSections[0].items.length, 7, '7 configurable sensor cards replace 94 raw probes');
const monDetailed = StudioCatalog.buildGallerySections(catalog, 'monitoring', '', true);
ok(monDetailed.reduce((a, s) => a + s.items.length, 0) > 80, 'showAllProbes exposes all detailed probes');
const zramSearch = StudioCatalog.buildGallerySections(catalog, 'essentials', 'zram', false);
ok(zramSearch.some(s => s.items.some(it => it.kind === 'zram_ratio')), 'search finds advanced probes even from Essentials');

ok(!/\banchors\s*\{[^{}]*\}\s*;/.test(canvasQml), 'no invalid grouped anchors separator');
ok(!/font\.pixelSize\s*:\s*\d+\.\d+/.test(canvasQml), 'font.pixelSize must be integer for Qt 6 QML');
ok(!/font\.pixelSize\s*:\s*\d+\.\d+/.test(galleryQml), 'StudioWidgetGalleryDialog font.pixelSize must be integer');

// 9. Thin styled scrollbars with dedicated non-overlapping gutters across all editor columns.
const pagesListQml = read('studio/StudioPageList.qml');
const propsQml = read('studio/StudioWidgetProperties.qml');
const pagesQml = read('studio/StudioPages.qml');
const drawerQml = read('studio/DrawerSettings.qml');
const devicesQml = read('plugins/devices/DevicesView.qml');

for (const [label, src, tokens] of [
    ['StudioPageList', pagesListQml, ['objectName: "pageListScrollBar"', 'id: pagesScrollHideTimer', 'readonly property int scrollBarWidth: 5', 'readonly property int scrollGutter: 9', 'readonly property real rowWidth: Math.max(0, pageList.width - scrollGutter)']],
    ['StudioWidgetProperties', propsQml, ['objectName: "multiInspectorScrollBar"', 'id: multiScrollHideTimer', 'parent: multiProps', 'height: multiProps.availableHeight', 'objectName: "inspectorScrollBar"', 'id: propsScrollHideTimer', 'parent: props', 'height: props.availableHeight', 'readonly property int scrollBarWidth: 5', 'readonly property int scrollGutter: 10', 'Math.max(0, props.availableWidth - propertiesPanel.scrollGutter)']],
    ['StudioPages', pagesQml, ['property real expandedPagesWidth: 224', 'property real expandedInspectorWidth: 332', 'SplitView.preferredWidth: editorPage.animatedInspectorWidth']],
    ['DrawerSettings', drawerQml, ['objectName: "drawerContentScrollBar"', 'id: drawerContentHideTimer', 'parent: contentScroll', 'height: contentScroll.availableHeight', 'objectName: "drawerAppearanceScrollBar"', 'id: drawerAppearanceHideTimer', 'parent: appearanceScroll', 'height: appearanceScroll.availableHeight', 'Math.max(0, contentScroll.availableWidth - panel.scrollGutter)']],
    ['DevicesView', devicesQml, ['objectName: "devicesScrollBar"', 'id: devicesScrollHideTimer', 'implicitWidth: 5', 'Math.max(0, viewport.width - 30)']]
]) {
    for (const token of tokens) ok(src.includes(token), label + ' scrollbar gutter: ' + token);
    ok(!/font\.pixelSize\s*:\s*\d+\.\d+/.test(src), label + ' integer font.pixelSize');
    ok(!/\banchors\s*\{[^{}]*\}\s*;/.test(src), label + ' valid grouped anchors');
}

// 10. Header icon button for minimize-to-tray and zoom factor in status bar.
const headerQml = read('studio/StudioHeader.qml');
ok(headerQml.includes('objectName: "hideToTrayButton"'), 'header hide-to-tray icon button');
ok(headerQml.includes('icons/actions/minimize-tray.svg'), 'header references minimize-tray icon');
ok(fs.existsSync(path.join(root, 'studio/icons/actions/minimize-tray.svg')), 'minimize-tray.svg exists');
ok(!headerQml.includes('Masquer dans la tray'), 'old text tray button removed');
ok(!headerQml.includes('Zoom : '), 'zoom label moved out of header');
ok(winQml.includes('objectName: "statusZoomState"'), 'zoom label moved to status bar');
ok(winQml.includes('"Zoom " + win.zoomPercent + " %"'), 'status bar shows current zoom percent');

for (const pref of ['catalogCollapsed', 'catalogRailCollapsed', 'catalogCompactMode', 'catalogCanvasRatio']) {
    ok(prefsQml.includes('property alias ' + pref + ': settings.' + pref), 'StudioPreferences alias: ' + pref);
    ok(winQml.includes('property alias ' + pref + ': studioPrefs.' + pref), 'StudioWindow alias: ' + pref);
}

ok(galleryQml.includes('Design.EdgeToolTip') && galleryQml.includes('border.color: cardRoot.hovered ? dlg.colors.accent : dlg.colors.border'), 'Widget gallery cards use high-visibility design system tooltips and accent hover border');
ok(fs.existsSync(path.join(root, 'studio/icons/actions/page.svg')), 'generic page.svg icon exists');
ok(pagesListQml.includes('component PageRailButton') && pagesListQml.includes('icons/actions/page.svg') && pagesListQml.includes('border.color: listPanel.editorColors.accent'), 'Collapsed pages rail uses generic page icon and high-visibility tooltips');

console.log(`${count} assertions Studio catalog (Option A rail + Option C vertical split, metadata, search, persistence) PASS`);
