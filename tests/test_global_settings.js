'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const base=__dirname+'/../';
const read=f=>fs.readFileSync(base+f,'utf8');
function load(f){const c=vm.createContext({});vm.runInContext(read(f),c);return c}
const L=require('./helpers/layout')(), S=load('core/Swipe.js'), O=load('core/Overview.js');
let n=0;function eq(a,b){assert.equal(a,b);n++}function ok(a){assert.ok(a);n++}function deep(a,b){eq(JSON.stringify(a),JSON.stringify(b))}
const defaults={swipeThreshold:25,wrapPages:false,showOverviewButton:true,overviewGesture:true,overviewThreshold:32,animationPercent:100,gestureStripHeight:18,showPageIndicator:false,chromeAutoHide:true,chromeAutoHideSeconds:2,overlayWidget:"audio",drawerAudioSelection:"",drawerAudioOrder:"[]",buttonShape:"original",buttonStyle:"original",widgetShape:"original",widgetStyle:"original",widgetOpacity:100,iconScale:100,iconColor:"original",iconWeight:"original",pageIconTheme:"builtin",themeId:"",sliderTrackWidth:7,audioStripWidth:0,audioPeakMeter:true,sliderShape:"original",sliderStyle:"original",drawerTopFlare:false,drawerShowBorder:true,drawerFlareRadius:14,sliderHandleStyle:"original",confirmDeletion:true};
for(const bad of [undefined,null,0,false,'a',[]])deep(L.globalOptions(bad),defaults);
let old=L.defaultConfig();delete old.globalSettings;deep(L.validate(old).globalSettings,defaults);
const cfg=L.defaultConfig();cfg.themeIndex=3;cfg.globalSettings={...defaults,swipeThreshold:17,wrapPages:true,showOverviewButton:false,overviewGesture:false,overviewThreshold:48,animationPercent:50,gestureStripHeight:0,showPageIndicator:true,chromeAutoHide:false,chromeAutoHideSeconds:5,overlayWidget:"off",buttonShape:"pill",buttonStyle:"outline"};
const validated=L.validate(cfg);deep(validated.globalSettings,cfg.globalSettings);deep(L.validate(JSON.parse(JSON.stringify(validated))),validated);deep(L.withMonitoringPreset(validated,'monitor').globalSettings,cfg.globalSettings);
eq(L.globalOption('swipeThreshold',0),5);eq(L.globalOption('swipeThreshold',100),90);eq(L.globalOption('swipeThreshold',12.4),12);eq(L.globalOption('swipeThreshold','30'),25);eq(L.globalOption('wrapPages','false'),false);eq(L.globalOption('showOverviewButton',0),true);eq(L.globalOption('gestureStripHeight',-1),0);eq(L.globalOption('animationPercent',999),200);eq(L.globalOption('overviewThreshold',5),12);eq(L.globalOption('chromeAutoHide','false'),true);eq(L.globalOption('chromeAutoHide',false),false);eq(L.globalOption('chromeAutoHideSeconds',0),1);eq(L.globalOption('chromeAutoHideSeconds',99),15);eq(L.globalOption('chromeAutoHideSeconds','bad'),2);eq(L.globalOption('unknown',1),undefined);
for(let count=1;count<=32;count++)for(let index=0;index<count;index++)for(const loop of [false,true])for(const direction of [-1,1]){
  const allowed=count>1&&(loop||index+direction>=0&&index+direction<count);
  const canonical=allowed?S.canonical(index+direction,count):index;
  eq(S.adjacent(index,direction,count,loop),canonical);
  const virtual=allowed?index+direction:index;
  eq(S.transitionTarget(index,canonical,direction,count,loop),virtual);
  for(const t of [5,10,15,17,25,33,50,75,90])for(const offset of [-.001,0,.001]){
    const frac=t/100+offset,p=S.position(index,-direction*frac*1280,1280,count,loop);
    ok(Math.abs(p-index)<=1+1e-10);
    const dest=S.destination(index,p,count,t,loop);
    eq(dest,allowed&&offset>=0?virtual:index);
    eq(S.canonical(dest,count),allowed&&offset>=0?canonical:index);
    if(allowed){eq(S.displayIndex(canonical,p,count,loop),virtual);eq(S.displayIndex(index,p,count,loop),index)}
  }
  if(allowed){
    // During a complete page transition both visible delegates travel continuously in the intended direction.
    for(const f of [.01,.1,.25,.5,.75,.9,.99]){
      const p=index+direction*f;
      eq(S.displayIndex(index,p,count,loop),index);
      eq(S.displayIndex(canonical,p,count,loop),virtual);
      ok(Math.abs((S.displayIndex(canonical,p,count,loop)-p)-direction*(1-f))<1e-9);
      ok(Math.abs((S.displayIndex(index,p,count,loop)-p)+direction*f)<1e-9);
    }
    eq(S.displayIndex(canonical,virtual,count,loop),virtual);
    eq(S.displayIndex(canonical,canonical,count,loop),canonical);
  }
}
eq(S.adjacent(0,1,1,true),0);eq(S.adjacent(-1,1,2,true),-1);eq(S.transitionTarget(0,1,0,2,true),1);eq(S.duration(1,0),0);eq(S.duration(1,50),125);eq(S.duration(1,100),250);eq(S.duration(1,200),500);
for(const t of [12,32,48,120])for(const open of [false,true]){eq(O.gesture(0,(open?1:-1)*t,open,t),true);eq(O.gesture(0,(open?1:-1)*(t-1),open,t),false)}
// Exercise actual QML store and canvas functions in a JS harness with model/animation doubles.
function extract(source,name){const start=source.indexOf('function '+name+'(');assert.ok(start>=0,name);let i=source.indexOf('{',start),d=1,j=i+1;for(;d&&j<source.length;j++){if(source[j]==='{')d++;else if(source[j]==='}')d--}return source.slice(start,j)}
const storeSrc=read('core/DashboardStore.qml'), shellSrc=read('shell.qml'), canvasSrc=read('core/DeckCanvas.qml');
const model={rows:[{pid:'a'},{pid:'b'},{pid:'c'}],get count(){return this.rows.length},get(i){return this.rows[i]}};
let saves=0;const store=vm.createContext({L,S,pages:model,ready:true,globalSettings:L.globalOptions({wrapPages:true}),navigationStep:0,currentPage:'a',selectedWidget:'w',themeIndex:3,revision:0,save(){saves++}});
vm.runInContext(['setGlobal','resetGlobals','pageIndex','choosePage','nextPage'].map(k=>extract(storeSrc,k)).join('\n'),store);
eq(store.setGlobal('wrapPages',true),true);eq(saves,0);eq(store.setGlobal('swipeThreshold',15),true);eq(saves,1);eq(store.setGlobal('unknown',1),false);
store.nextPage(-1);eq(store.currentPage,'c');eq(store.navigationStep,0);store.nextPage(1);eq(store.currentPage,'a');eq(store.selectedWidget,'');eq(saves,3);
eq(store.setGlobal('drawerShowBorder',false),true);eq(store.globalSettings.drawerShowBorder,false);eq(saves,4);
eq(store.setGlobal('drawerFlareRadius',87),true);eq(store.globalSettings.drawerFlareRadius,80);eq(saves,5);eq(store.setGlobal('drawerFlareRadius',80),true);eq(saves,5);eq(store.setGlobal('sliderHandleStyle','console'),true);eq(store.globalSettings.sliderHandleStyle,'console');eq(saves,6);
store.resetGlobals();deep(store.globalSettings,defaults);eq(store.themeIndex,0);store.nextPage(-1);eq(store.currentPage,'a');eq(saves,7);store.ready=false;eq(store.setGlobal('wrapPages',true),false);eq(saves,7);
store.ready=true;eq(store.setGlobal("twitchToolbarShowBorder",false),false);eq(saves,7);ok(!Object.hasOwn(store.globalSettings,"twitchToolbarShowBorder"));
for(const count of [2,3,32])for(const direction of [-1,1])for(const speed of [0,100]){
 const index=direction===1?count-1:0, rows=Array.from({length:count},(_,i)=>({pid:'p'+i}));
 const d={currentPage:rows[index].pid,pages:{count,get(i){return rows[i]}},globalSettings:{...defaults,wrapPages:true,swipeThreshold:15,animationPercent:speed},navigationStep:0,pageIndex(id){return rows.findIndex(p=>p.pid===id)},choosePage(id,step){this.currentPage=id;this.navigationStep=step;c.syncPage();this.navigationStep=0}};
 const settle={running:false,stop(){this.running=false},start(){this.running=true}};
 const c=vm.createContext({canvasRoot:{deckStore:d},SwipeLogic:S,settle,committedIndex:index,committedPage:d.currentPage,knownCount:count,pagePosition:index,dragging:false,swipeAxis:0,swipeOrigin:null,width:1280,inOverview:false,threeFinger:{active:false},wrapPages:true});
 vm.runInContext(['animateTo','syncPage','beginSwipe','moveSwipe','endSwipe','cancelSwipe','stripIndex'].map(k=>extract(canvasSrc,k)).join('\n'),c);
 eq(c.beginSwipe({x:0,y:0}),true);c.moveSwipe({x:-direction*1280*.149,y:0});c.endSwipe();eq(d.currentPage,rows[index].pid);if(speed){eq(settle.to,index);settle.stop();c.pagePosition=index;}
 eq(c.beginSwipe({x:0,y:0}),true);c.moveSwipe({x:-direction*1280*.15,y:0});c.endSwipe();const target=S.canonical(index+direction,count);eq(d.currentPage,rows[target].pid);eq(c.committedIndex,target);
 if(speed){eq(settle.to,index+direction);eq(settle.running,true);settle.stop();c.pagePosition=c.committedIndex;}else eq(c.pagePosition,target);
 eq(c.stripIndex(target),target);eq(c.beginSwipe({x:0,y:0}),true);c.moveSwipe({x:direction*1280*.3,y:0});c.cancelSwipe();eq(d.currentPage,rows[target].pid);if(speed)eq(settle.to,target);else eq(c.pagePosition,target);
}
ok(shellSrc.includes('DeckCanvas {'));
for(const token of ['canvasRoot.deckStore.globalSettings.swipeThreshold','canvas.stripIndex(pageIndex)','onFinished: canvas.pagePosition','canvasRoot.deckStore.globalSettings.showOverviewButton','canvasRoot.deckStore.globalSettings.showPageIndicator','canvasRoot.deckStore.globalSettings.gestureStripHeight','canvasRoot.deckStore.globalSettings.overviewGesture','canvasRoot.deckStore.globalSettings.overviewThreshold','canvasRoot.deckStore.globalSettings.chromeAutoHide','canvasRoot.deckStore.globalSettings.chromeAutoHideSeconds','activePage:widget.pid===canvasRoot.deckStore.currentPage'])ok(canvasSrc.includes(token));
// Verify DeckSecondaryStore.syncGlobals propagates themeIndex + globalSettings to secondary stores without triggering save().
const secSrc = read('core/DeckSecondaryStore.qml');
let secSaves = 0;
const secA = { themeIndex: 0, globalSettings: { wrapPages: false, showPageIndicator: false }, save() { secSaves++; } };
const secB = { themeIndex: 0, globalSettings: { wrapPages: false, showPageIndicator: false }, save() { secSaves++; } };
const secCtx = vm.createContext({
  globalSource: { themeIndex: 4, globalSettings: { ...defaults, wrapPages: true, showPageIndicator: true, chromeAutoHide: false, chromeAutoHideSeconds: 6 } },
  stores: [secA, secB],
  revision: 0
});
vm.runInContext(['_applyGlobalsToStore', 'syncGlobals'].map(k => extract(secSrc, k)).join('\n'), secCtx);
secCtx.syncGlobals();
eq(secA.themeIndex, 4); eq(secB.themeIndex, 4);
eq(secA.globalSettings.wrapPages, true); eq(secB.globalSettings.showPageIndicator, true);
eq(secA.globalSettings.chromeAutoHide, false); eq(secB.globalSettings.chromeAutoHideSeconds, 6);
eq(secSaves, 0); eq(secCtx.revision, 1);
for(const token of ['GlobalSettings {','visible:win.globalTab','onZoomRequested: percent => win.changeZoom(percent)'])ok(read('studio/StudioWindow.qml').includes(token));
for(const key of Object.keys(defaults))ok(read(['overlayWidget','drawerAudioSelection','drawerAudioOrder','drawerTopFlare','drawerShowBorder','drawerFlareRadius'].includes(key)?'studio/DrawerSettings.qml':key==='pageIconTheme'?'studio/StudioIconThemeSettings.qml':key==='themeId'?'core/DashboardStore.qml':/^(button|widget|icon|slider|audioStrip|audioPeak|twitchToolbar)/.test(key)?'studio/AppearanceSettings.qml':'studio/GlobalSettings.qml').includes(key));
console.log(n+' assertions global settings, migration, circular swipe, store and canvas harness OK');
