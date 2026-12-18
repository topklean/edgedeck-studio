// Exercise the real shared state and controller functions, with deterministic workers.
const assert = require('node:assert/strict');
const vm = require('node:vm');
const {read} = require('./helpers/module_sources');
function load(file, context) {
    const functions = read('modules/twitch/'+file+'.qml').match(/^    function \w+\([^\n]*?\) \{(?:[^\n]*?\}\s*$|[\s\S]*?^    \})/gm);
    vm.runInContext(functions.join('\n'), context);
}
const clients=[];
const worker=()=>({running:false,command:[]});
const shared=vm.createContext({activeClients:[],activePage:true,loaded:false,receivedState:false,requester:null,
    channels:[],selected:'',orderedChannels:[],profiles:{},profileStatusValid:false,receivedProfiles:false,
    channelsRevision:0,profileRequestRevision:-1,lastProfileKey:'',lastProfileAttempt:0,script:'favorites.py',profileScript:'profiles.py',stateWorker:worker(),profileWorker:worker(),
    Qt:{callLater(){}},console:{log(){},warn(){}},
    operationStarted(action){if(action!=='load') clients.forEach(c=>c.cancelResume());},
    operationApplied(client,action,channel){clients.forEach(c=>c.applyOperation(client,action,channel));},
    stateSettled(){clients.forEach(c=>{c.removalOptOut='';if(!shared.loaded)c.cancelResume();c.resumeFavorite();});},
    profilesSettled(valid){clients.forEach(c=>{if(!valid)c.cancelResume();c.resumeFavorite();});}
});
shared.controller=shared;
load('TwitchFavoritesState',shared);
function client(id,last) {
    const events=[], writes=[];
    const c=vm.createContext({sharedState:shared,boundService:null,activePage:true,inOverview:false,wantPlayback:false,initialized:false,
        widgetId:id,playbackChannel:'',startupPending:false,removalOptOut:'',Qt:{callLater(){}},
        playbackPrefs:{value:()=>last,setValue:(...args)=>writes.push(args),sync(){}},
        playRequested(auto){events.push([auto,c.playbackChannel]); c.wantPlayback=true;},
        stateApplied(){events.push('applied');},removalOptOutConfirmed(){events.push('confirmed');}});
    c.controller=c;
    Object.defineProperty(c,'canUpdate',{get:()=>shared.canUpdate()});
    for(const key of ['stateWorker','channels','selected','profileStatusValid','profiles','orderedChannels'])
        Object.defineProperty(c,key,{get:()=>shared[key]});
    load('TwitchFavoritesController',c); c.events=events;c.writes=writes;clients.push(c);c.initialize();return c;
}
function state(channels,selected){shared.acceptState(JSON.stringify({ok:true,channels,selected}));shared.stateWorker.running=false;shared.stateExited(0);}
function profile(data,code=0){shared.acceptProfiles(JSON.stringify(data));shared.profileWorker.running=false;shared.profilesExited(code);}
const a=client('a','a'), b=client('b','b');
assert.deepEqual([...shared.stateWorker.command],['python3','-u','favorites.py','load']);
assert.equal(shared.activeClients.length,2);
state(['a','b'],'a');
shared.refreshProfiles();const first=shared.profileWorker.command;shared.refreshProfiles(true);assert.equal(shared.profileWorker.command,first);
profile({ok:true,profiles:{a:{live:true},b:{live:true}}});
assert.deepEqual(a.events,[[true,'a']]);assert.deepEqual(b.events,[[true,'b']]);
assert.equal(a.channels,b.channels);assert.equal(a.profiles,b.profiles);
// Selecting from one widget changes only its playback intent, not the other's.
a.updateState('select','b');b.updateState('select','a'); // shared busy prevents competing request
assert.deepEqual([...shared.stateWorker.command],['python3','-u','favorites.py','select','b']);
state(['a','b'],'b');assert.equal(a.playbackChannel,'b');assert.deepEqual(b.events,[[true,'b']]);
b.updateState('select','a');state(['a','b'],'a');assert.equal(a.playbackChannel,'b');assert.equal(b.playbackChannel,'a');
a.rememberPlayback();assert.deepEqual(a.writes,[['a','b']]);
// Removing a playing favorite, even the last one, must leave both readers alone.
const aCount=a.events.length,bCount=b.events.length;
a.removeFavorite('b',true);state(['a'],'a');assert.equal(a.playbackChannel,'b');assert.equal(a.wantPlayback,true);assert.equal(b.events.length,bCount);assert.deepEqual(a.events.slice(aCount),['confirmed','applied']);
b.removeFavorite('a',false);state([],'');assert.equal(a.selected,'');assert.equal(b.channels.length,0);assert.equal(b.playbackChannel,'a');assert.equal(b.wantPlayback,true);
// Add and stale profile response, API failure, destroyed requester.
a.updateState('add','c');state(['c'],'c');assert.equal(a.playbackChannel,'c');assert.equal(b.playbackChannel,'a');
shared.refreshProfiles();a.updateState('add','d');state(['c','d'],'d');profile({ok:true,profiles:{c:{live:true}}});assert.equal(shared.profileStatusValid,false);
shared.refreshProfiles();profile({ok:false,message:'offline'},1);assert.equal(shared.profileStatusValid,false);assert.deepEqual([...b.channels],['c','d']);
b.updateState('remove','c');shared.acceptState('{"ok":false,"message":"error"}');shared.stateWorker.running=false;shared.stateExited(1);assert.deepEqual([...a.channels],['c','d']);
b.updateState('select','c');vm.runInContext('sharedState.detach(controller)',b);state(['c','d'],'c');assert.equal(b.playbackChannel,'a');assert.equal(shared.activeClients.length,1);
assert.equal(a.playbackChannel,'d');assert.equal(a.selected,'c');
// An ABA change of the list must not publish the old in-flight profile snapshot.
shared.refreshProfiles(true);a.removeFavorite('d',false);state(['c'],'c');a.updateState('add','d');state(['c','d'],'d');
profile({ok:true,profiles:{c:{live:true},d:{live:true}}});assert.equal(shared.profileStatusValid,false);
shared.refreshProfiles();assert.equal(shared.profileWorker.running,true);profile({ok:false,message:'offline'},1);
// Recreating a widget reads the shared snapshot without another load.
const cmd=shared.stateWorker.command;const c=client('new','c');assert.equal(shared.stateWorker.command,cmd);assert.deepEqual([...c.channels],['c','d']);
// Explicit import shares the projection but never starts or changes either player.
const beforeA=a.events.length,beforeC=c.events.length,playingA=a.playbackChannel,playingC=c.playbackChannel;
a.updateState('import','42');assert.deepEqual([...shared.stateWorker.command],['python3','-u','favorites.py','import','42']);
assert.equal(c.startupPending,false);state(['c','d','imported'],'d');assert.equal(a.playbackChannel,playingA);assert.equal(c.playbackChannel,playingC);
assert.deepEqual(a.events.slice(beforeA),['applied']);assert.equal(c.events.length,beforeC);assert.deepEqual([...c.channels],['c','d','imported']);
assert.match(shared.notice,/Import terminé/);
a.updateState('import','42');shared.acceptState('{"ok":false,"message":"Twitch HTTP 429"}');shared.stateWorker.running=false;shared.stateExited(1);assert.deepEqual([...c.channels],['c','d','imported']);
assert.match(shared.notice,/429/);
assert.ok(read('modules/twitch/TwitchSettings.qml').includes('page.updateState("import", page.twitchAccount.info.user_id)'));
// Actual page playback entry point: quality changes keep playing login, even after removal.
const page=vm.createContext({favorites:{cancelResume(){}},selected:'c',playbackChannel:'d',wantPlayback:true,playback:{startPlayback(){}}});
const pageSource=read('pages/FavoritesPage.qml');vm.runInContext(pageSource.match(/^    function startPlayback\([^\n]*\) \{[\s\S]*?^    \}/m)[0],page);
page.startPlayback(true);assert.equal(page.playbackChannel,'d');page.selected='';page.startPlayback(true);assert.equal(page.playbackChannel,'d');
page.wantPlayback=false;page.selected='c';page.startPlayback();assert.equal(page.playbackChannel,'c');
console.log('Shared favorites, per-widget playback, serialization, failure, stale response and lifetime transitions PASS');

// M05: malformed responses cannot replace the shared cache or certify a live.
shared.refreshProfiles(true);
profile({ok:true,profiles:{c:{name:'C',live:true},d:{live:false}}});
const cache=shared.profiles;
assert.equal(shared.profilesReady(),true);
shared.profileRequestRevision--;
assert.equal(shared.profilesReady(),false);
shared.profileRequestRevision++;
assert.equal(shared.profilesReady(),true);
for (const profiles of [[], 'invalid', {c:null}, {c:{live:'false'}}, {other:{live:true}}]) {
    shared.refreshProfiles(true);
    profile({ok:true,profiles});
    assert.equal(shared.profiles,cache);
    assert.equal(shared.profileLive('c'),false);
    assert.equal(shared.profileOffline('d'),false);
    shared.refreshProfiles();
    assert.equal(shared.profileWorker.running,false);
}
const previous=shared.channels;
for(const invalid of [{groups:{}},{favorites:42},{ok:'false'}]) {
    assert.equal(shared.updateState(c,'load',''),true);
    shared.acceptState(JSON.stringify({ok:true,channels:['changed'],selected:'changed',...invalid}));
    shared.stateWorker.running=false;
    shared.stateExited(0);
    assert.equal(shared.channels,previous);
}
const active=shared.activeClients;
vm.runInContext('sharedState.setActive(controller,true)',a);
assert.equal(shared.activeClients,active);
shared.setActive(null,true);
assert.equal(shared.activeClients,active);
console.log('M05: cache, unknown status, retry and idempotent subscriptions PASS');

// A reply naming another known channel must not redirect either player.
const events=a.events.length, selection=shared.selected;
assert.equal(a.updateState('select','missing'),false);
assert.equal(a.updateState('select','c'),true);
assert.equal(c.updateState('select','d'),false);
state(['c','d','imported'],'imported');
assert.equal(shared.selected,selection);
assert.equal(a.events.length,events);
assert.equal(a.playbackChannel,playingA);
assert.equal(c.playbackChannel,playingC);
shared.stateWorker=null;
assert.equal(a.updateState('select','c'),false);
assert.equal(shared.updateState(a,'select','c'),false);
assert.equal(shared.requester,null);
