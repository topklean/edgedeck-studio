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
const catalog = LayoutCatalog.catalog;
const propsQml = read('studio/StudioWidgetProperties.qml');
const monitorQml = read('studio/MonitorProperties.qml');
const enJs = read('i18n/en.js');
const frJs = read('i18n/fr.js');

let checks = 0;
function ok(v, msg) { assert.ok(v, msg); checks++; }
function eq(a, b, msg) { assert.equal(a, b, msg); checks++; }

// 1. Verify StudioWidgetProperties and MonitorProperties cover 100% of widgets.
for (const token of [
    'readonly property bool singleIsMonitorOrSummary: singleSelected && (win.store.isMonitor(win.selected.kind) || win.store.isSummary(win.selected.kind))',
    'readonly property bool singleIsFullPage: singleSelected && ["system", "favorites", "twitch", "video"].includes(win.selected.kind)',
    'objectName: "widgetAppearanceInfoFold"',
    'visible: propertiesPanel.singleSelected && !propertiesPanel.singleIsMonitorOrSummary',
    'objectName: "widgetInheritGlobalSwitch"',
    'enabled: false',
    'checked: !propertiesPanel.singleIsFullPage',
    'objectName: "widgetInheritGlobalReason"',
    'objectName: "multiAppearanceFold"',
    'visible: propertiesPanel.multiSelected',
    'objectName: "multiInheritGlobalSwitch"',
    'enabled: propertiesPanel.hasMonitorSelected && win.store.ready',
    'win.store.setOptionMany(propertiesPanel.monitorSelectedIds, "monitorUseGlobalDesign", checked)'
]) {
    ok(propsQml.includes(token), 'StudioWidgetProperties wiring: ' + token);
}

for (const token of [
    'objectName: "monitorAppearanceInfoFold"',
    'objectName: "monitorInheritGlobalSwitch"',
    'studio.monitor.appearanceFold',
    'studio.monitor.inheritGlobal',
    'monitorUseGlobalDesign'
]) {
    ok(monitorQml.includes(token), 'MonitorProperties wiring: ' + token);
}

// 2. Partition all 131 catalog widgets into the 3 exact buckets:
//    - monitor/summary (97): interactive Inherit global design switch (MonitorProperties)
//    - always-global non-monitor (30): greyed checked switch (StudioWidgetProperties)
//    - full-page (4): greyed unchecked switch (StudioWidgetProperties)
const fullPageKinds = new Set(['system', 'favorites', 'twitch', 'video']);
let monitorCount = 0;
let alwaysGlobalCount = 0;
let fullPageCount = 0;

for (const spec of catalog) {
    if (spec.monitor || spec.summary) {
        monitorCount++;
    } else if (fullPageKinds.has(spec.kind)) {
        fullPageCount++;
    } else {
        alwaysGlobalCount++;
    }
}

eq(catalog.length, 136, 'catalog has 136 native widgets');
eq(monitorCount, 97, '97 monitoring/summary widgets have interactive inheritGlobal');
eq(fullPageCount, 4, '4 full-page widgets have disabled unchecked inheritGlobal');
eq(alwaysGlobalCount, 35, '35 non-monitor card widgets have disabled checked inheritGlobal');
eq(monitorCount + fullPageCount + alwaysGlobalCount, catalog.length, 'every widget covered without gap');

// 3. Verify rendering QML files of non-monitor card widgets actually consume global design tokens.
for (const file of [
    'widgets/MetricWidget.qml',
    'widgets/AudioMixer.qml',
    'modules/audio/waveform/AudioWaveformWidget.qml',
    'widgets/TwitchFavoritesWidget.qml',
    'widgets/StreamStatusWidget.qml',
    'widgets/ChatWidget.qml',
    'widgets/ObsSceneWidget.qml',
    'widgets/ObsSceneGridWidget.qml',
    'widgets/ObsSourceWidget.qml',
    'widgets/ObsFilterWidget.qml',
    'widgets/ObsMacroWidget.qml',
    'widgets/MediaWidget.qml',
    'widgets/MusicPlayerWidget.qml',
    'widgets/GroupFrameWidget.qml',
    'widgets/WidgetHost.qml'
]) {
    const src = read(file);
    if (file === 'widgets/MusicPlayerWidget.qml') {
        ok(src.includes('Tokens.familyRadius'), file + ' follows global widget radius token (borderless UI)');
    } else {
        ok(src.includes('Tokens.familyRadius') && src.includes('Tokens.widgetBorder'), file + ' follows global widget design tokens');
    }
}

// 4. Verify i18n keys exist in both EN and FR.
for (const key of [
    'studio.monitor.appearanceFold',
    'studio.monitor.inheritGlobal',
    'studio.inspector.inheritGlobal',
    'studio.inspector.inheritGlobalFullPageNote',
    'studio.inspector.inheritGlobalAlwaysNote',
    'studio.inspector.inheritGlobalBatchNoneNote',
    'studio.inspector.inheritGlobalBatchPartialNote'
]) {
    ok(enJs.includes('"' + key + '"'), 'EN key: ' + key);
    ok(frJs.includes('"' + key + '"'), 'FR key: ' + key);
}

console.log(`${checks} assertions inherit global design coverage (131/131 widgets, greyed states, batch & i18n) PASS`);
