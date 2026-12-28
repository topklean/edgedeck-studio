.import "LayoutCatalog.js" as Catalog
.import "LayoutGeometry.js" as Geometry
.import "LayoutOptions.js" as Options
.import "LayoutValidation.js" as Validation
.import "LayoutPersistence.js" as Persistence

// Public schema-1 API. Keep object references and function signatures stable.
var catalog = Catalog.catalog
var themes = Catalog.themes
var COLS = Geometry.COLS
var ROWS = Geometry.ROWS
var monitorDefaults = Options.monitorDefaults
var globalDefaults = Options.globalDefaults
var globalRanges = Options.globalRanges
function spec(kind) { return Catalog.spec(kind) }
function isBackdrop(kind) { return Catalog.isBackdrop(kind) }
function clamp(v,min,max) { return Geometry.clamp(v,min,max) }
function normalizeBounds(bounds) { return Geometry.normalizeBounds(bounds) }
function gridForResolution(width,height,isEdge,zoomPercent) { return Geometry.gridForResolution(width,height,isEdge,zoomPercent) }
function roundGrid(v,step) { return Geometry.roundGrid(v,step) }
function clampStep(v,min,max,step) { return Geometry.clampStep(v,min,max,step) }
function rect(kind,x,y,w,h,step,bounds) { return Geometry.rect(kind,x,y,w,h,step,bounds) }
function overlaps(a,b) { return Geometry.overlaps(a,b) }
function fits(w,items,ignore,kind) { return Geometry.fits(w,items,ignore,kind) }
function findFree(kind,items,bounds) { return Geometry.findFree(kind,items,bounds) }
function findFreeSize(kind,items,prefW,prefH,nearX,nearY,bounds) { return Geometry.findFreeSize(kind,items,prefW,prefH,nearX,nearY,bounds) }
function fitsGroup(rects,items,ignoreIds,bounds) { return Geometry.fitsGroup(rects,items,ignoreIds,bounds) }
function moveGroupDelta(origins,dx,dy,items,step,bounds) { return Geometry.moveGroupDelta(origins,dx,dy,items,step,bounds) }
function alignGroup(origins,edge,items,bounds) { return Geometry.alignGroup(origins,edge,items,bounds) }
function findFreeGroup(clips,items,nearSamePage,bounds) { return Geometry.findFreeGroup(clips,items,nearSamePage,bounds) }
function twitchToolbarOptions(w, legacy) { return Options.twitchToolbarOptions(w, legacy) }
function twitchToolbarOpacity(value) { return Options.twitchToolbarOpacity(value) }
function audioDeviceId(value) { return Options.audioDeviceId(value) }
function integratedAudio(kind) { return Options.integratedAudio(kind) }
function latencyProfile(value) { return Options.latencyProfile(value) }
function monitorOption(key,value) { return Options.monitorOption(key,value) }
function monitorOptions(w) { return Options.monitorOptions(w) }
function audioOrder(value) { return Options.audioOrder(value) }
function globalOption(key,value) { return Options.globalOption(key,value) }
function globalOptions(raw) { return Options.globalOptions(raw) }
// Only reuse views that do not create a second video player or chat session.
function overlayEligible(kind) { let s=spec(kind);return !!s && !["favorites","twitch_favorites","twitch","video","music_player","chat","system","audio_waveform","group_frame","plugin_action","obs_scene","obs_scene_grid","obs_source","obs_source_show","obs_source_hide","obs_filter_show","obs_filter_hide","obs_filter_toggle","obs_macro"].includes(kind); }
function overlaySource(choice, widgets, audioSelection) {
 if(choice==='off')return null;
 let source=null;
 if(typeof choice==='string'&&choice.startsWith('widget:'))
  source=widgets.find(w=>w.wid===choice.slice(7)&&overlayEligible(w.kind));
 if(!source)source={kind:'audio',label:'',path:'',hiddenJson:'[]',showInputs:true,showOutputs:true,showApps:true,fontSize:24};
 let selection=globalOption('drawerAudioSelection',audioSelection);
 // An explicit selection overrides inherited filters, without editing the page widget.
 if(source.kind==='audio'&&selection!=='')return Object.assign({},source,{audioSelectionJson:selection,hiddenJson:'[]',showInputs:true,showOutputs:true,showApps:true});
 return source;
}
function defaultConfig() { return Validation.defaultConfig() }
function emptyDisplayConfig(cols, rows) { return Validation.emptyDisplayConfig(cols, rows) }
function cleanString(v,limit,fallback) { return Options.cleanString(v,limit,fallback) }
function titleVAlign(value) { return Options.titleVAlign(value) }
function isTwitchWidget(kind) { return Options.isTwitchWidget(kind) }
function twitchAccountId(value) { return Options.twitchAccountId(value) }
function validate(d, opts) { return Validation.validate(d, opts) }
function withMonitoringPreset(config, pid) { return Validation.withMonitoringPreset(config, pid) }

function pageIcon(value) { return Options.pageIcon(value) }
function pageIconTheme(value) { return Options.pageIconTheme(value) }
function favoritePreferences(value) { return Options.favoritePreferences(value) }

// Persistence boundary. validate() alone remains the historical model projection.
function readDashboard(text, opts) {
    const source = JSON.parse(text)
    const model = validate(source, opts)
    return {model:model, preserved:Persistence.capture(source, model)}
}
function dashboardSnapshot(model, preserved) { return Persistence.restore(model, preserved) }
function pluginSetting(preserved, wid, kind, contract, key) {
    return Persistence.setting(preserved, wid, kind, contract, key, false)
}
function changePluginSetting(preserved, wid, kind, contract, key, value) {
    return Persistence.setting(preserved, wid, kind, contract, key, true, value)
}
function extractWidgetData(preserved, wid, kind) {
    return Persistence.extractWidgetData(preserved, wid, kind)
}
function cloneWidgetData(preserved, sourceData, newWid, kind) {
    return Persistence.cloneWidgetData(preserved, sourceData, newWid, kind)
}
