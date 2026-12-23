'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

const read = p => fs.readFileSync(__dirname + '/../' + p, 'utf8');
const ctx = vm.createContext({});
vm.runInContext(read('studio/PageReorder.js').replace(/^\.pragma library\s*/m, ''), ctx);

const rowHeight = 40;
const spacing = 6;
const stride = rowHeight + spacing; // 46

// Slot detection across 4 rows (indices 0..3, slots 0..4).
assert.equal(ctx.slotForY(-20, 4, stride), 0);
assert.equal(ctx.slotForY(0, 4, stride), 0);
assert.equal(ctx.slotForY(22, 4, stride), 0);
assert.equal(ctx.slotForY(24, 4, stride), 1);
assert.equal(ctx.slotForY(68, 4, stride), 1);
assert.equal(ctx.slotForY(70, 4, stride), 2);
assert.equal(ctx.slotForY(115, 4, stride), 3);
assert.equal(ctx.slotForY(165, 4, stride), 4);
assert.equal(ctx.slotForY(999, 4, stride), 4);
assert.equal(ctx.slotForY(50, 0, stride), 0);

// Target index mapping for ListModel.move(from, to, 1).
// Dropping before or immediately after the source row is a no-op (-1).
assert.equal(ctx.targetIndexForSlot(0, 0, 4), -1);
assert.equal(ctx.targetIndexForSlot(0, 1, 4), -1);
assert.equal(ctx.targetIndexForSlot(0, 2, 4), 1);
assert.equal(ctx.targetIndexForSlot(0, 3, 4), 2);
assert.equal(ctx.targetIndexForSlot(0, 4, 4), 3);

assert.equal(ctx.targetIndexForSlot(2, 0, 4), 0);
assert.equal(ctx.targetIndexForSlot(2, 1, 4), 1);
assert.equal(ctx.targetIndexForSlot(2, 2, 4), -1);
assert.equal(ctx.targetIndexForSlot(2, 3, 4), -1);
assert.equal(ctx.targetIndexForSlot(2, 4, 4), 3);

assert.equal(ctx.targetIndexForSlot(0, 1, 1), -1);
assert.equal(ctx.targetIndexForSlot(-1, 2, 4), -1);
assert.equal(ctx.targetIndexForSlot(4, 0, 4), -1);

// Indicator center sits strictly centered in the 6px gap between rows.
assert.equal(ctx.indicatorCenterY(0, 4, rowHeight, spacing), 3);
assert.equal(ctx.indicatorCenterY(1, 4, rowHeight, spacing), 43); // between [0..40] and [46..86]
assert.equal(ctx.indicatorCenterY(2, 4, rowHeight, spacing), 89); // between [46..86] and [92..132]
assert.equal(ctx.indicatorCenterY(3, 4, rowHeight, spacing), 135);
assert.equal(ctx.indicatorCenterY(4, 4, rowHeight, spacing), 181);

// 50% threshold target index and sibling row shift helpers for dynamic gap opening.
assert.equal(ctx.targetIndexForTopY(-10, 4, stride), 0);
assert.equal(ctx.targetIndexForTopY(0, 4, stride), 0);
assert.equal(ctx.targetIndexForTopY(22, 4, stride), 0);
assert.equal(ctx.targetIndexForTopY(23, 4, stride), 1); // 50% of stride=46 switches to slot 1
assert.equal(ctx.targetIndexForTopY(68, 4, stride), 1);
assert.equal(ctx.targetIndexForTopY(69, 4, stride), 2); // 50% toward slot 2
assert.equal(ctx.targetIndexForTopY(115, 4, stride), 3);
assert.equal(ctx.targetIndexForTopY(200, 4, stride), 3);

// Moving row 0 down to target 2 shifts rows 1 and 2 upward by -stride.
assert.equal(ctx.rowShiftY(0, 0, 2, stride), 0);
assert.equal(ctx.rowShiftY(1, 0, 2, stride), -stride);
assert.equal(ctx.rowShiftY(2, 0, 2, stride), -stride);
assert.equal(ctx.rowShiftY(3, 0, 2, stride), 0);

// Moving row 2 up to target 0 shifts rows 0 and 1 downward by +stride.
assert.equal(ctx.rowShiftY(0, 2, 0, stride), stride);
assert.equal(ctx.rowShiftY(1, 2, 0, stride), stride);
assert.equal(ctx.rowShiftY(2, 2, 0, stride), 0);
assert.equal(ctx.rowShiftY(3, 2, 0, stride), 0);

// Same origin and target never shifts any row.
for (let i = 0; i < 4; ++i) assert.equal(ctx.rowShiftY(i, 1, 1, stride), 0);

// Static wiring checks on StudioPageList.qml, StudioPreferences.qml and DashboardStore.qml.
const qml = read('studio/StudioPageList.qml');
for (const token of [
    'import "PageReorder.js" as PageReorder',
    'objectName: "pageActionBar"',
    'objectName: "newPageButton"',
    'objectName: "duplicatePageButton"',
    'objectName: "movePageUpButton"',
    'objectName: "movePageDownButton"',
    'objectName: "deletePageButton"',
    'objectName: "pageOriginShadow"',
    'objectName: "pageTargetShadow"',
    'objectName: "pageDragHandle_" + pageRow.pid',
    'objectName: "pageHoverActions_" + pageRow.pid',
    'objectName: "pageRowDuplicate_" + pageRow.pid',
    'objectName: "pageRowMoveDown_" + pageRow.pid',
    'objectName: "pageRowMoveUp_" + pageRow.pid',
    'objectName: "pageRowDelete_" + pageRow.pid',
    'objectName: "pageRenameButton_" + pageRow.pid',
    'objectName: "pageInlineRenameField_" + pageRow.pid',
    'objectName: "pageDragGhost"',
    'objectName: "pageRowVisual_" + pageRow.pid',
    'readonly property bool listScrollable: pageList.contentHeight > pageList.height + 1',
    'boundsBehavior: Flickable.StopAtBounds',
    'win.pageHoverActionsDelayMs',
    'id: dragStartAnim',
    'id: settleAnim',
    'Easing.OutBack',
    'move: Transition {',
    'moveDisplaced: Transition {',
    'win.store.movePageTo(pid, target)',
    'win.store.renamePage(value, pid)',
    'win.store.duplicatePage(targetPid)',
    'ListView.delayRemove:',
]) {
    assert.ok(qml.includes(token), 'Missing token in StudioPageList.qml: ' + token);
}
assert.ok(!qml.includes('Nom de la page'), 'Legacy bottom rename field should be removed');
assert.ok(!qml.includes('Ajoute une page de monitoring sans remplacer les autres.'), 'Monitoring helper text should be removed');
assert.ok(!qml.includes('StudioSmallText'), 'Bottom helper texts should stay removed');
assert.ok(qml.indexOf('id: pageActionBar') < qml.indexOf('id: pageListContainer'), 'Quick action bar must sit above page list');

const prefs = read('studio/StudioPreferences.qml');
assert.ok(prefs.includes('property int hoverActionsDelayMs: 2000'));
assert.ok(prefs.includes('property alias hoverActionsDelayMs: settings.hoverActionsDelayMs'));

const store = read('core/DashboardStore.qml');
assert.ok(store.includes('function renamePage(value, id)'));
assert.ok(store.includes('function duplicatePage(id)'));

console.log('Studio page drag-and-drop reorder, shadows, settle animation, hidden delay config and inline rename PASS');
