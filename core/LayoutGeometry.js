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
