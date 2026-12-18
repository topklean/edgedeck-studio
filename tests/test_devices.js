'use strict';
const assert = require('node:assert/strict');
const vm = require('node:vm');
const {execFileSync} = require('node:child_process');
const {read} = require('./helpers/module_sources');
const context = vm.createContext({});
vm.runInContext(read('core/DeckTarget.js'), context);
vm.runInContext(read('plugins/devices/Devices.js'), context);
const {resolveDeck, describe, studioName, prerequisites, dimensions} = context;
const a = Object.freeze({name:'DP-3', width:2560, height:720, touch:true});
const b = Object.freeze({name:'DP-1', width:1920, height:1080});
const c = Object.freeze({name:'HDMI-A-1', width:1280, height:360});
const shell = read('shell.qml');
const binding = shell.match(/property var editorScreen: \{([\s\S]*?)\n    \}/);
assert.ok(binding);
const actualStudio = new vm.Script('(function(){'+binding[1]+'})()');
function state(screens, candidate='DP-3', preferred='DP-1') {
    const list = describe(screens, resolveDeck);
    const studio = studioName(candidate, preferred, screens);
    const native = actualStudio.runInNewContext({
        root:{outputName:candidate, studioOutput:preferred}, Quickshell:{screens}
    });
    assert.equal(studio, native ? native.name : null);
    return {list, studio, checks:prerequisites(list.rows, studio,
        resolveDeck('primary', candidate, screens))};
}
assert.equal(state([]).checks.ready,false);
assert.equal(state([a]).checks.distinctTargets,1);
assert.equal(state([a,b]).checks.ready,false);
assert.equal(state([a,b,c]).checks.ready,true);
assert.equal(state([a,b,c], 'DP-1').studio,'DP-3');
assert.equal(state([a,b,c], 'DP-1').checks.ready,true);
assert.equal(state([b,c], 'DP-3').checks.candidateResolved,false);
assert.equal(state([a,b,c,a]).checks.ready,false);
assert.equal(state([a,b,c,b]).checks.studioResolved,false);
assert.equal(state([a,b,c,{...c,width:500}]).checks.distinctTargets,1);
assert.equal(state([{...a,width:0},b,c]).checks.ready,false);
assert.equal(state([a,b,{...c,height:0}]).checks.knownGeometry,1);
const list = describe(Object.freeze([a,b,a,c,null,{name:''},{name:'  '}]),resolveDeck);
assert.equal(list.unnamed,3);
assert.equal(list.rows.length,3);
assert.equal(list.rows[0].count,2);
assert.equal(list.rows[0].deck.status,'ambiguous');
assert.equal(list.rows[0].deck.target,null);
assert.equal(list.rows[2].deck.target.capabilities.touch,null);
assert.equal(dimensions(resolveDeck('primary','DP-3',[{...a,width:0}]).target),'? × 720 (rapportées par Qt)');
assert.equal(dimensions(null),'Dimensions inconnues');
assert.equal(resolveDeck('primary','DP-3',[a]).target.capabilities.width,2560);

const registry = JSON.parse(execFileSync('python3',['-B','core/plugin_registry.py'],
    {cwd:__dirname+'/..',encoding:'utf8'}));
assert.deepEqual(registry.errors,{});
const plugin = registry.plugins.find(p=>p.id==='devices');
assert.ok(plugin);
assert.deepEqual(plugin.dependencies,[]);
assert.deepEqual(plugin.services,[]);
assert.deepEqual(plugin.widgets,[]);
const tabs = vm.runInNewContext(read('studio/StudioTabs.js')+'\ncontributions');
const tab = tabs(registry).find(t=>t.id==='devices');
assert.equal(tab.path,'plugins/devices/StudioPage.qml');
assert.equal(tab.title,'Devices');
assert.doesNotMatch(read('studio/StudioWindow.qml')+read('studio/StudioTabHost.qml'),/DevicesView|plugins\/devices/);
const entry = read('plugins/devices/StudioPage.qml'), view = read('plugins/devices/DevicesView.qml');
assert.match(entry,/Quickshell\.screens/);
assert.match(entry,/Quickshell\.env\("EDGE_OUTPUT"\) \|\| "DP-3"/);
assert.match(entry,/Quickshell\.env\("EDGE_STUDIO_OUTPUT"\) \|\| "DP-1"/);
assert.match(view,/Targets\.resolveDeck/);
assert.match(view,/Studio\.StudioButton/);
assert.match(view,/if \(!enabled\) return false/);
// Execute the actual page intentions against isolated state, including stale targets.
const actions = view.match(/    function choose\(name\) \{[\s\S]*?\n    \}\n    function resetChoice\(\) \{[\s\S]*?\n    \}/);
assert.ok(actions);
const ui = vm.createContext({Targets:{resolveDeck}, enabled:true, screens:[a,b,c],
    configuredOutput:'DP-3', requestedOutput:'DP-3'});
vm.runInContext(actions[0], ui);
assert.equal(ui.choose('HDMI-A-1'),true);
assert.equal(ui.requestedOutput,'HDMI-A-1');
assert.equal(ui.configuredOutput,'DP-3');
ui.screens=[a,b];
assert.equal(ui.choose('HDMI-A-1'),false);
assert.equal(ui.requestedOutput,'HDMI-A-1');
ui.screens=[a,b,c,c];
assert.equal(ui.choose('HDMI-A-1'),false);
ui.enabled=false;
assert.equal(ui.choose('DP-1'),false);
ui.resetChoice();
assert.equal(ui.requestedOutput,'HDMI-A-1');
ui.enabled=true;
ui.resetChoice();
assert.equal(ui.requestedOutput,'DP-3');

assert.doesNotMatch(entry+view,/DashboardStore|FileView|\bProcess\s*\{|\bSettings\s*\{|studioContext\.(?:store|win)\b|Quickshell\.exec/);
console.log('Devices: registre réel M01/M03, projection, ambiguïtés, préconditions et passivité PASS');

// Lot 14: two independent page states, with a shared immutable native snapshot.
const sharedScreens=Object.freeze([a,b,c]);
function pageState(screens,configuredOutput) {
    const page=vm.createContext({Targets:{resolveDeck},enabled:true,screens,
        configuredOutput,requestedOutput:configuredOutput});
    vm.runInContext(actions[0],page);
    return page;
}
const one=pageState(sharedScreens,'DP-3');
const two=pageState(sharedScreens,'DP-1');
const screensBefore=JSON.stringify(sharedScreens);
assert.equal(one.choose('HDMI-A-1'),true);
assert.equal(two.requestedOutput,'DP-1');
assert.equal(two.choose('DP-3'),true);
assert.equal(one.requestedOutput,'HDMI-A-1');
one.screens=Object.freeze([a,b]);
assert.equal(resolveDeck('primary',one.requestedOutput,one.screens).status,'missing');
assert.equal(resolveDeck('primary',two.requestedOutput,two.screens).status,'resolved');
one.enabled=false;
assert.equal(one.choose('DP-3'),false);
one.resetChoice();
assert.equal(one.requestedOutput,'HDMI-A-1');
two.resetChoice();
assert.equal(two.requestedOutput,'DP-1');
assert.equal(one.requestedOutput,'HDMI-A-1');
one.screens=sharedScreens;
one.enabled=true;
assert.equal(resolveDeck('primary',one.requestedOutput,one.screens).status,'resolved');
one.resetChoice();
assert.equal(one.requestedOutput,'DP-3');
assert.equal(two.requestedOutput,'DP-1');
assert.equal(JSON.stringify(sharedScreens),screensBefore);
console.log('PASS lot 14 Devices: deux états locaux isolés, refus inactif et instantané natif intact.');
