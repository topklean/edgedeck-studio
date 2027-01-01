'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const {Tokens} = require('./helpers/design_tokens');
const read = f => fs.readFileSync(__dirname+'/../'+f,'utf8');
const L = vm.createContext({}); require('./helpers/layout')(L);
let count=0;
function eq(a,b){assert.equal(a,b);count++;}
function has(f,t){assert.ok(read(f).includes(t),f+': '+t);count++;}
const shapes=['original','square','rounded','pill'];
const styles=['original','outline','filled'];
for(const shape of shapes)for(const style of styles){
    const cfg=L.defaultConfig(); cfg.globalSettings.buttonShape=shape; cfg.globalSettings.buttonStyle=style;
    const saved=L.validate(JSON.parse(JSON.stringify(cfg)));
    eq(saved.schemaVersion,1);eq(saved.globalSettings.buttonShape,shape);eq(saved.globalSettings.buttonStyle,style);
    for(const base of [4,8,9])for(const w of [0,10,26,40,100,200])for(const h of [0,10,26,40,100]){
        const limit=Math.min(w,h)/2;
        eq(Tokens.buttonRadiusFor(saved.globalSettings,base,w,h),shape==='original'?base:shape==='square'?0:shape==='rounded'?Math.min(12,limit):limit);
    }
    eq(Tokens.buttonFill(saved.globalSettings,'legacy','solid'),style==='original'?'legacy':style==='outline'?'transparent':'solid');
}
for(const bad of [undefined,null,0,[],{},'other','__proto__']){
    eq(L.globalOption('buttonShape',bad),'original');eq(L.globalOption('buttonStyle',bad),'original');
}
for(const t of [undefined,null,{}, {buttonShape:'unknown'}])eq(Tokens.buttonRadiusFor(t,4,40,40),4);
for(const t of [undefined,null,{}, {buttonStyle:'unknown'}])eq(Tokens.buttonFill(t,'legacy','solid'),'legacy');
const face=read('design/EdgeButtonFace.qml');
const radius=Function('Tokens','appearance','baseRadius','width','height','return '+face.match(/^    radius: (.+)$/m)[1]);
for(const shape of shapes)eq(radius(Tokens,{buttonShape:shape},8,40,30),Tokens.buttonRadiusFor({buttonShape:shape},8,40,30));
const widthFn=Function('outlined','strokeWidth','return '+face.match(/^    border.width: (.+)$/m)[1]);
for(const outlined of [false,true])for(const strokeWidth of [0,1,2])eq(widthFn(outlined,strokeWidth),outlined?Math.max(1,strokeWidth):strokeWidth);
for(const file of ['modules/twitch/DeckButton.qml','modules/twitch/DeckIconButton.qml','modules/twitch/TwitchToolbar.qml'])has(file,'appearance: page.theme');
has('core/WidgetDrawer.qml','appearance: drawer.store.theme');
has('widgets/MediaButton.qml','control.hasPicture || control.frameless ? Tokens.buttonRadius : Tokens.buttonRadiusFor');
has('widgets/MediaButton.qml','border.width: frameless ? 0 : 1');
has('core/DashboardStore.qml','Object.assign({}, themes[effectiveThemeIndex] || themes[0], {buttonShape:buttonShape, buttonStyle:buttonStyle,');
has('studio/GlobalSettings.qml','AppearanceSettings { store:panel.store; category:panel.category; visible:panel.appearanceCategory');
for(const k of ['buttonShape','buttonStyle'])has('studio/AppearanceSettings.qml','setGlobal("'+k+'", "original")');
has('studio/AppearanceSettings.qml','onClicked: settings.store.setGlobal("buttonShape", modelData.value)');
has('studio/AppearanceSettings.qml','onActivated: settings.store.setGlobal("buttonStyle", currentValue)');
has('studio/AppearanceSettings.qml','appearance: settings.theme');
// Toolbar outline is optional and independent of the six button faces.
for(const value of [true,false,undefined,null,0,1,'false',{},[]]) {
    const cfg=L.defaultConfig();cfg.globalSettings.twitchToolbarShowBorder=value;
    cfg.widgets.push({...L.findFree("favorites",[]),wid:"fav",pid:"page-1",kind:"favorites"});
    const saved=L.validate(JSON.parse(JSON.stringify(cfg)));
    eq(saved.schemaVersion,1);eq(saved.widgets[0].twitchToolbarShowBorder,value!==false);
    eq(Tokens.twitchToolbarBorderWidth(saved.widgets[0]),value===false?0:1);
}
for(const appearance of [undefined,null,{}])eq(Tokens.twitchToolbarBorderWidth(appearance),1);
for(const shape of shapes)for(const style of styles)for(const show of [true,false]) {
    const appearance={buttonShape:shape,buttonStyle:style,twitchToolbarShowBorder:show};
    eq(Tokens.twitchToolbarBorderWidth(appearance),show?1:0);
    eq(Tokens.buttonRadiusFor(appearance,8,40,40),Tokens.buttonRadiusFor({buttonShape:shape},8,40,40));
    eq(Tokens.buttonFill(appearance,'legacy','solid'),Tokens.buttonFill({buttonStyle:style},'legacy','solid'));
}
has('core/DashboardStore.qml','L.twitchToolbarOptions(x)');
has('studio/StudioWidgetProperties.qml','win.selected.twitchToolbarShowBorder !== false');
has('studio/StudioWidgetProperties.qml','setOption(win.selected.wid, "twitchToolbarShowBorder", checked)');
has('studio/StudioWidgetProperties.qml','setOption(win.selected.wid, "twitchToolbarShowBorder", true)');
has('studio/StudioWidgetProperties.qml','border.width: Tokens.twitchToolbarBorderWidth(win.selected)');
// Per-widget settings override the legacy value and survive a JSON round-trip.
for(const old of [true,false,undefined,null,'false'])for(const local of [true,false,undefined,null])for(const alpha of [-10,0,1,25,49.6,90,100,150,undefined,null,'20']) {
    const cfg=L.defaultConfig();cfg.globalSettings.twitchToolbarShowBorder=old;
    cfg.widgets.push({...L.findFree("favorites",[]),wid:"fav",pid:"page-1",kind:"favorites",twitchToolbarShowBorder:local,twitchToolbarOpacity:alpha});
    const saved=L.validate(cfg), w=saved.widgets[0], expected=Number.isFinite(alpha)?Math.max(0,Math.min(100,Math.round(alpha))):90;
    eq(Object.hasOwn(saved.globalSettings,'twitchToolbarShowBorder'),false);
    eq(w.twitchToolbarShowBorder,typeof local==='boolean'?local:old!==false);
    eq(w.twitchToolbarOpacity,expected);eq(Tokens.twitchToolbarBackgroundOpacity(w),expected/100);
    const again=L.validate(JSON.parse(JSON.stringify(saved))).widgets[0];
    eq(again.twitchToolbarShowBorder,w.twitchToolbarShowBorder);eq(again.twitchToolbarOpacity,expected);
}
for(const value of [undefined,null,{}, {twitchToolbarOpacity:'20'}])eq(Tokens.twitchToolbarBackgroundOpacity(value),.9);
for(let v=0;v<=100;v++)eq(Tokens.twitchToolbarBackgroundOpacity({twitchToolbarOpacity:v}),v/100);
for(const [v,a] of [[-5,0],[150,1],[49.5,.495]])eq(Tokens.twitchToolbarBackgroundOpacity({twitchToolbarOpacity:v}),a);
const storeSrc=read('core/DashboardStore.qml');
const start=storeSrc.indexOf('    function setOption('),end=storeSrc.indexOf('\n    }',start)+6;
let saves=0;const rows=[{kind:'favorites',twitchToolbarShowBorder:true,twitchToolbarOpacity:90},{kind:'audio',twitchToolbarShowBorder:true,twitchToolbarOpacity:90}];
const store=vm.createContext({L,ready:true,revision:0,widgetIndex:id=>id==='fav'?0:id==='audio'?1:-1,widgets:{get:i=>rows[i],setProperty:(i,k,v)=>rows[i][k]=v},save:()=>saves++});
vm.runInContext(storeSrc.slice(start,end),store);
store.setOption('fav','twitchToolbarOpacity',25);eq(rows[0].twitchToolbarOpacity,25);eq(saves,1);
store.setOption('fav','twitchToolbarShowBorder',false);eq(rows[0].twitchToolbarShowBorder,false);eq(saves,2);
store.setOption('fav','twitchToolbarOpacity',25);eq(saves,2);
store.setOption('audio','twitchToolbarOpacity',0);eq(rows[1].twitchToolbarOpacity,90);eq(saves,2);
store.ready=false;store.setOption('fav','twitchToolbarOpacity',0);eq(rows[0].twitchToolbarOpacity,25);eq(saves,2);
store.ready=true;store.setOption('fav','twitchToolbarOpacity',300);eq(rows[0].twitchToolbarOpacity,100);eq(saves,3);
has('shell.qml','DeckCanvas {');
for(const key of ['twitchToolbarShowBorder','twitchToolbarOpacity']) {
    has('core/DeckCanvas.qml',key+':widget.'+key);has('widgets/WidgetHost.qml',key+':host.'+key);
    has('pages/FavoritesPage.qml','property '+(key.endsWith('Border')?'bool':'int')+' '+key);
    eq(read('studio/AppearanceSettings.qml').includes(key),false);
}
has('modules/twitch/TwitchToolbar.qml','Tokens.twitchToolbarBackgroundOpacity(page)');
has('modules/twitch/TwitchToolbar.qml','opacity: page.toolbarShown ? 1 : 0');
has('studio/StudioWidgetProperties.qml','title: propertiesPanel.tr("studio.inspector.twitchToolbarFold", null, "Twitch View — Barre flottante")');
has('studio/StudioWidgetProperties.qml','from: 0; to: 100; stepSize: 1');
has('studio/StudioWidgetProperties.qml','setOption(editingWid, "twitchToolbarOpacity", Math.round(value))');
// Per-widget visibility migration and temporary slider feedback.
for(const value of [undefined,null,true,false,0,'false']){
    const cfg=L.defaultConfig();cfg.widgets.push({...L.findFree("favorites",[]),wid:"visibility",pid:"page-1",kind:"favorites",twitchToolbarEnabled:value});
    const saved=L.validate(cfg); const w=saved.widgets.find(w=>w.wid==='visibility');eq(w.twitchToolbarEnabled,value!==false);
    eq(L.validate(saved).widgets.find(w=>w.wid==='visibility').twitchToolbarEnabled,value!==false);
}
store.setOption('fav','twitchToolbarEnabled',false);eq(rows[0].twitchToolbarEnabled,false);eq(saves,4);
store.setOption('audio','twitchToolbarEnabled',false);eq(rows[1].twitchToolbarEnabled,undefined);eq(saves,4);
store.setOption('fav','twitchToolbarEnabled',true);eq(rows[0].twitchToolbarEnabled,true);eq(saves,5);
store.twitchToolbarPreview=null;
for(const name of ['previewTwitchToolbar','clearTwitchToolbarPreview']){
    const a=storeSrc.indexOf('    function '+name+'('),b=storeSrc.indexOf('\n    }',a)+6;vm.runInContext(storeSrc.slice(a,b),store);
}
store.previewTwitchToolbar('fav',31);eq(store.twitchToolbarPreview.wid,'fav');eq(store.twitchToolbarPreview.alpha,31);eq(saves,5);eq(rows[0].twitchToolbarOpacity,100);
store.previewTwitchToolbar('audio',20);eq(store.twitchToolbarPreview.wid,'fav');
store.clearTwitchToolbarPreview('audio');eq(store.twitchToolbarPreview.alpha,31);store.clearTwitchToolbarPreview('fav');eq(store.twitchToolbarPreview,null);eq(saves,5);
eq(Tokens.twitchToolbarBackgroundOpacity({twitchToolbarOpacity:90,twitchToolbarPreview:0}),0);
eq(Tokens.twitchToolbarBackgroundOpacity({twitchToolbarOpacity:90,twitchToolbarPreview:null}),.9);
for(const f of ['core/DashboardStore.qml','core/DeckCanvas.qml','widgets/WidgetHost.qml','pages/FavoritesPage.qml','studio/StudioWidgetProperties.qml'])has(f,'twitchToolbarEnabled');
console.log(count+' assertions button appearance, backwards compatibility, bounds, states and wiring (static/JS, not QML runtime)');
