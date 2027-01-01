.import "LayoutGeometry.js" as Geometry
.import "../modules/twitch/TwitchPreferences.js" as TwitchPreferences

// Keep the historical Core entry points; the domain owns its pure preference policy.
function twitchToolbarOptions(w, legacy) { return TwitchPreferences.twitchToolbarOptions(w, legacy); }
function twitchToolbarOpacity(value) { return TwitchPreferences.twitchToolbarOpacity(value); }
// Optional schema-1 route. Keep opaque Qt IDs exact; reject malformed explicit values.
function audioDeviceId(value) {
 if(value===undefined||value==='')return '';
 if(typeof value!=='string'||value.length>4096)return undefined;
 if((value.startsWith('hex:')&&value.length>4&&value.length%2===0&&!/[^0-9a-f]/.test(value.slice(4)))||(value.startsWith('text:')&&value.length>5&&value.indexOf('\u0000')<0))return value;
 return undefined;
}
function integratedAudio(kind) { return kind==='favorites'||kind==='video'||kind==='music_player'; }
function latencyProfile(value) { return TwitchPreferences.latencyProfile(value); }
var monitorDefaults = {"monitorSource":"","monitorStyle":"auto","monitorInterval":1000,"monitorHistory":60,"monitorMin":0,"monitorMax":0,"monitorWarn":0,"monitorCritical":0,"monitorColor":"","monitorWarnColor":"","monitorCriticalColor":"","monitorBg":"","monitorBorder":"","monitorRadius":7,"monitorBorderWidth":1,"monitorTransparent":false,"monitorUseGlobalDesign":false,"monitorHideTitle":false,"monitorStats":false,"monitorUnit":"","monitorLegend":true};
function monitorOption(key,value) {
 if(!Object.prototype.hasOwnProperty.call(monitorDefaults,key))return undefined;
 let fallback=monitorDefaults[key];
 if(typeof fallback==='boolean')return typeof value==='boolean'?value:fallback;
 if(key==='overlayWidget')return typeof value==='string' && (value==='off'||value==='audio'||(value.startsWith('widget:')&&value.length>7&&value.length<=2048))?value:fallback;
 if(key==='monitorStyle')return ['auto','number','ring','bar','line','area','bars','gauge','table','status'].includes(value)?value:'auto';
 if(key==='monitorInterval')return [1000,2000,5000,10000].includes(value)?value:1000;
 if(key==='monitorHistory')return [30,60,300,900,3600].includes(value)?value:60;
 if(key==='monitorColor'||key==='monitorWarnColor'||key==='monitorCriticalColor'||key==='monitorBg'||key==='monitorBorder')return typeof value==='string'&&/^#[0-9a-fA-F]{6}$/.test(value)?value:'';
 if(typeof fallback==='string')return cleanString(value,key==='monitorSource'?512:32,fallback);
 if(!Number.isFinite(value))return fallback;
 if(key==='monitorRadius')return Geometry.clamp(value,0,40);
 if(key==='monitorBorderWidth')return Geometry.clamp(value,0,8);
 return Geometry.clamp(value,-1000000000,1000000000);
}
function monitorOptions(w) { let a={};for(let k in monitorDefaults)a[k]=monitorOption(k,w[k]);return a; }
// Optional global options; schema 1 remains compatible with existing layouts.
var globalDefaults = {swipeThreshold:25, wrapPages:false, showOverviewButton:true, overviewGesture:true, overviewThreshold:32, animationPercent:100, gestureStripHeight:18, showPageIndicator:false, chromeAutoHide:true, chromeAutoHideSeconds:2, overlayWidget:"audio",drawerAudioSelection:"",drawerAudioOrder:"[]",buttonShape:"original",buttonStyle:"original",widgetShape:"original",widgetStyle:"original",widgetOpacity:100,iconScale:100,iconColor:"original",iconWeight:"original",pageIconTheme:"builtin",themeId:"",sliderTrackWidth:7,audioStripWidth:0,audioPeakMeter:true,sliderShape:"original",sliderStyle:"original",drawerTopFlare:false,drawerShowBorder:true,drawerFlareRadius:14,sliderHandleStyle:"original",confirmDeletion:true};
var globalRanges = {swipeThreshold:[5,90],overviewThreshold:[12,120],animationPercent:[0,200],gestureStripHeight:[0,40],chromeAutoHideSeconds:[1,15],widgetOpacity:[0,100],iconScale:[75,125],sliderTrackWidth:[4,12],drawerFlareRadius:[0,80]};
function audioOrder(value) {
 if(typeof value!=="string"||value.length>1048576)return "[]";
 try { let a=JSON.parse(value); if(Array.isArray(a))return JSON.stringify([...new Set(a.filter(k=>typeof k==='string' && /^(out|in|app|capture):.+$/.test(k) && k.length<=2048))].slice(0,512)); } catch(e) {}
 return "[]";
}
function globalOption(key,value) {
 if(!Object.prototype.hasOwnProperty.call(globalDefaults,key))return undefined;
 let fallback=globalDefaults[key];
 if(typeof fallback==='boolean')return typeof value==='boolean'?value:fallback;
 if(key==='overlayWidget')return typeof value==='string' && (value==='off'||value==='audio'||(value.startsWith('widget:')&&value.length>7&&value.length<=2048))?value:fallback;
 if(key==='drawerAudioOrder')return audioOrder(value);
 if(key==='drawerAudioSelection') {
  // Empty string = automatic/inherit; [] = explicitly no tracks.
  if(typeof value!=='string'||value===''||value.length>1048576)return fallback;
  try { let a=JSON.parse(value); if(Array.isArray(a))return JSON.stringify([...new Set(a.filter(k=>typeof k==='string' && /^(out|in|app|capture):.+$/.test(k) && k.length<=2048))].slice(0,512)); } catch(e) {}
  return fallback;
 }
 // 0 preserves adaptive width; a positive width is fixed in logical pixels.
 if(key==='audioStripWidth')return !Number.isFinite(value)||value===0?0:Geometry.clamp(value,70,150);
 if(key==='buttonShape')return ['original','square','rounded','pill'].includes(value)?value:fallback;
 if(key==='widgetShape'||key==='sliderShape')return ['original','square','rounded','pill'].includes(value)?value:fallback;
 if(key==='widgetStyle')return ['original','outline','flat'].includes(value)?value:fallback;
 if(key==='iconWeight')return ['original','thin','bold'].includes(value)?value:fallback;
 if(key==='iconColor')return ['original','accent','text','muted'].includes(value)?value:fallback;
 if(key==='pageIconTheme')return pageIconTheme(value);
 if(key==='themeId')return themeIdOption(value);
 if(key==='sliderHandleStyle')return ['original','console','metal','rubber','studio-pro','aluminium-minimal','precision','soft-b'].includes(value)?value:fallback;
 if(key==='sliderStyle')return ['original','accent','muted'].includes(value)?value:fallback;
 if(key==='buttonStyle')return ['original','outline','filled'].includes(value)?value:fallback;
 let r=globalRanges[key];return Number.isFinite(value)?Geometry.clamp(value,r[0],r[1]):fallback;
}
function globalOptions(raw) {let out={};if(!raw||typeof raw!=="object"||Array.isArray(raw))raw={};for(let k in globalDefaults)out[k]=globalOption(k,raw[k]);return out;}
function cleanString(v,limit,fallback) { return typeof v==='string' ? v.slice(0,limit) : fallback; }
function titleVAlign(value) { return ['top','center','bottom'].includes(value) ? value : ''; }
function isTwitchWidget(kind) {
 return ['favorites','twitch_favorites','twitch','chat','viewers','peak','average','duration','streamtitle'].includes(kind);
}
function twitchAccountId(value) {
 if(value===undefined||value===null||value==='')return '';
 return typeof value==='string'&&/^[0-9]{1,32}$/.test(value)?value:'';
}

function pageIcon(value) {
 if(value===undefined||value===null||value==='')return '';
 if(typeof value!=='string')return '';
 const clean=value.trim().toLowerCase();
 return /^[a-z0-9][a-z0-9_-]{0,63}$/.test(clean)?clean:'';
}
function pageIconTheme(value) {
 if(typeof value!=='string')return 'builtin';
 const clean=value.trim().toLowerCase();
 return /^[a-z0-9][a-z0-9_-]{0,63}$/.test(clean)?clean:'builtin';
}
function themeIdOption(value) {
 if(value===undefined||value===null||value==='')return '';
 if(typeof value!=='string')return '';
 const clean=value.trim().toLowerCase();
 return /^[a-z0-9][a-z0-9_-]{0,63}$/.test(clean)?clean:'';
}
function favoritePreferences(value) { return TwitchPreferences.favoritePreferences(value); }
