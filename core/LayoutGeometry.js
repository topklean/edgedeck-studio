.import "LayoutCatalog.js" as Catalog

var COLS = 64, ROWS = 18;
var MIN_GRID = 9, MAX_GRID = 256;
var DISPLAY_ZOOM_MIN = 75, DISPLAY_ZOOM_MAX = 200, DISPLAY_ZOOM_STEP = 5;
var DISPLAY_ZOOM_STEPS = [75, 100, 125, 150, 175, 200];
function clamp(v,min,max) { return Math.min(max,Math.max(min,Math.round(v))); }
function normalizeBounds(bounds) {
 if(!bounds || typeof bounds !== 'object') return {cols:COLS, rows:ROWS};
 const c = Number.isInteger(bounds.cols) ? clamp(bounds.cols, MIN_GRID, MAX_GRID) : COLS;
 const r = Number.isInteger(bounds.rows) ? clamp(bounds.rows, MIN_GRID, MAX_GRID) : ROWS;
 return {cols:c, rows:r};
}
function normalizeDisplayZoom(zoomPercent, isEdge) {
 const defZoom = isEdge ? 100 : 150;
 if(!Number.isFinite(zoomPercent)) return defZoom;
 const snapped = Math.round(zoomPercent / DISPLAY_ZOOM_STEP) * DISPLAY_ZOOM_STEP;
 return Math.max(DISPLAY_ZOOM_MIN, Math.min(DISPLAY_ZOOM_MAX, snapped));
}
function gridForResolution(width, height, isEdge, zoomPercent) {
 if(!Number.isFinite(width) || !Number.isFinite(height) || width <= 0 || height <= 0)
  return {cols:COLS, rows:ROWS};
 if(isEdge) {
  const scale = normalizeDisplayZoom(zoomPercent, true) / 100;
  const baseCols = width >= height ? COLS : clamp(Math.round(COLS * width / height), MIN_GRID, COLS);
  const baseRows = width >= height ? clamp(Math.round(COLS * height / width), MIN_GRID, COLS) : COLS;
  return {cols:clamp(Math.round(baseCols / scale), MIN_GRID, MAX_GRID), rows:clamp(Math.round(baseRows / scale), MIN_GRID, MAX_GRID)};
 }
 const scale = normalizeDisplayZoom(zoomPercent, false) / 100;
 return {cols:clamp(Math.round((width / scale) / 20), MIN_GRID, MAX_GRID), rows:clamp(Math.round((height / scale) / 20), MIN_GRID, MAX_GRID)};
}
function roundGrid(v,step) {
 let s = Number.isFinite(step) && step > 0 ? step : 0.05;
 return Math.round(Math.round(v / s) * s * 1000) / 1000;
}
function clampStep(v,min,max,step) {
 return Math.min(max,Math.max(min,roundGrid(v,step)));
}
function rect(kind,x,y,w,h,step,bounds) {
 let s=Catalog.spec(kind); if(!s || ![x,y,w,h].every(Number.isFinite)) return null;
 const b=normalizeBounds(bounds);
 let st = Number.isFinite(step) && step > 0 ? step : 0.05;
 const minW = Math.min(s.mw, b.cols), minH = Math.min(s.mh, b.rows);
 w=clampStep(w,minW,b.cols,st); h=clampStep(h,minH,b.rows,st);
 return {gx:clampStep(x,0,b.cols-w,st),gy:clampStep(y,0,b.rows-h,st),gw:w,gh:h};
}
function sameLayer(kindA, kindB) {
 return Catalog.isBackdrop(kindA) === Catalog.isBackdrop(kindB);
}
function overlaps(a,b) {
 const eps = 1e-6;
 return a.gx<b.gx+b.gw-eps && a.gx+a.gw>b.gx+eps && a.gy<b.gy+b.gh-eps && a.gy+a.gh>b.gy+eps;
}
function fits(w,items,ignore,kind) {
 const k = kind !== undefined ? kind : (w && w.kind);
 return !items.some(b=>b.wid!==ignore && sameLayer(k, b.kind) && overlaps(w,b));
}
function findFree(kind,items,bounds) {
 let s=Catalog.spec(kind); if(!s) return null;
 const b=normalizeBounds(bounds);
 for(let size of [[Math.min(s.w,b.cols),Math.min(s.h,b.rows)],[Math.min(s.mw,b.cols),Math.min(s.mh,b.rows)]])
  for(let y=0;y<=b.rows-size[1];y++) for(let x=0;x<=b.cols-size[0];x++) {
   let r=rect(kind,x,y,size[0],size[1],1,b); if(fits(r,items,'',kind)) return r;
  }
 return null;
}
function findFreeSize(kind,items,prefW,prefH,nearX,nearY,bounds) {
 let s=Catalog.spec(kind); if(!s) return null;
 const b=normalizeBounds(bounds);
 const minW = Math.min(s.mw, b.cols), minH = Math.min(s.mh, b.rows);
 let w=Number.isFinite(prefW)?clampStep(prefW,minW,b.cols,0.05):Math.min(s.w,b.cols);
 let h=Number.isFinite(prefH)?clampStep(prefH,minH,b.rows,0.05):Math.min(s.h,b.rows);
 if(Number.isFinite(nearX)&&Number.isFinite(nearY)) {
  for(let pos of [[nearX+w,nearY],[nearX,nearY+h],[nearX-w,nearY],[nearX,nearY-h]]) {
   if(pos[0]<0||pos[1]<0||pos[0]+w>b.cols||pos[1]+h>b.rows) continue;
   let r=rect(kind,pos[0],pos[1],w,h,0.05,b);
   if(r && fits(r,items,'',kind)) return r;
  }
 }
 for(let y=0;y<=b.rows-h;y++) for(let x=0;x<=b.cols-w;x++) {
  let r=rect(kind,x,y,w,h,0.05,b); if(fits(r,items,'',kind)) return r;
 }
 return findFree(kind,items,b);
}
function fitsGroup(rects,items,ignoreIds,bounds) {
 let skip=Array.isArray(ignoreIds)?ignoreIds:[];
 const b=normalizeBounds(bounds);
 const eps = 1e-6;
 for(let i=0;i<rects.length;i++) {
  let a=rects[i];
  if(!a || a.gx<-eps || a.gy<-eps || a.gx+a.gw>b.cols+eps || a.gy+a.gh>b.rows+eps) return false;
  for(let j=i+1;j<rects.length;j++) if(sameLayer(a.kind, rects[j].kind) && overlaps(a,rects[j])) return false;
  if(items.some(b=>skip.indexOf(b.wid)<0 && sameLayer(a.kind, b.kind) && overlaps(a,b))) return false;
 }
 return true;
}
function moveGroupDelta(origins,dx,dy,items,step,bounds) {
 if(!Array.isArray(origins)||origins.length===0||!Number.isFinite(dx)||!Number.isFinite(dy)) return null;
 const b=normalizeBounds(bounds);
 let minX=b.cols,minY=b.rows,maxX=0,maxY=0;
 let ids=[];
 for(let o of origins) {
  minX=Math.min(minX,o.gx); minY=Math.min(minY,o.gy);
  maxX=Math.max(maxX,o.gx+o.gw); maxY=Math.max(maxY,o.gy+o.gh);
  ids.push(o.wid);
 }
 let st = Number.isFinite(step) && step > 0 ? step : 1;
 let targetMinX = roundGrid(minX + dx, st);
 let targetMinY = roundGrid(minY + dy, st);
 let cdx = clampStep(targetMinX - minX, -minX, b.cols - maxX, 0.05);
 let cdy = clampStep(targetMinY - minY, -minY, b.rows - maxY, 0.05);
 let moved=origins.map(o=>({wid:o.wid,kind:o.kind,gx:roundGrid(o.gx+cdx,0.05),gy:roundGrid(o.gy+cdy,0.05),gw:o.gw,gh:o.gh}));
 return fitsGroup(moved,items,ids,b)?moved.map(m=>({wid:m.wid,gx:m.gx,gy:m.gy,gw:m.gw,gh:m.gh})):null;
}
function alignGroup(origins,edge,items,bounds) {
 if(!Array.isArray(origins)||origins.length<2) return null;
 const b=normalizeBounds(bounds);
 let minX=b.cols,minY=b.rows,maxX=0,maxY=0,ids=[];
 for(let o of origins) {
  minX=Math.min(minX,o.gx); minY=Math.min(minY,o.gy);
  maxX=Math.max(maxX,o.gx+o.gw); maxY=Math.max(maxY,o.gy+o.gh);
  ids.push(o.wid);
 }
 let moved=origins.map(o=>{
  if(edge==='left') return {wid:o.wid,kind:o.kind,gx:minX,gy:o.gy,gw:o.gw,gh:o.gh};
  if(edge==='right') return {wid:o.wid,kind:o.kind,gx:roundGrid(maxX-o.gw,0.05),gy:o.gy,gw:o.gw,gh:o.gh};
  if(edge==='top') return {wid:o.wid,kind:o.kind,gx:o.gx,gy:minY,gw:o.gw,gh:o.gh};
  if(edge==='bottom') return {wid:o.wid,kind:o.kind,gx:o.gx,gy:roundGrid(maxY-o.gh,0.05),gw:o.gw,gh:o.gh};
  return null;
 });
 if(moved.some(m=>!m)) return null;
 return fitsGroup(moved,items,ids,b)?moved.map(m=>({wid:m.wid,gx:m.gx,gy:m.gy,gw:m.gw,gh:m.gh})):null;
}
function findFreeGroup(clips,items,nearSamePage,bounds) {
 if(!Array.isArray(clips)||clips.length===0) return null;
 const b=normalizeBounds(bounds);
 let minX=b.cols,minY=b.rows,maxX=0,maxY=0;
 for(let c of clips) {
  let r=rect(c.kind,c.gx,c.gy,c.gw,c.gh,0.05,b);
  if(!r) return null;
  minX=Math.min(minX,r.gx); minY=Math.min(minY,r.gy);
  maxX=Math.max(maxX,r.gx+r.gw); maxY=Math.max(maxY,r.gy+r.gh);
 }
 let groupW=roundGrid(maxX-minX,0.05), groupH=roundGrid(maxY-minY,0.05);
 if(groupW>b.cols||groupH>b.rows) return null;
 let rel=clips.map(c=>{
  let r=rect(c.kind,c.gx,c.gy,c.gw,c.gh,0.05,b);
  return {kind:c.kind,rx:roundGrid(r.gx-minX,0.05),ry:roundGrid(r.gy-minY,0.05),gw:r.gw,gh:r.gh};
 });
 function tryAt(ox,oy) {
  if(ox<0||oy<0||ox+groupW>b.cols||oy+groupH>b.rows) return null;
  let placed=rel.map(r=>({kind:r.kind,gx:roundGrid(ox+r.rx,0.05),gy:roundGrid(oy+r.ry,0.05),gw:r.gw,gh:r.gh}));
  return fitsGroup(placed,items,[],b)?placed.map(p=>({gx:p.gx,gy:p.gy,gw:p.gw,gh:p.gh})):null;
 }
 if(nearSamePage) {
  for(let pos of [[maxX,minY],[minX,maxY],[minX-groupW,minY],[minX,minY-groupH]]) {
   let res=tryAt(pos[0],pos[1]); if(res) return res;
  }
 }
 for(let y=0;y<=b.rows-groupH;y++) for(let x=0;x<=b.cols-groupW;x++) {
  let res=tryAt(x,y); if(res) return res;
 }
 return null;
}
