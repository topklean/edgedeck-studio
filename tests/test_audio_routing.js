'use strict';
const assert = require('node:assert/strict');
const vm = require('node:vm');
const {read} = require('./helpers/module_sources');
const ctx = vm.createContext({});
vm.runInContext(read('modules/audio/AudioRouting.js'), ctx);
const a = {id:'qt-A', description:'Same label', isDefault:true};
const b = {id:'qt-B', description:'Same label', isDefault:false};
const absent = {id:'', description:'', isDefault:false};
let count = 0;
function eq(a,b) { assert.deepEqual(a,b); count++; }
function route(outputs, def, request, device, state) {
    const r = ctx.resolve(outputs,def,request);
    eq(r.device,device); eq(r.requestedId,request); eq(r.selectedId,ctx.encodeId(device.id)); eq(r.state,state); eq(r.blocked,state==='unavailable-muted');
}
route([a,b],a,'',a,'system-default');
route([a,b],a,'text:qt-B',b,'selected');
route([a,b],a,'text:qt-A',a,'selected');
route([a],a,'text:qt-B',a,'unavailable-muted');
route([],absent,'text:qt-B',absent,'unavailable-muted');
route([],absent,'',absent,'unavailable');
route([a,b],b,'text:qt-A',a,'selected');
route([a,b],b,'',b,'system-default');
const fresh = {...b};
route([a,fresh],a,'text:qt-B',fresh,'selected');
eq(ctx.findOutput([a,b],'Same label'),null);
eq(ctx.findOutput([a,b],'QT-B'),null);
eq(ctx.findOutput([a,b],''),null);
eq(ctx.findOutput([a,b],null),null);
eq(JSON.parse(JSON.stringify(ctx.describeOutputs([a,b]))),[{...a,id:"text:qt-A"},{...b,id:"text:qt-B"}]);
// Use real ArrayBuffers constructed in the same JS realm as the resolver.
const binary = vm.runInContext(`({
    first: new Uint8Array([0, 15, 128, 255]).buffer,
    second: new Uint8Array([0, 15, 128, 254]).buffer,
    fresh: new Uint8Array([0, 15, 128, 255]).buffer,
    empty: new ArrayBuffer(0),
    view: new Uint8Array([1, 2])
})`, ctx);
const x = {id:binary.first, description:'Media', isDefault:true};
const y = {id:binary.second, description:'Media', isDefault:false};
const replacement = {...x,id:binary.fresh};
eq(ctx.encodeId(binary.first),'hex:000f80ff');
eq(ctx.encodeId(binary.fresh),'hex:000f80ff');
eq(ctx.encodeId(binary.second),'hex:000f80fe');
eq(ctx.encodeId(binary.empty),'');
eq(ctx.encodeId(binary.view),'');
eq(ctx.encodeId({}),''); eq(ctx.encodeId(null),''); eq(ctx.encodeId(undefined),'');
eq(ctx.encodeId('hex:000f80ff'),'text:hex:000f80ff');
eq(ctx.encodeId('🎬 Media'),'text:🎬 Media');
eq(ctx.findOutput([x,y],'hex:000f80fe'),y);
eq(ctx.findOutput([replacement,y],'hex:000f80ff'),replacement);
eq(ctx.findOutput([x,y],'Media'),null);
eq(ctx.findOutput([x,y],'hex:000F80FF'),null);
eq(ctx.findOutput([x,y],{}),null);
eq(JSON.parse(JSON.stringify(ctx.describeOutputs([x,y]))),[
    {id:'hex:000f80ff',description:'Media',isDefault:true},
    {id:'hex:000f80fe',description:'Media',isDefault:false}]);
route([x,y],x,'hex:000f80fe',y,'selected');
route([x],x,'hex:000f80fe',x,'unavailable-muted');
route([replacement,y],y,'hex:000f80ff',replacement,'selected');
const emptyDevice = {id:binary.empty};
route([],emptyDevice,'hex:000f80fe',emptyDevice,'unavailable-muted');
eq(JSON.parse(JSON.stringify(ctx.describe(ctx.resolve([x,y],x,'hex:000f80fe')))),
    {requestedId:'hex:000f80fe',selectedId:'hex:000f80fe',selectedDescription:'Media',state:'selected',blocked:false});
// Exercise actual service function and instance registry in simulation, not QML binding tests.
const svc = read('modules/audio/AudioRoutingService.qml');
const set = svc.slice(svc.indexOf('    function setRoute('),svc.indexOf('    function snapshot('));
const rows = [
    {wid:'tw-1',pid:'p1',kind:'favorites',label:''},
    {wid:'v-1',pid:'p2',kind:'video',label:'Film'},
    {wid:'v-2',pid:'p3',kind:'video',label:''},
    {wid:'mpris',pid:'p1',kind:'media_play',label:''},
    {wid:'stats',pid:'p1',kind:'twitch',label:''}
];
const model = {get count(){return rows.length},get:i=>rows[i]};
const instances = ctx.playerInstances(model);
eq(JSON.parse(JSON.stringify(instances)),[
    {wid:'tw-1',target:'widget:tw-1',role:'twitch',pageId:'p1',label:'Twitch Favoris'},
    {wid:'v-1',target:'widget:v-1',role:'video',pageId:'p2',label:'Film'},
    {wid:'v-2',target:'widget:v-2',role:'video',pageId:'p3',label:'Vidéo locale'}]);
eq(ctx.playerInstances(null).length,0);
Object.assign(ctx,{Routing:ctx, mediaDevices:{audioOutputs:[a,b]},instances,requests:{}});
let writable=true;
ctx.routeStore={setAudioRoute(wid,id) {
    if(!writable)return false;
    const w=rows.find(w=>w.wid===wid);
    if(!w)return false;
    w.audioDeviceId=id;
    ctx.requests=ctx.requestsFromModel(model);
    return true;
}};
vm.runInContext(set,ctx);
const setRoute=(target,id)=>JSON.parse(ctx.setRoute(target,id));
const req=wid=>ctx.requestFor(ctx.requests,wid);
eq(setRoute('twitch','text:qt-A'),{ok:true,wid:'tw-1',role:'twitch',requestedId:'text:qt-A'});
eq(setRoute('widget:v-1','text:qt-B').ok,true);
eq(setRoute('widget:v-2','text:qt-A').ok,true);
eq(req('tw-1'),'text:qt-A'); eq(req('v-1'),'text:qt-B'); eq(req('v-2'),'text:qt-A');
const old=ctx.requests;
eq(setRoute('video','text:qt-A').error,'ambiguous-role');
eq(setRoute('widget:v-2','wrong').error,'unknown-output');
eq(setRoute('widget:missing','text:qt-A').error,'unknown-widget');
eq(setRoute('widget:mpris','text:qt-A').error,'unknown-widget');
eq(setRoute('other','text:qt-A').error,'unknown-role');
eq(ctx.requests,old);
writable=false; eq(setRoute('twitch','text:qt-B').error,'store-unavailable'); eq(ctx.requests,old); writable=true;
eq(setRoute('widget:v-1','text:qt-B').ok,true); eq(ctx.requests,old);
eq(setRoute('widget:v-1','').ok,true); eq(req('v-1'),''); eq(req('v-2'),'text:qt-A'); eq(req('tw-1'),'text:qt-A');
ctx.mediaDevices.audioOutputs = [x,y];
eq(setRoute('twitch','hex:000f80ff').ok,true);
eq(setRoute('widget:v-1','hex:000f80fe').ok,true);
eq(setRoute('twitch','{}').ok,false);
eq(req('tw-1'),'hex:000f80ff'); eq(req('v-1'),'hex:000f80fe');
eq(JSON.parse(JSON.stringify(ctx.requestsFromModel(model))),JSON.parse(JSON.stringify(ctx.requests)));
const moved=rows.map(w=>({...w,pid:'new-page'}));
const movedInstances=ctx.playerInstances({count:moved.length,get:i=>moved[i]});
eq(movedInstances.map(p=>p.pageId).join(","),"new-page,new-page,new-page");
eq(ctx.requestsFromModel({count:moved.length,get:i=>moved[i]}),ctx.requests);
rows.splice(rows.findIndex(w=>w.wid==='v-2'),1);
ctx.instances=ctx.playerInstances(model); ctx.requests=ctx.requestsFromModel(model);
eq(req('v-2'),''); eq(req('v-1'),'hex:000f80fe');
eq(setRoute('video','hex:000f80ff').ok,true); eq(req('v-1'),'hex:000f80ff');
rows.splice(0,rows.length); ctx.instances=ctx.playerInstances(model); ctx.requests=ctx.requestsFromModel(model);
eq(Object.keys(ctx.requests).length,0); eq(setRoute('twitch','').error,'no-instance');
const special=ctx.requestsFromModel({count:1,get:()=>({wid:'__proto__',kind:'video',audioDeviceId:'text:qt-A'})});
eq(ctx.requestFor(special,'__proto__'),'text:qt-A'); eq(Object.keys(special)[0],'widget:__proto__');
// A lost target remains requested, and reconnect resolves the original Qt device.
const wanted='hex:000f80fe';
const lost=ctx.resolve([x],x,wanted);
eq(lost.blocked,true); eq(lost.requestedId,wanted);
const restored=ctx.resolve([x,y],x,lost.requestedId);
eq(restored.blocked,false); eq(restored.device,y);
// Execute the actual snapshot implementation with simulated devices and two same-role instances.
ctx.instances=instances;
const snapshotRows=instances.map(p=>({wid:p.wid,kind:p.role==='twitch'?'favorites':'video',audioDeviceId:p.wid==='tw-1'?'text:qt-A':p.wid==='v-1'?'text:qt-B':''}));
ctx.requests=ctx.requestsFromModel({count:snapshotRows.length,get:i=>snapshotRows[i]});
ctx.mediaDevices={audioOutputs:[a,b],defaultAudioOutput:a};
ctx.routeFor=wid=>ctx.resolve(ctx.mediaDevices.audioOutputs,ctx.mediaDevices.defaultAudioOutput,ctx.requestFor(ctx.requests,wid));
vm.runInContext(svc.slice(svc.indexOf('    function snapshot('),svc.lastIndexOf('\n}')),ctx);
const snapshot=JSON.parse(ctx.snapshot());
eq(snapshot.players.length,3); eq(snapshot.video.state,'ambiguous-role');
eq(snapshot.twitch.selectedId,'text:qt-A'); eq(snapshot.players[1].selectedId,'text:qt-B');
eq(snapshot.players[2].state,'system-default'); eq(snapshot.players[1].target,'widget:v-1');
eq(snapshot.players[1].blocked,false); eq(snapshot.outputs[0].id,'text:qt-A');
const shell=read('shell.qml'), host=read('widgets/WidgetHost.qml'), adapter=read('modules/audio/RoutedAudioOutput.qml');
assert.equal((shell.match(/Audio\.AudioRoutingService\s*\{/g)||[]).length,1); count++;
assert.equal((svc.match(/MediaDevices\s*\{/g)||[]).length,1); count++;
assert.equal((host.match(/audioRouting:host\.service\.audioRouting/g)||[]).length,3); count++;
for (const [file,role] of [['FavoritesPage','twitch'],['VideoPage','video']]) {
    const source=read('pages/'+file+'.qml') + (role==='twitch' ? read('modules/twitch/TwitchPlaybackController.qml') : '');
    assert.equal((source.match(/\bMediaPlayer\s*\{/g)||[]).length,1); count++;
    assert.equal((source.match(/Audio\.RoutedAudioOutput\s*\{/g)||[]).length,1); count++;
    assert.ok(source.includes('route: page.audioRouting.routeFor(page.widgetId)')); count++;
    assert.ok(source.includes('required property string widgetId')); count++;
}
assert.ok(adapter.includes('device: output.route.device')); count++;
assert.ok(adapter.includes('required property var route')); count++;
assert.ok(adapter.includes('muted: output.userMuted || output.routeBlocked')); count++;
assert.ok(shell.includes('DeckCanvas {')); count++;
assert.ok(read('core/DeckCanvas.qml').includes('widgetId:widget.wid')); count++;
assert.ok(shell.includes('widgetModel: dashboard.widgets')); count++;
assert.ok(shell.includes('widgetRevision: dashboard.revision')); count++;
assert.equal((host.match(/widgetId:host\.widgetId/g)||[]).length,9); count++;
assert.ok(read('core/WidgetDrawer.qml').includes('widgetId:drawer.source')); count++;
assert.ok(read('modules/twitch/TwitchToolbar.qml').includes('audio.userMuted = !audio.userMuted')); count++;
assert.ok(read('modules/twitch/TwitchPlaybackController.qml').includes('if (!keepMute) audio.userMuted = false')); count++;
console.log(`${count} checks Qt audio routing (JS simulation / static, not hardware)`);
