// Native Twitch preference policy. Pure normalization; no store, services or QML objects.
// Per-widget toolbar design; old global outline migrates on schema-1 load.
function twitchToolbarOptions(w, legacy) {
 const old = legacy && legacy.twitchToolbarShowBorder;
 return {twitchToolbarShowBorder: typeof w.twitchToolbarShowBorder === 'boolean' ? w.twitchToolbarShowBorder : old !== false,
         twitchToolbarOpacity: twitchToolbarOpacity(w.twitchToolbarOpacity),
         twitchToolbarEnabled: w.twitchToolbarEnabled !== false};
}
function twitchToolbarOpacity(value) { return Number.isFinite(value) ? Math.min(100,Math.max(0,Math.round(value))) : 90; }

function latencyProfile(value) { return value === 'stable' || value === 'ultra' ? value : 'low'; }

// One validated scalar role per widget; no schema migration or shared view state.
function favoritePreferences(value) {
 let p={}; try { let parsed=JSON.parse(value || '{}'); if(parsed && typeof parsed==='object')p=parsed; } catch(e) {}
 return JSON.stringify({fontSize:Number.isFinite(p.fontSize)?Math.max(12,Math.min(32,Math.round(p.fontSize))):14,mode:p.mode==='grid'?'grid':'list',sort:['manual','name','audience','live'].includes(p.sort)?p.sort:'live',
   search:typeof p.search==='string'?p.search.slice(0,120):'',filter:['all','live','offline','unknown'].includes(p.filter)?p.filter:'all',
   collapsed:Array.isArray(p.collapsed)?Array.from(new Set(p.collapsed.filter(x=>typeof x==='string' && x.length<=100))).slice(0,512):[]});
}
