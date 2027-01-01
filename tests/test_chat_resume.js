'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const root = path.join(__dirname, '..');
const source = fs.readFileSync(path.join(root, 'core/ChatGesture.qml'), 'utf8');
let checks = 0;
function eq(a, b) { assert.equal(a, b); checks++; }
// Execute the actual QML JavaScript function bodies with a simulated view.
function fn(name) {
  const start = source.indexOf('function ' + name + '(');
  assert.ok(start >= 0, name);
  const open = source.indexOf('{', start);
  let depth = 1, end = open + 1;
  for (; depth && end < source.length; end++) {
    if (source[end] === '{') depth++;
    if (source[end] === '}') depth--;
  }
  assert.equal(depth, 0);
  return source.slice(start, end);
}
const queued = [];
let tailCalls = 0;
const ctx = vm.createContext({ pendingMessages: 0, followTail: true, pressed: false,
  tailQueued: false, selection: {visible: false, close() {this.visible = false;}},
  view: {count: 100, positionViewAtEnd() {tailCalls++;}},
  Qt: {callLater(f) {queued.push(f);}} });
for (const name of ['recordMessages', 'resumeLive', 'scheduleTail', 'resetTail']) vm.runInContext(fn(name), ctx);
function flush() { while (queued.length) queued.shift()(); }
ctx.recordMessages(100, 100); eq(ctx.pendingMessages, 0);
ctx.followTail = false;
for (let i = 1; i <= 1050; i++) {
  // Append then remove old row; net count is constant.
  ctx.recordMessages(100, 100); ctx.scheduleTail(); flush();
  eq(ctx.pendingMessages, i); eq(tailCalls, 0);
}
ctx.resumeLive(); eq(ctx.pendingMessages, 0); eq(ctx.followTail, true); eq(queued.length, 1);
flush(); eq(tailCalls, 1);
ctx.followTail = false; ctx.recordMessages(100, 104); eq(ctx.pendingMessages, 5);
ctx.recordMessages(10, 9); eq(ctx.pendingMessages, 5);
ctx.recordMessages(0, 10000); eq(ctx.pendingMessages, 10000);
ctx.selection.visible = true; ctx.resetTail(); eq(ctx.selection.visible, false); eq(ctx.pendingMessages, 0); eq(ctx.followTail, true); flush(); eq(tailCalls, 2);
ctx.followTail = false; ctx.recordMessages(0, 0); ctx.view.count = 0; ctx.scheduleTail(); flush(); eq(ctx.pendingMessages, 0); eq(ctx.followTail, true); eq(tailCalls, 2);
ctx.view.count = 100; ctx.pressed = true; ctx.scheduleTail(); eq(queued.length, 0); ctx.pressed = false; ctx.scheduleTail(); flush(); eq(tailCalls, 3);
for (const token of ['function onRowsInserted(parentIndex, first, last)', 'gesture.recordMessages(first, last)', 'onFollowTailChanged: if (followTail) pendingMessages = 0', 'if (vertical) followTail = nearEnd()', 'followTail = nearEnd()', 'visible: gesture.visible && !gesture.followTail && gesture.pendingMessages > 0', '&& !selection.visible', 'onClicked: gesture.resumeLive()', 'gesture.pendingMessages > 999', 'anchors.bottom: parent.bottom', 'highlighted: true']) eq(source.includes(token), true);
for (const name of ['widgets/ChatWidget.qml','pages/TwitchPage.qml','modules/twitch/TwitchChat.qml']) {
  const s = fs.readFileSync(path.join(root,name),'utf8');
  eq(/ChatGesture\s*\{\s*id:\s*chatGestures\b/.test(s), true);
  eq(s.includes('chatGestures.scheduleTail()'), true);
  eq(s.includes('chatGestures.resetTail()'), true);
}
eq(fs.readFileSync(path.join(root,'studio/StudioHeader.qml'),'utf8').includes('component StudioTab: T.TabButton'), true);
console.log(`${checks} assertions passed (actual QML JS functions with simulated model/view and static wiring; no QML runtime)`);
