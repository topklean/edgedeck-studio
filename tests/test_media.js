const fs=require('node:fs'),vm=require('node:vm'),path=require('node:path'),assert=require('node:assert/strict');
const base=path.join(__dirname,'..');
function load(n){let c=vm.createContext({});vm.runInContext(fs.readFileSync(path.join(base,'core',n),'utf8'),c);return c}
const M=load('Media.js'),L=require('./helpers/layout')(),S=load('Swipe.js');let n=0;
function eq(a,b){assert.deepEqual(JSON.parse(JSON.stringify(a)),JSON.parse(JSON.stringify(b)));n++}
const a={key:'a',playing:true,paused:false},b={key:'b',playing:true,paused:false},c={key:'c',playing:false,paused:true},d={key:'d',playing:false,paused:false};
eq(M.selectPlayer([], 'a','b'),'');eq(M.selectPlayer([c,a],'c',''),'a');eq(M.selectPlayer([a,b],'b',''),'b');eq(M.selectPlayer([a,c],'a','c'),'c');eq(M.selectPlayer([a,c],'c','missing'),'a');eq(M.selectPlayer([d,c],'d',''),'c');eq(M.selectPlayer([d],'',''),'d');eq(M.selectPlayer([c,{...b,playing:false,paused:true}],'b',''),'b');eq(M.selectPlayer([null,c],'',''),'c');
for(const action of ['toggle','next','previous','bad'])for(const ctrl of [true,false])for(const capable of [true,false]){let calls=[];let p={canControl:ctrl,canTogglePlaying:capable,canGoNext:capable,canGoPrevious:capable,togglePlaying(){calls.push('toggle')},next(){calls.push('next')},previous(){calls.push('previous')}};let should=ctrl&&capable&&action!=='bad';eq(M.perform(p,action),should);eq(calls,should?[action]:[])}
eq(M.perform(null,'toggle'),false);for(let u of ['https://example.test/a.jpg','http://example.test/a.png','file:///tmp/cover.png'])eq(M.artUrl(u),u);for(let u of ['',null,'javascript:alert(1)','qrc:/test','/tmp/file'])eq(M.artUrl(u),'');
let cfg=L.defaultConfig(),kinds=['media_previous','media_play','media_next','media_controls','media_info'];for(let k of kinds){let r=L.findFree(k,cfg.widgets);eq(!!r,true);cfg.widgets.push({...r,wid:k,pid:'page-1',kind:k})}let v=L.validate(cfg);eq(v.widgets.map(w=>w.kind),kinds);eq(L.validate(JSON.parse(JSON.stringify(v))),v);eq(L.catalog.filter(x=>x.media).length,5);
for(let [x,y,a] of [[0,0,0],[5,0,0],[6,0,1],[-6,0,1],[0,6,-1],[5,10,-1],[10,5,1]])eq(S.lockedAxis(0,x,y),a);
for(let file of ['shell.qml','widgets/WidgetHost.qml','studio/StudioCanvasCatalog.qml']){let s=fs.readFileSync(path.join(base,file),'utf8');eq(s.includes(file==='shell.qml'?'MediaService {':file==='widgets/WidgetHost.qml'?'MediaWidget {':'id:mediaPreview'),true)}
console.log(n+' assertions MPRIS, sélection, droits de contrôle, artwork, catalogue et gestes.');

// Two consumers may still display different frames of the shared selection.
const service = fs.readFileSync(path.join(base,'core/MediaService.qml'),'utf8');
const commands=[];
const media=vm.createContext({Logic:M,player:null});
vm.runInContext(service.match(/function act\(.*?\) \{[\s\S]*?\n    \}/)[0],media);
eq(media.act('next','a'),false);
media.player={dbusName:'b',canControl:true,canGoNext:true,next(){ commands.push('b') }};
eq(media.act('next','a'),false);
eq(media.act('next','b'),true);
media.player.canGoNext=false;
eq(media.act('next','b'),false);
eq(commands,['b']);
