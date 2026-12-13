'use strict';
const assert = require('node:assert/strict'), fs = require('node:fs'), vm = require('node:vm'), path = require('node:path');
const read = f => fs.readFileSync(path.join(__dirname, '..', f), 'utf8');
const qml = require('./helpers/module_sources').twitchSources();
assert.match(qml, /VideoPanGesture\s*\{/);
const P = vm.createContext({}); vm.runInContext(read('core/VideoPan.js'), P);
const S = vm.createContext({}); vm.runInContext(read('core/Swipe.js'), S);
let count = 0;
function eq(a,b) { assert.equal(a,b); count++; }
function near(a,b) { assert.ok(Math.abs(a-b) < 1e-8, `${a} != ${b}`); count++; }
const y = P.geometry(800, 360, 1920, 1080, true);
near(y.width,800); near(y.height,450); eq(y.xLimit,0); near(y.yLimit,45);
const x = P.geometry(400, 360, 1920, 1080, true);
near(x.width,640); near(x.height,360); near(x.xLimit,120); eq(x.yLimit,0);
for (const [w,h,sw,sh] of [[640,360,1920,1080],[800,360,0,1080],[800,360,1920,0],[0,360,1920,1080],[800,360,NaN,1080]]) {
    const g=P.geometry(w,h,sw,sh,true); eq(g.xLimit,0); eq(g.yLimit,0); eq(g.width,w); eq(g.height,h);
}
for (const w of [120,240,400,640,800,1024,1280]) for (const h of [100,270,360,720])
for (const [sw,sh] of [[1920,1080],[720,1280],[1024,768],[640,640],[2560,1080]]) {
    const g=P.geometry(w,h,sw,sh,true);
    assert.ok(g.width>=w && g.height>=h); count++;
    near(g.width/g.height,sw/sh); assert.ok(!g.xLimit || !g.yLimit); count++;
    for (const delta of [-10000,-10,0,10,10000]) {
        const dx=P.clamp(delta,g.xLimit), dy=P.clamp(delta,g.yLimit);
        assert.ok(-g.xLimit+dx <= 1e-8 && -g.xLimit+dx+g.width >= w-1e-8); count++;
        assert.ok(-g.yLimit+dy <= 1e-8 && -g.yLimit+dy+g.height >= h-1e-8); count++;
    }
    const fit=P.geometry(w,h,sw,sh,false); eq(fit.width,w); eq(fit.height,h); eq(fit.xLimit,0); eq(fit.yLimit,0);
}
eq(P.clamp(99,45),45); eq(P.clamp(-99,45),-45); eq(P.clamp(44,0),0); eq(P.clamp(NaN,45),0);
eq(P.action(1,x.xLimit,x.yLimit),'panX'); eq(P.action(-1,x.xLimit,x.yLimit),'ignore');
eq(P.action(1,y.xLimit,y.yLimit),'swipe'); eq(P.action(-1,y.xLimit,y.yLimit),'panY');
eq(P.action(1,0,0),'swipe'); eq(P.action(-1,0,0),'ignore'); eq(P.action(0,0,0),'pending');
eq(S.lockedAxis(0,2,2),0); eq(S.lockedAxis(0,3,10),-1); eq(S.lockedAxis(-1,100,2),-1);
// Exercise the real QML gesture functions with a simulated stable surface/canvas.
const gesture=read('core/VideoPanGesture.qml');
function fn(name,next) {
    const start=gesture.indexOf('    function '+name+'('), end=gesture.indexOf(next,start+1);
    assert.ok(start>=0 && end>start); return gesture.slice(start,end);
}
const nav={begin:0,move:0,end:0,cancel:0,allow:true,beginSwipe(){this.begin++;return this.allow},moveSwipe(){this.move++},endSwipe(){this.end++},cancelSwipe(){this.cancel++}};
const C=vm.createContext({Qt:{point:(x,y)=>({x,y})},Pan:P,SwipeLogic:S,navigation:nav,xLimit:0,yLimit:45,offsetX:0,offsetY:0,origin:{x:0,y:0},previous:{x:0,y:0},axis:0,mode:'pending',ownsSwipe:false,tracking:true,mapped:m=>({x:m.x,y:m.y})});
vm.runInContext(fn('updateGesture','    function finishGesture')+fn('finishGesture','    onPressed:'),C);
const move=(a,b)=>C.updateGesture({x:a,y:b});
move(0,3); eq(C.offsetY,0); move(2,20); eq(C.offsetY,20); move(90,200); eq(C.offsetY,45); eq(C.offsetX,0); move(90,190); eq(C.offsetY,35); eq(nav.begin,0); C.finishGesture(false); eq(C.mode,'pending'); eq(C.tracking,false); move(0,0); eq(C.offsetY,35);
C.tracking=true; C.origin=C.previous={x:0,y:0}; C.offsetY=0; move(20,1); eq(nav.begin,1); eq(nav.move,1); move(30,100); eq(C.offsetY,0); C.finishGesture(false); eq(nav.end,1);
C.tracking=true; C.origin=C.previous={x:0,y:0}; C.xLimit=120; C.yLimit=0; move(20,1); eq(C.offsetX,20); move(200,100); eq(C.offsetX,120); move(190,100); eq(C.offsetX,110); eq(nav.begin,1); C.finishGesture(true);
C.tracking=true; C.origin=C.previous={x:0,y:0}; move(1,20); eq(C.mode,'ignore'); move(100,30); eq(C.offsetX,110); C.finishGesture(false);
C.tracking=true; C.origin=C.previous={x:0,y:0}; C.xLimit=0; C.yLimit=45; move(20,0); C.finishGesture(true); eq(nav.cancel,1); eq(nav.end,1);
C.tracking=true; C.origin=C.previous={x:0,y:0}; nav.allow=false; move(20,0); C.finishGesture(false); eq(nav.end,1);
// Panning still works with no navigation (e.g. isolated/single-page widget).
C.navigation=null; C.tracking=true; C.origin=C.previous={x:0,y:0}; C.offsetY=0; move(0,-100); eq(C.offsetY,-45); C.finishGesture(false);
// Resizing mid-drag must not transfer a pan into navigation.
C.navigation=nav; nav.allow=true; C.tracking=true; C.origin=C.previous={x:0,y:0}; C.offsetY=0; move(0,20); C.yLimit=0; C.xLimit=120; move(100,50); eq(C.offsetY,0); eq(C.offsetX,110); eq(nav.begin,3); C.finishGesture(false);
// Scale: axis decision in canvas units, displacement in local units.
C.mapped=m=>({x:m.x*2,y:m.y*2}); C.tracking=true; C.origin=C.previous={x:0,y:0}; C.xLimit=0; C.yLimit=45; move(0,4); eq(C.offsetY,4); C.finishGesture(false);
assert.match(qml,/import "\.\.\/core\/VideoPan.js" as Pan/);
assert.match(qml,/Pan\.geometry\(width, height, video\.sourceRect\.width, video\.sourceRect\.height,/);
assert.match(qml,/color: page\.shade\("#070a10","black"\); clip: true/);
assert.match(qml,/width: playerPane\.panGeometry\.width/);
assert.match(qml,/height: playerPane\.panGeometry\.height/);
assert.match(qml,/x: \(playerPane\.width - width\) \/ 2 \+ Pan\.clamp/);
assert.match(qml,/y: \(playerPane\.height - height\) \/ 2 \+ Pan\.clamp/);
assert.match(qml,/page\.zoomed \? VideoOutput\.PreserveAspectCrop : VideoOutput\.PreserveAspectFit/);
assert.match(qml,/onZoomedChanged: if \(!applyingPinch\) resetVideoPan\(\)/);
assert.match(qml,/onPlaybackChannelChanged\(\) \{ page\.resetVideoPan\(\)/);
assert.match(qml,/SwipeSurface \{ navigation: page\.navigation; enabled: !videoPan\.enabled && page\.navigation !== null \}/);
assert.match(qml,/Pan\.clamp\(videoPan\.offsetX, playerPane\.panGeometry\.xLimit\)/);
assert.match(qml,/Pan\.clamp\(videoPan\.offsetY, playerPane\.panGeometry\.yLimit\)/);
assert.match(gesture,/onXLimitChanged: offsetX = Pan\.clamp\(offsetX, xLimit\)/);
assert.match(gesture,/onYLimitChanged: offsetY = Pan\.clamp\(offsetY, yLimit\)/);
assert.match(gesture,/onCanceled: finishGesture\(true\)/);
assert.match(gesture,/preventStealing: false/);
assert.match(gesture,/onReleased: mouse => releaseGesture\(mouse\)/);
assert.match(gesture,/function releaseGesture\(mouse\) \{\s*updateGesture\(mouse\);?\s*[\s\S]*?finishGesture\(false\)/);
console.log(`${count} checks video pan (geometry, gesture function harness and static QML wiring; no runtime)`);
