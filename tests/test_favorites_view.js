// Exercise the real page functions and geometry bindings with a simulated QML
// context. Static wiring checks are not a substitute for a Qt runtime test.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const source = fs.readFileSync(path.join(__dirname, '../pages/FavoritesPage.qml'), 'utf8');
const assembled = require('./helpers/module_sources').twitchSources();
let checks = 0;
function eq(a, b) { assert.deepEqual(a, b); checks++; }
function ok(v, msg) { assert.ok(v, msg); checks++; }
function has(fragment) { ok(assembled.includes(fragment), fragment); }
const controllerSource = require('./helpers/module_sources').read('modules/twitch/TwitchFavoritesController.qml');
const stateSource = require('./helpers/module_sources').read('modules/twitch/TwitchFavoritesState.qml');
function extract(name) {
    const text = ['profileOffline','updateFavoriteOrder','profileLive','canUpdate','profilesReady'].includes(name) ? stateSource : ['resumeFavorite','rememberPlayback','cancelResume'].includes(name) ? controllerSource : source;
    const match = text.match(new RegExp('^    function '+name+'\\([^\\n]*?\\) \\{(?:[^\\n]*?\\}\\s*$|[\\s\\S]*?^    \\})','m'));
    ok(match, name); return match[0];
}
const channels = ['bob', 'carol', 'alice', 'dave', 'eve', 'constructor', 'frank'];
const c = vm.createContext({channels, profiles: {alice:{live:true}, bob:{live:false},
    carol:{live:null}, dave:{live:true}, eve:{live:false}, frank:{live:'false'}},
    profileStatusValid:true, orderedChannels: [], selected:'bob'});
vm.runInContext(['profileOffline','updateFavoriteOrder'].map(extract).join('\n'), c);
c.updateFavoriteOrder();
eq(Array.from(c.orderedChannels), ['alice','dave','carol','constructor','frank','bob','eve']);
eq(c.selected,'bob'); eq(c.channels, channels); eq(c.channels.join(','), 'bob,carol,alice,dave,eve,constructor,frank');
const same = c.orderedChannels;
c.profiles = {...c.profiles}; c.updateFavoriteOrder(); eq(c.orderedChannels === same, true);
c.profiles.bob = {live:true}; c.updateFavoriteOrder();
eq(Array.from(c.orderedChannels), ['bob','alice','dave','carol','constructor','frank','eve']);
c.profileStatusValid = false; c.updateFavoriteOrder(); eq(Array.from(c.orderedChannels), channels);
c.profileStatusValid = true; c.channels = ['eve','alice']; c.updateFavoriteOrder(); eq(Array.from(c.orderedChannels), ['alice','eve']);
c.channels = []; c.updateFavoriteOrder(); eq(Array.from(c.orderedChannels), []);
c.channels = ['eve','bob']; c.profiles.bob = {live:false}; c.updateFavoriteOrder(); eq(Array.from(c.orderedChannels), ['eve','bob']);
// Evaluate the actual split bindings for both visibility states and many sizes.
const layout = vm.createContext({width:1280, splitRatio:0.68, chatVisible:true});
for (const name of ['dividerWidth','splitSpace','minVideoWidth','minChatWidth','maxVideoWidth','splitVideoWidth','videoPaneWidth','chatPaneWidth']) {
    const match = source.match(new RegExp('readonly property real '+name+': ([\\s\\S]*?)(?=\\n    (?:readonly property|function|property))'));
    ok(match, name);
    Object.defineProperty(layout, name, {get:()=>vm.runInContext(match[1],layout)});
}
vm.runInContext(extract('resizeSplit'),layout);
for (const width of [0,20,100,240,600,1280,2560]) for (const ratio of [0,0.2,0.68,0.95,1]) {
    Object.assign(layout,{width,splitRatio:ratio,chatVisible:true});
    const w=layout.videoPaneWidth, chat=layout.chatPaneWidth;
    ok(w>=0 && chat>=0); ok(Math.abs(w+chat+layout.dividerWidth-width)<1e-8);
    layout.chatVisible=false; eq(layout.videoPaneWidth,width); eq(layout.chatPaneWidth,chat);
    layout.resizeSplit(width/2); eq(layout.splitRatio,ratio);
    layout.chatVisible=true; eq(layout.videoPaneWidth,w); eq(layout.chatPaneWidth,chat);
}
// A custom split survives repeated toggles, including zoomed geometry changes.
Object.assign(layout,{width:1280,splitRatio:0.68,chatVisible:true});
eq(layout.minChatWidth, 180);
layout.resizeSplit(620); eq(layout.videoPaneWidth,620);
const ratio = layout.splitRatio;
const pan = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname,'../core/VideoPan.js'),'utf8'),pan);
for (const factor of [0,1,1.5,4]) for (const [sw,sh] of [[1920,1080],[720,1280],[2560,720]]) {
    const before = pan.geometry(layout.videoPaneWidth,360,sw,sh,true,factor);
    layout.chatVisible=false;
    const full = pan.geometry(layout.videoPaneWidth,360,sw,sh,true,factor);
    const x = pan.clamp(before.xLimit,full.xLimit), y = pan.clamp(-before.yLimit,full.yLimit);
    ok(Math.abs(x)<=full.xLimit && Math.abs(y)<=full.yLimit);
    if (full.width >= layout.videoPaneWidth) {
        ok((layout.videoPaneWidth-full.width)/2+x<=1e-8);
        ok((layout.videoPaneWidth+full.width)/2+x>=layout.videoPaneWidth-1e-8);
    }
    if (full.height >= 360) {
        ok((360-full.height)/2+y<=1e-8); ok((360+full.height)/2+y>=360-1e-8);
    }
    layout.chatVisible=true; eq(layout.splitRatio,ratio); eq(layout.videoPaneWidth,620);
    eq(pan.geometry(layout.videoPaneWidth,360,sw,sh,true,factor),before);
}
const actions = [];
const ui = vm.createContext({chatVisible:true, toolbarDetailsOpen:true, favoritesOpen:true, login:{focus:true},
    qualityBox:{popup:{close:()=>actions.push('popup')}}, playerPane:{pinchSession:true},
    videoPan:{finishGesture:canceled=>actions.push(canceled)}, splitRatio:0.68, pinchFactor:2,
    selected:'bob', wantPlayback:true});
vm.runInContext(extract('closeToolbarDetails') + '\n' + extract('setChatVisible'),ui);
ui.setChatVisible(false); eq(ui.chatVisible,false); eq(ui.favoritesOpen,false); eq(ui.login.focus,false); eq(ui.toolbarDetailsOpen,false);
eq(ui.playerPane.pinchSession,false); eq(actions,['popup',true]);
ui.setChatVisible(false); eq(actions,['popup',true]);
ui.setChatVisible(true); eq(ui.chatVisible,true); eq(actions,['popup',true,'popup',true]);
eq(ui.splitRatio,0.68); eq(ui.pinchFactor,2); eq(ui.selected,'bob'); eq(ui.wantPlayback,true);
for(const fragment of ['model: page.orderedChannels','const index = page.orderedChannels.indexOf(page.selected)',
    'function onProfilesChanged() { Qt.callLater(controller.updateFavoriteOrder) }',
    'function onProfileStatusValidChanged() { Qt.callLater(controller.updateFavoriteOrder) }',
    'function onChannelsChanged() { Qt.callLater(controller.updateFavoriteOrder) }',
    'page.updateState("select", modelData)', 'property bool chatVisible: true',
    'text: page.chatVisible ? toolbar.tr("twitch.toolbar.hideChat", null, "Masquer le chat") : toolbar.tr("twitch.toolbar.showChat", null, "Afficher le chat")',
    'onClicked: page.setChatVisible(!page.chatVisible)',
    'width: page.videoPaneWidth','width: page.chatPaneWidth',
    'visible: page.chatVisible; enabled: page.chatVisible',
    'visible: !page.chatVisible', 'id: hiddenChatNavigation',
    'SwipeSurface { id: navigationSurface; navigation: page.navigation }',
    'readonly property string desiredChat: (visited || activePage || wantPlayback) && !ownChannel && !accountChanging ? selected : ""',
    'model: page.ownChannel ? page.ownChatModel : messages',
    'onVisibleChanged: if (visible && chatGestures) chatGestures.scheduleTail()',
    'page.videoPaneWidth']) has(fragment);
for(const removed of ['immersive','setImmersion','immersionButton','immersionControl','chatHeader']) ok(!assembled.includes(removed), 'removed: ' + removed);
console.log(`${checks} checks favorite ordering, chat visibility, split geometry and static QML wiring (no runtime)`);

// Selection at startup is based on live status, not display order or an unverified login.
function startup(last,overrides={}) {
    const calls=[];
    const page=vm.createContext(Object.assign({
        playbackPrefs:{value:(key,fallback)=>last || fallback},widgetId:'test1',
        profileStatusValid:true,selected:'charlie',
        stateWorker:{running:false},channels:['bob','alice','charlie'],
        sharedState:{loaded:true,receivedProfiles:true,lastProfileKey:'bob,alice,charlie',profileWorker:{running:false}},
        playbackChannel:'',
        wantPlayback:false,startupPending:true,activePage:true,inOverview:false,
        profiles:{bob:{live:true},alice:{live:true},charlie:{live:false}},
        playRequested(resume){eq(resume,true);calls.push(page.playbackChannel)}
    },overrides));
    const state=vm.createContext({...page.sharedState,channels:page.channels,stateWorker:page.stateWorker,
        profileStatusValid:page.profileStatusValid,channelsRevision:1,profileRequestRevision:1});
    vm.runInContext(extract('canUpdate')+'\n'+extract('profilesReady'),state);
    page.sharedState=state;
    page.canUpdate=state.canUpdate();
    vm.runInContext(extract('resumeFavorite')+'\n'+extract('profileLive')+'\n'+extract('cancelResume'),page);
    page.resumeFavorite();
    page.resumeFavorite();
    return calls;
}
eq(startup('alice'),['alice']);
eq(startup('charlie'),['bob']);
eq(startup('removed'),['bob']);
eq(startup('',{selected:'alice'}),['alice']);
eq(startup('alice',{profiles:{bob:{live:false},alice:{}}}),[]);
for(const deny of [{activePage:false},{startupPending:false},{profileStatusValid:false},
        {wantPlayback:true},{inOverview:true},{stateWorker:{running:true}},{stateWorker:null},
        {sharedState:{loaded:false}},{sharedState:{loaded:true,profileWorker:{running:true}}},{sharedState:{loaded:true,profileWorker:{running:false},receivedProfiles:false}},{sharedState:{loaded:true,profileWorker:{running:false},receivedProfiles:true,lastProfileKey:'outdated'}}])
    eq(startup('alice',deny),[]);
assert.match(source,/onFrameConfirmed: favorites[.]rememberPlayback[(][)]/);
assert.match(require('./helpers/module_sources').read('modules/twitch/TwitchPlaybackController.qml'), /function firstFrame[(][)][^}]*frameConfirmed[(][)]/);
assert.match(extract('rememberPlayback'),/playbackPrefs\.setValue\(widgetId, playbackChannel\)/);
assert.match(extract('startPlayback'),/favorites[.]cancelResume[(][)]/);
assert.match(extract('cancelResume'),/startupPending = false/);
assert.match(assembled,/closePolicy: Popup.CloseOnEscape\s*\n/);
assert.match(assembled,/id: quickFavorites/);
assert.match(assembled,/model: drawer\.page\.orderedChannels/);
console.log('Twitch startup selection, manual priority and drawer wiring PASS');
const shell=require('./helpers/module_sources').read('shell.qml');
const deckCanvas=require('./helpers/module_sources').read('core/DeckCanvas.qml');
assert.match(shell,/DeckCanvas\s*\{/);
const handler=deckCanvas.match(/function ownsFavoriteEdge\(point\) \{[\s\S]*?\n +\}/)[0];
const area={available:true,width:400,height:360,edgeHeight:36,opened:false,
    mapFromItem:(_,x,y)=>({x:(x-1000)/2,y:y/2})};
const host=vm.createContext({widgetHost:{twitchView:{favoriteDrawer:area}},canvas:{},visible:true,enabled:true});
vm.runInContext(handler,host);
eq(host.ownsFavoriteEdge({x:1000,y:0}),true);
eq(host.ownsFavoriteEdge({x:1799,y:71}),true);
eq(host.ownsFavoriteEdge({x:1800,y:0}),false);
eq(host.ownsFavoriteEdge({x:999,y:10}),false);
eq(host.ownsFavoriteEdge({x:1400,y:72}),false);
area.opened=true;
eq(host.ownsFavoriteEdge({x:1400,y:72}),true);
area.available=false;
eq(host.ownsFavoriteEdge({x:1400,y:10}),false);
assert.match(deckCanvas,/if \(item && item.ownsFavoriteEdge\(point\)\) return false/);
assert.match(assembled,/anchors.fill: chatPane/);
assert.doesNotMatch(assembled,/id: grip\b/);
console.log('Chat edge, scaled placement and global drawer exclusion PASS');
