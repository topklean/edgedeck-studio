'use strict';
const assert=require('node:assert/strict'), fs=require('node:fs'), vm=require('node:vm'), path=require('node:path');
const base=path.join(__dirname,'..','core');
function moduleFrom(name) {const c=vm.createContext({});vm.runInContext(fs.readFileSync(path.join(base,name),'utf8'),c);return c;}
const L=require('./helpers/layout')(), A=moduleFrom('Audio.js');
const plain=x=>JSON.parse(JSON.stringify(x));
let tests=0;
function eq(a,b){assert.deepEqual(plain(a),plain(b));tests++}
function ok(x){assert.ok(x);tests++}
function throws(f){assert.throws(f);tests++}
eq(L.catalog.length,132);eq(L.themes.length,16);
eq(L.isBackdrop('group_frame'),true);
eq(L.isBackdrop('obs_scene'),false);
eq(L.overlayEligible('group_frame'),false);
eq(L.overlayEligible('music_player'),false);
eq(L.integratedAudio('music_player'),true);
eq(L.titleVAlign('top'),'top');eq(L.titleVAlign('center'),'center');eq(L.titleVAlign('bottom'),'bottom');eq(L.titleVAlign('bad'),'');
eq(L.catalog.filter(c=>c.group==='Twitch').map(c=>c.kind),['favorites','twitch_favorites']);
eq(L.catalog.filter(c=>c.group==='Streaming').map(c=>c.kind),['twitch','stream_status','chat','viewers','peak','average','duration','streamtitle']);
eq(L.catalog.filter(c=>c.group==='OBS').map(c=>c.kind),['obs_scene','obs_scene_grid','obs_source_show','obs_source_hide','obs_source','obs_filter_show','obs_filter_hide','obs_filter_toggle','obs_macro']);
for(const k of ['obs_scene','obs_scene_grid','obs_source_show','obs_source_hide','obs_source','obs_filter_show','obs_filter_hide','obs_filter_toggle','obs_macro'])eq(L.overlayEligible(k),false);
eq(L.defaultConfig().widgets,[]);eq(L.validate(L.defaultConfig()),L.defaultConfig());
for(const c of L.catalog){
 for(const x of [-500,0,20,63,200])for(const y of [-20,0,7,17,50])for(const w of [-5,c.mw,c.w,100])for(const h of [-4,c.mh,c.h,40]){
  const r=L.rect(c.kind,x,y,w,h);
  ok(r.gx>=0&&r.gy>=0&&r.gx+r.gw<=64&&r.gy+r.gh<=18&&r.gw>=c.mw&&r.gh>=c.mh);
 }
 const r=L.findFree(c.kind,[]);eq(r,{gx:0,gy:0,gw:c.w,gh:c.h});
}
eq(L.rect('cpu',NaN,0,5,5),null);eq(L.rect('unknown',0,0,5,5),null);
ok(!L.overlaps({gx:0,gy:0,gw:10,gh:10},{gx:10,gy:0,gw:10,gh:10}));
ok(L.overlaps({gx:0,gy:0,gw:10,gh:10},{gx:9,gy:0,gw:10,gh:10}));
const all={wid:'full',gx:0,gy:0,gw:64,gh:18};eq(L.findFree('audio',[all]),null);ok(L.fits(all,[all],'full'));
const cfg=L.defaultConfig();cfg.widgets.push({...L.findFree('audio',[]),wid:'audio1',pid:'page-1',kind:'audio',hiddenJson:'["in:mic"]',showInputs:false});
const saved=L.validate(cfg);eq(saved.widgets[0].hiddenJson,'["in:mic"]');eq(saved.widgets[0].showInputs,false);eq(L.validate(JSON.parse(JSON.stringify(saved))),saved);
throws(()=>L.validate({...cfg,schemaVersion:9}));throws(()=>L.validate({...cfg,pages:[]}));
throws(()=>L.validate({...cfg,widgets:[cfg.widgets[0],{...cfg.widgets[0],wid:'other'}]}));
throws(()=>L.validate({...cfg,widgets:[{...cfg.widgets[0],pid:'missing'}]}));
throws(()=>L.validate({...cfg,widgets:[{...cfg.widgets[0],kind:'unknown'}]}));
throws(()=>L.validate({...cfg,widgets:[{...cfg.widgets[0],gw:NaN}]}));
const out={name:'speakers',id:10,isSink:true,isStream:false}, mic={name:'mic',id:20,isSink:false,isStream:false}, app={name:'browser',id:30,isSink:false,isStream:true}, cap={name:'obs',id:31,isSink:true,isStream:true};
eq(A.key(mic),A.key({...mic,id:999}));eq(A.key(out),'out:speakers');eq(A.key(app),'app:browser');eq(A.key(cap),'capture:obs');
const ns=[out,mic,app,cap];eq(A.visible(ns,'[]',true,true,true),ns);eq(A.visible(ns,'["in:mic"]',true,true,true),[out,app,cap]);eq(A.visible(ns,'[]',false,true,false),[out]);eq(A.visible(ns,'bad',true,false,false),[mic]);eq(A.visible(ns,'[]',false,false,false),[]);
// Copy/paste geometry placement & M04 preserved settings cloning
const placedNext = L.findFreeSize('obs_scene', [{wid:'w1',gx:0,gy:0,gw:8,gh:6}], 8, 6, 0, 0);
eq(placedNext, {gx:8,gy:0,gw:8,gh:6});
const doc = L.defaultConfig();
doc.widgets.push({...L.findFree('obs_scene',[]),wid:'w-src',pid:'page-1',kind:'obs_scene',pluginSettings:{version:1,values:{scene:'Jeu',icon:'game',imagePath:'/tmp/a.jpg',showTitle:false}}});
const readState = L.readDashboard(JSON.stringify(doc));
const extracted = L.extractWidgetData(readState.preserved, 'w-src', 'obs_scene');
ok(typeof extracted === 'string' && extracted.includes('/tmp/a.jpg'));
const clonedPreserved = L.cloneWidgetData(readState.preserved, extracted, 'w-copy', 'obs_scene');
const sceneContract = {kind:'obs_scene',version:1,rules:{scene:v=>v,imagePath:v=>v,showTitle:v=>v}};
eq(L.pluginSetting(clonedPreserved, 'w-copy', 'obs_scene', sceneContract, 'scene'), 'Jeu');
eq(L.pluginSetting(clonedPreserved, 'w-copy', 'obs_scene', sceneContract, 'imagePath'), '/tmp/a.jpg');
eq(L.pluginSetting(clonedPreserved, 'w-copy', 'obs_scene', sceneContract, 'showTitle'), false);
// Multi-selection group move, alignment & group paste geometry
const grpOrigins = [{wid:'a',kind:'obs_scene',gx:0,gy:0,gw:8,gh:6},{wid:'b',kind:'obs_scene',gx:8,gy:2,gw:8,gh:6}];
const grpItems = grpOrigins.concat([{wid:'obs',gx:30,gy:0,gw:8,gh:6}]);
eq(L.moveGroupDelta(grpOrigins, 4, 2, grpItems), [{wid:'a',gx:4,gy:2,gw:8,gh:6},{wid:'b',gx:12,gy:4,gw:8,gh:6}]);
eq(L.moveGroupDelta(grpOrigins, 20, 0, grpItems), null); // overlaps 'obs' at x=30
eq(L.alignGroup(grpOrigins, 'top', grpItems), [{wid:'a',gx:0,gy:0,gw:8,gh:6},{wid:'b',gx:8,gy:0,gw:8,gh:6}]);
const pastedGrp = L.findFreeGroup(grpOrigins, grpOrigins, true);
eq(pastedGrp, [{gx:16,gy:0,gw:8,gh:6},{gx:24,gy:2,gw:8,gh:6}]);
// Half-cell (0.5), double-cell (2.0) and free-snap (0.05) grid geometry
eq(L.roundGrid(4.3, 0.5), 4.5);
eq(L.roundGrid(4.3, 2), 4);
eq(L.rect('obs_scene', 4.4, 2.6, 8.4, 6.2, 0.5), {gx:4.5, gy:2.5, gw:8.5, gh:6});
eq(L.rect('obs_scene', 4.9, 3.1, 8, 6, 2), {gx:4, gy:4, gw:8, gh:6});
ok(!L.overlaps({gx:0,gy:0,gw:8.5,gh:6},{gx:8.5,gy:0,gw:8,gh:6}));
eq(L.moveGroupDelta(grpOrigins, 1.4, 0.6, grpItems, 0.5), [{wid:'a',gx:1.5,gy:0.5,gw:8,gh:6},{wid:'b',gx:9.5,gy:2.5,gw:8,gh:6}]);
// Backdrop group_frame coexists with foreground widgets while forbidding same-layer overlap.
const gDoc = L.defaultConfig();
gDoc.widgets.push({wid:'gf1',pid:'page-1',kind:'group_frame',gx:0,gy:0,gw:24,gh:12,label:'Groupe OBS',titleVAlign:'bottom'});
gDoc.widgets.push({wid:'fg1',pid:'page-1',kind:'obs_scene',gx:2,gy:2,gw:8,gh:6,titleVAlign:'top'});
const gValid = L.validate(gDoc);
eq(gValid.widgets.length, 2);
eq(gValid.widgets[0].titleVAlign, 'bottom');
eq(gValid.widgets[1].titleVAlign, 'top');
throws(()=>L.validate({...gDoc, widgets:gDoc.widgets.concat([{wid:'gf2',pid:'page-1',kind:'group_frame',gx:4,gy:4,gw:12,gh:8}])}));
// Per-widget Twitch account selection (schema 1 optional scalar role).
for (const k of ['favorites','twitch_favorites','twitch','chat','viewers','peak','average','duration','streamtitle']) ok(L.isTwitchWidget(k));
for (const k of ['stream_status','obs_scene','cpu','audio']) ok(!L.isTwitchWidget(k));
eq(L.twitchAccountId('123456'), '123456');
eq(L.twitchAccountId('bad'), '');
eq(L.twitchAccountId(undefined), '');
const tDoc = L.defaultConfig();
tDoc.widgets.push({wid:'tf1',pid:'page-1',kind:'twitch_favorites',gx:0,gy:0,gw:18,gh:16,twitchAccountId:'98765'});
tDoc.widgets.push({wid:'vw1',pid:'page-1',kind:'viewers',gx:20,gy:0,gw:14,gh:6,twitchAccountId:'invalid'});
tDoc.widgets.push({wid:'cp1',pid:'page-1',kind:'cpu',gx:36,gy:0,gw:14,gh:8,twitchAccountId:'98765'});
const tValid = L.validate(tDoc);
eq(tValid.widgets[0].twitchAccountId, '98765');
eq(tValid.widgets[1].twitchAccountId, '');
eq(tValid.widgets[2].twitchAccountId, '');
console.log(`${tests} assertions JS réussies (géométrie, validation JSON, catalogue, filtres audio, copier-coller, multi-sélection).`);
