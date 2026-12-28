const fs=require('node:fs'),vm=require('node:vm'),path=require('node:path'),assert=require('node:assert/strict');
const base=path.join(__dirname,'..'), ctx=vm.createContext({});
require('./helpers/layout')(ctx);
let count=0;function eq(a,b){assert.deepEqual(JSON.parse(JSON.stringify(a)),JSON.parse(JSON.stringify(b)));count++}
const manifest=JSON.parse(fs.readFileSync(path.join(base,'backend/monitor_catalog.json'),'utf8'));
eq(ctx.catalog.filter(x=>x.monitor).length,94);eq(ctx.catalog.length,132);
for(const spec of manifest){let x=ctx.spec(spec.kind);eq(x.name,spec.name);eq(x.unit,spec.unit);eq(x.defaultStyle,spec.defaultStyle);}
for(const style of ['auto','number','ring','bar','line','area','bars','gauge','table','status'])eq(ctx.monitorOption('monitorStyle',style),style);
eq(ctx.monitorOption('monitorStyle','invalid'),'auto');eq(ctx.monitorOption('monitorInterval',250),1000);eq(ctx.monitorOption('monitorHistory',3600),3600);eq(ctx.monitorOption('monitorColor','#abcdef'),'#abcdef');eq(ctx.monitorOption('monitorColor','red'),'');eq(ctx.monitorOption('monitorWarnColor','#e5a34d'),'#e5a34d');eq(ctx.monitorOption('monitorWarnColor','amber'),'');eq(ctx.monitorOption('monitorCriticalColor','#ef7777'),'#ef7777');eq(ctx.monitorOption('monitorCriticalColor','#123'),'');eq(ctx.monitorOption('monitorBorderWidth',999),8);eq(ctx.monitorOption('monitorRadius',-2),0);eq(ctx.monitorOption('monitorMin',-80),-80);eq(ctx.monitorOption('monitorTransparent',true),true);
for(const spec of ctx.catalog){let cfg=ctx.defaultConfig();cfg.widgets.push({...ctx.findFree(spec.kind,[]),wid:'w',pid:'page-1',kind:spec.kind,monitorSource:'test',monitorStyle:'ring',monitorHistory:900,monitorColor:'#123456',monitorWarnColor:'#ffaa00',monitorCriticalColor:'#ff2244',monitorStats:true,latencyProfile:'ultra',fontSize:42});let v=ctx.validate(cfg);eq(v.widgets[0].monitorSource,'test');eq(v.widgets[0].monitorStyle,'ring');eq(v.widgets[0].monitorHistory,900);eq(v.widgets[0].monitorColor,'#123456');eq(v.widgets[0].monitorWarnColor,'#ffaa00');eq(v.widgets[0].monitorCriticalColor,'#ff2244');eq(v.widgets[0].monitorStats,true);eq(v.widgets[0].latencyProfile,'ultra');eq(v.widgets[0].fontSize,42);eq(ctx.validate(JSON.parse(JSON.stringify(v))),v);}
const old=ctx.defaultConfig();old.widgets.push({...ctx.findFree('cpu',[]),wid:'old',pid:'page-1',kind:'cpu'});eq(ctx.validate(old).widgets[0].monitorStyle,'auto');eq(ctx.validate(old).widgets[0].monitorHistory,60);eq(ctx.validate(old).widgets[0].monitorWarnColor,'');eq(ctx.validate(old).widgets[0].monitorCriticalColor,'');
const zonesCtx=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(base,'core/MonitorZones.js'),'utf8').replace(/^\.pragma library\s*/m,''),zonesCtx);
eq(zonesCtx.colorAt(0.0,'#00aa00','#ffaa00','#ff0000'),'#00aa00');
eq(zonesCtx.colorAt(0.66,'#00aa00','#ffaa00','#ff0000'),'#00aa00');
eq(zonesCtx.colorAt(0.70,'#00aa00','#ffaa00','#ff0000'),'#80aa00');
eq(zonesCtx.colorAt(0.74,'#00aa00','#ffaa00','#ff0000'),'#ffaa00');
eq(zonesCtx.colorAt(0.86,'#00aa00','#ffaa00','#ff0000'),'#ffaa00');
eq(zonesCtx.colorAt(0.90,'#00aa00','#ffaa00','#ff0000'),'#ff5500');
eq(zonesCtx.colorAt(0.94,'#00aa00','#ffaa00','#ff0000'),'#ff0000');
eq(zonesCtx.colorAt(1.0,'#00aa00','#ffaa00','#ff0000'),'#ff0000');
eq(zonesCtx.colorAt(0.5,'#ff112233','#ffaa00','#ff0000'),'#112233');
const stops=zonesCtx.gradientStops('#00aa00','#ffaa00','#ff0000');
eq(stops.length,8);eq(stops[0].offset,0);eq(stops[2].offset,0.7);eq(stops[5].offset,0.9);eq(stops[7].offset,1);
eq(fs.readFileSync(path.join(base,'shell.qml'),'utf8').includes('DeckCanvas {'),true);
for(const k of Object.keys(ctx.monitorDefaults)){let store=fs.readFileSync(path.join(base,'core/DeckCanvas.qml'),'utf8');eq(store.includes(' '+k+'\n'),true);eq(store.includes(k+':widget.'+k),true);}
console.log(`${count} assertions monitoring catalogue, validation et migration.`);
