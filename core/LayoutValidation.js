.import "LayoutCatalog.js" as Catalog
.import "LayoutGeometry.js" as Geometry
.import "LayoutOptions.js" as Options

function defaultConfig() { return {schemaVersion:1,themeIndex:0,globalSettings:Options.globalOptions({}),currentPage:'page-1',pages:[{pid:'page-1',name:'Page 1',icon:''}],widgets:[]}; }
function emptyDisplayConfig(cols, rows) {
 const b = Geometry.normalizeBounds({cols:cols, rows:rows});
 const out = {schemaVersion:1,themeIndex:0,globalSettings:Options.globalOptions({}),currentPage:'',pages:[],widgets:[]};
 if (b.cols !== Geometry.COLS || b.rows !== Geometry.ROWS) {
  out.canvasCols = b.cols;
  out.canvasRows = b.rows;
 }
 return out;
}
function validate(d, opts) {
 const allowEmpty = !!(opts && opts.allowEmptyPages === true);
 if(!d || d.schemaVersion!==1 || !Array.isArray(d.pages) || !Array.isArray(d.widgets) || (!allowEmpty && d.pages.length<1) || d.pages.length>32 || d.widgets.length>128) throw Error('Format de configuration invalide');
 const bounds = Geometry.normalizeBounds({cols:d.canvasCols, rows:d.canvasRows});
 let pages=[], widgets=[], pageIds=new Set(), ids=new Set(), singles=new Set();
 for(let p of d.pages) {
  if(!p || typeof p.pid!=='string' || !p.pid || pageIds.has(p.pid)) throw Error('ID de page invalide');
  pageIds.add(p.pid); pages.push({pid:p.pid,name:Options.cleanString(p.name,80,'Page')||'Page',icon:Options.pageIcon(p.icon)});
 }
 for(let w of d.widgets) {
  let s=w && Catalog.spec(w.kind); if(!s || typeof w.wid!=='string'|| !w.wid||ids.has(w.wid)||!pageIds.has(w.pid)) throw Error('Widget invalide');
  if(s.single && singles.has(w.kind)) throw Error('Widget unique en double');
  let r=Geometry.rect(w.kind,w.gx,w.gy,w.gw,w.gh,0.05,bounds);
  if(!r || !Geometry.fits(r,widgets.filter(b=>b.pid===w.pid),'',w.kind)) throw Error('Placement invalide');
  let hidden=[]; try { let a=JSON.parse(w.hiddenJson||'[]'); if(Array.isArray(a)) hidden=a.filter(x=>typeof x==='string').slice(0,512); } catch(e) {}
  ids.add(w.wid); singles.add(w.kind);
  const route=Options.integratedAudio(w.kind)?Options.audioDeviceId(w.audioDeviceId):'';
  if(route===undefined)throw Error("Destination audio invalide");
  widgets.push(Object.assign({waveformPrefs:typeof w.waveformPrefs==="string"?w.waveformPrefs:"",favoritePrefs:Options.favoritePreferences(w.favoritePrefs),audioDeviceId:route,twitchAccountId:Options.isTwitchWidget(w.kind)?Options.twitchAccountId(w.twitchAccountId):'',wid:w.wid,pid:w.pid,kind:w.kind,label:Options.cleanString(w.label,500,''),titleVAlign:Options.titleVAlign(w.titleVAlign),path:Options.cleanString(w.path,2000,''),hiddenJson:JSON.stringify(hidden),audioOrderJson:Options.audioOrder(w.audioOrderJson),showInputs:w.showInputs!==false,showOutputs:w.showOutputs!==false,showApps:w.showApps!==false,fontSize:Number.isFinite(w.fontSize)?Geometry.clamp(w.fontSize,10,80):24,latencyProfile:Options.latencyProfile(w.latencyProfile)},r,Options.monitorOptions(w),Options.twitchToolbarOptions(w,w.kind==='favorites'?d.globalSettings:null)));
 }
 const curPage = pageIds.has(d.currentPage) ? d.currentPage : (pages.length > 0 ? pages[0].pid : '');
 const out = {schemaVersion:1,themeIndex:Number.isInteger(d.themeIndex)?Geometry.clamp(d.themeIndex,0,Catalog.themes.length-1):0,globalSettings:Options.globalOptions(d.globalSettings),currentPage:curPage,pages:pages,widgets:widgets};
 if (bounds.cols !== Geometry.COLS || bounds.rows !== Geometry.ROWS) {
  out.canvasCols = bounds.cols;
  out.canvasRows = bounds.rows;
 }
 return out;
}

// Add the documented example as a new page. No existing records or theme are changed.
function withMonitoringPreset(config, pid) {
 let base=validate(config);
 if(typeof pid!=="string" || !pid || base.pages.some(p=>p.pid===pid)) throw Error("Identifiant de page invalide");
 const plan=[
  ["cpu","CPU",0,0,13,9,"ring","#63e6e2",36],
  ["gpu","GPU",13,0,13,9,"ring","#b7a0ff",36],
  ["ram","RAM",26,0,13,9,"ring","#7de1a2",36],
  ["vram_pct","VRAM",39,0,12,9,"ring","#ffbc74",36],
  ["monitor_temperatures","TEMPÉRATURES",51,0,13,9,"auto","#63e6e2",24],
  ["cpu","CPU · HISTORIQUE",0,9,17,9,"area","#63e6e2",24],
  ["gpu","GPU · HISTORIQUE",17,9,17,9,"area","#b7a0ff",24],
  ["monitor_network","RÉSEAU · RX / TX",34,9,17,9,"auto","#7de1a2",24],
  ["monitor_storage","STOCKAGE",51,9,13,9,"auto","#63e6e2",24]
 ];
 if(base.pages.length>=32 || base.widgets.length+plan.length>128) throw Error("Limite : 32 pages / 128 widgets. Libère de la place.");
 let name="Monitoring", suffix=2;
 while(base.pages.some(p=>p.name===name)) name="Monitoring "+suffix++;
 const added=plan.map((a,i)=>({wid:pid+"-w"+(i+1),pid:pid,kind:a[0],label:a[1],gx:a[2],gy:a[3],gw:a[4],gh:a[5],monitorStyle:a[6],monitorColor:a[7],fontSize:a[8],monitorHistory:60,monitorLegend:false,monitorUseGlobalDesign:true}));
 return validate({schemaVersion:1,themeIndex:base.themeIndex,globalSettings:base.globalSettings,currentPage:pid,pages:base.pages.concat([{pid:pid,name:name,icon:'monitoring'}]),widgets:base.widgets.concat(added)});
}
