'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const L = require('./helpers/layout')();
const local = vm.createContext({});
const source = fs.readFileSync(path.join(__dirname, '../modules/twitch/TwitchPreferences.js'), 'utf8');
vm.runInContext(source, local);
const plain = x => JSON.parse(JSON.stringify(x));
const surfaces = [local, L.Options, L];
let checks = 0;
const eq = (actual, expected) => { assert.deepEqual(plain(actual), plain(expected)); checks++; };
const defaults = {fontSize:14, mode:'list', sort:'live', search:'', filter:'all', collapsed:[]};
const longIds = Array.from({length:520}, (_, i) => 'g'+i);
for (const api of surfaces) {
    for (const raw of [undefined, null, '', 'not-json', 'null', 'true', '[]', '1', '"text"', '{}'])
        eq(api.favoritePreferences(raw), JSON.stringify(defaults));
    const input = {
        fontSize:31.6, mode:'grid', sort:'manual', search:'é'.repeat(121),
        filter:'unknown', collapsed:['g0', 'g0', null, 1, 'x'.repeat(101), ...longIds],
        future:'opaque'
    };
    const expected = {...defaults, fontSize:32, mode:'grid', sort:'manual',
        search:'é'.repeat(120), filter:'unknown', collapsed:longIds.slice(0,512)};
    const serialized = api.favoritePreferences(JSON.stringify(input));
    eq(serialized, JSON.stringify(expected));
    eq(api.favoritePreferences(serialized), serialized);
    for (const [fontSize, expectedSize] of [[-1,12],[12.5,13],[99,32],['20',14],[null,14]]) {
        eq(JSON.parse(api.favoritePreferences(JSON.stringify({fontSize}))).fontSize, expectedSize);
    }
    for (const sort of ['manual','name','audience','live','invalid'])
        eq(JSON.parse(api.favoritePreferences(JSON.stringify({sort}))).sort, sort==='invalid'?'live':sort);
    for (const filter of ['all','live','offline','unknown','invalid'])
        eq(JSON.parse(api.favoritePreferences(JSON.stringify({filter}))).filter, filter==='invalid'?'all':filter);
    for (const [alpha, expectedAlpha] of [[undefined,90],[NaN,90],[Infinity,90],['50',90],
        [null,90],[-1,0],[0,0],[33.5,34],[100.1,100]]) {
        eq(api.twitchToolbarOpacity(alpha), expectedAlpha);
    }
    for (const [profile, expectedProfile] of [['stable','stable'],['ultra','ultra'],['low','low'],
        ['invalid','low'],[undefined,'low'],[null,'low'],[1,'low']]) {
        eq(api.latencyProfile(profile), expectedProfile);
    }
    eq(api.twitchToolbarOptions({}), {twitchToolbarShowBorder:true,twitchToolbarOpacity:90,twitchToolbarEnabled:true});
    eq(api.twitchToolbarOptions({}, {twitchToolbarShowBorder:false}),
        {twitchToolbarShowBorder:false,twitchToolbarOpacity:90,twitchToolbarEnabled:true});
    eq(api.twitchToolbarOptions({twitchToolbarShowBorder:true,twitchToolbarEnabled:false,twitchToolbarOpacity:21.5},
        {twitchToolbarShowBorder:false}), {twitchToolbarShowBorder:true,twitchToolbarOpacity:22,twitchToolbarEnabled:false});
}
// Coexistence of the historical reader, two native favorites lists and a video.
const old = JSON.parse(fs.readFileSync(path.join(__dirname,'fixtures/dashboard-m04.json'),'utf8'));
old.pages.push({pid:'r',name:'Lecteur'});
old.globalSettings.twitchToolbarShowBorder=false;
old.widgets.push({wid:'reader',pid:'r',kind:'favorites',gx:0,gy:0,gw:64,gh:18,
    twitchToolbarOpacity:37.5,twitchToolbarEnabled:false,latencyProfile:'stable'});
const original = JSON.stringify(old);
const state = L.readDashboard(original);
const byId = (rows, id) => rows.find(w => w.wid===id);
const reader = byId(state.model.widgets,'reader');
eq([reader.twitchToolbarShowBorder,reader.twitchToolbarOpacity,reader.twitchToolbarEnabled,reader.latencyProfile],
    [false,38,false,'stable']);
eq(byId(state.model.widgets,'a').twitchToolbarShowBorder,true);
eq(byId(state.model.widgets,'b').twitchToolbarShowBorder,true);
const a = byId(state.model.widgets,'a');
a.favoritePrefs = L.favoritePreferences(JSON.stringify({...JSON.parse(a.favoritePrefs),fontSize:27,mode:'grid'}));
state.model.widgets.reverse();
const snapshot = plain(L.dashboardSnapshot(state.model,state.preserved));
eq(JSON.parse(byId(snapshot.widgets,'a').favoritePrefs).futurePref,true);
eq(JSON.parse(byId(snapshot.widgets,'a').favoritePrefs).fontSize,27);
eq(JSON.parse(byId(snapshot.widgets,'b').favoritePrefs).fontSize,16);
eq(byId(snapshot.widgets,'a').pluginSettings,old.widgets[0].pluginSettings);
eq(byId(snapshot.widgets,'c').audioDeviceId,'text:absent');
eq(byId(snapshot.widgets,'c').pluginSettings,old.widgets[2].pluginSettings);
eq(snapshot.futureRoot,old.futureRoot);
eq(snapshot.schemaVersion,1);
assert.ok(!('twitchToolbarShowBorder' in snapshot.globalSettings));
const again=L.readDashboard(JSON.stringify(snapshot));
eq(L.dashboardSnapshot(again.model,again.preserved),snapshot);
eq(JSON.stringify(old),original);
console.log('Twitch preference migration: '+checks+' assertions PASS (pure module, two facades, native coexistence and schema-1 round trip)');
