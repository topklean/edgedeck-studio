'use strict';
const assert=require('node:assert/strict'), fs=require('node:fs'), vm=require('node:vm'), path=require('node:path');
const base=path.join(__dirname,'..');
function load(n){let c=vm.createContext({});vm.runInContext(fs.readFileSync(path.join(base,'core',n),'utf8'),c);return c}
const L=require('./helpers/layout')(),S=load('MonitorSummary.js');let n=0;
function eq(a,b){assert.deepEqual(JSON.parse(JSON.stringify(a)),JSON.parse(JSON.stringify(b)));n++}
function ok(v){assert.ok(v);n++}
function throws(f){assert.throws(f);n++}
const initial=L.defaultConfig();initial.themeIndex=2;initial.widgets.push({...L.findFree('favorites',[]),wid:'legacy-fav',pid:'page-1',kind:'favorites',fontSize:32,latencyProfile:'ultra'});
let old=L.validate(initial),preset=L.withMonitoringPreset(initial,'preset');
eq(initial.pages.length,1);eq(initial.widgets.length,1);eq(preset.themeIndex,2);eq(preset.currentPage,'preset');eq(preset.pages.length,2);eq(preset.pages[1].name,'Monitoring');eq(preset.widgets.slice(0,1),old.widgets);
const tiles=preset.widgets.filter(w=>w.pid==='preset');eq(tiles.length,9);eq(tiles.slice(0,4).map(w=>w.kind),['cpu','gpu','ram','vram_pct']);eq(tiles.slice(0,4).map(w=>w.monitorStyle),['ring','ring','ring','ring']);eq(tiles.slice(5,7).map(w=>w.monitorStyle),['area','area']);
for(let y=0;y<18;y++)for(let x=0;x<64;x++)eq(tiles.filter(w=>x>=w.gx&&x<w.gx+w.gw&&y>=w.gy&&y<w.gy+w.gh).length,1);
for(let i=0;i<tiles.length;i++)for(let j=i+1;j<tiles.length;j++)ok(!L.overlaps(tiles[i],tiles[j]));
eq(L.validate(JSON.parse(JSON.stringify(preset))),preset);
const twice=L.withMonitoringPreset(preset,'preset2');eq(twice.pages[2].name,'Monitoring 2');eq(twice.widgets.slice(0,preset.widgets.length),preset.widgets);eq(twice.widgets.length,19);
throws(()=>L.withMonitoringPreset(preset,'preset'));throws(()=>L.withMonitoringPreset({...initial,pages:Array.from({length:32},(_,i)=>({pid:'page-'+(i+1),name:'Page'}))},'too-many'));
let full=L.defaultConfig();full.pages=Array.from({length:8},(_,i)=>({pid:'page-'+(i+1),name:'Page'}));full.widgets=[];
for(let p of full.pages)for(let y=0;y<16;y+=4)for(let x=0;x<56;x+=7)if(full.widgets.length<120)full.widgets.push({wid:'w'+full.widgets.length,pid:p.pid,kind:'cpu',gx:x,gy:y,gw:7,gh:4});
throws(()=>L.withMonitoringPreset(full,'too-many-widgets'));
const rec=(name,value,id='default',stamp=100)=>({name,value,id,stamp});
let map={temp:[rec('CPU max',62)],gpu_temp:[rec('GPU',71)],disk_temp:[rec('drivetemp · SATA',33),rec('nvme · Composite',43)],sensor_temp:[rec('k10temp · Tctl',62),rec('nct6798 · SYSTIN',36)],disk:[rec('/',64,'/'),rec('/home',42,'/home'),rec('/mnt/absent',null,'/mnt/absent')],rx:[rec('eth0',200,'eth0'),rec('Toutes interfaces',10.5)],tx:[rec('Toutes interfaces',1.5)]};
eq(S.temperatureRows(map).map(r=>r.value),[62,71,43,36]);eq(S.temperatureRows({}).map(r=>r.value),[null,null,null,null]);eq(S.temperatureRows({sensor_temp:[rec('k10temp · Tctl',70)]})[3].value,null);eq(S.storageRows(map).map(r=>[r.name,r.value]),[['/',64],['/home',42]]);
eq(S.networkSample(map),{rx:10.5,tx:1.5,stamp:100});eq(S.networkSample({}),{rx:null,tx:null,stamp:0});eq(S.networkSample({rx:[rec('eth0',3,'eth0')]}),{rx:null,tx:null,stamp:0});
let hist=S.pushNetwork([],S.networkSample(map),60);eq(hist,[{t:100,rx:10.5,tx:1.5}]);eq(S.pushNetwork(hist,S.networkSample(map),60),hist);eq(S.pushNetwork(hist,{stamp:200,rx:0,tx:null},60),[{t:200,rx:0,tx:null}]);
// Check the preset, semi-circular gauge bounds and ephemeral simulation wiring across Studio and Deck.
const read=n=>fs.readFileSync(path.join(base,n),'utf8');
ok(read('studio/StudioPageList.qml').includes('win.store.addMonitoringPreset()'));
ok(read('core/DashboardStore.qml').includes('L.withMonitoringPreset(snapshot(),uid("page"))'));
ok(read('core/DashboardStore.qml').includes('property var monitorSimulationPreview: null'));
ok(read('core/DashboardStore.qml').includes('function previewMonitorSimulation(id, value)'));
ok(read('core/DashboardStore.qml').includes('function clearMonitorSimulationPreview(id)'));
ok(read('studio/StudioCanvasCatalog.qml').includes('MonitorWidget {'));ok(read('studio/StudioCanvasCatalog.qml').includes('MonitorSummary {'));
ok(read('studio/StudioCanvasCatalog.qml').includes('win.store.monitorSimulationPreview'));
ok(read('widgets/WidgetHost.qml').includes('host.monitorSpec.summary?summaryComp'));
ok(read('widgets/WidgetHost.qml').includes('property var monitorDemoValue: null'));
ok(read('widgets/WidgetHost.qml').includes('demoValue:host.monitorDemoValue'));
ok(read('core/DashboardRequirements.qml').includes('s.isSummary(kind)'));
ok(read('shell.qml').includes('DashboardRequirements { id: requirements; store: dashboard; extraStores: secondaryStores.stores; extraRevision: secondaryStores.revision }'));
ok(read('shell.qml').includes('DeckCanvas {'));
ok(read('core/DeckCanvas.qml').includes('monitorDemoValue: canvasRoot.deckStore.monitorSimulationPreview'));
ok(read('studio/MonitorProperties.qml').includes('demoValue:panel.simulate?panel.testValue:null'));
ok(read('studio/MonitorProperties.qml').includes('store.previewMonitorSimulation(panel.selected.wid, panel.testValue)'));
ok(read('studio/StudioWindow.qml').includes('store.clearMonitorSimulationPreview()'));
ok(read('widgets/MonitorWidget.qml').includes('Math.min(w/2-pad,h-pad-bottomPad)'));
console.log(`${n} assertions: preset, migration, géométrie, données réelles et raccordements.`);
