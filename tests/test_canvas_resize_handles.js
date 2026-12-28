'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.resolve(__dirname, '..');
const catalog = fs.readFileSync(path.join(root, 'studio/StudioCanvasCatalog.qml'), 'utf8');

let count = 0;
function ok(v, m) { assert.ok(v, m); count++; }

// 1. All 8 directional handles defined with proper Qt cursor shapes
for (const token of [
    '{ id: "nw", fx: 0, fy: 0, dx: -1, dy: -1, cursor: Qt.SizeFDiagCursor }',
    '{ id: "ne", fx: 1, fy: 0, dx: 1, dy: -1, cursor: Qt.SizeBDiagCursor }',
    '{ id: "sw", fx: 0, fy: 1, dx: -1, dy: 1, cursor: Qt.SizeBDiagCursor }',
    '{ id: "se", fx: 1, fy: 1, dx: 1, dy: 1, cursor: Qt.SizeFDiagCursor }',
    '{ id: "n",  fx: 0.5, fy: 0, dx: 0, dy: -1, cursor: Qt.SizeVerCursor }',
    '{ id: "s",  fx: 0.5, fy: 1, dx: 0, dy: 1, cursor: Qt.SizeVerCursor }',
    '{ id: "w",  fx: 0, fy: 0.5, dx: -1, dy: 0, cursor: Qt.SizeHorCursor }',
    '{ id: "e",  fx: 1, fy: 0.5, dx: 1, dy: 0, cursor: Qt.SizeHorCursor }'
]) ok(catalog.includes(token), 'Resize handle spec: ' + token);

// 2. Border-centered unclipped layer, hidden during drag, hover/active scale + glow
for (const token of [
    'objectName: "studioSelectionHandlesLayer"',
    'visible: !!selectedItem && !preview.dragVisualActive && !preview.dragSettling',
    'x: Math.round(modelData.fx * selectionHandlesLayer.width - width / 2)',
    'y: Math.round(modelData.fy * selectionHandlesLayer.height - height / 2)',
    'scale: handleItem.isActive ? 1.32 : handleItem.isHovered ? 1.24 : 1.0',
    'objectName: "canvasResizeHandle_" + modelData.id',
    'cursorShape: preview.cursorForHandle(handleItem.modelData.id)',
    'cursorShape: mode === "resize" ? preview.cursorForHandle(preview.activeHandleId)',
    'const rightEdge = ox + ow',
    'const bottomEdge = oy + oh'
]) ok(catalog.includes(token), 'Selection handles layer & resize behavior: ' + token);

console.log(`${count} assertions 8-direction border-centered interactive resize handles PASS`);
