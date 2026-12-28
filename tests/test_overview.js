const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const base=__dirname+'/../';
const ctx=vm.createContext({});vm.runInContext(fs.readFileSync(base+'core/Overview.js','utf8'),ctx);
const L=vm.createContext({});require('./helpers/layout')(L);
let n=0;function check(v){assert.ok(v);n++}function eq(a,b){assert.equal(a,b);n++}
for(let count=1;count<=32;count++){
 const g=ctx.layout(count,1280,360);check(g.w>0);check(g.h>0);
 const cards=Array.from({length:count},(_,i)=>ctx.card(g,i));
 for(let i=0;i<count;i++){
  const r=cards[i],unit=r.w/64;
  check(r.x>=0&&r.y>=40&&r.x+r.w<=1280+.0001&&r.y+r.title+r.h<=360+.0001);
  check(Math.abs(r.w/r.h-1280/360)<.00001);
  eq(ctx.hit(g,r.x+r.w/2,r.y+r.title+r.h/2),i);
  eq(ctx.widgetDrop(g,r.x+r.w/2,r.y+r.title/2,0,0,10,5),null);
  for(let j=i+1;j<count;j++){let q=cards[j];check(r.x+r.w<=q.x+.0001||q.x+q.w<=r.x+.0001||r.y+r.title+r.h<=q.y+.0001||q.y+q.title+q.h<=r.y+.0001)}
  for(const [w,h] of [[1,1],[10,5],[64,18]]){
   for(const [x,y] of [[0,0],[32,9],[63.9,17.9]]){
    const d=ctx.widgetDrop(g,r.x+x*unit,r.y+r.title+y*unit,0,0,w,h);
    check(d);eq(d.index,i);check(d.gx>=0&&d.gy>=0&&d.gx+w<=64&&d.gy+h<=18);
   }
  }
  for(let j=0;j<count;j++)eq(ctx.validMove(i,j,count),i!==j);
 }
 eq(ctx.hit(g,0,0),-1);eq(ctx.widgetDrop(g,0,0,0,0,8,4),null);
}
for(const [dx,dy,opened,want] of [[0,-32,false,true],[0,32,true,true],[0,-31,false,false],[32,-32,false,false],[0,-60,true,false],[0,60,false,false],[100,80,true,false],[10,-80,false,true],[NaN,60,true,false]])eq(ctx.gesture(dx,dy,opened),want);
eq(ctx.isDrag(7,0),false);eq(ctx.isDrag(8,0),true);eq(ctx.lerp(1,0.2,0),1);check(Math.abs(ctx.lerp(1,0.2,1)-.2)<1e-8);
eq(ctx.validMove(-1,0,2),false);eq(ctx.validMove(0,2,2),false);
// Execute the store's actual relocation methods using in-memory ListModel doubles.
const source=fs.readFileSync(base+'core/DashboardStore.qml','utf8');
function extract(name){let start=source.indexOf('function '+name+'('), i=source.indexOf('{',start),depth=1,j=i+1;for(;depth&&j<source.length;j++){if(source[j]==='{')depth++;else if(source[j]==='}')depth--}return source.slice(start,j)}
function model(rows){return {rows,get count(){return this.rows.length},get(i){return this.rows[i]},move(from,to,len){this.rows.splice(to,0,...this.rows.splice(from,len))},set(i,v){Object.assign(this.rows[i],v)}}}
const pages=model([{pid:'p1'},{pid:'p2'},{pid:'p3'}]),widgets=model([{wid:'a',pid:'p1',kind:'cpu',gx:0,gy:0,gw:14,gh:8,label:'my cpu'},{wid:'b',pid:'p2',kind:'ram',gx:0,gy:0,gw:14,gh:8}]);
const store=vm.createContext({pages,widgets,O:ctx,L,ready:true,revision:0,status:'',saves:0,currentPage:'p1',gridBounds:{cols:64,rows:18},save(){this.saves++}});
vm.runInContext('function save(){saves++}\n'+['_tr','pageIndex','widgetIndex','items','movePageTo','canMoveWidgetTo','moveWidgetTo'].map(extract).join('\n'),store);
eq(store.movePageTo('p1',2),true);eq(pages.get(2).pid,'p1');eq(store.currentPage,'p1');eq(store.saves,1);
eq(store.movePageTo('p1',2),false);eq(store.movePageTo('missing',0),false);eq(store.saves,1);
eq(store.moveWidgetTo('a','p2',0,0),false);eq(widgets.get(0).pid,'p1');eq(store.saves,1);
eq(store.moveWidgetTo('a','p2',14,0),true);eq(widgets.get(0).pid,'p2');eq(widgets.get(0).gx,14);eq(widgets.get(0).wid,'a');eq(widgets.get(0).label,'my cpu');eq(store.saves,2);
eq(store.moveWidgetTo('a','p2',14,0),true);eq(store.saves,2);
store.ready=false;eq(store.movePageTo('p1',0),false);eq(store.moveWidgetTo('a','p3',0,0),false);eq(store.saves,2);
const shell=fs.readFileSync(base+'shell.qml','utf8');
const deckCanvas=fs.readFileSync(base+'core/DeckCanvas.qml','utf8');
check(shell.includes('DeckCanvas {'));
check(shell.includes('function overview():void'));
for(const expected of ['minimumPointCount: 3','maximumPointCount: 3','PointerDevice.TouchScreen','activePage:widget.pid===canvasRoot.deckStore.currentPage','canvasRoot.deckStore.movePageTo(id,dest)','canvasRoot.deckStore.moveWidgetTo(id,','enabled: !canvas.inOverview && !drawer.shown && pid === canvasRoot.deckStore.currentPage','canvas.resetWidgetDrag()'])check(deckCanvas.includes(expected));
console.log(n+' assertions overview (geometry, gestures, model relocation, static wiring) OK');
