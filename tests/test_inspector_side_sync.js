'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.join(__dirname, '..');
const pagesSrc = fs.readFileSync(path.join(root, 'studio/StudioPages.qml'), 'utf8');
const propsSrc = fs.readFileSync(path.join(root, 'studio/StudioWidgetProperties.qml'), 'utf8');

let count = 0;
const ok = (v, msg) => { assert.ok(v, msg); count++; };

// 1. Bindings to win.* must remain readonly (never broken by direct assignment in toggle functions)
ok(pagesSrc.includes('readonly property bool inspectorOnLeft:'), 'inspectorOnLeft keeps reactive binding');
ok(pagesSrc.includes('readonly property bool inspectorCollapsed:'), 'inspectorCollapsed keeps reactive binding');
ok(pagesSrc.includes('readonly property bool pagesCollapsed:'), 'pagesCollapsed keeps reactive binding');

// 2. Late Core.Settings load or profile switch resyncs SplitView side and widths
ok(pagesSrc.includes('function syncInspectorSide()'), 'syncInspectorSide helper defined');
ok(pagesSrc.includes('onInspectorOnLeftChanged: syncInspectorSide()'), 'resyncs side when inspectorOnLeft changes after init');
ok(pagesSrc.includes('onInspectorCollapsedChanged:'), 'resyncs width when inspectorCollapsed changes after init');
ok(pagesSrc.includes('onPagesCollapsedChanged:'), 'resyncs width when pagesCollapsed changes after init');

// 3. Inspector arrow reflects actual physical side (inspectorMovedToLeft)
ok(pagesSrc.includes('inspectorOnLeft: editorPage.inspectorMovedToLeft'), 'StudioWidgetProperties receives physical side');

// 4. Arrow directions match physical side (right: collapse=arrow-right, expand=arrow-left)
ok(propsSrc.includes('iconFile: propertiesPanel.inspectorOnLeft ? "arrow-right.svg" : "arrow-left.svg"'), 'expand arrow direction');
ok(propsSrc.includes('propertiesPanel.inspectorOnLeft ? "icons/actions/arrow-left.svg" : "icons/actions/arrow-right.svg"'), 'collapse arrow direction');

console.log('Inspector side & collapse arrow init sync: ' + count + ' assertions PASS');
