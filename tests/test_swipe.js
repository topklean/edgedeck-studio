const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const ctx=vm.createContext({});vm.runInContext(fs.readFileSync(__dirname+'/../core/Swipe.js','utf8'),ctx);
let n=0;function eq(a,b){assert.equal(a,b);n++}
for(let count=1;count<=32;count++)for(let index=0;index<count;index++)for(const width of [320,1280,2560])for(const fraction of [-2,-1,-.251,-.25,-.249,0,.249,.25,.251,1,2]){
  const p=ctx.position(index,fraction*width,width,count);
  assert.ok(p>=0&&p<count&&Math.abs(p-index)<=1);n++;
  const expected=fraction<=-.25?Math.min(count-1,index+1):fraction>=.25?Math.max(0,index-1):index;
  eq(ctx.destination(index,p,count),expected);
}
eq(ctx.axis(5,0),0);eq(ctx.axis(8,3),1);eq(ctx.axis(3,8),-1);eq(ctx.axis(-8,3),1);

// Velocity calculation
eq(ctx.velocity([]),0);
eq(ctx.velocity([{x:100,t:0},{x:200,t:100}], 300), 0); // stopped > 110ms before release
assert.ok(ctx.velocity([{x:500,t:0},{x:400,t:80}], 80) <= -1200); n++;
assert.ok(ctx.velocity([{x:100,t:0},{x:200,t:80}], 80) >= 1200); n++;

// Flick on ultra-wide 2560px: 100px (< 4%) with fast velocity triggers next/prev page
const pLeft = ctx.position(0, -100, 2560, 4, false);
eq(ctx.destination(0, pLeft, 4, 25, false, -900, 2560), 1);
const pRight = ctx.position(2, 100, 2560, 4, false);
eq(ctx.destination(2, pRight, 4, 25, false, 900, 2560), 1);

// Micro-tap (< 36px) even fast must NOT switch page
const pTiny = ctx.position(1, -20, 2560, 4, false);
eq(ctx.destination(1, pTiny, 4, 25, false, -900, 2560), 1);

// Ultra-wide slow drag cap: 300px on 2560px (11.7%) switches page without needing 640px
const pSlowCap = ctx.position(0, -300, 2560, 4, false);
eq(ctx.destination(0, pSlowCap, 4, 25, false, 0, 2560), 1);

// Fast flick shortens remaining settle duration
const dSlow = ctx.duration(0.8, 100, 0, 2560);
const dFast = ctx.duration(0.8, 100, -3000, 2560);
assert.ok(dFast < dSlow && dFast >= 95); n++;

console.log(n+' assertions swipe OK');
