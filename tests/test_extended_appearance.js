'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const {Tokens:T} = require('./helpers/design_tokens');
const read = f => fs.readFileSync(__dirname+'/../'+f,'utf8');
const L=vm.createContext({});require('./helpers/layout')(L);
let count=0;
function eq(a,b){assert.equal(a,b);count++;}
function ok(v,msg){assert.ok(v,msg);count++;}
function has(f,t){ok(read(f).includes(t),f+': '+t);}
const defaults={widgetShape:'original',widgetStyle:'original',widgetOpacity:100,iconScale:100,iconColor:'original',iconWeight:'original',sliderShape:'original',sliderStyle:'original',sliderTrackWidth:7,audioStripWidth:0,drawerTopFlare:false,drawerShowBorder:true,drawerFlareRadius:14,sliderHandleStyle:"original"};
let cfg=L.defaultConfig();cfg.globalSettings={buttonShape:'pill',buttonStyle:'outline',overlayWidget:'audio'};
cfg.widgets.push({...L.findFree('cpu',[]),wid:'w',pid:'page-1',kind:'cpu',monitorRadius:22,monitorBorderWidth:3,monitorBg:'#123456'});
let old=L.validate(cfg);
for(const [k,v] of Object.entries(defaults))eq(old.globalSettings[k],v);
eq(old.globalSettings.buttonShape,'pill');eq(old.widgets[0].monitorUseGlobalDesign,false);eq(old.widgets[0].monitorRadius,22);
const choices={widgetShape:['original','square','rounded','pill'],widgetStyle:['original','outline','flat'],iconColor:['original','accent','text','muted'],iconWeight:['original','thin','bold'],sliderShape:['original','square','rounded','pill'],sliderStyle:['original','accent','muted'],sliderHandleStyle:['original','console','metal','rubber','studio-pro','aluminium-minimal','precision','soft-b']};
for(const [k,values] of Object.entries(choices)){
 for(const v of values){const c=L.defaultConfig();c.globalSettings[k]=v;eq(L.validate(JSON.parse(JSON.stringify(c))).globalSettings[k],v);}
 for(const bad of [null,undefined,{},[],0,'__proto__','bad'])eq(L.globalOption(k,bad),defaults[k]);
}
for(const [k,lo,hi] of [['widgetOpacity',0,100],['iconScale',75,125],['sliderTrackWidth',4,12],['drawerFlareRadius',0,80]]){
 eq(L.globalOption(k,lo-100),lo);eq(L.globalOption(k,hi+100),hi);eq(L.globalOption(k,'10'),defaults[k]);eq(L.globalOption(k,NaN),defaults[k]);
}
for(const value of [false,true])eq(L.globalOption('drawerTopFlare',value),value);
for(const value of ['true',1,null,undefined])eq(L.globalOption('drawerTopFlare',value),false);
for(const value of [false,true])eq(L.globalOption('drawerShowBorder',value),value);
for(const value of ['false',0,null,undefined])eq(L.globalOption('drawerShowBorder',value),true);
const custom={...defaults,widgetShape:'pill',widgetStyle:'flat',widgetOpacity:50,iconScale:125,iconColor:'accent',iconWeight:'bold',sliderShape:'square',sliderStyle:'muted',sliderTrackWidth:12,drawerTopFlare:true,drawerShowBorder:false,drawerFlareRadius:56,sliderHandleStyle:"metal"};
Object.assign(old.globalSettings,custom);old.widgets[0].monitorUseGlobalDesign=true;
const saved=L.validate(JSON.parse(JSON.stringify(old)));eq(saved.schemaVersion,1);eq(JSON.stringify(saved.globalSettings),JSON.stringify(old.globalSettings));eq(saved.widgets[0].monitorUseGlobalDesign,true);eq(saved.widgets[0].monitorRadius,22);eq(saved.widgets[0].monitorBorderWidth,3);eq(saved.widgets[0].monitorBg,'#123456');eq(saved.widgets[0].wid,'w');
for(const theme of L.themes){
 for(const [key,base] of [['widgetShape',7],['sliderShape',4]])for(const shape of choices[key])for(const w of [0,5,20,70,200])for(const h of [0,7,30,120]){
  const t={...theme,[key]:shape};const limit=Math.min(w,h)/2;
  eq(T.familyRadius(t,key,base,w,h),shape==='original'?base:shape==='square'?0:shape==='rounded'?Math.min(12,limit):limit);
 }
 for(const style of choices.widgetStyle)for(const opacity of [0,10,50,100])for(const frameless of [false,true]){
  const t={...theme,widgetStyle:style,widgetOpacity:opacity};
  eq(T.widgetBorder(t,1,frameless),frameless||style==='flat'?0:1);
  const alpha=Math.round(255*opacity/100).toString(16).padStart(2,'0');
  eq(T.widgetFill(t,theme.panel,frameless),frameless||style==='outline'?'transparent':opacity===100?theme.panel:'#'+alpha+theme.panel.slice(1));
 }
 for(const color of choices.iconColor){const t={...theme,iconColor:color};eq(T.iconInk(t,'legacy'),color==='original'?'legacy':theme[color]);}
 for(const weight of choices.iconWeight)for(const color of choices.iconColor)for(const glyph of ['play','stop','volume-on','chevron-up','zoom-in','keyboard','send']){
  const t={...theme,iconColor:color,iconWeight:weight};const target=T.iconPath(t,glyph);
  ok(fs.existsSync(__dirname+'/../pages/icons/'+target),target);
  const dark=theme.name==='Arctic Light'&&color==='original';eq(target.includes('dark/'),dark);
  const shouldWeight=weight!=='original'&&!['play','stop'].includes(glyph);
  eq(target.startsWith(weight+'/'),shouldWeight);
  if(shouldWeight){const original=read('pages/icons/'+(dark?'dark/':'')+glyph+'.svg');eq(read('pages/icons/'+target),original.replace('stroke-width="1.8"',weight==='thin'?'stroke-width="1.2"':'stroke-width="2.5"'));}
 }
 for(const s of choices.sliderStyle)eq(T.sliderInk({...theme,sliderStyle:s},'legacy'),s==='original'?'legacy':theme[s]);
}
for(const scale of [75,100,125])for(const max of [0,10,20,40])eq(T.iconSizeFor({iconScale:scale},20,max),Math.min(20*scale/100,max));
for(const n of [4,7,12])eq(T.sliderWidth({sliderTrackWidth:n}),n);
eq(T.sliderWidth({}),7);eq(T.sliderWidth({sliderTrackWidth:0}),4);eq(T.sliderWidth({sliderTrackWidth:99}),12);
// Monitor inheritance is explicitly opt-in. Test actual bindings including drawer priority.
for(const f of ['widgets/MonitorWidget.qml','widgets/MonitorSummary.qml']){
 const s=read(f),t={...L.themes[0],...custom};
 const calc=key=>Function('Tokens','options','theme','frameless','width','height','return ('+s.match(new RegExp('^    '+key.replace('.','\\.')+': (.+)$','m'))[1]+')');
 for(const inherit of [false,true])for(const frameless of [false,true]){
  const opts={monitorUseGlobalDesign:inherit,monitorRadius:22,monitorBorderWidth:3,monitorBg:'#123456',monitorBorder:'#654321'};
  eq(calc('radius')(T,opts,t,frameless,100,40),inherit&&!frameless?20:22);
  eq(calc('color')(T,opts,t,frameless,100,40),inherit&&!frameless?T.widgetFill(t,t.panel,false):'#123456');
  eq(calc('border.width')(T,opts,t,frameless,100,40),frameless?0:inherit?0:3);
  eq(calc('border.color')(T,opts,t,frameless,100,40),inherit&&!frameless?t.border:'#654321');
 }
}
// Evaluate the actual Canvas contour against a recording context: outward top
// joins, mirrored geometry, two bevel paths and no top border when attached.
const canvas=read('design/DrawerFlare.qml');const paint=Function('getContext','width','height','flare','Tokens','theme','Qt','showBorder',canvas.slice(canvas.indexOf('onPaint: {')+'onPaint: {'.length,canvas.lastIndexOf('    }')));
for(const [w,h,pw] of [[1280,360,1000],[1280,360,800],[80,40,48],[400,100,368]]){
 const ph=Math.min(320,h-20);
 eq(T.drawerFlare(w,pw,ph),Math.min(14,(w-pw)/2,ph/4));
 for(const requested of [0,1,7,14,24,40,56,80,100,-1,NaN]){
 const r=T.drawerFlare(w,pw,ph,requested),cw=pw+2*r;
 eq(r,Math.max(0,Math.min(Number.isFinite(requested)?Math.max(0,Math.min(80,requested)):14,(w-pw)/2,ph/4,pw/2)));
 ok(cw<=w);ok(r<=80);ok(r<=ph/4);
 const paths=[];let path;let fill=0,stroke=0;
 const c={clearRect(){},beginPath(){path=[];paths.push(path)},moveTo(...a){path.push(['M',...a])},lineTo(...a){path.push(['L',...a])},quadraticCurveTo(...a){path.push(['Q',...a])},fill(){fill++},stroke(){stroke++}};
 paint(()=>c,cw,ph,r,T,L.themes[0],{darker:x=>x,lighter:x=>x},true);
 eq(fill,1);eq(stroke,2);eq(paths.length,2);
 for(const [i,p] of paths.entries()){
  const inset=i*T.drawerRim;eq(p[0][1],inset);eq(p[0][2],0);eq(p[1][1],r+inset);eq(p[1][2],0);eq(p[1][3],r+inset);eq(p[1][4],r);
  eq(p.at(-1)[1],cw-r-inset);eq(p.at(-1)[2],0);eq(p.at(-1)[3],cw-inset);eq(p.at(-1)[4],0);
  for(const cmd of p)for(let k=1;k<cmd.length;k+=2){ok(cmd[k]>=0&&cmd[k]<=cw);ok(cmd[k+1]>=0&&cmd[k+1]<=ph);}
 }
 const original=JSON.stringify(paths[0]);paths.length=0;fill=0;stroke=0;
 paint(()=>c,cw,ph,r,T,L.themes[0],{darker:x=>x,lighter:x=>x},false);
 eq(fill,1);eq(stroke,0);eq(paths.length,1);eq(JSON.stringify(paths[0]),original);
 }
}
const drawer=read('core/WidgetDrawer.qml');const y=Function('height','drawer','return '+drawer.match(/y:(-height\+[^\n]+)/)[1]);
for(const h of [80,320])for(const flare of [false,true])for(const progress of [0,.25,.5,.75,1])eq(y(h,{topFlare:flare,progress}),-h+(h+(flare?0:4))*progress);
const rimVisible=Function('drawer','return '+drawer.match(/visible: (!drawer\.topFlare[^\n]+)/)[1]);
for(const topFlare of [false,true])for(const showBorder of [false,true])eq(rimVisible({topFlare,showBorder}),!topFlare&&showBorder);
has('core/WidgetDrawer.qml','showBorder: drawer.showBorder');has('design/DrawerFlare.qml','onShowBorderChanged: requestPaint()');
has('studio/DrawerSettings.qml','setGlobal("drawerShowBorder",checked)');has('studio/DrawerSettings.qml','showBorder: panel.store.globalSettings.drawerShowBorder');has('studio/DrawerSettings.qml','visible: panel.store.globalSettings.drawerShowBorder');
has('core/WidgetDrawer.qml','visible: !drawer.topFlare');has('core/WidgetDrawer.qml','x: sheet.x - drawer.flareWidth; y: sheet.y');has('design/DrawerFlare.qml','enabled: false');has('studio/DrawerSettings.qml','setGlobal("drawerTopFlare",checked)');has('studio/MonitorProperties.qml','panel.set("monitorUseGlobalDesign",checked)');has('core/DashboardStore.qml','L.monitorOptions({monitorUseGlobalDesign:true})');
for(const k of Object.keys(defaults))if(!['drawerTopFlare','drawerShowBorder','drawerFlareRadius'].includes(k)){has('studio/AppearanceSettings.qml',k);has('core/DashboardStore.qml',k+':globalSettings.'+k);}
for(const f of ['widgets/AudioMixer.qml','widgets/MetricWidget.qml','widgets/WidgetHost.qml','widgets/MediaWidget.qml','widgets/ChatWidget.qml']){has(f,'Tokens.widgetFill');has(f,'Tokens.widgetBorder');has(f,'Tokens.familyRadius');}
has('widgets/AudioMixer.qml','height - handleHeight');has('widgets/AudioMixer.qml','width: Tokens.audioFaderTrackWidth(mixer.theme, fader.handleStyle)');has('widgets/AudioMixer.qml','SwipeLogic.faderLevel(y, height, handleHeight)');
has('modules/twitch/DeckIconButton.qml','Design.EdgeCommandIcon');has('modules/twitch/TwitchToolbar.qml','Design.EdgeCommandIcon');has('design/EdgeCommandIcon.qml','layer.enabled:');has('widgets/MediaButton.qml','Tokens.iconSizeFor');
has('core/WidgetDrawer.qml','panelHeight, store.globalSettings.drawerFlareRadius)');
has('studio/DrawerSettings.qml','onPressedChanged: if (!pressed && enabled)');
has('studio/DrawerSettings.qml','Tokens.drawerFlare(2560,panel.previewLogicalWidth,panel.previewLogicalHeight,radiusSlider.value)');
has('widgets/AudioMixer.qml','handleStyle: fader.handleStyle');
has('studio/AppearanceSettings.qml','handleStyle: handlePreview.modelData.value');
has('design/EdgeSliderHandle.qml','visible: handle.styledFace');
has('design/EdgeSliderHandle.qml','model: handle.rubberFace ? 3 : handle.consoleFace ? 2 : 0');
// The three approved models share exactly the same geometry in Studio and runtime.
const swipe=vm.createContext({});vm.runInContext(read('core/Swipe.js'),swipe);
for(const style of choices.sliderHandleStyle){
 const pro=['studio-pro','aluminium-minimal','precision'].includes(style);
 eq(T.audioProStyle(style),pro);
 for(const h of [24,30,48,70,94,100,150,320]){
  const kh=T.audioFaderHandleHeight(style,h), kw=T.audioFaderHandleWidth(style,kh);
  eq(kh,style==='soft-b'?Math.min(24,h*.6):pro?Math.min(56,h*.6):20);
  eq(kw,style==='soft-b'?26:pro?34*kh/56:34);
  ok(h-kh>0);if(pro)ok(h-kh>=h*.4-1e-9);
  for(let i=0;i<=100;i++)eq(swipe.faderLevel(kh/2+(h-kh)*(1-i/100),h,kh),i/100);
 }
 if(pro){
  const svg=read('design/faders/'+style+'.svg');
  ok(svg.includes('viewBox="0 0 34 56"'));
  has('studio/AppearanceSettings.qml','value:"'+style+'"');
 }
}
has('widgets/AudioMixer.qml','readonly property string handleStyle: mixer.theme.sliderHandleStyle || "original"');
has('widgets/AudioMixer.qml','Tokens.audioFaderHandleWidth(fader.handleStyle, fader.handleHeight, mixer.frameless)');
has('widgets/AudioMixer.qml','y: fader.handleHeight/2');
has('widgets/AudioMixer.qml','y: (1-fader.level)*fader.travel');
has('widgets/AudioMixer.qml','consoleTrack: fader.proStyle');
has('studio/AppearanceSettings.qml','consoleTrack: previewTrack.proStyle');
has('studio/AppearanceSettings.qml','height: previewTrack.knobHeight');
has('design/EdgeSliderTrack.qml','model: track.consoleTrack && track.vertical ? 11 : 0');
has('design/EdgeSliderHandle.qml','visible: handle.handleStyle === "precision"');
has('design/EdgeSliderHandle.qml','border.width: 0');
for(const style of ['studio-pro','aluminium-minimal','precision'])ok(!read('design/faders/'+style+'.svg').includes('#080d14'),'no black shadow '+style);
for(const w of [4,7,12]){eq(T.audioFaderTrackWidth({sliderTrackWidth:w},'original'),w);eq(T.audioFaderTrackWidth({sliderTrackWidth:w},'soft-b'),Math.max(14,Math.min(18,w+7)));}
for(const theme of L.themes){eq(T.audioFaderTrackWidth(theme,'soft-b'),14);ok(!!theme.accent);}
has('studio/AppearanceSettings.qml','value:"soft-b"');has('studio/StudioAudioPreview.qml','softFill:trackArea.style === "soft-b"');has('widgets/AudioMixer.qml','softFill: fader.handleStyle === "soft-b"');
console.log(count+' assertions extended appearance: schema, legacy defaults, SVG variants, local overrides, bounded faders, actual drawer contour and static QML wiring');
