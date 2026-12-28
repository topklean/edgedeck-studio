'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const W=vm.createContext({});vm.runInContext(fs.readFileSync(__dirname+'/Waveform.js','utf8'),W);
const plain=x=>JSON.parse(JSON.stringify(x));
assert.equal(W.modes.length,10);assert.equal(new Set(W.modes.map(x=>x.id)).size,10);
const defaults={response:"balanced",hold:true,glow:true,symmetric:true,density:64};
const prefs=JSON.parse(W.preferences("{}"));
assert.deepEqual(JSON.parse(W.preferences('bad')),{mode:'mirror',source:'',gain:100,...defaults});
assert.deepEqual(JSON.parse(W.preferences('{"mode":"helix","source":"in:mic","gain":400}')),{mode:'helix',source:'in:mic',gain:300,...defaults});
assert.equal(JSON.parse(W.preferences('{"source":"capture:x"}')).source,'');
assert.equal(JSON.parse(W.preferences('{"source":"app:x\\u0000"}')).source,'');
const app={isStream:true,isSink:false,name:'player',audio:{}},mic={isStream:false,isSink:false,name:'mic',audio:{}},out={isStream:false,isSink:true,name:'out',audio:{}},rec={isStream:true,isSink:true,name:'rec',audio:{}};
const key=n=>(n.isStream?'app:':n.isSink?'out:':'in:')+n.name;
assert.equal(W.selectNodes([app,mic,out,rec,app],'',key).length,1);
assert.equal(W.selectNodes([app,mic,out,rec],'in:mic',key)[0],mic);
assert.equal(W.selectNodes([app,{...app}],'app:player',key).length,0);
assert.equal(W.selectNodes([app],'in:missing',key).length,0);
assert.equal(W.sourceRows([app,{...app},mic,out,rec],key,'in:missing').find(r=>r.key==='app:player').available,false);
assert.equal(W.sourceRows([app,app],key,'').find(r=>r.key==='app:player').available,true);
assert.equal(W.sourceRows([app,mic,out,rec],key,'in:missing').find(r=>r.key==='in:missing').available,false);
assert.equal(W.level([[.3,.8],[.2]]),.8);assert.equal(W.level([[0]]),0);assert.equal(W.level([[NaN,.7],[-1],[Infinity]]),null);assert.equal(W.level([[3]]),1);
// Fixed anchors react to real stereo peaks, never move historical values to neighbours.
assert.deepEqual(plain(W.stereo([[.2,.7],[.4]])),{left:.4,right:.7});
assert.deepEqual(plain(W.stereo([[0]])),{left:0,right:0});
assert.equal(W.stereo([[NaN,.7],[-1],[Infinity],[.1,.2,.3]]),null);
assert.equal(W.advance(null,null,20,prefs),null);
assert.equal(W.advance(null,{left:-1,right:0},20,prefs),null);
assert.deepEqual(JSON.parse(W.preferences('{"mode":"wire","response":"soft","hold":false,"glow":false,"symmetric":false,"density":32}')),
 {mode:'wire',source:'',gain:100,response:'soft',hold:false,glow:false,symmetric:false,density:32});
assert.deepEqual(JSON.parse(W.preferences('{"mode":"neon","response":"other","density":128}')),
 {mode:'neon',source:'',gain:100,...defaults});
let f=null;
const mono={left:.8,right:.8};
for(let i=0;i<80;i++)f=W.advance(f,mono,20,prefs);
assert.equal(f.values.length,64);
assert.equal(f.peaks.length,64);
assert.equal(f.holds.length,64);
const steady=f;
f=W.advance(f,{left:0,right:0},20,prefs);
for(let i=0;i<64;i++){assert.ok(f.values[i]<steady.values[i]);assert.equal(f.peaks[i],steady.peaks[i]);}
for(let i=0;i<250;i++)f=W.advance(f,{left:0,right:0},20,prefs);
assert.ok(f.values.every(v=>v===0));assert.ok(f.peaks.every(v=>v===0));
assert.equal(W.needsAnimation(null,{left:0,right:0}),true);
assert.equal(W.needsAnimation(f,{left:0,right:0}),false);
assert.equal(W.needsAnimation(f,{left:.1,right:0}),true);
assert.equal(W.needsAnimation(steady,{left:0,right:0}),true);
assert.equal(W.needsAnimation(steady,null),false);
assert.equal(W.advance(steady,mono,20,prefs),steady);
assert.equal(W.advance(steady,null,20,prefs),null);
const quick=W.advance(null,mono,20,{...prefs,response:'fast'}),slow=W.advance(null,mono,20,{...prefs,response:'soft'});
assert.ok(quick.values.every((v,i)=>v>slow.values[i]));
const noHold=W.advance(steady,{left:0,right:0},20,{...prefs,hold:false});
assert.deepEqual(plain(noHold.peaks),plain(noHold.values));
const left=W.advance(null,{left:1,right:0},20,prefs), right=W.advance(null,{left:0,right:1},20,prefs);
assert.notDeepEqual(plain(left.values),plain(right.values));
const theme={accent:'#66ccff',secondary:'#cba6f7',muted:'#888888',text:'#ffffff'};
function paint(mode,w,h,frame,options=prefs){
 const ops=[];
 const ctx=new Proxy({}, {get:(o,k)=>o[k]||((...args)=>{for(const n of args)if(typeof n==='number')assert.ok(Number.isFinite(n),mode+': '+k);ops.push([k,...args]);}),set:(o,k,v)=>{o[k]=v;ops.push(['set',k,v]);return true;}});
 W.draw(ctx,w,h,frame,mode,theme,100,options);
 return ops;
}
const signatures=new Set();
for(const mode of W.modes) for(const [w,h] of [[1,1],[120,60],[400,180],[1280,360]]) {
 const demo=paint(mode.id,w,h,W.demo(prefs));
 assert.ok(demo.length>2);
 if(w===400)signatures.add(JSON.stringify(demo));
 const idle=paint(mode.id,w,h,f);assert.ok(idle.length>2);
 assert.equal(paint(mode.id,w,h,null).length,1);
 paint(mode.id,w,h,steady,{...prefs,density:32,glow:false,hold:false,symmetric:false});
}
assert.equal(signatures.size,10);
// Compare coordinates with two nonzero signals. Bars/points/curves have identical X anchors.
function xAnchors(ops){
 return [...new Set(ops.filter(o=>['moveTo','lineTo','fillRect','arc'].includes(o[0])).map(o=>o[1]))].sort((a,b)=>a-b);
}
for(const mode of ['retro','mirror','trace','ribbon','helix','dots','wire','neon']){
 const p=paint(mode,400,180,steady),q=paint(mode,400,180,left);
 assert.deepEqual(xAnchors(p),xAnchors(q),mode+' horizontal anchors');
 assert.notDeepEqual(p,q,mode+' amplitude must change');
}
for(const mode of ['radial','pulse']){
 const p=paint(mode,400,180,steady),q=paint(mode,400,180,left);
 assert.notDeepEqual(p,q,mode+' amplitude must change');
 if(mode==='pulse')assert.deepEqual(p.filter(o=>o[0]==='arc').map(o=>o.slice(1,3)),q.filter(o=>o[0]==='arc').map(o=>o.slice(1,3)));
 else {
   const angles=ops=>ops.filter(o=>o[0]==='lineTo').map(o=>Math.atan2(o[2]-90,o[1]-200));
   const a=angles(p),b=angles(q);assert.ok(a.every((v,i)=>Math.abs(Math.sin(v-b[i]))<1e-10));
 }
}
console.log('PASS: 10 formes, ancrages stationnaires, attaque/release, maintien, stéréo, silence, limites et sources.');

// Execute the actual broker functions in an isolated JS model, not a PipeWire runtime.
const brokerSource=fs.readFileSync(__dirname+'/../AudioPeakBroker.qml','utf8');
const brokerContext=vm.createContext({Waveform:W,taps:[],revision:0});
vm.runInContext(brokerSource.slice(brokerSource.indexOf('    function attach('),brokerSource.lastIndexOf('\n}')),brokerContext);
const a={node:app,monitor:{},wanted:true,grantedNode:null};
const b={node:app,monitor:{},wanted:true,grantedNode:null};
const d={node:mic,monitor:{},wanted:true,grantedNode:null};
brokerContext.attach(a);brokerContext.attach(b);brokerContext.attach(d);brokerContext.attach(a);
assert.equal(brokerContext.taps.length,3);assert.equal(a.grantedNode,app);assert.equal(b.grantedNode,null);assert.equal(d.grantedNode,mic);
assert.equal(brokerContext.monitorFor(app),a.monitor);
a.wanted=false;brokerContext.sync();assert.equal(a.grantedNode,null);assert.equal(b.grantedNode,app);
b.node=mic;brokerContext.sync();assert.equal(brokerContext.monitorFor(app),null);assert.equal(b.grantedNode,mic);assert.equal(d.grantedNode,null);
brokerContext.detach(b);assert.equal(b.grantedNode,null);assert.equal(d.grantedNode,mic);assert.equal(brokerContext.monitorFor(mic),d.monitor);
brokerContext.detach(d);brokerContext.detach(a);assert.equal(brokerContext.taps.length,0);
const L=require('../../../tests/helpers/layout')();
let cfg=L.defaultConfig();
cfg.widgets.push({...L.findFree('audio_waveform',[]),wid:'wave',pid:'page-1',kind:'audio_waveform',waveformPrefs:'{"mode":"helix","source":"app:player","gain":125}'});
const saved=L.validate(cfg);assert.equal(saved.schemaVersion,1);
assert.deepEqual(JSON.parse(W.preferences(saved.widgets[0].waveformPrefs)),{mode:'helix',source:'app:player',gain:125,...defaults});
assert.deepEqual(plain(L.validate(plain(saved))),plain(saved));
delete cfg.widgets[0].waveformPrefs;assert.deepEqual(JSON.parse(W.preferences(L.validate(cfg).widgets[0].waveformPrefs)),{mode:'mirror',source:'',gain:100,...defaults});
assert.equal(L.overlayEligible('audio_waveform'),false);
// M04 preserves legacy string and unknown fields, changes one wid only, refuses invalid values.
const legacy='{"mode":"helix","gain":125,"future":"opaque"}';
cfg.widgets[0].waveformPrefs=legacy;
cfg.widgets.push({...L.findFree('audio_waveform',cfg.widgets),wid:'wave2',pid:'page-1',kind:'audio_waveform',waveformPrefs:'{"mode":"neon"}'});
let state=L.readDashboard(JSON.stringify(cfg)), data=state.preserved;
const model=state.model;
const store={pluginSetting:(wid,contract,key)=>L.pluginSetting(data,wid,'audio_waveform',contract,key)};
assert.equal(JSON.parse(W.effective(store,'wave',legacy)).gain,125);
assert.equal(L.changePluginSetting(data,'wave','audio_waveform',W.contract,'gain',500),undefined);
assert.equal(L.changePluginSetting(data,'wave','audio',W.contract,'gain',150),undefined);
data=L.changePluginSetting(data,'wave','audio_waveform',W.contract,'gain',150);
assert.equal(JSON.parse(W.effective(store,'wave',legacy)).gain,150);
assert.equal(JSON.parse(W.effective(store,'wave2',model.widgets[1].waveformPrefs)).mode,'neon');
const restored=L.dashboardSnapshot(model,data);
assert.equal(restored.widgets[0].waveformPrefs,legacy);
assert.equal(restored.widgets[0].pluginSettings.values.gain,150);
assert.equal(restored.widgets[1].pluginSettings,undefined);
const unknown=plain(cfg); unknown.widgets[1].waveformPrefs={future:42};
const opaque=L.readDashboard(JSON.stringify(unknown));
assert.deepEqual(plain(L.dashboardSnapshot(opaque.model,opaque.preserved).widgets[1].waveformPrefs),{future:42});
const noLegacy=plain(cfg); delete noLegacy.widgets[1].waveformPrefs;
const absent=L.readDashboard(JSON.stringify(noLegacy));
assert.ok(!('waveformPrefs' in L.dashboardSnapshot(absent.model,absent.preserved).widgets[1]));
let reload=L.readDashboard(JSON.stringify(restored));data=reload.preserved;
assert.equal(JSON.parse(W.effective(store,'wave',reload.model.widgets[0].waveformPrefs)).gain,150);
const read=f=>fs.readFileSync(__dirname+'/../../../'+f,'utf8');
for(const [f,t] of [
 ['core/DashboardStore.qml','waveformPrefs:x.waveformPrefs'],
 ['shell.qml','DeckCanvas {'],
 ['core/DeckCanvas.qml','Waveform.effective(canvasRoot.deckStore,widget.wid,widget.waveformPrefs)'],
 ['widgets/WidgetHost.qml','preferencesJson:host.waveformPrefs'],
 ['modules/audio/waveform/AudioWaveformWidget.qml','!preview && !!broker && activePage && visible && (enabled || readOnlyLive)'],
 ['modules/audio/waveform/AudioWaveformWidget.qml','model: visualizer.captureActive ? visualizer.eligibleNodes : []'],
 ['modules/audio/waveform/AudioWaveformWidget.qml','Waveform.stereo(samples)'],
 ['modules/audio/waveform/AudioWaveformWidget.qml','Waveform.advance(visualizer.animationFrame,visualizer.targetSample,interval,visualizer.prefs)'],
 ['modules/audio/waveform/AudioWaveformWidget.qml','onCaptureActiveChanged: resetSignal()'],
 ['modules/audio/waveform/StudioWaveformProperties.qml','panel.setPreference("density",modelData)'],
 ['studio/StudioCanvasCatalog.qml','audioNodes:win.service.audioNodes; peakBroker:win.service.audioPeakBroker || null'],
 ['modules/audio/waveform/StudioWaveformProperties.qml','store.setPluginSetting(wid,Waveform.contract,key,value)'],
 ['widgets/AudioMixer.qml','peakBroker.monitorFor(strip.node)']
])assert.ok(read(f).includes(t),f+': '+t);
console.log('PASS: cycle de vie simulé du broker, persistance schema 1 et raccordements statiques.');

// Lot 14: two local consumers evolve independently, including an opaque legacy field.
const settingsFixture=plain(cfg);
const parallelState=L.readDashboard(JSON.stringify(settingsFixture));
let parallelData=parallelState.preserved;
const parallelStore={pluginSetting:(wid,contract,key)=>L.pluginSetting(parallelData,wid,'audio_waveform',contract,key)};
const beforeSecond=W.effective(parallelStore,'wave2',settingsFixture.widgets[1].waveformPrefs);
const originalData=JSON.stringify(parallelData);
const firstChange=L.changePluginSetting(parallelData,'wave','audio_waveform',W.contract,'density',32);
assert.ok(firstChange);
assert.equal(JSON.stringify(parallelData),originalData);
parallelData=firstChange;
assert.equal(JSON.parse(W.effective(parallelStore,'wave',legacy)).density,32);
assert.equal(W.effective(parallelStore,'wave2',settingsFixture.widgets[1].waveformPrefs),beforeSecond);
const beforeFirst=W.effective(parallelStore,'wave',legacy);
parallelData=L.changePluginSetting(parallelData,'wave2','audio_waveform',W.contract,'response','soft');
assert.ok(parallelData);
assert.equal(W.effective(parallelStore,'wave',legacy),beforeFirst);
assert.equal(JSON.parse(W.effective(parallelStore,'wave2',settingsFixture.widgets[1].waveformPrefs)).response,'soft');
const snapshot=L.dashboardSnapshot(parallelState.model,parallelData);
assert.equal(snapshot.widgets[0].waveformPrefs,legacy);
assert.deepEqual(plain(snapshot.widgets[0].pluginSettings.values),{density:32});
assert.deepEqual(plain(snapshot.widgets[1].pluginSettings.values),{response:'soft'});
const reloaded=L.readDashboard(JSON.stringify(snapshot));
parallelData=reloaded.preserved;
assert.equal(W.effective(parallelStore,'wave',legacy),beforeFirst);
const options1=JSON.parse(beforeFirst),options2=JSON.parse(W.effective(parallelStore,'wave2',settingsFixture.widgets[1].waveformPrefs));
let frame1=W.advance(null,{left:.9,right:.1},20,options1);
let frame2=W.advance(null,{left:.1,right:.8},20,options2);
const savedFrame2=plain(frame2), savedFrame1=plain(frame1);
frame1=W.advance(frame1,{left:0,right:0},20,options1);
assert.notDeepEqual(plain(frame1),savedFrame1);
assert.deepEqual(plain(frame2),savedFrame2);
const firstAfter=plain(frame1);
frame2=W.advance(frame2,null,20,options2);
assert.equal(frame2,null);
assert.deepEqual(plain(frame1),firstAfter);
assert.equal(W.needsAnimation(frame2,null),false);
console.log('PASS lot 14 Waveform: mutations M04 par wid, instantanés et cycles d’animation indépendants.');
