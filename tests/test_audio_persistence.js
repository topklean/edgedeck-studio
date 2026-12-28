'use strict';
const assert=require('node:assert/strict');
const vm=require('node:vm');
const {read}=require('./helpers/module_sources');
const L=vm.createContext({}); require('./helpers/layout')(L);
const R=vm.createContext({}); vm.runInContext(read('modules/audio/AudioRouting.js'),R);
let n=0; const eq=(a,b)=>{assert.deepEqual(a,b);n++};
const serial=v=>JSON.parse(JSON.stringify(v));
const model=rows=>({count:rows.length,get:i=>rows[i]});
const cfg=L.defaultConfig(); cfg.pages.push({pid:'p2',name:'P2'});
cfg.widgets.push({...L.findFree('favorites',[]),kind:'favorites',wid:'tw',pid:'page-1'}, {...L.findFree('video',[]),kind:'video',wid:'v',pid:'p2'});
let clean=L.validate(cfg); eq(clean.schemaVersion,1); eq(clean.widgets.map(w=>w.audioDeviceId).join(','),',');
const routeA='hex:6d6564696173',routeB='hex:6d75736963';
clean.widgets[0].audioDeviceId=routeA; clean.widgets[1].audioDeviceId=routeB;
let restored=L.validate(serial(clean)); eq(serial(restored),serial(clean));
eq(serial(R.requestsFromModel(model(restored.widgets))),{'widget:tw':routeA,'widget:v':routeB});
for(const bad of [{},null,1,'hex:','hex:a','hex:AB','hex:ab\n','bad','text:','hex:'+ 'ab'.repeat(2048)]) {
  const invalid=serial(clean); invalid.widgets[0].audioDeviceId=bad;
  assert.throws(()=>L.validate(invalid),/Destination audio invalide/); n++;
}
eq(L.audioDeviceId('text:opaque 🎵'),'text:opaque 🎵');
eq(L.audioDeviceId(undefined),'');
const a={id:'a',description:'Même nom',isDefault:true},b={id:'b',description:'Même nom',isDefault:false};
const choices=serial(R.outputChoices([a,b,{id:'',description:'Invalid'}],'hex:ab'));
eq(choices.map(c=>c.id),['','text:a','text:b','hex:ab']);
assert.notEqual(choices[1].label,choices[2].label);n++;
eq(choices[3].label,'Indisponible · hex:ab');
eq(R.outputChoices([a,b],'text:b').length,3);
eq(R.resolve([a,b],a,routeA).blocked,true);
// Execute the actual store mutation function against a model stand-in.
const source=read('core/DashboardStore.qml');
const store=vm.createContext({L,ready:true,revision:0,widgets:{get:i=>restored.widgets[i],setProperty:(i,k,v)=>{restored.widgets[i][k]=v}},widgetIndex:id=>restored.widgets.findIndex(w=>w.wid===id),saves:0});
store.save=()=>store.saves++;
vm.runInContext(source.slice(source.indexOf('    function setAudioRoute('),source.indexOf('    function setOption(')),store);
eq(store.setAudioRoute('tw',routeA),true); eq(store.saves,0);
eq(store.setAudioRoute('tw',routeB),true); eq(store.saves,1); eq(store.revision,1);
eq(restored.widgets[1].audioDeviceId,routeB);
eq(store.setAudioRoute('v',''),true); eq(store.saves,2);
store.ready=false; eq(store.setAudioRoute('tw',''),false); eq(store.saves,2); store.ready=true;
eq(store.setAudioRoute('tw','invalid'),false); eq(store.setAudioRoute('missing',routeA),false);
eq(L.validate(serial(restored)).widgets[0].audioDeviceId,routeB); eq(L.validate(serial(restored)).widgets[1].audioDeviceId,'');
eq(store.setAudioRoute('tw',undefined),false);
// Exercise actual snapshot/save/load code with a fake atomic FileView and model, not disk or QML.
function mutableModel(initial) { let rows=serial(initial); return {get count(){return rows.length},get:i=>rows[i],clear:()=>{rows=[]},append:x=>rows.push(serial(x)),setProperty:(i,k,v)=>{rows[i][k]=v}}; }
const H=vm.createContext({}); vm.runInContext(read('core/UndoHistory.js').replace(/^\.pragma library\s*/m,''),H);
const store2=vm.createContext({L,H,preservedJson:"{}",ready:true,revision:0,themeIndex:restored.themeIndex,globalSettings:restored.globalSettings,currentPage:restored.currentPage,canvasCols:64,canvasRows:18,allowEmptyPages:false,configPath:'',historyState:H.create('',H.MAX_STEPS),_historyByPath:{},_applyingHistory:false,saveState:'saved',saveSettleTimer:{restart(){},stop(){}},pages:mutableModel(restored.pages),widgets:mutableModel(restored.widgets),status:'',console:{warn:()=>{}}});
let persisted=''; store2.disk={setText:text=>{persisted=text},text:()=>persisted}; store2.widgetIndex=id=>Array.from({length:store2.widgets.count},(_,i)=>i).find(i=>store2.widgets.get(i).wid===id)??-1;
vm.runInContext(source.slice(source.indexOf('    function _tr('),source.indexOf('    property bool allowEmptyPages:')),store2);
vm.runInContext(source.slice(source.indexOf('    function snapshot('),source.indexOf('    Component.onCompleted: if (configPath) load()')),store2);
vm.runInContext(source.slice(source.indexOf('    function setAudioRoute('),source.indexOf('    function setOption(')),store2);
eq(store2.setAudioRoute('tw',routeA),true); eq(JSON.parse(persisted).widgets[0].audioDeviceId,routeA);
eq(JSON.parse(persisted).schemaVersion,1); store2.widgets.clear(); store2.load(); eq(store2.ready,true); eq(store2.widgets.get(0).audioDeviceId,routeA);
eq(store2.widgets.get(1).audioDeviceId,''); eq(serial(R.requestsFromModel(store2.widgets)),{'widget:tw':routeA});
eq(store2.setAudioRoute('tw',''),true); eq(JSON.parse(persisted).widgets[0].audioDeviceId,'');
const corrupt=JSON.parse(persisted); corrupt.widgets[0].audioDeviceId='invalid'; persisted=JSON.stringify(corrupt); store2.load(); eq(store2.ready,false); eq(store2.setAudioRoute('tw',routeA),false); eq(persisted,JSON.stringify(corrupt));
assert.ok(source.includes('audioDeviceId:x.audioDeviceId'));n++;
assert.ok(source.includes('audioDeviceId:""'));n++;
assert.ok(read('shell.qml').includes('routeStore: dashboard'));n++;
const ui=read('studio/StudioAudioRoute.qml');
for(const t of ['routing.outputChoices(widgetId)','routing.routeFor(widgetId)','panel.routing.setRoute("widget:" + panel.widgetId','currentValue: panel.selectedId','panel.route.blocked']) {assert.ok(ui.includes(t),t);n++}
assert.ok(read('studio/StudioWidgetProperties.qml').includes('["favorites","video","music_player"].includes(win.selected.kind)')); n++;
console.log(`${n} checks audio persistence (JS simulation / static)`);
