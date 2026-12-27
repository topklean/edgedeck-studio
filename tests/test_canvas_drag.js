'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

const read = p => fs.readFileSync(__dirname + '/../' + p, 'utf8');
const plain = v => JSON.parse(JSON.stringify(v));
const D = vm.createContext({});
vm.runInContext(read('core/CanvasDrag.js').replace(/^\.pragma library\s*/m, ''), D);

function verifyNonOverlapping(plan, allItems) {
    const map = Object.create(null);
    for (const it of allItems) map[it.wid] = {...it};
    for (const m of plan.moving) map[m.wid] = {...m};
    for (const p of plan.pushed) map[p.wid] = {...p};
    const rects = Object.values(map);
    for (let i = 0; i < rects.length; ++i) {
        assert.ok(D.inBounds(rects[i]), 'out of bounds: ' + JSON.stringify(rects[i]));
        for (let j = i + 1; j < rects.length; ++j)
            assert.ok(!D.overlaps(rects[i], rects[j]), 'overlap: ' + JSON.stringify([rects[i], rects[j]]));
    }
}

// 1. Free move on half-cell grid (0.5): no widget pushed.
const a = {wid:'a', gx:0, gy:0, gw:8, gh:6};
const b = {wid:'b', gx:20, gy:0, gw:8, gh:6};
const freePlan = D.resolveDrag([a], [a, b], 4.4, 2.6, 0.5);
assert.deepEqual(plain(freePlan.moving[0]), {wid:'a', gx:4.5, gy:2.5, gw:8, gh:6});
assert.equal(freePlan.pushed.length, 0);
verifyNonOverlapping(freePlan, [a, b]);

// 2. Dragging A directly onto adjacent sibling B automatically pushes/swaps B cleanly.
const bAdj = {wid:'b', gx:8, gy:0, gw:8, gh:6};
const pushPlan = D.resolveDrag([a], [a, bAdj], 8, 0, 0.5);
assert.deepEqual(plain(pushPlan.moving[0]), {wid:'a', gx:8, gy:0, gw:8, gh:6});
assert.equal(pushPlan.pushed.length, 1);
assert.equal(pushPlan.pushed[0].wid, 'b');
verifyNonOverlapping(pushPlan, [a, bAdj]);

// 3. Cascade push across 3 tiles in a row: dragging C(16,0) onto A(0,0) pushes A and B to the right.
const c = {wid:'c', gx:16, gy:0, gw:8, gh:6};
const cascadePlan = D.resolveDrag([c], [a, bAdj, c], -16, 0, 1);
assert.deepEqual(plain(cascadePlan.moving[0]), {wid:'c', gx:0, gy:0, gw:8, gh:6});
assert.ok(cascadePlan.pushed.length >= 1);
verifyNonOverlapping(cascadePlan, [a, bAdj, c]);

// 4. Multi-widget group drag pushing an obstacle cleanly.
const g1 = {wid:'g1', gx:0, gy:0, gw:8, gh:6};
const g2 = {wid:'g2', gx:8, gy:0, gw:8, gh:6};
const obs = {wid:'obs', gx:20, gy:0, gw:8, gh:6};
const groupPlan = D.resolveDrag([g1, g2], [g1, g2, obs], 10, 0, 0.5);
assert.equal(groupPlan.moving.length, 2);
verifyNonOverlapping(groupPlan, [g1, g2, obs]);

// 5. Fallback when canvas is completely full: returns safe original placement without overlap.
const full = {wid:'full', gx:8, gy:0, gw:56, gh:18};
const small = {wid:'small', gx:0, gy:0, gw:8, gh:18};
const tightPlan = D.resolveDrag([small], [small, full], 20, 0, 1);
verifyNonOverlapping(tightPlan, [small, full]);

// 6. Backdrop group_frame does not block or get pushed by foreground widgets (and vice versa).
const frame = {wid:'gf1', kind:'group_frame', gx:0, gy:0, gw:24, gh:12};
const tile = {wid:'w1', kind:'obs_scene', gx:26, gy:0, gw:8, gh:6};
const ontoFrame = D.resolveDrag([tile], [frame, tile], -24, 2, 0.5);
assert.deepEqual(plain(ontoFrame.moving[0]), {wid:'w1', gx:2, gy:2, gw:8, gh:6});
assert.equal(ontoFrame.pushed.length, 0);
const frameBehind = D.resolveDrag([frame], [frame, tile], 20, 0, 0.5);
assert.deepEqual(plain(frameBehind.moving[0]), {wid:'gf1', gx:20, gy:0, gw:24, gh:12});
assert.equal(frameBehind.pushed.length, 0);

console.log('CanvasDrag auto-push, cascade, nearest-target fallback, backdrop layer and non-overlap PASS');
