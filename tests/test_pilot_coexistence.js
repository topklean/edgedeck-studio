'use strict';
// Lot 14: actual pure projections and broker functions, interleaved in a private model.
// This does not claim Quickshell mounting, real capture, or display qualification.
const assert=require('node:assert/strict');
const vm=require('node:vm');
const {execFileSync}=require('node:child_process');
const {read}=require('./helpers/module_sources');
const L=require('./helpers/layout')();
const plain=x=>JSON.parse(JSON.stringify(x));
const W=vm.createContext({});
vm.runInContext(read('modules/audio/waveform/Waveform.js'),W);
const D=vm.createContext({});
vm.runInContext(read('core/DeckTarget.js'),D);
vm.runInContext(read('plugins/devices/Devices.js'),D);
const registry=JSON.parse(execFileSync('python3',['-B','core/plugin_registry.py'],
    {cwd:__dirname+'/..',encoding:'utf8'}));
assert.deepEqual(registry.errors,{});
const devices=registry.plugins.find(p=>p.id==='devices');
assert.ok(devices);
assert.deepEqual(devices.services,[]);
assert.deepEqual(devices.dependencies,[]);
assert.ok(!registry.plugins.some(p=>p.widgets.some(w=>w.kind==='audio_waveform')));
const tabs=vm.runInNewContext(read('studio/StudioTabs.js')+'\ncontributions')(registry);
assert.equal(tabs.find(t=>t.id==='devices').path,'plugins/devices/StudioPage.qml');

// Two real native catalogue entries, both independent under the existing M04 contract.
const cfg=L.defaultConfig();
for(const wid of ['wave-a','wave-b'])
    cfg.widgets.push({...L.findFree('audio_waveform',cfg.widgets),wid,pid:cfg.pages[0].pid,kind:'audio_waveform',
        waveformPrefs:'{"mode":"helix","future":"preserved"}'});
const model=L.readDashboard(JSON.stringify(cfg));
let preserved=model.preserved;
const store={pluginSetting:(wid,contract,key)=>L.pluginSetting(preserved,wid,'audio_waveform',contract,key)};
const snapshot=()=>JSON.stringify(L.dashboardSnapshot(model.model,preserved));

const brokerSource=read('modules/audio/AudioPeakBroker.qml');
const broker=vm.createContext({taps:[],revision:0});
vm.runInContext(brokerSource.slice(brokerSource.indexOf('    function attach('),brokerSource.lastIndexOf('\n}')),broker);
const node={name:'player',isStream:true,isSink:false,audio:{}};
const first={node,wanted:true,monitor:{id:'wave-a'},grantedNode:null};
const second={node,wanted:true,monitor:{id:'wave-b'},grantedNode:null};
broker.attach(first);broker.attach(second);
assert.equal(broker.monitorFor(node),first.monitor);
assert.equal(second.grantedNode,null);

const a=Object.freeze({name:'DP-3',width:2560,height:720});
const b=Object.freeze({name:'DP-1',width:1920,height:1080});
const c=Object.freeze({name:'HDMI-A-1',width:1280,height:360});
const screens=Object.freeze([a,b,c]);
const pageSource=read('plugins/devices/DevicesView.qml');
const actions=pageSource.match(/    function choose\(name\) \{[\s\S]*?\n    \}\n    function resetChoice\(\) \{[\s\S]*?\n    \}/);
assert.ok(actions);
const page=vm.createContext({Targets:{resolveDeck:D.resolveDeck},enabled:true,screens,
    configuredOutput:'DP-3',requestedOutput:'DP-3'});
vm.runInContext(actions[0],page);
const brokerRevision=broker.revision;
const initialSnapshot=snapshot();
assert.equal(page.choose('HDMI-A-1'),true);
page.screens=[a,b];
assert.equal(D.resolveDeck('primary',page.requestedOutput,page.screens).status,'missing');
assert.equal(page.choose('HDMI-A-1'),false);
page.enabled=false;page.resetChoice();
assert.equal(page.requestedOutput,'HDMI-A-1');
assert.equal(snapshot(),initialSnapshot);
assert.equal(broker.revision,brokerRevision);
assert.equal(broker.monitorFor(node),first.monitor);

// An explicit audio setting and broker transfer do not alter the association.
preserved=L.changePluginSetting(preserved,'wave-a','audio_waveform',W.contract,'gain',150);
assert.ok(preserved);
assert.equal(JSON.parse(W.effective(store,'wave-a',cfg.widgets[0].waveformPrefs)).gain,150);
assert.equal(JSON.parse(W.effective(store,'wave-b',cfg.widgets[1].waveformPrefs)).gain,100);
first.wanted=false;broker.sync();
assert.equal(broker.monitorFor(node),second.monitor);
assert.equal(first.grantedNode,null);
const frame=W.advance(null,{left:.5,right:.8},20,JSON.parse(W.effective(store,'wave-b',cfg.widgets[1].waveformPrefs)));
assert.ok(frame.values.some(v=>v>0));
assert.equal(page.requestedOutput,'HDMI-A-1');
assert.equal(page.configuredOutput,'DP-3');
const changedSnapshot=snapshot();

page.screens=screens;page.enabled=true;
const candidate=D.resolveDeck('primary',page.requestedOutput,page.screens);
const studio=D.studioName(candidate.outputName,'DP-1',screens);
assert.equal(D.prerequisites(D.describe(screens,D.resolveDeck).rows,studio,candidate).ready,true);
page.resetChoice();
assert.equal(page.requestedOutput,'DP-3');
assert.equal(snapshot(),changedSnapshot);
broker.detach(first);broker.detach(second);
assert.equal(broker.taps.length,0);
assert.equal(broker.monitorFor(node),null);
const restored=L.readDashboard(changedSnapshot);
assert.equal(restored.model.widgets.length,2);
assert.equal(L.pluginSetting(restored.preserved,'wave-a','audio_waveform',W.contract,'gain'),150);
assert.deepEqual(plain(L.dashboardSnapshot(restored.model,restored.preserved)),JSON.parse(changedSnapshot));
assert.equal(JSON.stringify(screens),JSON.stringify([a,b,c]));

// Keep architecture assertions distinct from interleaved simulation.
assert.equal((read('modules/audio/AudioService.qml').match(/AudioPeakBroker\s*\{/g)||[]).length,1);
assert.doesNotMatch(pageSource+read('plugins/devices/StudioPage.qml'),/AudioPeakBroker|AudioPeakTap|Waveform\.js|DashboardStore|FileView|\bProcess\s*\{/);
console.log('PASS lot 14: registre M01/M03 + catalogue Waveform, coexistence simulée association/M04/broker et round-trip.');
