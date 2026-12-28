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

// 50% threshold target index (legacy 3-arg fallback and origin-preserving 4-arg mode).
assert.equal(ctx.targetIndexForTopY(-10, 4, stride), 0);
assert.equal(ctx.targetIndexForTopY(0, 4, stride), 0);
assert.equal(ctx.targetIndexForTopY(22, 4, stride), 0);
assert.equal(ctx.targetIndexForTopY(23, 4, stride), 1); // 50% of stride=46 switches to slot 1
assert.equal(ctx.targetIndexForTopY(68, 4, stride), 1);
assert.equal(ctx.targetIndexForTopY(69, 4, stride), 2); // 50% toward slot 2
assert.equal(ctx.targetIndexForTopY(115, 4, stride), 3);
assert.equal(ctx.targetIndexForTopY(200, 4, stride), 3);

// Origin-preserving targetVisualSlot and targetIndexForTopY(..., fromIndex).
assert.equal(ctx.targetVisualSlot(0, 0), 0);
assert.equal(ctx.targetVisualSlot(0, 1), 2);
assert.equal(ctx.targetVisualSlot(0, 2), 3);
assert.equal(ctx.targetVisualSlot(0, 3), 4);
assert.equal(ctx.targetVisualSlot(2, 0), 0);
assert.equal(ctx.targetVisualSlot(2, 1), 1);
assert.equal(ctx.targetVisualSlot(2, 2), 2);
assert.equal(ctx.targetVisualSlot(2, 3), 4);

// Dragging row 0 down: slots 0 and 1 stay at origin (row 1 never fills slot 0); slot 2 opens targetIndex 1.
assert.equal(ctx.targetIndexForTopY(0, 4, stride, 0), 0);
assert.equal(ctx.targetIndexForTopY(46, 4, stride, 0), 0);
assert.equal(ctx.targetIndexForTopY(68, 4, stride, 0), 0);
assert.equal(ctx.targetIndexForTopY(69, 4, stride, 0), 1);
assert.equal(ctx.targetIndexForTopY(115, 4, stride, 0), 2);
assert.equal(ctx.targetIndexForTopY(161, 4, stride, 0), 3);
assert.equal(ctx.targetIndexForTopY(240, 4, stride, 0), 3);

// Dragging row 2 up/down: slots 0..1 map directly; slots 2..3 stay at origin; slot 4 opens targetIndex 3.
assert.equal(ctx.targetIndexForTopY(0, 4, stride, 2), 0);
assert.equal(ctx.targetIndexForTopY(68, 4, stride, 2), 1);
assert.equal(ctx.targetIndexForTopY(69, 4, stride, 2), 2);
assert.equal(ctx.targetIndexForTopY(138, 4, stride, 2), 2);
assert.equal(ctx.targetIndexForTopY(161, 4, stride, 2), 3);

// Moving row 0 down to target 2 keeps origin slot 0 empty: rows 1 and 2 stay put, row 3 shifts +stride.
assert.equal(ctx.rowShiftY(0, 0, 2, stride), 0);
assert.equal(ctx.rowShiftY(1, 0, 2, stride), 0);
assert.equal(ctx.rowShiftY(2, 0, 2, stride), 0);
assert.equal(ctx.rowShiftY(3, 0, 2, stride), stride);

// Moving row 2 up to target 0 keeps origin slot 2 empty: row 0 shifts +stride, row 1 skips slot 2 (+2*stride), row 3 shifts +stride.
assert.equal(ctx.rowShiftY(0, 2, 0, stride), stride);
assert.equal(ctx.rowShiftY(1, 2, 0, stride), 2 * stride);
assert.equal(ctx.rowShiftY(2, 2, 0, stride), 0);
assert.equal(ctx.rowShiftY(3, 2, 0, stride), stride);

// Moving row 2 up to target 1: row 0 stays put, row 1 skips origin slot 2 (+2*stride), row 3 shifts +stride.
assert.equal(ctx.rowShiftY(0, 2, 1, stride), 0);
assert.equal(ctx.rowShiftY(1, 2, 1, stride), 2 * stride);
assert.equal(ctx.rowShiftY(2, 2, 1, stride), 0);
assert.equal(ctx.rowShiftY(3, 2, 1, stride), stride);

// Same origin and target never shifts any row.
for (let i = 0; i < 4; ++i) assert.equal(ctx.rowShiftY(i, 1, 1, stride), 0);

// Exhaustive invariant across count 2..5: no sibling ever occupies originSlot or targetVisualSlot,
// sibling visual order stays strictly increasing, and all visual slots are partitioned cleanly.
for (let count = 2; count <= 5; ++count) {
    for (let from = 0; from < count; ++from) {
        for (let target = 0; target < count; ++target) {
            const targetSlot = ctx.targetVisualSlot(from, target);
            const occupied = [];
            for (let i = 0; i < count; ++i) {
                if (i === from) continue;
                const shift = ctx.rowShiftY(i, from, target, stride);
                assert.equal(shift % stride, 0);
                const visualSlot = i + shift / stride;
                assert.notEqual(visualSlot, from, `Sibling ${i} filled origin ${from} (target=${target})`);
                if (target !== from) {
                    assert.notEqual(visualSlot, targetSlot, `Sibling ${i} filled targetSlot ${targetSlot}`);
                    assert.ok(visualSlot >= 0 && visualSlot <= count);
                } else {
                    assert.ok(visualSlot >= 0 && visualSlot < count);
                }
                if (occupied.length > 0) {
                    assert.ok(visualSlot > occupied[occupied.length - 1], 'Sibling visual order must remain increasing');
                }
                occupied.push(visualSlot);
            }
            const expectedCount = target === from ? count : count + 1;
            const emptySlots = new Set(target === from ? [from] : [from, targetSlot]);
            assert.equal(occupied.length + emptySlots.size, expectedCount);
        }
    }
}

// Static wiring checks on StudioPageList.qml, StudioPreferences.qml and DashboardStore.qml.
const qml = read('studio/StudioPageList.qml');
for (const token of [
    'import "PageReorder.js" as PageReorder',
    'PageReorder.targetVisualSlot(',
    'readonly property int dragTargetVisualSlot:',
    'footer: Item {',
    'objectName: "pageActionBar"',
    'objectName: "newPageButton"',
    'objectName: "duplicatePageButton"',
    'objectName: "movePageUpButton"',
    'objectName: "movePageDownButton"',
    'objectName: "deletePageButton"',
    'objectName: "pageOriginShadow"',
    'objectName: "pageTargetShadow"',
    'layer.enabled: pageRow.isDragged',
    'saturation: -0.75',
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
    'objectName: "pageDragGhostThumb"',
    'objectName: "pageDragGhostIcon"',
]) {
    assert.ok(qml.includes(token), 'Missing token in StudioPageList.qml: ' + token);
}
assert.ok(!qml.includes('StudioPalette.mix(listPanel.editorColors.bg, "#000000"'), 'Origin drag card should use a tinted darker fill, not crushed black');
assert.ok(qml.includes('to: 0.55'), 'Dragged full-button ghost should animate to ~55% opacity');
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

// Parity checks on StreamDeckPagesEditor.qml page drag & drop animations and visuals.
const sdQml = read('modules/streamdeck/StreamDeckPagesEditor.qml');
for (const token of [
    'id: sdPageDragStartAnim',
    'id: sdPageSettleAnim',
    'objectName: "sdPageDragGhost"',
    'objectName: "sdPageDragGhostThumb"',
    'transformOrigin: Item.Center',
    'visible: sdPageListWrap.dragVisualActive',
    'color: sdPageListWrap.dragSelected ? editor.colors.selected : editor.colors.surface',
    'border.width: 1.5',
    'to: 0.94',
    'easing.overshoot: 2.2',
    'easing.overshoot: 1.8',
    'function cancelDragImmediately()',
    'color: pageRow.isDragged',
    'sdPageListWrap.dragUsedKeys + " / " + sdPageListWrap.dragTotalKeys',
]) {
    assert.ok(sdQml.includes(token), 'Missing parity token in StreamDeckPagesEditor.qml: ' + token);
}
const sdStartIdx = sdQml.indexOf('id: sdPageDragStartAnim');
const sdSettleIdx = sdQml.indexOf('id: sdPageSettleAnim');
assert.ok(sdStartIdx > 0 && sdSettleIdx > sdStartIdx, 'Stream Deck drag animations must be defined');
const sdStartBlock = sdQml.slice(sdStartIdx, sdSettleIdx);
assert.ok(!sdStartBlock.includes('to: 1.02'), 'Stream Deck drag ghost must shrink to 0.94, never grow to 1.02');
assert.ok(sdStartBlock.includes('to: 0.55') && sdStartBlock.includes('duration: 100'), 'Stream Deck drag start opacity must match Deck');
assert.ok(sdStartBlock.includes('to: 0.94') && sdStartBlock.includes('duration: 150') && sdStartBlock.includes('Easing.OutBack'), 'Stream Deck drag start scale must match Deck');
const sdSettleBlock = sdQml.slice(sdSettleIdx, sdQml.indexOf('onFinished: sdPageListWrap.completeSettle()', sdSettleIdx));
assert.ok(sdSettleBlock.includes('duration: 120') && sdSettleBlock.includes('duration: 140') && sdSettleBlock.includes('duration: 110'), 'Stream Deck settle durations must match Deck');
assert.ok(sdSettleBlock.includes('to: 1.0') && !sdSettleBlock.includes('to: 0.0'), 'Stream Deck settle opacity must solidify to 1.0 like Deck');

console.log('Studio page drag-and-drop reorder, shadows, settle animation, hidden delay config and inline rename PASS');
