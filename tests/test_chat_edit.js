const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const assert = require('node:assert/strict');
const root = path.join(__dirname, '..');
const scope = vm.createContext({});
for (const name of ['core/Swipe.js', 'core/PropertyEdit.js']) vm.runInContext(fs.readFileSync(path.join(root,name),'utf8'),scope);
let count=0;
function eq(a,b) { assert.equal(a,b); count++; }
for (const [low,high] of [[0,63],[0,17],[1,64],[1,18],[10,80]]) {
  for(let n=low-3;n<=high+3;n++) eq(scope.integer(String(n),low,high),n>=low&&n<=high?n:null);
  for(const x of ['', ' ', '1.2','1e1','0x10','12abc','--1','Infinity','9007199254740993']) eq(scope.integer(x,low,high),null);
  eq(scope.integer('  '+high+'  ',low,high),high);
}
for(let x=-15;x<=15;x++) for(let y=-15;y<=15;y++) {
  const expected=Math.max(Math.abs(x),Math.abs(y))<6?0:Math.abs(x)>Math.abs(y)?1:-1;
  eq(scope.lockedAxis(0,x,y),expected);
  eq(scope.lockedAxis(1,x,y),1);
  eq(scope.lockedAxis(-1,x,y),-1);
}
for(const direction of [-1,1]) for(const fraction of [.24,.25,.26]) {
  const p=scope.position(1,-direction*fraction*1280,1280,3);
  eq(scope.destination(1,p,3),fraction>=.25?1+direction:1);
}
for(const name of ['widgets/ChatWidget.qml','pages/TwitchPage.qml','modules/twitch/TwitchChat.qml']) {
  const s=fs.readFileSync(path.join(root,name),'utf8');
  eq(s.includes('ChatGesture {'),true);
  eq(s.includes('interactive: false'),true);
  eq(s.includes('chatGestures.scheduleTail()'),true);
}
const studio=fs.readFileSync(path.join(root,'studio/StudioWidgetProperties.qml'),'utf8');
for(const role of ['gx','gy','gw','gh','fontSize','label','path']) eq(studio.includes('roleName:"'+role+'"'),true);
console.log(`${count} assertions passed (logic and static wiring; no QML runtime)`);
