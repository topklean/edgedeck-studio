'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const studio = fs.readFileSync(__dirname + '/../studio/StudioZoomController.qml', 'utf8') + fs.readFileSync(__dirname + '/../studio/StudioWindow.qml', 'utf8');
const preferences = fs.readFileSync(__dirname + '/../studio/StudioPreferences.qml', 'utf8');
const panel = fs.readFileSync(__dirname + '/../studio/GlobalSettings.qml', 'utf8');
let count = 0;
function eq(a,b){assert.equal(a,b);count++;}
function ok(v){assert.ok(v);count++;}
function extract(name){
    const start=studio.indexOf('function '+name+'(');
    assert.ok(start>=0,name);
    let i=studio.indexOf('{',start),d=1,j=i+1;
    for(;d&&j<studio.length;j++){if(studio[j]==='{')d++;else if(studio[j]==='}')d--;}
    return studio.slice(start,j);
}
const wheelModifiers={ctrl:1,shift:2,alt:4,meta:8,ctrlShift:3,ctrlAlt:5,disabled:0};
const c=vm.createContext({wheelModifiers,preferences:{zoomPercent:125,zoomWheelModifier:'ctrl'},wheelRemainder:0,wheelModifierMask:15});
vm.runInContext(['validZoomModifier','changeZoomModifier','changeZoom','zoomByWheel','wheelZoomDelta'].map(extract).join('\n')+`
Object.defineProperty(this,'zoomPercent',{get(){return Math.max(75,Math.min(200,preferences.zoomPercent))}});
Object.defineProperty(this,'zoomModifier',{get(){return validZoomModifier(preferences.zoomWheelModifier)?preferences.zoomWheelModifier:'ctrl'}});`,c);
function reset(zoom=125,modifier='ctrl'){c.preferences.zoomPercent=zoom;c.preferences.zoomWheelModifier=modifier;c.wheelRemainder=0;}
for(const key of Object.keys(wheelModifiers)){
    reset();c.changeZoomModifier(key);eq(c.zoomModifier,key);
    c.zoomByWheel(120);eq(c.zoomPercent,key==='disabled'?125:135);
    c.zoomByWheel(-120);eq(c.zoomPercent,125);
    ok(panel.includes('value:"'+key+'"'));
}
for(const value of [null,undefined,123,'','bogus','__proto__','constructor']){
    reset();c.changeZoomModifier(value);eq(c.zoomModifier,'ctrl');
    c.preferences.zoomWheelModifier=value;eq(c.zoomModifier,'ctrl');
}
for(let initial=75;initial<=200;initial++)for(const delta of [-1200,-360,-120,0,120,360,1200]){
    reset(initial);c.zoomByWheel(delta);
    eq(c.zoomPercent,Math.min(200,Math.max(75,initial+delta/12)));
}
reset();for(let i=0;i<7;i++){c.zoomByWheel(15);eq(c.zoomPercent,125);}c.zoomByWheel(15);eq(c.zoomPercent,135);eq(c.wheelRemainder,0);
reset();c.zoomByWheel(100);c.zoomByWheel(-100);eq(c.zoomPercent,125);eq(c.wheelRemainder,-100);c.zoomByWheel(-20);eq(c.zoomPercent,115);
reset(195);c.zoomByWheel(150);eq(c.zoomPercent,200);eq(c.wheelRemainder,0);c.zoomByWheel(-120);eq(c.zoomPercent,190);
reset(80);c.zoomByWheel(-150);eq(c.zoomPercent,75);eq(c.wheelRemainder,0);c.zoomByWheel(120);eq(c.zoomPercent,85);
reset();for(const delta of [NaN,Infinity,-Infinity,'120',undefined])c.zoomByWheel(delta);eq(c.zoomPercent,125);
// Exercise actual event routing logic, including wrong combinations and
// Shift-remapped wheels, pixel-only scrolling and no modifier.
for(const key of Object.keys(wheelModifiers)){
    reset(125,key);
    for(let mods=0;mods<16;mods++){
        const matches=key!=='disabled' && mods===wheelModifiers[key];
        eq(c.wheelZoomDelta(mods,0,120,0,0),matches?120:0);
        eq(c.wheelZoomDelta(mods,0,-120,0,0),matches?-120:0);
        eq(c.wheelZoomDelta(mods,0,0,0,40),matches?120:0);
        eq(c.wheelZoomDelta(mods,0,0,0,-40),matches?-120:0);
        eq(c.wheelZoomDelta(mods,120,0,0,0),matches&&['shift','ctrlShift'].includes(key)?120:0);
        eq(c.wheelZoomDelta(mods,0,0,-40,0),matches&&['shift','ctrlShift'].includes(key)?-120:0);
        eq(c.wheelZoomDelta(mods,0,0,0,0),0);
    }
}
reset();eq(c.wheelZoomDelta(17,0,120,0,0),120); // ignore unrelated modifier bits
reset();eq(c.wheelZoomDelta(1,0,120,0,40),120); // no duplicate angle/pixel counting
for(const token of ['zoomModifier:win.zoomModifier','onZoomModifierRequested: modifier => win.changeZoomModifier(modifier)','WheelHandler {','id: studioWheelCapture','acceptedDevices: PointerDevice.AllDevices','acceptedModifiers: Qt.KeyboardModifierMask','blocking: false','controller.wheelZoomDelta(event.modifiers','controller.zoomByWheel(delta)','event.accepted = handled','onZoomModifierChanged: wheelRemainder = 0','wheelIdle.restart()','EDGE_STUDIO_WHEEL_DEBUG','[EdgeDeck wheel]'])ok(studio.includes(token));
ok(preferences.includes('property string zoomWheelModifier: "ctrl"'));
ok(!/\bz:\s*1000\b/.test(studio));
for(const token of ['onActivated: panel.zoomModifierRequested(currentValue)','panel.zoomModifierRequested("ctrl")','valueRole:"value"'])ok(panel.includes(token));
console.log(count+' assertions wheel zoom, modifiers, bounds and static wiring OK');

// Exercise event acceptance and idle timer policy through the actual handler.
c.controller=c;
c.wheelDebug=false;
c.wheelIdle={running:false,restart(){this.running=true},stop(){this.running=false}};
vm.runInContext(extract('handleWheel'),c);
function wheel(modifiers,y){
    const event={modifiers,angleDelta:{x:0,y},pixelDelta:{x:0,y:0}};
    c.handleWheel(event);
    return event.accepted;
}
reset();
eq(wheel(1,60),true);
eq(c.wheelIdle.running,true);
eq(c.wheelRemainder,60);
eq(wheel(0,120),false);
eq(c.wheelIdle.running,false);
eq(c.wheelRemainder,0);
eq(wheel(1,60),true);
eq(c.zoomPercent,125);
eq(wheel(1,60),true);
eq(c.zoomPercent,135);
reset(100,'disabled');
eq(wheel(1,120),false);
eq(c.zoomPercent,100);
console.log('Studio wheel acceptance and scroll handoff PASS');
