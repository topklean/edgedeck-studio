'use strict';
const assert = require('node:assert/strict'), fs = require('node:fs'), vm = require('node:vm'), path = require('node:path');
const read = f => fs.readFileSync(path.join(__dirname, '..', f), 'utf8');
const P = vm.createContext({}); vm.runInContext(read('core/VideoPan.js'), P);
let count=0;
function eq(a,b){assert.equal(a,b);count++}
function near(a,b){assert.ok(Math.abs(a-b)<1e-8,`${a} != ${b}`);count++}
function ok(v){assert.ok(v);count++}
// Start at full image, cross the cover threshold, then crop both axes.
const w=800,h=360,sw=1920,sh=1080;
near(P.presetFactor(w,h,sw,sh,false),1);
near(P.presetFactor(w,h,sw,sh,true),1.25);
let g=P.geometry(w,h,sw,sh,false,1);
near(g.width,640); near(g.height,360); eq(g.xLimit,0); eq(g.yLimit,0);
g=P.geometry(w,h,sw,sh,true,1.25); near(g.width,800); near(g.height,450); near(g.xLimit,0); near(g.yLimit,45);
g=P.geometry(w,h,sw,sh,true,2); near(g.width,1280); near(g.height,720); near(g.xLimit,240); near(g.yLimit,180);
let n=P.pinchStep(w,h,sw,sh,2,1.25,10,20,500,220);
near(n.factor,2.5); near(n.offsetX,-12.5); near(n.offsetY,15);
n=P.pinchStep(w,h,sw,sh,n.factor,0.8,n.offsetX,n.offsetY,500,220);
near(n.factor,2); near(n.offsetX,10); near(n.offsetY,20);
n=P.pinchStep(w,h,sw,sh,2,100,10,20,500,220); eq(n.factor,4);
n=P.pinchStep(w,h,sw,sh,n.factor,0.9,n.offsetX,n.offsetY,500,220); near(n.factor,3.6);
n=P.pinchStep(w,h,sw,sh,n.factor,0.001,n.offsetX,n.offsetY,500,220); eq(n.factor,1); eq(n.offsetX,0); eq(n.offsetY,0);
n=P.pinchStep(w,h,sw,sh,n.factor,1.1,n.offsetX,n.offsetY,500,220); near(n.factor,1.1);
for(const delta of [0,-1,Infinity,NaN,1]) eq(P.pinchStep(w,h,sw,sh,2,delta,0,0,400,180),null);
eq(P.pinchStep(w,h,0,sh,2,1.1,0,0,400,180),null);
// Pinch in portrait, landscape, square; all clipped axes bounded, others centered.
for(const W of [240,400,640,800,1280]) for(const H of [100,270,360,720])
for(const [SW,SH] of [[1920,1080],[720,1280],[1024,768],[640,640],[2560,1080]]){
    const cover=P.presetFactor(W,H,SW,SH,true), max=Math.max(4,cover);
    for(const factor of [1,1.1,cover,max]) for(const delta of [0.01,0.9,1.1,100]){
        const old=P.geometry(W,H,SW,SH,true,factor);
        const step=P.pinchStep(W,H,SW,SH,factor,delta,old.xLimit, -old.yLimit,W*0.8,H*0.2);
        ok(step.factor>=1&&step.factor<=max);
        const next=P.geometry(W,H,SW,SH,true,step.factor);
        near(next.width/next.height,SW/SH);
        ok(Math.abs(step.offsetX)<=next.xLimit+1e-8); ok(Math.abs(step.offsetY)<=next.yLimit+1e-8);
        if(next.xLimit===0) eq(step.offsetX,0);
        if(next.yLimit===0) eq(step.offsetY,0);
        if(next.width>=W) {ok((W-next.width)/2+step.offsetX<=1e-8);ok((W+next.width)/2+step.offsetX>=W-1e-8)}
        if(next.height>=H) {ok((H-next.height)/2+step.offsetY<=1e-8);ok((H+next.height)/2+step.offsetY>=H-1e-8)}
    }
}
const qml=require('./helpers/module_sources').twitchSources(), gesture=read('core/VideoPanGesture.qml'), shell=read('shell.qml');
assert.match(qml,/PinchHandler\s*\{/);
assert.match(qml,/minimumPointCount: 2\s+maximumPointCount: 2/);
assert.match(qml,/acceptedDevices: PointerDevice.TouchScreen/);
assert.match(qml,/target: null/);
assert.match(qml,/onScaleChanged: delta =>/);
assert.match(qml,/PointerHandler.CanTakeOverFromItems\s*\| PointerHandler.ApprovesTakeOverByHandlersOfDifferentType\s*\| PointerHandler.ApprovesCancellation/);
assert.match(qml,/pinching: videoPinch.active/);
assert.match(gesture,/onPinchingChanged: if \(pinching\) finishGesture\(true\)/);
assert.match(gesture,/if \(pinching\) \{ mouse.accepted = false; return \}/);
assert.match(qml,/enabled: page.activePage && playerPane.videoReady/);
assert.match(qml,/onVideoReadyChanged: if \(!videoReady\) page.resetVideoPan\(\)/);
assert.match(qml,/page.zoomed = !page.zoomed/);
assert.match(shell,/DeckCanvas\s*\{/);
assert.match(read('core/DeckCanvas.qml'),/minimumPointCount: 3\s+maximumPointCount: 3/);
// Exercise the real page functions, including the guard around the legacy
// zoom-mode change signal and invalidation of an in-progress pinch.
const start=qml.indexOf('    function resetVideoPan()'), end=qml.indexOf('    // Keep the user',start);
ok(start>=0&&end>start);
const C=vm.createContext({Pan:P,playerPane:{width:w,height:h,pinchSession:true,videoReady:true},
    video:{sourceRect:{width:sw,height:sh}},videoPan:{offsetX:0,offsetY:0,reset(){this.offsetX=this.offsetY=0}},
    activePage:true,pinchFactor:0,applyingPinch:false});
vm.runInContext(qml.slice(start,end),C);
let zoomed=false, resets=0;
Object.defineProperty(C,'zoomed',{get(){return zoomed},set(v){if(v!==zoomed){zoomed=v;if(!C.applyingPinch){resets++;C.resetVideoPan()}}}});
const center={x:500,y:220};
C.applyPinch(2,center); eq(C.pinchFactor,2); eq(C.zoomed,true); eq(resets,0); eq(C.playerPane.pinchSession,true);
C.applyPinch(0.1,center); eq(C.pinchFactor,1); eq(C.zoomed,false); eq(resets,0); eq(C.videoPan.offsetX,0); eq(C.videoPan.offsetY,0);
C.applyPinch(1.5,center); near(C.pinchFactor,1.5); eq(C.zoomed,true);
C.resetVideoPan(); eq(C.pinchFactor,0); eq(C.zoomed,true); eq(C.playerPane.pinchSession,false); eq(C.videoPan.offsetY,0);
C.applyPinch(2,center); eq(C.pinchFactor,0);
C.playerPane.pinchSession=true; C.applyPinch(2,center); near(C.pinchFactor,2.5); // cover preset, not fit
C.zoomed=false; eq(resets,1); eq(C.pinchFactor,0); eq(C.playerPane.pinchSession,false);
C.playerPane.pinchSession=true; C.activePage=false; C.applyPinch(2,center); eq(C.pinchFactor,0);
C.activePage=true; C.playerPane.videoReady=false; C.applyPinch(2,center); eq(C.pinchFactor,0);
// Pinch takeover uses the existing cancellation path; ending a canceled
// one-finger swipe cannot commit a page change, nor can a stale move pan.
const S=vm.createContext({}); vm.runInContext(read('core/Swipe.js'),S);
const nav={begin:0,move:0,end:0,cancel:0,beginSwipe(){this.begin++;return true},moveSwipe(){this.move++},endSwipe(){this.end++},cancelSwipe(){this.cancel++}};
const D=vm.createContext({Pan:P,SwipeLogic:S,Qt:{point:(x,y)=>({x,y})},navigation:nav,xLimit:0,yLimit:0,offsetX:0,offsetY:0,origin:{x:0,y:0},previous:{x:0,y:0},axis:0,mode:'pending',ownsSwipe:false,tracking:true,mapped:m=>m});
const gs=gesture.indexOf('    function updateGesture'), ge=gesture.indexOf('    onPressed:',gs);
ok(gs>=0&&ge>gs); vm.runInContext(gesture.slice(gs,ge),D);
D.updateGesture({x:100,y:1}); eq(nav.begin,1); eq(nav.move,1);
D.finishGesture(true); eq(nav.cancel,1); eq(D.tracking,false);
D.updateGesture({x:200,y:1}); D.finishGesture(false); eq(nav.end,0); eq(nav.move,1);
D.tracking=true; D.origin=D.previous={x:0,y:0}; D.xLimit=240; D.yLimit=180;
D.updateGesture({x:25,y:10}); eq(D.offsetX,25); eq(D.offsetY,0); D.updateGesture({x:35,y:100}); eq(D.offsetX,35); eq(D.offsetY,0); D.finishGesture(false);
D.tracking=true; D.origin=D.previous={x:0,y:0}; D.updateGesture({x:10,y:30}); eq(D.offsetX,35); eq(D.offsetY,30); D.finishGesture(false); eq(nav.begin,1);
console.log(`${count} checks pinch zoom (geometry, bounds, focal point and static wiring; no runtime)`);
