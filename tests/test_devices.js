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

// Product identity uses the native model; connector and geometry are not proof.
const {identifyEdge, isEdgeModel, metric} = context;
const edge = Object.freeze({name:'DP-7', model:'CORSAIR XENEON EDGE', serialNumber:'fixture',
    width:1280, height:360, scale:2, density:10.123});
assert.equal(isEdgeModel('XENEON EDGE'),true);
assert.equal(isEdgeModel('Corsair xeneon-edge'),true);
for (const model of [undefined, '', 'EDGE', 'XENEON 27QHD', 'XENEON EDGEX', 'NotXENEON EDGE'])
    assert.equal(isEdgeModel(model),false);
assert.equal(identifyEdge([a,b,c],resolveDeck).status,'missing');
const recognized = identifyEdge([a,b,edge],resolveDeck);
assert.equal(recognized.status,'resolved');
assert.equal(recognized.target.name,'DP-7');
assert.equal(recognized.target.capabilities.width,1280);
assert.equal(recognized.target.capabilities.touch,null);
assert.equal(recognized.target.details.model,'CORSAIR XENEON EDGE');
assert.equal(recognized.target.details.serialNumber,'fixture');
assert.equal(metric(recognized.target.details.density,' px/mm'),'10.12 px/mm');
assert.equal(identifyEdge([edge,{...a,name:'DP-7'}],resolveDeck).status,'ambiguous');
assert.equal(identifyEdge([edge,{...edge,name:'DP-8'}],resolveDeck).status,'ambiguous');
assert.equal(identifyEdge([{...edge,name:''}],resolveDeck).status,'ambiguous');
assert.equal(identifyEdge([{...edge,scale:NaN,density:0,serialNumber:''}],resolveDeck).target.details.scale,null);
assert.equal(metric(null,'×'),'Inconnu');
assert.equal(identifyEdge([{...edge,width:0}],resolveDeck).target.capabilities.width,null);
assert.equal(describe([a,edge],resolveDeck).rows[1].details.isEdge,true);
assert.equal(describe([edge,edge],resolveDeck).rows[0].details,null);
assert.equal(identifyEdge([edge,b],resolveDeck).target.name,'DP-7');
console.log('PASS Devices: identification par modèle et caractéristiques natives, sans substitution.');

const {validRotation, rotationGeometry} = context;
for (const angle of [0,90,-90,180,-180]) {
    assert.equal(validRotation(angle),true);
    const geometry = rotationGeometry(recognized.target,angle);
    assert.equal(geometry.width,Math.abs(angle) === 90 ? 360 : 1280);
    assert.equal(geometry.height,Math.abs(angle) === 90 ? 1280 : 360);
}
for (const invalid of [45,360,NaN,'90',null]) {
    assert.equal(validRotation(invalid),false);
    assert.equal(rotationGeometry(recognized.target,invalid),null);
}
assert.equal(rotationGeometry(null,90),null);
assert.equal(rotationGeometry(identifyEdge([{...edge,width:0}],resolveDeck).target,90),null);
const portrait = identifyEdge([{...edge,width:360,height:1280}],resolveDeck);
assert.equal(rotationGeometry(portrait.target,0).width,1280);
assert.equal(rotationGeometry(portrait.target,-90).width,360);
const rotateAction = view.match(/    function setRotation\(degrees\) \{[\s\S]*?\n    \}/);
assert.ok(rotateAction);
const rotationUi = vm.createContext({Devices:{validRotation,rotationGeometry},enabled:true,
    edge:recognized,edgeIdentity:'fixture',rotationDegrees:0,rotationIdentity:''});
vm.runInContext(rotateAction[0],rotationUi);
assert.equal(rotationUi.setRotation(-90),true);
assert.equal(rotationUi.rotationDegrees,-90);
assert.equal(rotationUi.setRotation('90'),false);
rotationUi.enabled=false;
assert.equal(rotationUi.setRotation(180),false);
rotationUi.enabled=true;
rotationUi.edge=identifyEdge([edge,edge],resolveDeck);
assert.equal(rotationUi.setRotation(180),false);
assert.equal(rotationUi.rotationDegrees,-90);
assert.equal(edge.width,1280);
console.log('PASS Devices: rotations simulées signées, dimensions, garde active et cible unique.');

// Manual scan re-evaluates the native snapshot binding without re-association.
const {scanStats, scanStatus} = context;
const nativeEntry = entry.match(/    function readNativeScreens\(revision\) \{[\s\S]*?\n    \}/);
assert.ok(nativeEntry);
assert.match(entry,/screens: readNativeScreens\(scanRevision\)/);
const scanAction = view.match(/    function requestScan\(\) \{[\s\S]*?\n    \}/);
assert.ok(scanAction);
assert.match(view,/onClicked: page\.requestScan\(\)/);
let reads=0;
let nativeScreens=[];
const nativeUi=vm.createContext({studioContext:{active:true,windowVisible:true},
    Quickshell:{get screens(){reads++;return nativeScreens;}},enabled:true,
    scanRevision:0,requestedOutput:'DP-3',rotationDegrees:-90});
vm.runInContext(nativeEntry[0]+'\n'+scanAction[0],nativeUi);
function refresh() {return nativeUi.readNativeScreens(nativeUi.scanRevision);}
assert.equal(scanStatus(scanStats(refresh()),identifyEdge(refresh(),resolveDeck)),'Aucun écran détecté par Qt.');
nativeScreens=[{name:'DP-1',model:'Other',width:1920,height:1080}];
let scanned=refresh();
assert.equal(scanStats(scanned).connected,1);
assert.match(scanStatus(scanStats(scanned),identifyEdge(scanned,resolveDeck)),/Aucun XENEON EDGE détecté/);
nativeScreens.push({name:'DP-7',model:'CORSAIR XENEON EDGE',serialNumber:'fixture',
    width:2560,height:720,devicePixelRatio:1,physicalPixelDensity:10});
assert.equal(nativeUi.requestScan(),true);
assert.equal(nativeUi.scanRevision,1);
scanned=refresh();
assert.equal(scanStats(scanned).connected,2);
assert.equal(identifyEdge(scanned,resolveDeck).target.details.scale,1);
assert.equal(identifyEdge(scanned,resolveDeck).target.details.density,10);
assert.equal(scanStatus(scanStats(scanned),identifyEdge(scanned,resolveDeck)),'Edge reconnu : DP-7');
assert.equal(nativeUi.requestedOutput,'DP-3');
assert.equal(nativeUi.rotationDegrees,-90);
nativeScreens[1].model='';
assert.equal(scanned[1].model,'CORSAIR XENEON EDGE'); // no handle escapes
scanned=refresh();
assert.equal(scanStats(scanned).unknownModels,1);
assert.match(scanStatus(scanStats(scanned),identifyEdge(scanned,resolveDeck)),/Edge non confirmé/);
nativeScreens=[null];
scanned=refresh();
assert.equal(scanStats(scanned).unavailable,1);
assert.equal(scanStats(scanned).connected,0);
assert.match(scanStatus(scanStats(scanned),identifyEdge(scanned,resolveDeck)),/non confirmé/);
const beforeReads=reads;
nativeUi.studioContext.active=false;
nativeUi.enabled=false;
assert.equal(nativeUi.requestScan(),false);
assert.equal(nativeUi.scanRevision,1);
assert.equal(refresh().length,0);
nativeUi.studioContext.active=true;
nativeUi.studioContext.windowVisible=false;
assert.equal(refresh().length,0);
assert.equal(reads,beforeReads);
console.log('PASS Devices: scan natif simulé, rafraîchissement manuel, métadonnées et suspension.');
