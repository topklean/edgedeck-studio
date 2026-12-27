'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const read=f=>fs.readFileSync(__dirname+'/../'+f,'utf8');
function load(f){const c=vm.createContext({});vm.runInContext(read(f),c);return c;}
const A=load('core/Audio.js'), L=require('./helpers/layout')(), T=load('design/Tokens.js'), S=load('core/Swipe.js');
let n=0;function eq(a,b){assert.equal(a,b);n++;}function deep(a,b){eq(JSON.stringify(a),JSON.stringify(b));}function ok(a){assert.ok(a);n++;}
const nodes=Array.from({length:8},(_,i)=>({name:'track'+i,isSink:true,id:i,audio:{volume:i/10,muted:i%2===0}}));
const keys=nodes.map(A.key), original=JSON.stringify(nodes), J=JSON.stringify;
for(let count=2;count<=8;count++)for(let from=0;from<count;from++)for(let to=0;to<count;to++){
 const visible=nodes.slice(0,count), want=keys.slice(0,count), saved=J(keys);
 const result=A.movedOrder(visible,saved,from,to);
 if(from===to){eq(result,null);continue;}
 want.splice(to,0,want.splice(from,1)[0]);
 deep(A.ordered(visible,result).map(A.key),want);
 deep(JSON.parse(result).slice(count),keys.slice(count));
 deep(A.ordered(nodes,result).map(A.key),want.concat(keys.slice(count)));
 deep(A.ordered(visible.concat({name:'new',isSink:true}),result).map(A.key),want.concat('out:new'));
 deep(A.ordered(visible.filter((_,i)=>i!==0),result).map(A.key),want.filter(k=>k!==keys[0]));
 eq(JSON.stringify(nodes),original);
}
const filtered=[nodes[0],nodes[2],nodes[4]];
const moved=A.movedOrder(filtered,J(keys),2,0);
deep(JSON.parse(moved),[keys[4],keys[1],keys[0],keys[3],keys[2],keys[5],keys[6],keys[7]]);
for(const pair of [[-1,0],[0,8],[.5,2],[0,0]])eq(A.movedOrder(nodes,'[]',...pair),null);
eq(A.movedOrder([nodes[0],nodes[0]],'[]',0,1),null);
deep(A.ordered(nodes,'[]'),nodes);deep(A.ordered(nodes,'invalid'),nodes);
for(const v of [undefined,null,{},[],0,'invalid','null','{}']){eq(L.audioOrder(v),'[]');eq(L.globalOption('drawerAudioOrder',v),'[]');}
eq(L.audioOrder('["out:a","out:a",5,"bad","in:b"]'),'["out:a","in:b"]');
eq(JSON.parse(L.audioOrder(J(Array.from({length:600},(_,i)=>'out:'+i)))).length,512);
const cfg=L.defaultConfig();cfg.widgets.push({wid:'a',pid:cfg.currentPage,kind:'audio',gx:0,gy:0,gw:28,gh:18});
let restored=L.validate(cfg);eq(restored.widgets[0].audioOrderJson,'[]');eq(restored.globalSettings.drawerAudioOrder,'[]');
restored.widgets[0].audioOrderJson=J(keys.slice().reverse());restored.globalSettings.drawerAudioOrder=moved;
const round=L.validate(JSON.parse(J(restored)));eq(round.widgets[0].audioOrderJson,restored.widgets[0].audioOrderJson);eq(round.globalSettings.drawerAudioOrder,moved);eq(round.schemaVersion,1);
for(const screen of [20,160,320,720,1280,2560])for(const w of [0,70,77,112,150])for(let count=0;count<=40;count++){
 const theme={audioStripWidth:w}, cap=Math.max(0,Math.min(1000,screen-32));
 const panel=T.audioDrawerWidth(theme,screen,count);
 ok(panel>=0&&panel<=cap);eq(panel,Math.min(cap,Math.max(count===0?220:160,Math.ceil(count*T.audioStripWidth(theme,Math.max(0,cap-24),count)+Math.max(0,count-1)*5+24))));
 const actualWidth=T.audioStripWidth(theme,Math.max(0,panel-24),count), content=count*actualWidth+Math.max(0,count-1)*5;
 if(count>0&&panel<cap)ok(content<=panel-24+1e-8);
 if(count>1&&panel<cap&&panel>160&&w!==0)eq(panel,content+24);
}
for(const w of [70,77,112,150])for(let i=0;i<20;i++){
 eq(A.reorderTarget(i*(w+5)+w/2,w,5,20),i);
 eq(A.reorderTarget(-100,w,5,20),0);eq(A.reorderTarget(99999,w,5,20),19);
}
for(const width of [70,150,500]){eq(A.reorderScrollStep(width/2,width),0);ok(A.reorderScrollStep(0,width)<0);ok(A.reorderScrollStep(width,width)>0);eq(A.reorderScrollStep(-1000,width),-12);eq(A.reorderScrollStep(width+1000,width),12);}
// Exercise actual header event function (not a Qt runtime test).
const qml=read('widgets/AudioMixer.qml');
const header=qml.match(/function updateHeader\(mouse\) \{[\s\S]*?\n                            \}/)[0];
for(const frameless of [true,false]){
 const calls={stop:0,begin:0,move:0,order:0};
 const c=vm.createContext({ordering:false,axis:0,origin:{x:100,y:100},navOrigin:{x:100,y:100},initialScroll:80,ownsSwipe:false,lastX:100,SwipeLogic:S,AudioLogic:A,
 mapToItem:(item,x,y)=>({x,y}),holdTimer:{stop(){calls.stop++}},scroll:{contentX:80,contentWidth:600,width:300},
 mixer:{frameless,navigation:{beginSwipe(){calls.begin++;return true},moveSwipe(){calls.move++}},updateOrder(){calls.order++}}});
 vm.runInContext(header,c);c.updateHeader({x:102,y:102});eq(c.axis,0);eq(calls.stop,0);
 c.updateHeader({x:60,y:101});eq(c.axis,1);eq(calls.stop,1);eq(c.scroll.contentX,frameless?120:80);eq(calls.begin,frameless?0:1);
 c.updateHeader({x:45,y:200});eq(c.axis,1);eq(calls.order,0);
 c.ordering=true;const x=c.scroll.contentX,nav=calls.move;c.updateHeader({x:10,y:100});eq(calls.order,1);eq(c.scroll.contentX,x);eq(calls.move,nav);
 c.ordering=false;c.axis=0;c.updateHeader({x:101,y:115});eq(c.axis,-1);eq(calls.stop,2);
}
for(const [file,tokens] of Object.entries({
 'widgets/AudioMixer.qml':['interval: 450','holdTimer.restart()','if(ordering) { ordering=false; ownsSwipe=false; axis=0; mixer.endOrder(true); return }','onVisibleNodesChanged: if (dragIndex >= 0) endOrder(false)','AudioLogic.reorderScrollStep','transform: Translate','orderRequested(next)','AudioLogic.ordered','mixer.dragIndex < 0'],
 'widgets/WidgetHost.qml':['orderJson:host.audioOrderJson','host.audioOrderRequested(order)'],
 'shell.qml':['DeckCanvas {'],
 'core/DeckCanvas.qml':['required property string audioOrderJson','audioOrderJson:widget.audioOrderJson','canvasRoot.deckStore.setOption(widget.wid,"audioOrderJson",order)'],
 'core/DashboardStore.qml':['audioOrderJson:x.audioOrderJson','audioOrderJson:"[]"','value=L.audioOrder(value)'],
 'core/WidgetDrawer.qml':['AudioLogic.visible(service.audioNodes','Tokens.audioDrawerWidth(store.theme,width,audioCount)','drawer.store.setGlobal("drawerAudioOrder",order)']
}))for(const token of tokens)ok(read(file).includes(token));
console.log(n+' assertions ordre audio, largeur dynamique, migration, gestes simules et raccordements statiques OK');
