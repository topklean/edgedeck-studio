'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const read=f=>fs.readFileSync(__dirname+'/../'+f,'utf8');
function load(f){const c=vm.createContext({});vm.runInContext(read(f).replace(/^\.pragma library\s*/m,''),c);return c;}
const L=require('./helpers/layout')(),T=load('design/Tokens.js'),A=load('core/Audio.js');
const globals=read('studio/GlobalSettings.qml'),appearance=read('studio/AppearanceSettings.qml'),iconThemesSettings=read('studio/StudioIconThemeSettings.qml'),drawer=read('studio/DrawerSettings.qml'),window=read('studio/StudioWindow.qml');
let count=0;
function ok(v,m){assert.ok(v,m);count++;}
function eq(a,b,m){assert.equal(a,b,m);count++;}
function deep(a,b,m){eq(JSON.stringify(a),JSON.stringify(b),m);}
// Check the actual group bodies, not just the presence of a key somewhere in the file.
function group(source,property,key){
    const marker=`visible: ${property} === "${key}"`;
    const alt=`visible:${property} === "${key}"`;
    let at=source.indexOf(marker);if(at<0)at=source.indexOf(alt);
    ok(at>=0,`${key}: visible group`);
    let start=source.lastIndexOf('ColumnLayout {',at),i=source.indexOf('{',start),depth=1,j=i+1,quote=null;
    for(;j<source.length&&depth;j++){
        const c=source[j];if(quote){if(c==='\\')j++;else if(c===quote)quote=null;continue;}
        if(c==='"'||c==="'"){quote=c;continue;}
        if(c==='{')depth++;else if(c==='}')depth--;
    }
    eq(depth,0,`${key}: balanced group`);return source.slice(start,j);
}
const families={themes:['themeId'],buttons:['buttonShape','buttonStyle'],widgets:['widgetShape','widgetStyle','widgetOpacity'],icons:['iconScale','iconWeight','iconColor'],pageIcons:['pageIconTheme'],audio:['audioPeakMeter','audioStripWidth','sliderShape','sliderTrackWidth','sliderStyle','sliderHandleStyle'],navigation:['swipeThreshold','wrapPages','animationPercent','gestureStripHeight','showPageIndicator','chromeAutoHide','chromeAutoHideSeconds'],overview:['showOverviewButton','overviewGesture','overviewThreshold'],studio:['confirmDeletion']};
const categories=[...globals.matchAll(/\{key:"([^"\n]+)",\s*label:[^\n]+,\s*group:[^\n]+\}/g)].map(m=>m[1]);
deep(categories,Object.keys(families),'nine unique editor categories in order');
const keys=[];
for(const [family,fields] of Object.entries(families)){
    if(family==='pageIcons'){
        ok(globals.includes('StudioIconThemeSettings {')&&globals.includes('visible: panel.pageIconsCategory'),'pageIcons dedicated settings view');
        for(const field of fields){ok(iconThemesSettings.includes(field),`${family}/${field}`);keys.push(field);}
        continue;
    }
    const inAppearance=['themes','buttons','widgets','icons','audio'].includes(family);
    const body=group(inAppearance?appearance:globals,inAppearance?'settings.category':'panel.category',family);
    const themeSettings=read('studio/StudioThemeSettings.qml');
    for(const field of fields){
        if(family==='themes'&&field==='themeId'){ok(themeSettings.includes('setThemeById')&&read('core/DashboardStore.qml').includes('globalSettings.themeId'),`${family}/${field}`);keys.push(field);continue;}
        ok(body.includes(field),`${family}/${field}`);keys.push(field);
    }
    if(inAppearance)eq([...appearance.matchAll(new RegExp(`visible: settings.category === "${family}"`,'g'))].length,2+(family==='audio'?1:0),`${family} controls and preview (plus combined reset for audio)`);
}
const drawerKeys=['overlayWidget','drawerAudioSelection','drawerAudioOrder','drawerTopFlare','drawerShowBorder','drawerFlareRadius'];
for(const field of drawerKeys){ok(drawer.includes(field),field);keys.push(field);}
deep([...new Set(keys)].sort(),Object.keys(L.globalDefaults).sort(),'every global setting remains accessible');
ok(globals.includes('panel.zoomRequested(n)')&&globals.includes('panel.zoomModifierRequested(currentValue)'),'editor prefs');
ok(globals.includes('panel.store.resetGlobals()'),'global reset retained');
const map=appearance.match(/readonly property var familyDefaults: \((\{[\s\S]*?\})\)/)[1];
const defaults=vm.runInNewContext('('+map+')');
for(const [family,fields] of Object.entries(defaults)){
    deep(Object.keys(fields).sort(),families[family].slice().sort(),family+' reset scope');
    for(const [key,value] of Object.entries(fields))eq(value,L.globalDefaults[key],key+' default');
}
ok(appearance.includes('settings.resetFamilies(["widgets","icons","audio"])'),'historical grouped reset retained');
const palette=load('studio/StudioPalette.js').colors;
for(const k of ['bg','panel','surface','border','accent','text','muted'])ok(/^#[0-9a-f]{6}$/i.test(palette[k]),k);
ok(!window.includes('store.theme'),'editor chrome independent of dashboard theme');
ok(appearance.includes('readonly property var theme: store.theme'),'appearance preview receives real theme');
ok(drawer.includes('theme:panel.store.theme; names:panel.previewNames'),'drawer preview uses selected real track names');
const preview=read('studio/StudioAudioPreview.qml').replace(/^\s*\/\/.*$/gm,'');
for(const token of ['Design.EdgeSliderTrack','Design.EdgeSliderHandle','Design.EdgeStereoMeter','Widgets.AudioMuteButton','onClicked:strip.muted=!strip.muted','contentWidth: Math.max(width, strips.width)'])ok(preview.includes(token),token);
for(const token of ['PwNodePeakMonitor','Pipewire','setGlobal(','setOption(','setVolume(','service.audioNodes','AudioMixer {'])ok(!preview.includes(token),'passive preview: '+token);
for(const type of ['StudioPageList','StudioCanvasCatalog','StudioWidgetProperties'])ok(read('studio/StudioPages.qml').includes(type+' {'),type);
for(const f of ['StudioPages.qml','AppearanceSettings.qml','DrawerSettings.qml'])ok(read('studio/'+f).includes('SplitView {'),f+' resizable panels');
for(const f of ['StudioWidgetProperties.qml','MonitorProperties.qml'])ok(read('studio/'+f).includes('StudioFold {'),f+' fold');
const canvas=read('studio/StudioCanvasCatalog.qml');eq((canvas.match(/theme:win.store.theme; service:win.service/g)||[]).length,2,'real monitoring previews');ok(canvas.includes('theme:win.store.theme; media:win.service.mediaService'),'real MPRIS preview');
ok(canvas.includes('active: win.pagesTab && block.visible && block.graphical && win.visible'),'existing loader lifecycle');
// Evaluate the actual new preview expressions for realistic selections/widths.
const nodes=Array.from({length:16},(_,i)=>({id:i,name:'node'+i,isSink:true,description:'Piste '+i}));
const widthExpr=drawer.match(/readonly property real previewLogicalWidth: (.*)/)[1];
const flareExpr=drawer.match(/readonly property real previewFlare: (.*)/)[1];
const scaleExpr=drawer.match(/readonly property real previewScale: (.*)/)[1];
for(let n=0;n<=nodes.length;n++)for(const w of [0,70,88,112,150]){
    const theme={audioStripWidth:w};const previewNodes=nodes.slice(0,n);
    const store={theme};const width=Function('isAudio','Tokens','store','previewNodes','return '+widthExpr)(true,T,store,previewNodes);
    eq(width,T.audioDrawerWidth(theme,2560,n),'drawer actual geometry helper');
    ok(width>=160&&width<=1000,'drawer width bounded');
    for(const radius of [0,14,40,80])for(const available of [460,600,1000]){
        const panel={previewLogicalWidth:width,previewLogicalHeight:350};
        const f=Function('Tokens','panel','radiusSlider','return '+flareExpr)(T,panel,{value:radius});
        const s=Function('width','panel','return '+scaleExpr)(available,panel);
        ok(f>=0&&f<=radius,'bounded flare');ok(s>0&&s<=.68,'preview scale');ok((width+2*f)*s<=available-24+1e-8,'preview fits panel');
    }
}
// The reference store preserves order, filtering, schema, and does not change volume.
const selected=JSON.stringify(['out:node4','out:node2','out:node7']);
const chosen=A.visible(nodes,'[]',true,true,true,selected);
deep(Array.from(A.ordered(chosen,JSON.stringify(['out:node7','out:node4'])),A.key),['out:node7','out:node4','out:node2']);
console.log(count+' assertions Studio Minimal: category coverage, reset scopes, preview isolation, geometry, split panes and static wiring (not QML runtime)');
