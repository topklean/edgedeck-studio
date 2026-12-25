'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

const read = p => fs.readFileSync(__dirname + '/../' + p, 'utf8');
const H = vm.createContext({});
vm.runInContext(read('core/UndoHistory.js').replace(/^\.pragma library\s*/m, ''), H);

assert.equal(H.MAX_STEPS, 10);

// Empty undo/redo returns null.
let state = H.create('s0');
assert.equal(state.past.length, 0);
assert.equal(state.present, 's0');
assert.equal(state.future.length, 0);
assert.equal(H.undo(state), null);
assert.equal(H.redo(state), null);

// Identical snapshot does not create a duplicate history entry.
state = H.push(state, 's0');
assert.equal(state.past.length, 0);

// Push 14 distinct edits: history keeps at most 10 past entries (s4..s13).
for (let i = 1; i <= 14; ++i) state = H.push(state, 's' + i);
assert.equal(state.present, 's14');
assert.equal(state.past.length, 10);
assert.equal(state.past[0], 's4');
assert.equal(state.past[9], 's13');
assert.equal(state.future.length, 0);

// Undo 3 times -> present becomes s11, future holds [s12, s13, s14].
for (const expected of ['s13', 's12', 's11']) {
    const res = H.undo(state);
    assert.ok(res);
    assert.equal(res.snapshot, expected);
    state = res.state;
}
assert.equal(state.present, 's11');
assert.equal(state.past.length, 7);
assert.deepEqual([...state.future], ['s12', 's13', 's14']);

// Redo 2 times -> present becomes s13.
let r1 = H.redo(state);
assert.equal(r1.snapshot, 's12');
state = r1.state;
let r2 = H.redo(state);
assert.equal(r2.snapshot, 's13');
state = r2.state;
assert.deepEqual([...state.future], ['s14']);

// Non-undoable navigation (replacePresent) preserves past and future stacks.
state = H.replacePresent(state, 's13-page2');
assert.equal(state.present, 's13-page2');
assert.equal(state.past.length, 9);
assert.deepEqual([...state.future], ['s14']);

// New edit clears future branch.
state = H.push(state, 's15-new');
assert.equal(state.present, 's15-new');
assert.equal(state.past.length, 10);
assert.equal(state.future.length, 0);

// Undo all 10 steps then fail on 11th.
for (let k = 0; k < 10; ++k) {
    const step = H.undo(state);
    assert.ok(step);
    state = step.state;
}
assert.equal(state.past.length, 0);
assert.equal(H.undo(state), null);
assert.equal(state.future.length, 10);

// Verify UndoHistory comparableSnapshot & needsSave (dirty state across edits/deletions/undo/redo)
const baseDoc = JSON.stringify({schemaVersion: 1, currentPage: 'page-1', pages: [{pid: 'page-1', name: 'P1'}], widgets: [{wid: 'w1'}]});
const navDoc = JSON.stringify({schemaVersion: 1, currentPage: 'page-2', pages: [{pid: 'page-1', name: 'P1'}], widgets: [{wid: 'w1'}]});
const deletedDoc = JSON.stringify({schemaVersion: 1, currentPage: 'page-1', pages: [{pid: 'page-1', name: 'P1'}], widgets: []});
const savedCmp = H.comparableSnapshot(baseDoc);
let dState = H.create(baseDoc, 10);
assert.equal(H.needsSave(dState, savedCmp), false);
// Page navigation alone must not require saving
dState = H.replacePresent(dState, navDoc);
assert.equal(H.needsSave(dState, savedCmp), false);
// Deleting a widget marks state as needing save
dState = H.push(dState, deletedDoc);
assert.equal(H.needsSave(dState, savedCmp), true);
// Undoing the deletion clears the need to save
const undoneDel = H.undo(dState);
dState = undoneDel.state;
assert.equal(H.needsSave(dState, savedCmp), false);
// Redoing the deletion requires saving again
const redoneDel = H.redo(dState);
dState = redoneDel.state;
assert.equal(H.needsSave(dState, savedCmp), true);
// After explicit commitSave at deletedDoc, undoing requires saving again
const savedAfterDel = H.comparableSnapshot(deletedDoc);
assert.equal(H.needsSave(dState, savedAfterDel), false);
dState = H.undo(dState).state;
assert.equal(H.needsSave(dState, savedAfterDel), true);
dState = H.redo(dState).state;
assert.equal(H.needsSave(dState, savedAfterDel), false);

console.log('UndoHistory 10-step stack, dedup, replacePresent, dirty state and undo/redo PASS');
