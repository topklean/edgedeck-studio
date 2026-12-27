'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.join(__dirname, '..');
const L = require('./helpers/layout')();

function loadModule(relPath) {
    const ctx = vm.createContext({});
    const src = fs.readFileSync(path.join(root, relPath), 'utf8').replace(/^\.pragma library\s*/m, '');
    vm.runInContext(src, ctx);
    return ctx;
}

const G = loadModule('widgets/ObsSceneGrid.js');
const plain = x => x === undefined ? undefined : JSON.parse(JSON.stringify(x));
let tests = 0;
function eq(a, b) { assert.deepEqual(plain(a), plain(b)); tests++; }
function ok(x, msg) { assert.ok(x, msg); tests++; }

// 1. Catalogue & layout integration
const spec = L.spec('obs_scene_grid');
ok(spec && spec.group === 'OBS' && spec.w === 18 && spec.h === 10 && spec.mw === 8 && spec.mh === 6, 'spec obs_scene_grid');
eq(L.overlayEligible('obs_scene_grid'), false);
eq(L.isBackdrop('obs_scene_grid'), false);
eq(L.isTwitchWidget('obs_scene_grid'), false);

// 2. Contract rules & defaults (strictly scalar M04 values)
eq(G.contract.kind, 'obs_scene_grid');
eq(G.contract.version, 1);
eq(JSON.parse(G.preferences('{}')), {
    layoutMode: 'grid',
    columns: 0,
    showHeader: true,
    showStatusBadges: true,
    compact: false,
    hiddenScenesJson: '[]'
});
eq(JSON.parse(G.preferences('invalid-json')), JSON.parse(G.preferences('{}')));

eq(G.contract.rules.layoutMode('grid'), 'grid');
eq(G.contract.rules.layoutMode('list'), 'list');
eq(G.contract.rules.layoutMode('cards'), undefined);

eq(G.contract.rules.columns(0), 0);
eq(G.contract.rules.columns(3), 3);
eq(G.contract.rules.columns(6), 6);
eq(G.contract.rules.columns(2.6), 3);
eq(G.contract.rules.columns(-1), undefined);
eq(G.contract.rules.columns(7), undefined);
eq(G.contract.rules.columns('3'), undefined);
eq(G.contract.rules.columns(NaN), undefined);

eq(G.contract.rules.showHeader(true), true);
eq(G.contract.rules.showHeader(false), false);
eq(G.contract.rules.showHeader('yes'), undefined);
eq(G.contract.rules.showStatusBadges(false), false);
eq(G.contract.rules.compact(true), true);

eq(G.contract.rules.hiddenScenesJson('["BG","Cam","BG","",123]'), '["BG","Cam"]');
eq(G.contract.rules.hiddenScenesJson('not-json'), undefined);
eq(G.contract.rules.hiddenScenesJson('{}'), undefined);
eq(G.contract.rules.hiddenScenesJson(['BG']), undefined); // must be scalar string for M04

// 3. Hidden scenes toggle & filtering
eq(G.parseHiddenScenes('["A","B","A",""]'), ['A', 'B']);
eq(G.parseHiddenScenes('corrupt'), []);
const h1 = G.toggleHiddenScene('[]', '[BG] Fond');
eq(h1, '["[BG] Fond"]');
const h2 = G.toggleHiddenScene(h1, 'Cam brute');
eq(h2, '["[BG] Fond","Cam brute"]');
const h3 = G.toggleHiddenScene(h2, '[BG] Fond');
eq(h3, '["Cam brute"]');
eq(G.toggleHiddenScene(h3, ''), '["Cam brute"]');

eq(G.filterVisibleScenes(['Intro', 'Jeu', '[BG]', 'Pause', 'Jeu'], '["[BG]"]'), ['Intro', 'Jeu', 'Pause']);
eq(G.filterVisibleScenes([], '["Intro"]'), []);
eq(G.filterVisibleScenes(null, '[]'), []);

// 4. Auto & fixed column computation
eq(G.computeColumns(400, 3, 2, false), 3); // fixed columns respected
eq(G.computeColumns(400, 6, 10, false), 6);
eq(G.computeColumns(360, 0, 6, false), 3); // auto fits 3 tiles of ~112px
eq(G.computeColumns(360, 0, 2, false), 2); // capped to itemCount in auto mode
eq(G.computeColumns(90, 0, 6, false), 1);  // narrow tile collapses to 1 column
eq(G.computeColumns(300, 0, 6, true), 3);  // compact fits more columns

// 5. Demo snapshot for passive Studio preview
const demo = G.demoSnapshot();
eq(demo.obs_connected, true);
ok(Array.isArray(demo.scenes) && demo.scenes.length >= 4, 'demo scenes populated');
ok(demo.scenes.includes(demo.current_scene), 'demo current_scene in scenes');
ok(demo.scenes.includes(demo.preview_scene) && demo.preview_scene !== demo.current_scene, 'demo preview_scene distinct');

// 6. M04 persistence round-trip via Layout.js
const doc = L.defaultConfig();
doc.widgets.push({
    ...L.findFree('obs_scene_grid', []),
    wid: 'w-grid',
    pid: 'page-1',
    kind: 'obs_scene_grid',
    pluginSettings: {
        version: 1,
        values: {
            layoutMode: 'list',
            columns: 4,
            showHeader: false,
            showStatusBadges: true,
            compact: true,
            hiddenScenesJson: '["[BG]"]'
        }
    }
});
const readState = L.readDashboard(JSON.stringify(doc));
const mockStore = {
    pluginSetting(wid, contract, key) {
        return L.pluginSetting(readState.preserved, wid, 'obs_scene_grid', contract, key);
    }
};
eq(JSON.parse(G.effective(mockStore, 'w-grid')), {
    layoutMode: 'list',
    columns: 4,
    showHeader: false,
    showStatusBadges: true,
    compact: true,
    hiddenScenesJson: '["[BG]"]'
});

// 7. Static QML & wiring assertions (including integer font.pixelSize invariant)
const widgetQml = fs.readFileSync(path.join(root, 'widgets/ObsSceneGridWidget.qml'), 'utf8');
const propsQml = fs.readFileSync(path.join(root, 'studio/StudioObsSceneGridProperties.qml'), 'utf8');
const catalogJs = fs.readFileSync(path.join(root, 'studio/StudioCatalog.js'), 'utf8');
const propsHostQml = fs.readFileSync(path.join(root, 'studio/StudioWidgetProperties.qml'), 'utf8');
const shellQml = fs.readFileSync(path.join(root, 'shell.qml'), 'utf8');

ok(widgetQml.includes('Design.EdgeButtonFace'), 'uses Design System EdgeButtonFace');
ok(widgetQml.includes('ObsDisconnectedBadge'), 'shows ObsDisconnectedBadge when offline');
ok(widgetQml.includes('MultiEffect'), 'desaturates when offline');
ok(widgetQml.includes('onClicked:'), 'handles clicks');
ok(widgetQml.includes('if (canActivate && !isCurrent) root.sceneRequested(modelData)'), 'does not re-trigger current scene');
ok(widgetQml.includes('interactive: !root.preview'), 'preview is strictly passive');
ok(!/font\.pixelSize\s*:\s*\d+\.\d+/.test(widgetQml), 'no fractional font.pixelSize in widget');
ok(!/font\.pixelSize\s*:\s*\d+\.\d+/.test(propsQml), 'no fractional font.pixelSize in properties');
ok(propsQml.includes('StudioFold'), 'uses StudioFold');
ok(propsQml.includes('StudioSwitch'), 'uses StudioSwitch');
ok(propsQml.includes('StudioComboBox'), 'uses StudioComboBox');
ok(catalogJs.includes('"obs_scene_grid"'), 'OBS brand icon registered');
ok(propsHostQml.includes('StudioObsSceneGridProperties'), 'Studio inspector wired');
ok(shellQml.includes('DeckCanvas {') && fs.readFileSync(path.join(root, 'core/DeckCanvas.qml'), 'utf8').includes('ObsSceneGrid.effective(canvasRoot.deckStore,widget.wid)'), 'shell.qml mounts DeckCanvas and binds obsSceneGridPrefs');

console.log(`${tests} assertions JS réussies (obs_scene_grid : contrat M04, colonnes, filtrage, persistance, QML).`);
