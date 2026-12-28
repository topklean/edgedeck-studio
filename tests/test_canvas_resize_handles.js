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
    'const bottomEdge = oy + oh',
    'return { wid: w.wid, gx: w.gx, gy: w.gy, gw: w.gw, gh: w.gh }',
    'const inX = Math.max(2, Math.min(6, bw * 0.22))',
    'const inY = Math.max(2, Math.min(6, bh * 0.22))'
]) ok(catalog.includes(token), 'Selection handles layer & resize behavior: ' + token);

// 3. Behavioral regression: hitResizeHandle leaves center of small widgets (e.g. note 4x3) free for drag while borders remain grabbable
const vm = require('node:vm');
const hitFnMatch = catalog.match(/function hitResizeHandle\(px, py\) \{[\s\S]*?\n            \}/);
ok(!!hitFnMatch, 'Extract hitResizeHandle function');
const smallWidget = { wid: 'w_note', pid: 'p1', kind: 'text', gx: 10, gy: 5, gw: 4, gh: 3 };
const ctx = {
    preview: { dragVisualActive: false, dragSettling: false },
    win: {
        store: {
            selectedWidgets: ['w_note'],
            selectedWidget: 'w_note',
            currentPage: 'p1',
            widget: () => smallWidget,
            spec: () => ({ mw: 2, mh: 2 })
        }
    },
    cell: 8,
    cellY: 8,
    resizeHandlesSpec: [
        { id: 'nw', fx: 0, fy: 0, dx: -1, dy: -1, cursor: 'nw' },
        { id: 'ne', fx: 1, fy: 0, dx: 1, dy: -1, cursor: 'ne' },
        { id: 'sw', fx: 0, fy: 1, dx: -1, dy: 1, cursor: 'sw' },
        { id: 'se', fx: 1, fy: 1, dx: 1, dy: 1, cursor: 'se' },
        { id: 'n',  fx: 0.5, fy: 0, dx: 0, dy: -1, cursor: 'n' },
        { id: 's',  fx: 0.5, fy: 1, dx: 0, dy: 1, cursor: 's' },
        { id: 'w',  fx: 0, fy: 0.5, dx: -1, dy: 0, cursor: 'w' },
        { id: 'e',  fx: 1, fy: 0.5, dx: 1, dy: 0, cursor: 'e' }
    ]
};
vm.runInNewContext(hitFnMatch[0], ctx);
// Widget rect: x=80..112 (bw=32), y=40..64 (bh=24), center=(96, 52)
assert.equal(ctx.hitResizeHandle(96, 52), null, 'Center of small widget must stay free for direct drag');
count++;
assert.equal(ctx.hitResizeHandle(80, 40).handleId, 'nw', 'Top-left corner handle still hits cleanly');
count++;
assert.equal(ctx.hitResizeHandle(116, 68).handleId, 'se', 'Outward corner padding (4 px outside se) still hits cleanly');
count++;

console.log(`${count} assertions 8-direction border-centered interactive resize handles PASS`);
