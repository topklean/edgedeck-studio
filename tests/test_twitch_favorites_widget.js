const fs = require('fs'), assert = require('assert');
const read = p => fs.readFileSync(p, 'utf8');
const widget = read('widgets/TwitchFavoritesWidget.qml');
assert.ok(!/\b(?:Process|Timer|MediaPlayer)\s*\{/.test(widget));
assert.ok(widget.includes('!preview && activePage'));
assert.ok(widget.includes('View.entries(root.favorites.groups'));
assert.ok(widget.includes('root.favorites.profileLive(channel)') || widget.includes('favorites.profileLive(channel)'));
assert.ok(widget.includes('navigation.playFavorite(channel, acctId)'));
assert.ok(read('core/LayoutCatalog.js').includes("kind:'twitch_favorites'"));
assert.ok(read('widgets/WidgetHost.qml').includes('host.kind==="twitch_favorites"?favoriteListComp'));
assert.ok(read('studio/StudioCanvasCatalog.qml').includes('label:block.label; preview:true'));
assert.ok(read('shell.qml').includes('DeckCanvas {'));
assert.ok(read('core/DeckCanvas.qml').includes('view.requestLive(channel)'));
for (const path of ['shell.qml','core/DeckCanvas.qml','widgets/TwitchFavoritesWidget.qml',
    ...['TwitchSettings','TwitchToolbar','TwitchFavorites','TwitchFavoriteDrawer'].map(n=>'modules/twitch/'+n+'.qml')])
    assert.doesNotMatch(read(path), /\b(?:stateWorker|profileWorker|stateProc)\b/,path);
assert.ok(read('core/DeckCanvas.qml').includes('canvasRoot.deckStore.choosePage(item.pid)'));
assert.ok(read('core/Layout.js').includes('"favorites","twitch_favorites"'));
console.log('Twitch favorites widget: static wiring PASS');
// Exercise the actual shell routing functions with a single existing player.
const vm = require('vm');
function fn(src,name) {
  const start = src.indexOf('function '+name+'('), open=src.indexOf('{',start);
  assert.ok(start>=0); let depth=1,i=open+1;
  for (;depth && i<src.length;i++) {if(src[i]==='{')depth++; if(src[i]==='}')depth--;}
  assert.equal(depth,0); return src.slice(start,i);
}
const shell=read('core/DeckCanvas.qml'), calls=[];
const view=vm.createContext({canUpdateFavorites:true,channels:['alice','bob'],
    profileLive:c=>c==='alice'||c==='unknown',updateState:(...args)=>{calls.push(args);return true}});
vm.runInContext(fn(read('pages/FavoritesPage.qml'),'requestLive'),view);
const context=vm.createContext({widgetHost:{twitchView:view},inOverview:false,drawer:{shown:false},canvasRoot:{deckStore:{choosePage:p=>calls.push(['page',p])},service:{}}});
vm.runInContext(fn(shell,'requestFavoritePlayback')+'\n'+fn(shell,'playFavorite'),context);
const item={pid:'player',requestFavoritePlayback:context.requestFavoritePlayback};
context.widgetRepeater={count:2,itemAt:i=>i===0?null:item};
assert.equal(context.playFavorite('bob'),false); assert.deepEqual(calls,[]);
context.inOverview=true; assert.equal(context.playFavorite('alice'),false); context.inOverview=false;
context.drawer.shown=true; assert.equal(context.playFavorite('alice'),false); context.drawer.shown=false;
assert.equal(context.playFavorite('unknown'),false);
view.canUpdateFavorites=false; assert.equal(context.playFavorite('alice'),false); view.canUpdateFavorites=true;
assert.equal(context.playFavorite('alice'),true); assert.deepEqual(calls,[['select','alice'],['page','player']]);
calls.length=0;
view.updateState=()=>false;
assert.equal(context.playFavorite('alice'),false);
assert.deepEqual(calls,[]);
context.widgetHost.twitchView=null; assert.equal(context.playFavorite('alice'),false);
// A deactivated list no longer owns an in-flight transaction.
const clients=new Set();
const list=vm.createContext({root:{},initialized:true,registeredService:null,registeredCollector:false,collect:false,activePage:false,preview:false,
    favorites:{setActive(client,active){assert.equal(active,true); clients.add(client)},
        detach(client){assert.ok(clients.delete(client))}}});
vm.runInContext(fn(widget,'syncActive'),list);
for (const active of [false,true,true,false,false,true,false]) {
    list.activePage=list.collect=active;
    list.syncActive();
    assert.equal(clients.size, Number(active));
}
list.activePage=list.collect=true;
list.syncActive();
const oldService=list.favorites;
list.favorites=null;
list.syncActive();
assert.equal(clients.size,0);
list.favorites=oldService;
list.syncActive();
assert.equal(clients.size,1);
let starts=0;
let releases=0;
list.favorites={setActive(){starts++},detach(){releases++}};
list.syncActive();
assert.equal(clients.size,0);
assert.equal(starts,1);
list.collect=false;
list.syncActive();
assert.equal(releases,1); // management mode releases the active subscription
list.preview=true;
list.syncActive();
assert.equal(releases,2); // manager can no longer own a pending mutation
assert.equal(starts,1);
const L=require('./helpers/layout')();
const config=L.defaultConfig(), pid=config.pages[0].pid;
config.widgets=[{...L.findFree('twitch_favorites',[]),wid:'list',pid,kind:'twitch_favorites'}];
assert.equal(L.validate(config).widgets[0].kind,'twitch_favorites');
assert.equal(L.overlayEligible('twitch_favorites'),false);
console.log('Twitch favorites widget: routing and persistence PASS');

// The dedicated settings panel uses the actual dashboard theme and screen overlay,
// never the small widget dimensions or the default Qt control surfaces.
assert.match(widget, /component FavoriteButton: Twitch\.DeckButton/);
assert.match(widget, /component FavoriteField: Basic\.TextField/);
assert.match(widget, /component FavoriteCombo: Basic\.ComboBox/);
assert.match(widget, /readonly property int controlHeight: 56/);
assert.match(widget, /readonly property int settingsFont: 18/);
assert.match(widget, /popupHost: Overlay\.overlay \|\| root/);
assert.match(widget, /width: root\.popupWidth\(root\.editing \? 960 : 720\)/);
assert.match(widget, /background: FavoritePopupFace/);
assert.match(widget, /color: root\.theme\.panel/);
assert.match(widget, /color: root\.theme\.surface/);
assert.match(widget, /id: closeButton[\s\S]*onClicked: settings\.close\(\)/);
console.log('Twitch favorites widget: theme and popup contracts PASS (static)');

// The Studio manager reuses the service without registering a collector or playing a stream.
assert.match(widget, /collect: !preview && activePage && !managementMode/);
assert.match(widget, /if \(preview \|\| managementMode \|\| !activePage/);
assert.match(widget, /nameFont: prefs.fontSize/);
assert.match(widget, /height: modelData.header \? root.headerHeight : root.rowHeight/);
const manager = read('studio/StudioWindow.qml');
assert.match(manager, /managementMode: true/);
assert.match(manager, /onOpened: if \(favoriteManager\.managedFavorites\) favoriteManager\.managedFavorites\.ensureLoaded\(\)/);
assert.match(read('studio/AccountSettings.qml'), /panel\.manageFavoritesRequested\(accountCard\.modelData\.user_id\)/);
assert.doesNotMatch(read('studio/StudioPages.qml'), /openFavoriteManager/);
const inspector = read('studio/StudioFavoriteProperties.qml');
assert.doesNotMatch(inspector, /openFavoriteManager/);
assert.match(inspector, /win.store.setOption\(wid, "favoritePrefs", Options.favoritePreferences/);
assert.match(read('studio/StudioWidgetProperties.qml'), /StudioTwitchAccountProperties \{/);
assert.match(read('studio/StudioWidgetProperties.qml'), /StudioFavoriteProperties \{/);
// Exercise the real activation handler even when currentIndex has not changed yet.
const activation = inspector.match(/onActivated:\s*(index\s*=>\s*\{[^}]*\})/);
assert.ok(activation);
const changes = [];
const activationContext = vm.createContext({currentIndex:0, preference:'sort',
  values:['manual','name','audience','live'], panel:{setPreference:(...args)=>changes.push(args)}});
for (const index of [2,-1,4]) vm.runInContext(`(${activation[1]})(${index})`, activationContext);
assert.deepEqual(changes,[['sort','audience']]);
console.log('Studio favorites: preferences, explicit shared management and no playback (static/simulated) PASS');
