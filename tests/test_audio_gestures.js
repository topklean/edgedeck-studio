const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const ctx=vm.createContext({});vm.runInContext(fs.readFileSync(__dirname+'/../core/Swipe.js','utf8'),ctx);
let n=0;function eq(a,b){assert.equal(a,b);n++}
for(let x=-20;x<=20;x++)for(let y=-20;y<=20;y++){
  const expected=Math.max(Math.abs(x),Math.abs(y))<6?0:Math.abs(x)>Math.abs(y)?1:-1;
  eq(ctx.lockedAxis(0,x,y),expected);
  eq(ctx.lockedAxis(1,x,y),1);eq(ctx.lockedAxis(-1,x,y),-1);
}
for(const h of [24,40,100,200,300,720]){
  eq(ctx.faderLevel(-20,h),1);eq(ctx.faderLevel(10,h),1);eq(ctx.faderLevel(h/2,h),.5);eq(ctx.faderLevel(h-10,h),0);eq(ctx.faderLevel(h+20,h),0);
  for(let i=0;i<=100;i++)eq(ctx.faderLevel(10+(h-20)*(1-i/100),h),i/100);
}
// Axis locks before a later motion can turn it into the opposite action.
for(const start of [[9,2],[-9,2],[2,9],[2,-9]]){
  let a=ctx.lockedAxis(0,2,2);eq(a,0);a=ctx.lockedAxis(a,...start);
  const horizontal=Math.abs(start[0])>Math.abs(start[1]);eq(a,horizontal?1:-1);
  eq(ctx.lockedAxis(a,horizontal?2:300,horizontal?300:2),a);
}
console.log(n+' assertions gestures/volume OK');

// v0.4.7: test actual fader gesture function with stable viewport coordinates.
const audio=vm.createContext({});vm.runInContext(fs.readFileSync(__dirname+'/../core/Audio.js','utf8'),audio);
const {Tokens}=require('./helpers/design_tokens');
const qml=fs.readFileSync(__dirname+'/../widgets/AudioMixer.qml','utf8');
const drawer=fs.readFileSync(__dirname+'/../core/WidgetDrawer.qml','utf8');
const heightExpr=drawer.match(/readonly property real panelHeight: ([^\n]+)/)[1];
const panelHeight=Function('source','height','return '+heightExpr);
for(const h of [100,200,320,360,720]){
  eq(panelHeight({kind:'audio'},h),Math.max(0,Math.min(350,h-8)));
  eq(panelHeight({kind:'cpu'},h),Math.min(320,h-20));
}
for(const w of [70,320,984])for(const extra of [0,1,70,900])for(const start of [0,extra/2,extra])for(const delta of [-1000,-100,0,100,1000]){
  eq(audio.scrollOffset(start,delta,w+extra,w),Math.max(0,Math.min(extra,start-delta)));
}
for(const style of ['original','console','metal','rubber','studio-pro','aluminium-minimal','precision','soft-b'])for(const h of [24,48,70,100,180,240]){
  const pro=Tokens.audioProStyle(style);
  const kh=Tokens.audioFaderHandleHeight(style,h,true);
  eq(kh,style==='soft-b'?Math.min(20,h*.6):pro?Math.min(44,h*.6):18);
  eq(Tokens.audioFaderHandleWidth(style,kh,true),style==='soft-b'?24:pro?34*kh/56:30);
  for(let i=0;i<=100;i++)eq(ctx.faderLevel(kh/2+(h-kh)*(1-i/100),h,kh),i/100);
}
const fn=qml.match(/^([ \t]*)function updateGesture\(mouse\) \{[\s\S]*?\n\1\}/m)[0];
function gesture(frameless,start=150,contentWidth=600){
  const calls={volume:[],begin:0,move:0};
  const g=vm.createContext({axis:0,origin:{x:100,y:100},startContentX:start,ownsSwipe:false,
    SwipeLogic:ctx,AudioLogic:audio,mapped:m=>({x:m.x,y:m.y}),
    mixer:{frameless,navigation:{beginSwipe(){calls.begin++;return true},moveSwipe(){calls.move++}}},
    scroll:{width:300,contentWidth,contentX:start},fader:{setAt(y){calls.volume.push(y)}}});
  vm.runInContext(fn,g);return {g,calls};
}
{
  const {g,calls}=gesture(true);
  g.updateGesture({x:103,y:102});eq(g.axis,0);eq(g.scroll.contentX,150);eq(calls.volume.length,0);
  g.updateGesture({x:50,y:105});eq(g.axis,1);eq(g.scroll.contentX,200);
  g.updateGesture({x:30,y:290});eq(g.axis,1);eq(g.scroll.contentX,220);eq(calls.volume.length,0);eq(calls.begin,0);
  g.updateGesture({x:-500,y:290});eq(g.scroll.contentX,300);
  g.updateGesture({x:500,y:290});eq(g.scroll.contentX,0);
}
{
  const {g,calls}=gesture(true);
  g.updateGesture({x:102,y:112});eq(g.axis,-1);eq(calls.volume.length,1);
  g.updateGesture({x:290,y:120});eq(g.axis,-1);eq(calls.volume.length,2);eq(g.scroll.contentX,150);eq(calls.begin,0);
}
{
  const {g,calls}=gesture(true,0,300);
  g.updateGesture({x:10,y:100});eq(g.scroll.contentX,0);eq(calls.volume.length,0);
}
{
  const {g,calls}=gesture(false);
  g.updateGesture({x:50,y:105});eq(calls.begin,1);eq(calls.move,1);eq(g.scroll.contentX,150);eq(calls.volume.length,0);
}
for(const code of ['preventStealing: mixer.frameless','interactive: mixer.frameless && contentWidth > width + 1','if (mixer.frameless) scroll.cancelFlick()','origin = mapped(mouse); startContentX = scroll.contentX','if (axis === 0) fader.setAt(mouse.y)','Tokens.audioFaderHandleHeight(handleStyle, height, mixer.frameless)','Tokens.audioFaderHandleWidth(fader.handleStyle, fader.handleHeight, mixer.frameless)'])eq(qml.includes(code),true);
console.log(n+' assertions cumulées : gestes, dimensions, scroll borné et non-régression page (simulation JS/QML statique)');
