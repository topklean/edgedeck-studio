'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const W=vm.createContext({});vm.runInContext(fs.readFileSync(__dirname+'/../core/LayoutWaveform.js','utf8'),W);
const plain=x=>JSON.parse(JSON.stringify(x));
assert.equal(W.modes.length,8);assert.equal(new Set(W.modes.map(x=>x.id)).size,8);
assert.deepEqual(JSON.parse(W.preferences('bad')),{mode:'mirror',source:'',gain:100});
assert.deepEqual(JSON.parse(W.preferences('{"mode":"helix","source":"in:mic","gain":400}')),{mode:'helix',source:'in:mic',gain:300});
assert.equal(JSON.parse(W.preferences('{"source":"capture:x"}')).source,'');
assert.equal(JSON.parse(W.preferences('{"source":"app:x\\u0000"}')).source,'');
const app={isStream:true,isSink:false,name:'player',audio:{}},mic={isStream:false,isSink:false,name:'mic',audio:{}},out={isStream:false,isSink:true,name:'out',audio:{}},rec={isStream:true,isSink:true,name:'rec',audio:{}};
const key=n=>(n.isStream?'app:':n.isSink?'out:':'in:')+n.name;
assert.equal(W.selectNodes([app,mic,out,rec,app],'',key).length,1);
assert.equal(W.selectNodes([app,mic,out,rec],'in:mic',key)[0],mic);
assert.equal(W.selectNodes([app,{...app}],'app:player',key).length,0);
assert.equal(W.selectNodes([app],'in:missing',key).length,0);
assert.equal(W.sourceRows([app,{...app},mic,out,rec],key,'in:missing').find(r=>r.key==='app:player').available,false);
assert.equal(W.sourceRows([app,mic,out,rec],key,'in:missing').find(r=>r.key==='in:missing').available,false);
const m1={},m2={},t1={wanted:true,node:app,monitor:m1},t2={wanted:true,node:app,monitor:m2},t3={wanted:true,node:mic,monitor:m2};
assert.equal(W.owners([t1,t2,t3]).length,2);assert.equal(W.owners([t1,t2,t3])[0],t1);t1.wanted=false;assert.equal(W.owners([t1,t2,t3])[0],t2);
assert.equal(W.level([[.3,.8],[.2]]),.8);assert.equal(W.level([[0]]),0);assert.equal(W.level([[NaN,.7],[-1],[Infinity]]),null);assert.equal(W.level([[3]]),1);
let history=[];for(let i=0;i<1000;i++)history=W.append(history,i%10/10);assert.equal(history.length,64);assert.deepEqual(plain(W.append(history,null)),[]);assert.deepEqual(plain(W.append([],0)),[0]);
const theme={accent:'#66ccff',muted:'#888888',text:'#ffffff'};
const signatures=new Set();
for(const mode of W.modes) for(const [w,h] of [[1,1],[120,60],[400,180],[1280,360]]) {
    const ops=[];const ctx=new Proxy({}, {get:(o,k)=>o[k]||((...args)=>{for(const n of args)if(typeof n==='number')assert.ok(Number.isFinite(n),mode.id+': '+k);ops.push([k,...args]);}),set:(o,k,v)=>{o[k]=v;return true;}});
    W.draw(ctx,w,h,W.demo(),mode.id,theme,100);assert.ok(ops.length>2);if(w===400)signatures.add(JSON.stringify(ops));
    W.draw(ctx,w,h,[0],mode.id,theme,300);W.draw(ctx,w,h,[],mode.id,theme,100);
}
assert.equal(signatures.size,8);console.log('PASS: 8 formes distinctes, tailles, silence, limites, sources, arbitrage et historique.');

// Execute the actual broker functions in an isolated JS model, not a PipeWire runtime.
const brokerSource=fs.readFileSync(__dirname+'/../modules/audio/AudioPeakBroker.qml','utf8');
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
const L=require('./helpers/layout')();
let cfg=L.defaultConfig();
cfg.widgets.push({...L.findFree('audio_waveform',[]),wid:'wave',pid:'page-1',kind:'audio_waveform',waveformPrefs:'{"mode":"helix","source":"app:player","gain":125}'});
const saved=L.validate(cfg);assert.equal(saved.schemaVersion,1);
assert.deepEqual(JSON.parse(saved.widgets[0].waveformPrefs),{mode:'helix',source:'app:player',gain:125});
assert.deepEqual(plain(L.validate(plain(saved))),plain(saved));
delete cfg.widgets[0].waveformPrefs;assert.deepEqual(JSON.parse(L.validate(cfg).widgets[0].waveformPrefs),{mode:'mirror',source:'',gain:100});
assert.equal(L.overlayEligible('audio_waveform'),false);
const read=f=>fs.readFileSync(__dirname+'/../'+f,'utf8');
for(const [f,t] of [
 ['core/DashboardStore.qml','waveformPrefs:L.waveformPreferences(x.waveformPrefs)'],
 ['shell.qml','waveformPrefs:widget.waveformPrefs'],
 ['widgets/WidgetHost.qml','preferencesJson:host.waveformPrefs'],
 ['widgets/AudioWaveformWidget.qml','!preview && !!broker && activePage && visible && enabled'],
 ['widgets/AudioWaveformWidget.qml','model: visualizer.captureActive ? visualizer.eligibleNodes : []'],
 ['studio/StudioCanvasCatalog.qml','theme:win.store.theme; label:block.label; preview:true'],
 ['studio/StudioWaveformProperties.qml','win.store.setOption(wid,"waveformPrefs"'],
 ['widgets/AudioMixer.qml','peakBroker.monitorFor(strip.node)']
])assert.ok(read(f).includes(t),f+': '+t);
console.log('PASS: cycle de vie simulé du broker, persistance schema 1 et raccordements statiques.');
