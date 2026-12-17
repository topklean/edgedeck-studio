'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const L = require('./helpers/layout')();
const fixture = fs.readFileSync(path.join(__dirname,'fixtures/dashboard-m04.json'),'utf8');
const original = JSON.parse(fixture);
const plain = x => JSON.parse(JSON.stringify(x));
const kind = 'twitch_favorites';
const contract = {kind, version:1, rules:{
    density: x => Number.isInteger(x) && x >= 1 && x <= 4 ? x : undefined,
    caption: x => typeof x === 'string' ? x.trim() : undefined,
    compact: x => typeof x === 'boolean' ? x : undefined,
    invalid: () => { throw Error('rejected'); }
}};
const {model,preserved} = L.readDashboard(fixture);
const snapshot = data => plain(L.dashboardSnapshot(plain(model),data));
const before = snapshot(preserved);
assert.deepEqual(plain(L.validate(before)),plain(model));
assert.deepEqual(before.futureRoot,original.futureRoot);
assert.deepEqual(before.widgets[0].pluginSettings,original.widgets[0].pluginSettings);
assert.equal(before.globalSettings.futureGlobal,'keep');
assert.equal(before.globalSettings.drawerAudioOrder,'["out:absent"]');
assert.equal(before.globalSettings.drawerAudioSelection,'[]');
assert.equal(before.widgets[2].audioDeviceId,'text:absent');
assert.equal(JSON.parse(before.widgets[0].favoritePrefs).futurePref,true);
assert.ok(!('pluginSettings' in before.widgets[1]));
assert.ok(!('pluginSettings' in model.widgets[0]));
assert.equal(L.pluginSetting(preserved,'a',kind,contract,'density'),2);
const update = (key,value,owner=contract) => L.changePluginSetting(preserved,'a',kind,owner,key,value);
assert.equal(update('density',2),preserved);
for (const value of [0,5,'2',false,null,{},[],NaN,Infinity,undefined])
    assert.equal(update('density',value),undefined);
for (const key of ['__proto__','constructor','invalid','other','toString'])
    assert.equal(update(key,1),undefined);
for (const owner of [null,{}, {...contract,kind:'video'}, {...contract,version:2}])
    assert.equal(update('density',1,owner),undefined);
assert.equal(L.changePluginSetting(preserved,'c','video',{...contract,kind:'video'},'density',2),undefined);
// Dynamically added rows and unusual IDs must not fall through to inherited keys.
const added = plain(model);
added.widgets[1].wid = '__proto__';
const extra = L.changePluginSetting(preserved,'__proto__',kind,contract,'density',3);
assert.equal(L.dashboardSnapshot(added,extra).widgets[1].pluginSettings.values.density,3);
assert.equal(L.pluginSetting(extra,'__proto__',kind,contract,'density'),3);
assert.equal(L.pluginSetting(extra,'b',kind,contract,'density'),undefined);
assert.equal(L.pluginSetting(extra,'a','video',contract,'density'),undefined);
assert.equal(L.changePluginSetting(preserved,'',kind,contract,'density',3),undefined);
assert.equal(update('invalid',1),undefined);
assert.equal(update('density',1,{...contract,rules:{density:()=>NaN}}),undefined);
assert.equal(update('density',1,{...contract,rules:{density:()=>({})}}),undefined);
const a = update('caption','  titre  ');
const b = L.changePluginSetting(a,'b',kind,contract,'compact',false);
const expected = plain(before);
expected.widgets[0].pluginSettings.values.caption='titre';
expected.widgets[1].pluginSettings={version:1,values:{compact:false}};
assert.deepEqual(snapshot(b),expected);
assert.deepEqual(snapshot(preserved),before);
model.pages.reverse();
model.widgets.reverse();
model.widgets[2].pid='q';
assert.deepEqual(snapshot(b).pages.map(p=>p.futurePage),[2,1]);
assert.deepEqual(snapshot(b).widgets[2].pluginSettings,expected.widgets[0].pluginSettings);
assert.deepEqual(snapshot(b).widgets[0].pluginSettings,original.widgets[2].pluginSettings);
model.widgets.pop();
assert.ok(!JSON.stringify(snapshot(b)).includes('futureWidget'));
for (const pluginSettings of [null,[],42,{version:1,values:null},{version:1,values:{density:'bad'}}]) {
    const doc=plain(original);
    doc.widgets[0].pluginSettings=pluginSettings;
    const state=L.readDashboard(JSON.stringify(doc));
    assert.equal(L.changePluginSetting(state.preserved,'a',kind,contract,'density',1),undefined);
    assert.deepEqual(plain(L.dashboardSnapshot(state.model,state.preserved)).widgets[0].pluginSettings,pluginSettings);
}
assert.throws(()=>L.readDashboard(fixture.replace('"futurePage":1','"futurePage":9007199254740993')));
assert.throws(()=>L.readDashboard(fixture.replace('"video"','"absent"')));
for (const doc of [L.defaultConfig(),L.withMonitoringPreset(L.defaultConfig(),'monitor'),expected]) {
    const state=L.readDashboard(JSON.stringify(doc));
    assert.deepEqual(plain(L.dashboardSnapshot(state.model,state.preserved)),plain(doc));
}
// Real filesystem, JS codec. No claim about Qt FileView.
const dir=fs.mkdtempSync(path.join(os.tmpdir(),'m04-'));
try {
    const file=path.join(dir,'dashboard.json');
    fs.writeFileSync(file,fixture);
    fs.copyFileSync(file,file+'.bak');
    const state=L.readDashboard(fs.readFileSync(file,'utf8'));
    fs.writeFileSync(file,JSON.stringify(L.dashboardSnapshot(state.model,b)));
    const reload=L.readDashboard(fs.readFileSync(file,'utf8'));
    assert.deepEqual(plain(L.dashboardSnapshot(reload.model,reload.preserved)),expected);
    fs.copyFileSync(file+'.bak',file);
    assert.equal(fs.readFileSync(file,'utf8'),fixture);
} finally { fs.rmSync(dir,{recursive:true,force:true}); }
console.log('M04: schema 1, local rules, opaque data, two instances, disk and rollback PASS (JS)');
