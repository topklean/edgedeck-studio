'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const root = path.join(__dirname, '..');
const scope = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(root,'core/ChatIcons.js'),'utf8'),scope);
let count = 0;
function eq(a,b) { assert.equal(a,b); count++ }
function dims(w,h,size,maxWidth,expectedW,expectedH) {
  const d=scope.emoteDimensions(w,h,size,maxWidth);
  eq(d.width,expectedW); eq(d.height,expectedH);
}
dims(56,56,28,400,28,28);
dims(112,56,28,400,56,28);
dims(28,56,28,400,14,28);
dims(280,56,28,70,70,14);
dims(56,56,100,400,64,64);
dims(56,56,2,400,12,12);
dims(56,56,28,8,8,8);
for (const [w,h,s,m] of [[0,56,28,400],[56,0,28,400],[-1,56,28,400],[56,NaN,28,400],[Infinity,56,28,400],[56,56,NaN,400],[56,56,28,0],[56,56,28,Infinity]]) eq(scope.emoteDimensions(w,h,s,m),null);
for (let w=8;w<=160;w+=8) for (let h=8;h<=160;h+=8) for (const size of [12,28,64]) for (const max of [8,32,100,400]) {
  const d=scope.emoteDimensions(w,h,size,max);
  const f=Math.min(size/h,max/w);
  assert.ok(d.width>=1 && d.width<=max && d.height>=1 && d.height<=size);count++;
  assert.ok(Math.abs(d.width-w*f)<1 && Math.abs(d.height-h*f)<1);count++;
}
const emote='https://static-cdn.jtvnw.net/emoticons/v2/test/static/dark/2.0';
const pieces=[{text:'wide',url:emote},{text:' https://example.org'}];
const link=' <a href="'+scope.anchorFor('https://example.org')+'">https://example.org</a>';
eq(scope.render(pieces,'',{},28,400),'wide'+link);
eq(scope.render(pieces,'',{[emote]:{width:112,height:56}},28,400),'<img src="'+emote+'" width="56" height="28"/>'+link);
eq(scope.render(pieces,'',{[emote]:{width:28,height:56}},28,400),'<img src="'+emote+'" width="14" height="28"/>'+link);
eq(scope.render(pieces,'',{[emote]:{width:112,height:56}},28,32),'<img src="'+emote+'" width="32" height="16"/>'+link);
eq(scope.render(pieces,'',{[emote]:{width:0,height:56}},28,400),'wide'+link);
const qml=fs.readFileSync(path.join(root,'core/ChatMessageContent.qml'),'utf8');
for(const token of ['image.status === Image.Ready','width: image.sourceSize.width','height: image.sourceSize.height','ready[image.modelData]','Math.max(0, content.width - 8)','fillMode: Image.PreserveAspectFit'])eq(qml.includes(token),true);
eq(fs.readFileSync(path.join(root,'studio/StudioHeader.qml'),'utf8').includes('component StudioTab: T.TabButton'),true);
console.log(`${count} assertions passed (emote geometry, rendering, fallback and wiring)`);
