const fs=require('node:fs'),vm=require('node:vm'),path=require('node:path'),assert=require('node:assert/strict');
const base=path.join(__dirname,'..'), ctx=vm.createContext({});
require('./helpers/layout')(ctx);
let count=0;function eq(a,b){assert.deepEqual(JSON.parse(JSON.stringify(a)),JSON.parse(JSON.stringify(b)));count++}
const manifest=JSON.parse(fs.readFileSync(path.join(base,'backend/monitor_catalog.json'),'utf8'));
eq(ctx.catalog.filter(x=>x.monitor).length,94);eq(ctx.catalog.length,122);
for(const spec of manifest){let x=ctx.spec(spec.kind);eq(x.name,spec.name);eq(x.unit,spec.unit);eq(x.defaultStyle,spec.defaultStyle);}
for(const style of ['auto','number','ring','bar','line','area','bars','gauge','table','status'])eq(ctx.monitorOption('monitorStyle',style),style);
eq(ctx.monitorOption('monitorStyle','invalid'),'auto');eq(ctx.monitorOption('monitorInterval',250),1000);eq(ctx.monitorOption('monitorHistory',3600),3600);eq(ctx.monitorOption('monitorColor','#abcdef'),'#abcdef');eq(ctx.monitorOption('monitorColor','red'),'');eq(ctx.monitorOption('monitorBorderWidth',999),8);eq(ctx.monitorOption('monitorRadius',-2),0);eq(ctx.monitorOption('monitorMin',-80),-80);eq(ctx.monitorOption('monitorTransparent',true),true);
for(const spec of ctx.catalog){let cfg=ctx.defaultConfig();cfg.widgets.push({...ctx.findFree(spec.kind,[]),wid:'w',pid:'page-1',kind:spec.kind,monitorSource:'test',monitorStyle:'ring',monitorHistory:900,monitorColor:'#123456',monitorStats:true,latencyProfile:'ultra',fontSize:42});let v=ctx.validate(cfg);eq(v.widgets[0].monitorSource,'test');eq(v.widgets[0].monitorStyle,'ring');eq(v.widgets[0].monitorHistory,900);eq(v.widgets[0].monitorColor,'#123456');eq(v.widgets[0].monitorStats,true);eq(v.widgets[0].latencyProfile,'ultra');eq(v.widgets[0].fontSize,42);eq(ctx.validate(JSON.parse(JSON.stringify(v))),v);}
const old=ctx.defaultConfig();old.widgets.push({...ctx.findFree('cpu',[]),wid:'old',pid:'page-1',kind:'cpu'});eq(ctx.validate(old).widgets[0].monitorStyle,'auto');eq(ctx.validate(old).widgets[0].monitorHistory,60);
for(const k of Object.keys(ctx.monitorDefaults)){let store=fs.readFileSync(path.join(base,'shell.qml'),'utf8');eq(store.includes(' '+k+'\n'),true);eq(store.includes(k+':widget.'+k),true);}
console.log(`${count} assertions monitoring catalogue, validation et migration.`);
