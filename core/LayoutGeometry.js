.import "LayoutCatalog.js" as Catalog

var COLS = 64, ROWS = 18;
function clamp(v,min,max) { return Math.min(max,Math.max(min,Math.round(v))); }
function rect(kind,x,y,w,h) {
 let s=Catalog.spec(kind); if(!s || ![x,y,w,h].every(Number.isFinite)) return null;
 w=clamp(w,s.mw,COLS); h=clamp(h,s.mh,ROWS);
 return {gx:clamp(x,0,COLS-w),gy:clamp(y,0,ROWS-h),gw:w,gh:h};
}
function overlaps(a,b) { return a.gx<b.gx+b.gw && a.gx+a.gw>b.gx && a.gy<b.gy+b.gh && a.gy+a.gh>b.gy; }
function fits(w,items,ignore) { return !items.some(b=>b.wid!==ignore && overlaps(w,b)); }
function findFree(kind,items) {
 let s=Catalog.spec(kind); if(!s) return null;
 for(let size of [[s.w,s.h],[s.mw,s.mh]])
  for(let y=0;y<=ROWS-size[1];y++) for(let x=0;x<=COLS-size[0];x++) {
   let r=rect(kind,x,y,size[0],size[1]); if(fits(r,items,'')) return r;
  }
 return null;
}
function findFreeSize(kind,items,prefW,prefH,nearX,nearY) {
 let s=Catalog.spec(kind); if(!s) return null;
 let w=Number.isFinite(prefW)?clamp(prefW,s.mw,COLS):s.w;
 let h=Number.isFinite(prefH)?clamp(prefH,s.mh,ROWS):s.h;
 if(Number.isFinite(nearX)&&Number.isFinite(nearY)) {
  for(let pos of [[nearX+w,nearY],[nearX,nearY+h],[nearX-w,nearY],[nearX,nearY-h]]) {
   if(pos[0]<0||pos[1]<0||pos[0]+w>COLS||pos[1]+h>ROWS) continue;
   let r=rect(kind,pos[0],pos[1],w,h);
   if(r && fits(r,items,'')) return r;
  }
 }
 for(let y=0;y<=ROWS-h;y++) for(let x=0;x<=COLS-w;x++) {
  let r=rect(kind,x,y,w,h); if(fits(r,items,'')) return r;
 }
 return findFree(kind,items);
}
function fitsGroup(rects,items,ignoreIds) {
 let skip=Array.isArray(ignoreIds)?ignoreIds:[];
 for(let i=0;i<rects.length;i++) {
  let a=rects[i];
  if(!a || a.gx<0 || a.gy<0 || a.gx+a.gw>COLS || a.gy+a.gh>ROWS) return false;
  for(let j=i+1;j<rects.length;j++) if(overlaps(a,rects[j])) return false;
  if(items.some(b=>skip.indexOf(b.wid)<0 && overlaps(a,b))) return false;
 }
 return true;
}
function moveGroupDelta(origins,dx,dy,items) {
 if(!Array.isArray(origins)||origins.length===0||!Number.isFinite(dx)||!Number.isFinite(dy)) return null;
 let minX=COLS,minY=ROWS,maxX=0,maxY=0;
 let ids=[];
 for(let o of origins) {
  minX=Math.min(minX,o.gx); minY=Math.min(minY,o.gy);
  maxX=Math.max(maxX,o.gx+o.gw); maxY=Math.max(maxY,o.gy+o.gh);
  ids.push(o.wid);
 }
 let cdx=clamp(Math.round(dx),-minX,COLS-maxX);
 let cdy=clamp(Math.round(dy),-minY,ROWS-maxY);
 let moved=origins.map(o=>({wid:o.wid,gx:o.gx+cdx,gy:o.gy+cdy,gw:o.gw,gh:o.gh}));
 return fitsGroup(moved,items,ids)?moved:null;
}
function alignGroup(origins,edge,items) {
 if(!Array.isArray(origins)||origins.length<2) return null;
 let minX=COLS,minY=ROWS,maxX=0,maxY=0,ids=[];
 for(let o of origins) {
  minX=Math.min(minX,o.gx); minY=Math.min(minY,o.gy);
  maxX=Math.max(maxX,o.gx+o.gw); maxY=Math.max(maxY,o.gy+o.gh);
  ids.push(o.wid);
 }
 let moved=origins.map(o=>{
  if(edge==='left') return {wid:o.wid,gx:minX,gy:o.gy,gw:o.gw,gh:o.gh};
  if(edge==='right') return {wid:o.wid,gx:maxX-o.gw,gy:o.gy,gw:o.gw,gh:o.gh};
  if(edge==='top') return {wid:o.wid,gx:o.gx,gy:minY,gw:o.gw,gh:o.gh};
  if(edge==='bottom') return {wid:o.wid,gx:o.gx,gy:maxY-o.gh,gw:o.gw,gh:o.gh};
  return null;
 });
 if(moved.some(m=>!m)) return null;
 return fitsGroup(moved,items,ids)?moved:null;
}
function findFreeGroup(clips,items,nearSamePage) {
 if(!Array.isArray(clips)||clips.length===0) return null;
 let minX=COLS,minY=ROWS,maxX=0,maxY=0;
 for(let c of clips) {
  let r=rect(c.kind,c.gx,c.gy,c.gw,c.gh);
  if(!r) return null;
  minX=Math.min(minX,r.gx); minY=Math.min(minY,r.gy);
  maxX=Math.max(maxX,r.gx+r.gw); maxY=Math.max(maxY,r.gy+r.gh);
 }
 let groupW=maxX-minX, groupH=maxY-minY;
 if(groupW>COLS||groupH>ROWS) return null;
 let rel=clips.map(c=>{
  let r=rect(c.kind,c.gx,c.gy,c.gw,c.gh);
  return {rx:r.gx-minX,ry:r.gy-minY,gw:r.gw,gh:r.gh};
 });
 function tryAt(ox,oy) {
  if(ox<0||oy<0||ox+groupW>COLS||oy+groupH>ROWS) return null;
  let placed=rel.map(r=>({gx:ox+r.rx,gy:oy+r.ry,gw:r.gw,gh:r.gh}));
  return fitsGroup(placed,items,[])?placed:null;
 }
 if(nearSamePage) {
  for(let pos of [[maxX,minY],[minX,maxY],[minX-groupW,minY],[minX,minY-groupH]]) {
   let res=tryAt(pos[0],pos[1]); if(res) return res;
  }
 }
 for(let y=0;y<=ROWS-groupH;y++) for(let x=0;x<=COLS-groupW;x++) {
  let res=tryAt(x,y); if(res) return res;
 }
 return null;
}
