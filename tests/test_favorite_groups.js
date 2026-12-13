const fs=require('fs'), vm=require('vm'), assert=require('assert');
const ctx=vm.createContext({}); vm.runInContext(fs.readFileSync('modules/twitch/FavoriteView.js','utf8'),ctx);
const L=require('./helpers/layout')();
const groups=[{id:'ungrouped',name:'Non classés'},{id:'games',name:'Gaming'}];
const rows=[{login:'bob',groupId:'games'},{login:'alice',groupId:'games'},{login:'charlie',groupId:'ungrouped'}];
const profiles={bob:{live:false},alice:{live:true,viewers:10},charlie:{live:true}};
const prefs=JSON.parse(L.favoritePreferences('{}'));
const render=(p,e=false,n=1,valid=true)=>JSON.parse(JSON.stringify(ctx.entries(groups,rows,profiles,valid,{...prefs,...p},e,n)));
const cells=a=>a.flatMap(r=>r.cells);
assert.deepEqual(cells(render({})),['charlie','alice','bob']);
assert.deepEqual(cells(render({},true)),['charlie','bob','alice']);
assert.deepEqual(cells(render({search:'gaming'})),['alice','bob']);
assert.deepEqual(cells(render({filter:'offline'})),['bob']);
assert.deepEqual(cells(render({filter:'offline'},false,1,false)),[]);
assert.deepEqual(cells(render({collapsed:['games']})),['charlie']);
assert.equal(render({},true,2).find(r=>r.group==='games'&&!r.header).cells.length,2);
assert.equal(rows[0].login,'bob');
const d=L.defaultConfig(),pid=d.pages[0].pid;
d.widgets=[{...L.findFree('twitch_favorites',[]),wid:'a',pid,kind:'twitch_favorites',favoritePrefs:JSON.stringify({mode:'grid',sort:'name',collapsed:['games'],fontSize:26})},{...L.findFree('twitch_favorites',[{...L.findFree('twitch_favorites',[]),wid:'a'}]),wid:'b',pid,kind:'twitch_favorites'}];
const restored=L.validate(d).widgets; assert.equal(JSON.parse(restored[0].favoritePrefs).mode,'grid'); assert.equal(JSON.parse(restored[1].favoritePrefs).mode,'list');
console.log('Groupes: vue, tri, filtre, grille, ordre manuel et preferences indépendantes PASS');

assert.equal(JSON.parse(restored[0].favoritePrefs).fontSize,26);
assert.equal(JSON.parse(restored[1].favoritePrefs).fontSize,14);
for(const [input,expected] of [[-1,12],[99,32],[17.6,18],['25',14],[null,14]])
    assert.equal(JSON.parse(L.favoritePreferences(JSON.stringify({fontSize:input}))).fontSize,expected);
assert.equal(JSON.parse(L.favoritePreferences('bad json')).fontSize,14);
console.log('Taille de texte: bornes, migration additive, instances indépendantes PASS');
