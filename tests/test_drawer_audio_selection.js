'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const read=f=>fs.readFileSync(__dirname+'/../'+f,'utf8');
function load(f){let c=vm.createContext({});vm.runInContext(read(f),c);return c;}
const L=require('./helpers/layout')(),A=load('core/Audio.js');
let count=0;
function eq(a,b){assert.equal(a,b);count++;}
function deep(a,b){eq(JSON.stringify(a),JSON.stringify(b));}
function ok(a){assert.ok(a);count++;}
const nodes=[{id:1,isSink:true,name:'browser',description:'Browser',audio:{volume:.8,muted:false}}, {id:2,isSink:true,name:'browser.headphones',description:'Browser',audio:{volume:1,muted:true}}, {id:3,isSink:false,name:'mic',description:'Micro'}, {id:4,isStream:true,isSink:false,name:'music',description:'Music'}, {id:5,isStream:true,isSink:true,name:'capture'}];
const keys=['out:browser','out:browser.headphones','in:mic','app:music','capture:capture'];
const js=JSON.stringify;
const shown=(source,ns=nodes)=>A.visible(ns,source.hiddenJson,source.showInputs,source.showOutputs,source.showApps,source.audioSelectionJson).map(A.key);
const page={wid:'audio-page',kind:'audio',hiddenJson:'["out:browser.headphones"]',showInputs:false,showOutputs:true,showApps:false};
const original=js(page),volumes=js(nodes);
const rows=[page,{wid:'clock',kind:'clock'}];
const opt='drawerAudioSelection';
eq(L.globalOptions({})[opt],'');
for(const v of [undefined,null,0,true,[],{},'bad','null','{}','"[]"'])eq(L.globalOption(opt,v),'');
eq(L.globalOption(opt,'[]'),'[]');
eq(L.globalOption(opt,'["out:browser","out:browser",null,12,"unknown","in:","app:music"]'),'["out:browser","app:music"]');
eq(JSON.parse(L.globalOption(opt,js(Array.from({length:600},(_,i)=>'out:'+i)))).length,512);
eq(L.globalOption(opt,js(['out:'+'x'.repeat(2048)])),'[]');
let cfg=L.defaultConfig();cfg.globalSettings[opt]=js([keys[0],keys[3]]);
eq(L.validate(JSON.parse(js(cfg))).globalSettings[opt],cfg.globalSettings[opt]);
let old=L.defaultConfig();delete old.globalSettings[opt];eq(L.validate(old).globalSettings[opt],'');
deep(shown(L.overlaySource('audio',rows,'')),keys);
deep(shown(L.overlaySource('widget:audio-page',rows,'')),[keys[0]]);
eq(L.overlaySource('widget:audio-page',rows,''),page);
for(const choice of ['audio','widget:audio-page','widget:deleted']){
  for(let mask=0;mask<32;mask++){
    const selected=keys.filter((k,i)=>mask&(1<<i));
    const source=L.overlaySource(choice,rows,js(selected));
    deep(shown(source),selected);
    deep(shown(source,nodes.filter(n=>n.id!==1)),selected.filter(k=>k!==keys[0]));
    deep(shown(source,nodes.map(n=>({...n,id:n.id+100}))),selected);
    deep(shown(source,nodes.concat([{id:88,isSink:true,name:'new'}])),selected);
    eq(js(page),original);eq(js(nodes),volumes);
  }
}
eq(L.overlaySource('off',rows,js(keys)),null);
eq(L.overlaySource('widget:clock',rows,js(keys)),rows[1]);
let selected=A.toggleSelection('[]',keys[3],true);eq(selected,js([keys[3]]));
eq(A.toggleSelection(selected,keys[3],true),selected);eq(A.toggleSelection(selected,keys[3],false),'[]');
deep(A.selectionKeys(nodes.concat(nodes)),keys);
let choices=A.selectionRows(nodes.slice(0,3),js([keys[0],keys[3],keys[4]]));
eq(choices.length,5);eq(choices[3].present,false);eq(choices[4].key,keys[4]);
ok(choices[0].label.includes('browser'));ok(choices[1].label.includes('browser.headphones'));
eq(A.selectionRows(nodes.concat(nodes),js(keys)).length,5);
eq(A.selectionRows(nodes,js(keys))[4].present,true);
// Exercise actual persistent store functions in the existing JS harness pattern.
function extract(source,name){const start=source.indexOf('function '+name+'(');ok(start>=0);let i=source.indexOf('{',start),d=1,j=i+1;for(;d&&j<source.length;j++){if(source[j]==='{')d++;else if(source[j]==='}')d--}return source.slice(start,j);}
let saves=0;const store=vm.createContext({L,ready:true,globalSettings:L.globalOptions({overlayWidget:'widget:audio-page'}),widget:id=>rows.find(w=>w.wid===id),save(){saves++}});
vm.runInContext(['setGlobal','overlaySource'].map(k=>extract(read('core/DashboardStore.qml'),k)).join('\n'),store);
eq(store.setGlobal(opt,js([keys[1],keys[4]])),true);eq(saves,1);deep(shown(store.overlaySource()),[keys[1],keys[4]]);
eq(store.setGlobal(opt,js([keys[1],keys[4]])),true);eq(saves,1);
store.setGlobal('overlayWidget','widget:clock');eq(store.overlaySource().kind,'clock');
store.setGlobal('overlayWidget','audio');deep(shown(store.overlaySource()),[keys[1],keys[4]]);
store.setGlobal(opt,'[]');deep(shown(store.overlaySource()),[]);
store.setGlobal(opt,'');deep(shown(store.overlaySource()),keys);
store.ready=false;eq(store.setGlobal(opt,js(keys)),false);eq(store.globalSettings[opt],'');
for(const [file,tokens] of Object.entries({
  'core/WidgetDrawer.qml':['drawer.source.audioSelectionJson','audioSelectionJson:'],
  'widgets/WidgetHost.qml':['property string audioSelectionJson: ""','selectionJson:host.audioSelectionJson'],
  'widgets/AudioMixer.qml':['property string selectionJson: ""','showApps,selectionJson)'],
  'studio/DrawerSettings.qml':['visible: panel.isAudio','StudioTrackCheckBox {','panel.visibleAudioKeys','AudioLogic.toggleSelection','panel.store.setGlobal("drawerAudioSelection", "[]")','contentWidth:availableWidth','service.audioNodes'],
  'studio/StudioWindow.qml':['height: Math.max(win.pagesTab ? 570 : 490, studioViewport.height / scale)','visible:win.drawerTab; store:win.globalStore; service:win.service']
}))for(const token of tokens)ok(read(file).includes(token));
console.log(count+' assertions selection audio du tiroir, migration, hotplug simule, persistance et raccordements statiques OK');
