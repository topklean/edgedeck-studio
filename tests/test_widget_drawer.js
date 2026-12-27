'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const base=__dirname+'/../',read=f=>fs.readFileSync(base+f,'utf8');
function load(f){const c=vm.createContext({});vm.runInContext(read(f),c);return c}
function extract(source,name){const start=source.indexOf('function '+name+'(');assert.ok(start>=0,name);let i=source.indexOf('{',start),d=1,j=i+1;for(;d&&j<source.length;j++){if(source[j]==='{')d++;else if(source[j]==='}')d--}return source.slice(start,j)}
let n=0;function eq(a,b){assert.equal(a,b);n++}function ok(a){assert.ok(a);n++}
const L=require('./helpers/layout')(),D=load('core/Drawer.js'),S=load('core/Swipe.js');
for(const x of [undefined,null,0,false,[],{},'video','widget:','x'.repeat(2049)])eq(L.globalOption('overlayWidget',x),'audio');
for(const x of ['off','audio','widget:my-audio'])eq(L.globalOption('overlayWidget',x),x);
let old=L.defaultConfig();delete old.globalSettings.overlayWidget;eq(L.validate(old).globalSettings.overlayWidget,'audio');eq(L.validate(old).schemaVersion,1);
for(const kind of ['favorites','video','twitch','chat','system','not-a-widget'])eq(L.overlayEligible(kind),false);
for(const kind of ['audio','clock','media_controls','cpu','image','monitor_network'])eq(L.overlayEligible(kind),true);
let rows=[{wid:'a',kind:'audio',hiddenJson:'["out:foo"]',showApps:false},{wid:'b',kind:'video'},{wid:'c',kind:'cpu'}];
eq(L.overlaySource('off',rows),null);eq(L.overlaySource('audio',rows).kind,'audio');eq(L.overlaySource('audio',[]).showApps,true);eq(L.overlaySource('widget:a',rows),rows[0]);eq(L.overlaySource('widget:c',rows),rows[2]);eq(L.overlaySource('widget:b',rows).kind,'audio');eq(L.overlaySource('widget:missing',rows).kind,'audio');
for(let h=0;h<=40;h++){eq(D.edgeHeight(h,false),h);eq(D.edgeHeight(h,true),Math.max(18,h))}
for(const h of [100,200,320,360]){
 const t=Math.min(64,Math.max(32,h*.2));
 eq(D.commit(false,t-1,h),false);eq(D.commit(false,t,h),true);eq(D.commit(false,-h,h),false);
 eq(D.commit(true,-t+1,h),true);eq(D.commit(true,-t,h),false);eq(D.commit(true,h,h),true);
 for(const start of [0,.25,.5,.75,1])for(let dy=-400;dy<=400;dy+=4){const f=D.fraction(start,dy,h);eq(f,Math.max(0,Math.min(1,start+dy/h)));ok(f>=0&&f<=1)}
}
// Exercise actual QML functions, no synthetic Qt runtime claim.
const sheet=read('core/WidgetDrawer.qml'),gesture=read('core/DrawerGesture.qml'),shell=read('shell.qml'),storeSrc=read('core/DashboardStore.qml');
let anim={stop(){},start(){sheetCtx.progress=this.to}},focus=0;
const sheetCtx=vm.createContext({DrawerLogic:D,available:true,opened:false,progress:0,dragging:false,dragWasOpen:false,dragStart:0,panelHeight:320,animation:anim,store:{globalSettings:{animationPercent:100}},navigation:{inOverview:false,forceActiveFocus(){focus++}}});
vm.runInContext(['setOpened','beginDrag','moveDrag','finishDrag','cancelDrag','reset'].map(k=>extract(sheet,k)).join('\n'),sheetCtx);
const calls={begin:0,move:0,end:0,cancel:0};
const nav={width:1280,beginSwipe(){calls.begin++;return true},moveSwipe(){calls.move++},endSwipe(){calls.end++},cancelSwipe(){calls.cancel++}};
const g=vm.createContext({controller:sheetCtx,navigation:nav,SwipeLogic:S,closing:false,horizontalAllowed:true,openOnCenterTap:true,axis:0,tracking:false,ownsSwipe:false,origin:null});
vm.runInContext(['beginGesture','moveGesture','finishGesture','cancelGesture'].map(k=>extract(gesture,k)).join('\n'),g);
function start(x=10,y=0){g.beginGesture({x,y})}function move(x,y){g.moveGesture({x,y})}function finish(x,y){g.finishGesture({x,y})}
start();move(10,32);eq(sheetCtx.progress,.1);finish(10,63);eq(sheetCtx.opened,false);eq(sheetCtx.progress,0);
start();move(10,80);eq(sheetCtx.progress,.25);finish(10,80);eq(sheetCtx.opened,true);eq(sheetCtx.progress,1);eq(calls.begin,0);
g.closing=true;g.openOnCenterTap=false;g.horizontalAllowed=false;
start(10,25);move(10,-15);eq(sheetCtx.progress,.875);finish(10,-15);eq(sheetCtx.opened,true);
start(10,25);move(10,-100);finish(10,-100);eq(sheetCtx.opened,false);eq(sheetCtx.progress,0);
g.closing=false;g.openOnCenterTap=true;g.horizontalAllowed=true;
start();move(60,0);move(60,240);finish(60,240);eq(calls.begin,1);eq(calls.end,1);eq(sheetCtx.opened,false);eq(sheetCtx.progress,0);
start();move(10,20);move(300,90);finish(300,90);eq(sheetCtx.opened,true);eq(calls.begin,1);
sheetCtx.reset();start();move(10,150);g.cancelGesture();eq(sheetCtx.opened,false);eq(sheetCtx.progress,0);
start();move(100,0);g.cancelGesture();eq(calls.cancel,1);eq(calls.end,1);
start(640,0);finish(641,1);eq(sheetCtx.opened,true);ok(focus>0);
sheetCtx.reset();start(10,0);finish(10,0);eq(sheetCtx.opened,false);
g.horizontalAllowed=false;start();move(100,0);finish(100,0);eq(calls.begin,2);eq(sheetCtx.opened,false);
start();move(10,100);finish(10,100);eq(sheetCtx.opened,true);sheetCtx.navigation.inOverview=true;sheetCtx.reset();eq(sheetCtx.opened,false);eq(sheetCtx.progress,0);sheetCtx.setOpened(true);eq(sheetCtx.opened,false);
sheetCtx.navigation.inOverview=false;sheetCtx.available=false;sheetCtx.setOpened(true);eq(sheetCtx.opened,false);sheetCtx.available=true;sheetCtx.store.globalSettings.animationPercent=0;sheetCtx.setOpened(true);eq(sheetCtx.progress,1);sheetCtx.setOpened(false);eq(sheetCtx.progress,0);
// Reuse model roles (copy), not a widget/player instance. Deleted widget fallback.
let records=[{wid:'a',pid:'p',kind:'audio',label:'Mon audio',path:'',hiddenJson:'["out:test"]',showInputs:false,showOutputs:true,showApps:false,fontSize:24},{wid:'b',pid:'p',kind:'favorites',label:'Live'}];
let model={get count(){return records.length},get(i){return records[i]}};
const store=vm.createContext({L,widgets:model,pages:{get(){return {name:'Page A'}}},pageIndex(){return 0},widget(id){return records.find(w=>w.wid===id)||null},globalSettings:{overlayWidget:'widget:a'}});
vm.runInContext(['overlayChoices','overlaySource'].map(k=>extract(storeSrc,k)).join('\n'),store);
eq(store.overlayChoices().length,3);eq(store.overlayChoices()[2].value,'widget:a');let src=store.overlaySource();eq(src.hiddenJson,'["out:test"]');eq(src.showApps,false);eq(src.spec.kind,'audio');records[0].showApps=true;eq(src.showApps,false);eq(store.overlaySource().showApps,true);records.shift();eq(store.overlaySource().kind,'audio');eq(store.overlaySource().showInputs,true);store.globalSettings.overlayWidget='off';eq(store.overlaySource(),null);
ok(shell.includes('DeckCanvas {'));
const deckCanvas=read('core/DeckCanvas.qml');
for(const t of ['WidgetDrawer { id:drawer; anchors.fill:parent; z:120','height: canvas.topGestureStripHeight','horizontalAllowed:canvasRoot.deckStore.globalSettings.gestureStripHeight>0','topDrawerGesture.cancelGesture();drawer.reset()','enabled: !canvas.inOverview && !drawer.shown && pid === canvasRoot.deckStore.currentPage','activePage:widget.pid===canvasRoot.deckStore.currentPage'])ok(deckCanvas.includes(t));
for(const t of ['WidgetHost {','service:drawer.service','navigation:null','active:drawer.shown','enabled:drawer.opened && !drawer.dragging','onClicked:drawer.setOpened(false)','onInOverviewChanged()','onAvailableChanged: if(!available)reset()','controller:drawer; navigation:drawer.navigation; closing:true'])ok(sheet.includes(t));
ok(read('studio/DrawerSettings.qml').includes('panel.store.setGlobal("overlayWidget", currentValue)'));
console.log(n+' assertions drawer: selection, migration, bounds, simulated gestures, store and static wiring OK');
