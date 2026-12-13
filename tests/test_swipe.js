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
console.log(n+' assertions swipe OK');
