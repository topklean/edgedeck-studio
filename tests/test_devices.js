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
assert.equal(tab.title,'Périphériques');
assert.doesNotMatch(read('studio/StudioWindow.qml')+read('studio/StudioTabHost.qml'),/DevicesView|plugins\/devices/);
const entry = read('plugins/devices/StudioPage.qml'), view = read('plugins/devices/DevicesView.qml');
const runtime=read('plugins/devices/runtime/DeviceRuntime.qml');
assert.match(runtime,/Quickshell\.screens/);
assert.match(shell,/DevicePlugin\.DeviceRuntime\.instance\.startup\(\)/);
assert.match(runtime,/pragma Singleton/);
const viewModule = read('plugins/devices/qmldir');
assert.equal(viewModule.trim(), 'DevicesView DevicesView.qml');
assert.doesNotMatch(view,/^import (?:Quickshell|qs\.plugins\.devices\.runtime)\b/m);
const fs = require('node:fs');
for (const name of ['DeviceRuntime','DeviceProbe'])
    assert.equal(fs.existsSync(__dirname+'/../plugins/devices/'+name+'.qml'),false);
const qmldir = read('plugins/devices/runtime/qmldir');
assert.match(qmldir,/^singleton DeviceRuntime DeviceRuntime\.qml$/m);
assert.match(qmldir,/^DeviceProbe DeviceProbe\.qml$/m);
assert.doesNotMatch(qmldir,/DevicesView|StudioPage/);
assert.match(qmldir,/^module qs\.plugins\.devices\.runtime$/m);
for (const source of [shell, entry, read("devices-runtime-check.qml")])
    assert.match(source,/^import qs\.plugins\.devices\.runtime as DevicePlugin$/m);
assert.equal((view.match(/\bid:\s*identityRow\b/g)||[]).length,1);
assert.equal((view.match(/\bid:\s*characteristicsRow\b/g)||[]).length,1);
assert.equal((view.match(/\bid:\s*infoRow\b/g)||[]).length,0);
assert.match(runtime,/readonly property QtObject instance: runtime/);
assert.match(entry,/readonly property var deviceRuntime: DevicePlugin\.DeviceRuntime\.instance/);
assert.match(entry,/screens: runtimeReady \? deviceRuntime\.screens : \[\]/);
assert.match(entry,/typeof deviceRuntime\.scan === "function"/);
assert.match(entry,/Quickshell\.env\("EDGE_OUTPUT"\) \|\| "DP-3"/);
assert.match(entry,/Quickshell\.env\("EDGE_STUDIO_OUTPUT"\) \|\| "DP-1"/);
assert.match(view,/Targets\.resolveDeck/);
assert.match(view,/Studio\.StudioButton/);
// Enlarged device cards reserve generous height, full-card click target, inline rename & bottom-right Deck switch.
assert.match(view,/id: screenCard[\s\S]*?Layout\.minimumHeight: 112[\s\S]*?implicitHeight: Math\.max\(112, entry\.implicitHeight \+ 24\)/);
assert.match(view,/objectName: "choose_" \+ screenCard\.modelData\.name[\s\S]*?anchors\.fill: parent/);
assert.match(view,/objectName: "renameDisplayBtn_" \+ screenCard\.modelData\.name/);
assert.match(view,/objectName: "cardDeckSwitch_" \+ screenCard\.modelData\.name[\s\S]*?Layout\.alignment: Qt\.AlignRight \| Qt\.AlignBottom/);
assert.match(view,/if \(!enabled\) return false/);
// Execute the actual page intentions against isolated state, including stale targets.
const actions = view.match(/    function choose\(name\) \{[\s\S]*?\n    \}/);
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
assert.equal(ui.requestedOutput,'HDMI-A-1');
ui.enabled=true;
ui.screens=[a,b,c];
assert.equal(ui.choose('DP-3'),true);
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
assert.equal(one.requestedOutput,'HDMI-A-1');
assert.equal(two.choose('DP-1'),true);
assert.equal(two.requestedOutput,'DP-1');
assert.equal(one.requestedOutput,'HDMI-A-1');
one.screens=sharedScreens;
one.enabled=true;
assert.equal(resolveDeck('primary',one.requestedOutput,one.screens).status,'resolved');
assert.equal(one.choose('DP-3'),true);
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
assert.equal(context.orientation('Normal'),0);
assert.equal(context.orientation('Rotate90'),90);
assert.equal(context.orientation('270'),270);
assert.equal(context.orientation('flipped'),null);
console.log('PASS Devices: géométrie des rotations et lecture de l’orientation réelle.');

// Manual scan re-evaluates the native snapshot binding without re-association.
const {scanStats, scanStatus} = context;
const nativeEntry = runtime.match(/    function readNativeScreens\(revision\) \{[\s\S]*?\n    \}/);
assert.ok(nativeEntry);
assert.match(runtime,/screens: readNativeScreens\(revision\)/);
const scanAction = view.match(/    function requestScan\(\) \{[\s\S]*?\n    \}/);
assert.ok(scanAction);
assert.match(view,/onClicked: page\.requestScan\(\)/);
let reads=0;
let nativeScreens=[];
const nativeUi=vm.createContext({available:true,
    Quickshell:{get screens(){reads++;return nativeScreens;}},enabled:true,
    scanRevision:0,scanAvailable:true,probeBusy:false,requestedOutput:'DP-3',rotationDegrees:-90});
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
nativeUi.scanAvailable=false;
assert.equal(nativeUi.requestScan(),false);
assert.equal(nativeUi.scanRevision,1);
nativeUi.scanAvailable=true;
nativeUi.enabled=false;
assert.equal(nativeUi.requestScan(),false);
assert.equal(nativeUi.scanRevision,1);
// Closing Studio no longer stops the shell-owned snapshot.
assert.equal(refresh().length,1);
nativeUi.available=false;
assert.equal(refresh().length,0);
assert.equal(reads,beforeReads+1);
console.log('PASS Devices: instantané natif de durée de vie shell, relance manuelle et métadonnées.');

// Native report enriches only an exact Qt connector, and simulation cannot write it.
const {combinedEdge, scanKey, validFeatureValue, modeById, modeLabel} = context;
const report = Object.freeze({schema:1,status:'resolved',target:Object.freeze({
    name:'DP-7',model:'XENEON EDGE',serial:'fixture',niri:{modes:[{id:'2560x720@60266',width:2560,height:720,refreshMilliHz:60266}]},ddc:null
})});
const unknownQt = {...edge,model:'',serialNumber:''};
assert.equal(combinedEdge([unknownQt,b],resolveDeck,report).target.details.serialNumber,'fixture');
assert.equal(combinedEdge([unknownQt,b],resolveDeck,report).target.details.model,'XENEON EDGE');
assert.equal(combinedEdge([edge,b],resolveDeck,report).status,'resolved');
assert.equal(combinedEdge([b],resolveDeck,report).status,'ambiguous');
assert.equal(combinedEdge([edge,{...b,name:'DP-7'}],resolveDeck,report).status,'ambiguous');
assert.equal(combinedEdge([{...edge,serialNumber:'another'}],resolveDeck,report).status,'ambiguous');
assert.equal(combinedEdge([{...edge,model:'Other monitor'}],resolveDeck,report).status,'ambiguous');
assert.equal(combinedEdge([edge,b],resolveDeck,{schema:1,status:'ambiguous'}).status,'ambiguous');
assert.equal(combinedEdge([edge,b],resolveDeck,{schema:1,status:'missing'}).status,'resolved');
assert.notEqual(scanKey([edge]),scanKey([{...edge,serialNumber:'another'}]));
assert.equal(scanKey([edge]),scanKey([{...edge,width:3000}]));
const m = report.target.niri.modes[0];
assert.equal(modeById([m],m.id),m);
assert.equal(modeLabel(m),'2560 × 720 @ 60.266 Hz');
const bright={code:'10',kind:'continuous',current:50,maximum:100};
const colour={code:'14',kind:'choice',current:'05',choices:['01','05']};
assert.equal(validFeatureValue(bright,100),true);
for (const value of [-1,101,1.5,'50',NaN]) assert.equal(validFeatureValue(bright,value),false);
assert.equal(validFeatureValue(colour,'01'),true);
assert.equal(validFeatureValue(colour,'03'),false);
assert.equal(validFeatureValue({code:'10'},10),false);
const realTarget={...report.target,display:{backend:'Niri',scale:1,transform:'Normal',currentMode:m.id,modes:[m]},
    ddc:{serial:'fixture',features:[{...bright,declared:true},{...colour,declared:true}]}};
const intents=[];
const realUi=vm.createContext({Devices:{canApply:context.canApply},enabled:true,realAvailable:true,probeBusy:false,
    edge:recognized,probeTarget:realTarget,applyReal:(...args)=>{intents.push(args);return true;}});
const guarded=view.match(/    function canWrite\(kind, value, code\) \{[\s\S]*?\n    \}\n    function write\(kind, value, code\) \{[\s\S]*?\n    \}/);
assert.ok(guarded); vm.runInContext(guarded[0],realUi);
for (const name of ['setMode','setScale','setFeature','setRotation']) {
    const fn=view.split('\n').find(line=>line.startsWith('    function '+name+'('));
    assert.ok(fn,name); vm.runInContext(fn,realUi);
}
assert.equal(realUi.setMode(m.id),true);
assert.equal(realUi.setMode('fake'),false);
assert.equal(realUi.setScale(1.25),true);
assert.equal(realUi.setScale(0),false);
assert.equal(realUi.setFeature('10',80),true);
assert.equal(realUi.setFeature('14','01'),true);
assert.equal(realUi.setFeature('14','03'),false);
for (const deg of [0,90,-90,180,-180]) assert.equal(realUi.setRotation(deg),true);
assert.equal(realUi.setRotation('90'),false);
assert.equal(realUi.setFeature('60','01'),false);
assert.equal(intents.length,9);
assert.equal(realTarget.display.transform,'Normal');
assert.equal(bright.current,50);
assert.equal(colour.current,'05');
realUi.probeBusy=true;
assert.equal(realUi.setFeature('10',0),false);
assert.equal(realUi.setMode(m.id),false);
realUi.probeBusy=false;realUi.enabled=false;
assert.equal(realUi.setScale(2),false);
realUi.enabled=true;realUi.edge=identifyEdge([edge,edge],resolveDeck);
assert.equal(realUi.setRotation(90),false);
assert.equal(intents.length,9);
const adapter=read('plugins/devices/runtime/DeviceProbe.qml');
assert.match(adapter,/if \(!active \|\| busy \|\| suspended\) return false/);
assert.match(adapter,/requestedKey !== adapter.sourceKey/);
assert.match(adapter,/onSourceKeyChanged: \{\s*invalidate\(\)\s*scheduleAutomatic\(\)/);
assert.match(adapter,/onActiveChanged: \{\s*invalidate\(\)\s*if \(active\) scheduleAutomatic\(\)/);
assert.match(entry,/onScanRevisionChanged: if \(enabled && scanAvailable\) deviceRuntime\.scan\(\)/);
assert.match(runtime,/suspended: runtime.writing/);
assert.match(runtime,/stdinEnabled: true/);
assert.match(adapter,/data.request !== adapter.requestToken/);
assert.equal((adapter.match(/: Process \{/g)||[]).length,1);
assert.doesNotMatch(view+entry+adapter,/setvcp|DashboardStore|FileView|Quickshell\.exec|\bSettings\s*\{/);
console.log('PASS Devices: fusion multi-sources, garde identité, intentions réelles gardées sans mutation des instantanés.');

// Presentation: real values have a single location, Qt fallbacks are not
// promoted to a native mode, and missing metadata is reported separately.
const {informationRows} = context;
const qtRows = informationRows(recognized.target, null, null, null);
assert.equal(qtRows.characteristics.find(r => r.label === 'Dimensions logiques (Qt)').value, '1280 × 360 px');
assert.ok(qtRows.missing.includes('Mode actuel (compositeur)'));
assert.ok(!qtRows.characteristics.some(r => r.value === 'Inconnu'));
const nativeMode = {...m,preferred:true};
const fullRows = informationRows(recognized.target, {
    modes:[nativeMode], currentMode:nativeMode.id, manufacturer:'Fixture fabricant',
    physicalMm:[360,110], logicalSize:[2560,720], position:[0,1800], scale:1,
    transform:'Normal', vrrSupported:false, vrrEnabled:false, maxBpc:8
}, {manufacturerId:'CRX', productCode:12345, binarySerial:42, year:2011, week:23,
    version:'1.4', digital:true, validExtensions:1, extensionCount:1, gamma:2.2},
    {bus:8,connector:'card1-DP-7',vcpVersion:'2.2'});
assert.equal(fullRows.identity.find(r => r.label === 'Code produit').value,'12345 (0x3039)');
assert.equal(fullRows.identity.find(r => r.label === 'N° de série').value,'fixture · Qt');
assert.equal(fullRows.characteristics.find(r => r.label === 'Mode actuel et préféré').value,'2560 × 720 @ 60.266 Hz');
assert.equal(fullRows.characteristics.find(r => r.label === 'Position logique').value,'0, 1800 · Niri');
assert.equal(fullRows.characteristics.find(r => r.label === 'VRR').value,'Non supporté');
assert.equal(fullRows.characteristics.filter(r => r.label.includes('Échelle')).length,1);
assert.ok(!fullRows.characteristics.some(r => r.label === 'Mode préféré'));
assert.equal(fullRows.missing.length,0);
const ddcRows = informationRows(recognized.target,null,null,{productCode:123,binarySerial:42,manufactureDate:'2011, semaine 23',manufacturer:'CRX - Fixture',bus:8});
assert.equal(ddcRows.identity.find(r => r.label === 'Code produit').value,'123 (0x7B)');
assert.ok(ddcRows.missing.includes('Taille physique'));
assert.equal(informationRows(null,null,null,null).identity.length,0);
console.log('PASS Devices: présentation des valeurs réelles, repli Qt et informations manquantes.');

// The initial/hotplug scan is debounced, stops when hidden, and never polls.
assert.match(adapter,/Component.onCompleted: \{[\s\S]*?ready = true[\s\S]*?scheduleAutomatic\(\)/);
assert.match(adapter,/readonly property Timer settle: Timer \{[\s\S]*?repeat: false[\s\S]*?autoPending && !adapter.busy/);
assert.match(runtime,/readonly property bool lab: !!Quickshell.env\("EDGE_LAB"\)/);
assert.match(runtime,/active: runtime.available/);
const timer={restarts:0,stops:0,restart(){this.restarts++},stop(){this.stops++}};
const lifecycle=vm.createContext({active:true,automatic:true,suspended:false,ready:false,autoPending:false,
    state:'idle',settle:timer,deadline:null,worker:null,accepting:false,result:null,advanceToken(){}});
for (const name of ['scheduleAutomatic','invalidate']) {
    const fn=adapter.match(new RegExp('    function '+name+'\\(\\) \\{[\\s\\S]*?\\n    \\}'));
    assert.ok(fn,name);
    vm.runInContext(fn[0],lifecycle);
}
lifecycle.scheduleAutomatic();
assert.equal(timer.restarts,0);
lifecycle.ready=true;
lifecycle.scheduleAutomatic();
assert.equal(timer.restarts,1);
assert.equal(lifecycle.state,'scheduled');
lifecycle.invalidate();
assert.equal(lifecycle.autoPending,false);
assert.equal(timer.stops,1);
lifecycle.active=false;
lifecycle.scheduleAutomatic();
assert.equal(timer.restarts,1);
lifecycle.active=true;lifecycle.automatic=false;
lifecycle.scheduleAutomatic();
assert.equal(timer.restarts,1);
const portable={...report,target:{...report.target,name:'DP-99',display:{backend:'KScreen',serial:'fixture',modes:[m]},niri:null}};
const alias=combinedEdge([edge,b],resolveDeck,portable);
assert.equal(alias.target.name,edge.name);
assert.equal(alias.target.probeName,'DP-99');
assert.equal(combinedEdge([{...edge,serialNumber:''},b],resolveDeck,portable).status,'ambiguous');
assert.equal(combinedEdge([edge,{...b,serialNumber:'fixture'}],resolveDeck,portable).status,'ambiguous');
const portableRows=informationRows(recognized.target,{backend:'KScreen',modes:[nativeMode],currentMode:nativeMode.id,scale:1},null,null);
assert.equal(portableRows.characteristics.find(r=>r.label==='Échelle réelle (KScreen)').value,'1×');
const drmRows=informationRows(recognized.target,null,{drmModes:['2560x720'],year:2011,week:23,version:'1.4',digital:true,validExtensions:0,extensionCount:0},null);
assert.equal(drmRows.characteristics.find(r=>r.label==='Résolutions DRM (sans fréquence)').value,'2560x720');
console.log('PASS Devices: scan automatique borné, source portable et correspondance série unique.');

// Option 3: two-column layout, quick actions bar, themed StudioComboBox + zoom.
const {preferredMode, modeChoices, choiceFeatureOptions, nextRotation} = context;
const altMode = {id:'1920x1080@60000', width:1920, height:1080, refreshMilliHz:60000, preferred:false};
assert.equal(preferredMode([altMode, nativeMode]).id, nativeMode.id);
assert.equal(preferredMode([altMode]), null);
const choices = modeChoices([nativeMode, altMode], nativeMode.id);
assert.equal(choices.length, 2);
assert.match(choices[0].label, /actuel · préféré/);
assert.ok(!choices[1].label.includes('actuel'));
const choiceOpts = JSON.parse(JSON.stringify(choiceFeatureOptions(colour)));
assert.deepEqual(choiceOpts, [{value:'01', label:'0x01'}, {value:'05', label:'0x05 · actuel'}]);
assert.deepEqual(JSON.parse(JSON.stringify(choiceFeatureOptions(bright))), []);
assert.equal(nextRotation(0), 90);
assert.equal(nextRotation(90), 180);
assert.equal(nextRotation(180), -90);
assert.equal(nextRotation(270), 0);
assert.equal(nextRotation(null), null);

for (const icon of ['scan.svg','preferred-mode.svg','rotate-cw.svg','reset-drafts.svg','expand-all.svg','collapse-all.svg']) {
    const svg = read('plugins/devices/icons/' + icon);
    assert.match(svg, /viewBox="0 0 24 24"/, icon + ' viewBox');
    assert.match(svg, /stroke="#e2edf9"/, icon + ' monochrome stroke');
}
for (const token of [
    'objectName: "devicesLeftRail"',
    'objectName: "devicesQuickActionsBar"',
    'objectName: "quickPreferredMode"',
    'objectName: "quickRotateNext"',
    'objectName: "quickResetDrafts"',
    'objectName: "quickToggleFold"',
    'objectName: "displayModeCombo"',
    'objectName: "vcpChoiceCombo_"',
    'popupZoom: page.studioZoom'
]) {
    assert.ok(view.includes(token), 'DevicesView Option 3 token: ' + token);
}
assert.doesNotMatch(view, /(^|[^.\w])ComboBox\s*\{/m, 'DevicesView must use StudioComboBox only');
assert.match(read('studio/StudioTabHost.qml'), /property real zoom:\s*1/);
assert.match(read('studio/StudioTabHost.qml'), /zoom:\s*host\.zoom/);
assert.match(read('studio/StudioWindow.qml'), /zoom:\s*win\.uiScale/);
console.log('PASS Devices Option 3: actions rapides, navigation sections, icônes SVG et StudioComboBox zoomé.');

// Non-touch Deck mode, left-column devices list, per-profile multi-display config & adaptive grid with per-display zoom (150% default non-Edge, 25% steps).
const {isNonTouchRow, normalizeDisplayZoom, displayZoomPercent, gridForResolution, isDisplayDeckEnabled, isDisplayFullscreen, displayConfig, screenInformationRows} = context;
const mixedDesc = describe([edge, b, c], resolveDeck);
assert.equal(isNonTouchRow(mixedDesc.rows[0]), false);
assert.equal(isNonTouchRow(mixedDesc.rows[1]), true);
assert.equal(isNonTouchRow(mixedDesc.rows[2]), true);
assert.deepEqual(Array.from(context.DISPLAY_ZOOM_STEPS), [75, 100, 125, 150, 175, 200]);
assert.equal(normalizeDisplayZoom(undefined, false), 150);
assert.equal(normalizeDisplayZoom(undefined, true), 100);
assert.equal(normalizeDisplayZoom(70, false), 75);
assert.equal(normalizeDisplayZoom(75, true), 75);
assert.equal(normalizeDisplayZoom(137, false), 135);
assert.equal(normalizeDisplayZoom(140, false), 140);
assert.equal(normalizeDisplayZoom(250, false), 200);
assert.equal(displayZoomPercent('HDMI-A-1', {}, false), 150);
assert.equal(displayZoomPercent('DP-3', {}, true), 100);
// Harmonized Edge zoom (100% = 64x18 native baseline, 75%..200% + fine 5% steps)
assert.deepEqual(JSON.parse(JSON.stringify(gridForResolution(2560, 720, true, 75))), {cols: 85, rows: 24});
assert.deepEqual(JSON.parse(JSON.stringify(gridForResolution(2560, 720, true))), {cols: 64, rows: 18});
assert.deepEqual(JSON.parse(JSON.stringify(gridForResolution(2560, 720, true, 125))), {cols: 51, rows: 14});
assert.deepEqual(JSON.parse(JSON.stringify(gridForResolution(2560, 720, true, 150))), {cols: 43, rows: 12});
assert.deepEqual(JSON.parse(JSON.stringify(gridForResolution(2560, 720, true, 175))), {cols: 37, rows: 10});
assert.deepEqual(JSON.parse(JSON.stringify(gridForResolution(2560, 720, true, 200))), {cols: 32, rows: 9});
assert.deepEqual(JSON.parse(JSON.stringify(gridForResolution(720, 2560, true))), {cols: 18, rows: 64});
// Default 150% zoom on non-Edge displays
assert.deepEqual(JSON.parse(JSON.stringify(gridForResolution(1920, 1080, false))), {cols: 64, rows: 36});
assert.deepEqual(JSON.parse(JSON.stringify(gridForResolution(2560, 1440, false))), {cols: 85, rows: 48});
assert.deepEqual(JSON.parse(JSON.stringify(gridForResolution(3440, 1440, false))), {cols: 115, rows: 48});
// Explicit zoom steps including 75% and fine 5% steps
assert.deepEqual(JSON.parse(JSON.stringify(gridForResolution(1920, 1080, false, 75))), {cols: 128, rows: 72});
assert.deepEqual(JSON.parse(JSON.stringify(gridForResolution(1920, 1080, false, 100))), {cols: 96, rows: 54});
assert.deepEqual(JSON.parse(JSON.stringify(gridForResolution(2560, 1440, false, 100))), {cols: 128, rows: 72});
assert.deepEqual(JSON.parse(JSON.stringify(gridForResolution(2560, 1440, false, 125))), {cols: 102, rows: 58});
assert.deepEqual(JSON.parse(JSON.stringify(gridForResolution(2560, 1440, false, 135))), {cols: 95, rows: 53});
assert.deepEqual(JSON.parse(JSON.stringify(gridForResolution(2560, 1440, false, 200))), {cols: 64, rows: 36});
assert.equal(isDisplayDeckEnabled('DP-3', {}, 'DP-3'), true);
assert.equal(isDisplayDeckEnabled('HDMI-A-1', {'DP-3':{enabled:true,primary:true},'HDMI-A-1':{enabled:true,primary:false}}, 'DP-3'), true);
assert.equal(isDisplayDeckEnabled('DP-3', {'DP-3':{enabled:false,primary:true}}, 'DP-3'), false);
assert.equal(isDisplayFullscreen('DP-3', {}, true), true);
assert.equal(isDisplayFullscreen('HDMI-A-1', {}, false), false);
assert.equal(isDisplayFullscreen('HDMI-A-1', {'HDMI-A-1':{enabled:true, fullscreen:false}}, false), false);
assert.equal(isDisplayFullscreen('HDMI-A-1', {'HDMI-A-1':{enabled:true, fullscreen:true}}, false), true);
const unconfiguredDisp = JSON.parse(JSON.stringify(displayConfig('HDMI-A-1', {}, {cols:96, rows:54}, false)));
assert.equal(unconfiguredDisp.configured, false);
assert.equal(unconfiguredDisp.fullscreen, false);
assert.equal(unconfiguredDisp.pageCount, 0);
assert.equal(unconfiguredDisp.widgetCount, 0);
assert.equal(unconfiguredDisp.canvasCols, 96);
assert.equal(unconfiguredDisp.canvasRows, 54);
const edgeUnconfiguredDisp = JSON.parse(JSON.stringify(displayConfig('DP-3', {}, {cols:64, rows:18}, true)));
assert.equal(edgeUnconfiguredDisp.fullscreen, true);
const windowedDisp = JSON.parse(JSON.stringify(displayConfig('HDMI-A-1', {'HDMI-A-1':{enabled:true, fullscreen:false, canvasCols:128, canvasRows:72}}, {cols:128, rows:72})));
assert.equal(windowedDisp.fullscreen, false);
const otherInfo = JSON.parse(JSON.stringify(screenInformationRows(mixedDesc.rows[1], {cols: 96, rows: 54})));
assert.equal(otherInfo.identity.find(r => r.label === 'Connecteur').value, 'DP-1');
assert.match(otherInfo.characteristics.find(r => r.label === 'Grille Deck adaptée').value, /96 × 54/);
for (const token of [
    'objectName: "devicesLeftListScroll"',
    'objectName: "cardDeckSwitch_"',
    'objectName: "renameDisplayBtn_"',
    'objectName: "renameDisplayInput_"',
    'objectName: "deckFullscreenSwitch"',
    'objectName: "deckZoomControl"',
    'objectName: "deckZoomBtn_"',
    'objectName: "deckZoomSlider"',
    'objectName: "applyDisplayZoom"',
    'objectName: "fitGridToScreenButton"'
]) {
    assert.ok(view.includes(token), 'DevicesView contextual/multi-Deck token: ' + token);
}
assert.ok(!view.includes('objectName: "deckModeSwitch"'), 'No duplicate deckModeSwitch in right column of DevicesView');
assert.ok(!view.includes('displayProfileCombo'), 'No per-screen profile selector in DevicesView');
assert.ok(!view.includes('objectName: "editDisplayLayoutButton"'), 'No redundant editDisplayLayoutButton in DevicesView');
assert.ok(!view.includes('objectName: "resetDevices"'), 'No legacy launch-reset banner in DevicesView');
assert.ok(!view.includes('Lancement (EDGE_OUTPUT)'), 'No legacy EDGE_OUTPUT footer banner in DevicesView');
const shellSrc = read('shell.qml');
const deckCanvasSrc = read('core/DeckCanvas.qml');
const pageListSrc = read('studio/StudioPageList.qml');
assert.match(shellSrc, /function setDisplayDeckEnabled\(/);
assert.match(shellSrc, /function setDisplayFullscreen\(/);
assert.match(shellSrc, /function setDisplayZoom\(/);
assert.match(shellSrc, /function setDisplayLabel\(/);
assert.match(shellSrc, /function activeDeckDisplayList\(/);
assert.match(shellSrc, /function editDisplayInStudio\(/);
assert.match(shellSrc, /function studioStore\(\)/);
assert.match(shellSrc, /function profileGlobalStore\(\)/);
assert.match(shellSrc, /function autoFitEmptyDisplayGrids\(\)/);
assert.match(shellSrc, /DeckSecondaryStore\s*\{\s*id:\s*secondaryStores\s*globalSource:\s*dashboard\s*\}/);
assert.match(read('studio/StudioWindow.qml'), /readonly property var globalStore:/);
assert.match(read('studio/StudioWindow.qml'), /GlobalSettings\s*\{[\s\S]*?store:\s*win\.globalStore/);
assert.match(read('studio/StudioWindow.qml'), /DrawerSettings\s*\{[\s\S]*?store:\s*win\.globalStore/);
assert.match(deckCanvasSrc, /readonly property bool chromeIndicatorsVisible:/);
assert.match(deckCanvasSrc, /function wakeChrome\(\)/);
assert.match(deckCanvasSrc, /chromeHideTimer\.interval = chromeAutoHideMs/);
assert.match(deckCanvasSrc, /onCommittedPageChanged:\s*wakeChrome\(\)/);
assert.match(deckCanvasSrc, /onKnownCountChanged:\s*wakeChrome\(\)/);
assert.match(deckCanvasSrc, /onShowOverviewButtonEnabledChanged:\s*if \(showOverviewButtonEnabled\) wakeChrome\(\)/);
assert.match(deckCanvasSrc, /onShowPageIndicatorEnabledChanged:\s*if \(showPageIndicatorEnabled\) wakeChrome\(\)/);
assert.match(deckCanvasSrc, /point\.scenePosition\.x/);
assert.match(deckCanvasSrc, /objectName:\s*"chromePointerObserver"[\s\S]*?z:\s*190[\s\S]*?PointHandler\s*\{/);
assert.match(deckCanvasSrc, /objectName:\s*"overviewEntryButton"[\s\S]*?enabled:\s*canvas\.chromeIndicatorsVisible \|\| opacity > 0\.05/);
assert.match(read('widgets/MusicPlayerWidget.qml'), /navigation\.chromeIndicatorsVisible !== false/);
assert.match(read('pages/FavoritesPage.qml'), /page\.navigation\.chromeIndicatorsVisible !== false/);
// Composite widgets (Twitch/Favorites, Video, System) must fill their widget bounds instead of forcing 1280x360 Edge aspect ratio.
const widgetHostSrc = read('widgets/WidgetHost.qml');
assert.ok(!widgetHostSrc.includes('width:1280; height:360'), 'WidgetHost must not lock composite widgets to 1280x360');
assert.match(widgetHostSrc, /FavoritesPage\s*\{[^}]*anchors\.fill:parent/);
assert.match(widgetHostSrc, /TwitchPage\s*\{[^}]*anchors\.fill:parent/);
assert.match(widgetHostSrc, /VideoPage\s*\{[^}]*anchors\.fill:parent/);
assert.match(widgetHostSrc, /SystemPage\s*\{[^}]*anchors\.fill:parent/);
assert.ok(shellSrc.indexOf('DeckSecondaryStore {') < shellSrc.indexOf('Variants {'), 'Secondary store pool lives at ShellRoot level before Variants');
assert.match(shellSrc, /Audio\.AudioRoutingService\s*\{[\s\S]*?extraStores:\s*secondaryStores\.stores[\s\S]*?extraRevision:\s*secondaryStores\.revision/);
assert.match(shellSrc, /DashboardRequirements\s*\{[\s\S]*?extraStores:\s*secondaryStores\.stores[\s\S]*?extraRevision:\s*secondaryStores\.revision/);
assert.match(shellSrc, /StudioWindow\s*\{\s*store:root\.studioStore\(\)/);
assert.match(shellSrc, /readonly property var deckStore:\s*isPrimary \? dashboard : secondaryStores\.storeFor\(deckOutputName\)/);
assert.match(shellSrc, /Loader\s*\{[\s\S]*?active:\s*!!panel\.deckStore[\s\S]*?sourceComponent:\s*DeckCanvas\s*\{/);
assert.match(shellSrc, /Loader\s*\{[\s\S]*?active:\s*!!windowedDeck\.deckStore[\s\S]*?sourceComponent:\s*DeckCanvas\s*\{/);
// Switching Studio display must never reload the primary dashboard store (prevents Twitch disconnect & audio route loss).
const editDisplayBody = shellSrc.slice(shellSrc.indexOf('function editDisplayInStudio('), shellSrc.indexOf('property var targets:'));
assert.ok(!editDisplayBody.includes('dashboard.reloadFromPath'), 'editDisplayInStudio must never reload primary dashboard');
const onDisplayLayoutReadyBody = shellSrc.slice(shellSrc.indexOf('onDisplayLayoutReady:'), shellSrc.indexOf('onDisplayGridUpdated:'));
assert.ok(!onDisplayLayoutReadyBody.includes('dashboard.reloadFromPath'), 'onDisplayLayoutReady must never reload primary dashboard');
// Top return banner removed from StudioPages (replaced by StudioPageList switcher).
const studioPagesSrc = read('studio/StudioPages.qml');
assert.ok(!studioPagesSrc.includes('secondaryDisplayBanner'), 'StudioPages must not render secondaryDisplayBanner');
assert.ok(!studioPagesSrc.includes('returnPrimaryDisplayButton'), 'StudioPages must not render returnPrimaryDisplayButton');
// AudioRoutingService aggregates secondary stores with value-stable _requestsJson so unrelated edits do not disturb live AudioOutput.
const audioRoutingSrc = read('modules/audio/AudioRoutingService.qml');
assert.match(audioRoutingSrc, /property var extraStores:\s*\[\]/);
assert.match(audioRoutingSrc, /property int extraRevision:\s*0/);
assert.match(audioRoutingSrc, /readonly property string _requestsJson:/);
assert.match(shellSrc, /DeckCanvas\s*\{/);
assert.ok(!shellSrc.includes('WlrLayer.Bottom'), 'No WlrLayer.Bottom override on PanelWindow');
assert.match(shellSrc, /function openStudioFromDeck\(fromOutput\)/);
assert.match(shellSrc, /FloatingWindow\s*\{[\s\S]*?id:\s*windowedDeck[\s\S]*?onClosed:\s*\{[\s\S]*?setDisplayDeckEnabled\(deckOutputName,\s*false/);
assert.match(deckCanvasSrc, /width:canvasRoot\.deckStore\.canvasCols\*20; height:canvasRoot\.deckStore\.canvasRows\*20/);
assert.ok(deckCanvasSrc.includes('objectName: "overviewOpenStudioButton"'), 'Overview Studio quick-escape button');
assert.ok(deckCanvasSrc.includes('objectName: "overviewToggleWindowedButton"'), 'Overview Windowed/Fullscreen quick-escape button');
assert.match(deckCanvasSrc, /event\.key === Qt\.Key_S && \(event\.modifiers & Qt\.ControlModifier\) && \(event\.modifiers & Qt\.ShiftModifier\)/);
for (const token of [
    'objectName: "pageListDeckDisplaySelector"',
    'objectName: "pageListDeckDisplayButtons"',
    'objectName: "pageListDeckDisplayCombo"',
    'objectName: "collapsedDeckDisplayButton"',
    'popupZoom: listPanel.win && Number.isFinite(listPanel.win.uiScale)'
]) {
    assert.ok(pageListSrc.includes(token), 'StudioPageList Deck display switcher token: ' + token);
}
assert.match(read('studio/StudioTabHost.qml'), /setDisplayDeckEnabled:\s*host\.setDisplayDeckEnabled/);
assert.match(read('studio/StudioTabHost.qml'), /setDisplayFullscreen:\s*host\.setDisplayFullscreen/);
assert.match(read('studio/StudioTabHost.qml'), /setDisplayZoom:\s*host\.setDisplayZoom/);
assert.ok(read('studio/StudioPreferences.qml').includes('\\/displays\\/[^/]+\\.json'), 'StudioPreferences maps per-display JSON to profile studio.ini');
assert.equal((read('studio/StudioWindow.qml').match(/^    Component\.onCompleted:/gm) || []).length, 1, 'StudioWindow single top-level Component.onCompleted');
assert.equal((deckCanvasSrc.match(/^        Component\.onCompleted:/gm) || []).length, 1, 'DeckCanvas canvas single Component.onCompleted');
console.log('PASS Devices: pool multi-écrans stable (zéro déco Twitch / routage audio préservé), sans bandeau haut, sélecteur Pages adaptatif.');

// Full i18n localization of Devices.js helpers (EN + FR) and VCP feature labels.
const i18nCtx = vm.createContext({});
vm.runInContext(read('core/I18n.js').replace(/^\.pragma library\s*/m, ''), i18nCtx);
const loadDict = rel => { const c = vm.createContext({}); vm.runInContext(read(rel).replace(/^\.pragma library\s*/m, ''), c); return c.data; };
const dicts = { en: loadDict('i18n/en.js'), fr: loadDict('i18n/fr.js') };
const tEn = (k, p, fb) => i18nCtx.translate(dicts, 'en', 'en', k, p, fb);
const tFr = (k, p, fb) => i18nCtx.translate(dicts, 'fr', 'en', k, p, fb);

assert.equal(context.status(null, tEn), 'Invalid output name');
assert.equal(context.status({status:'resolved'}, tEn), 'Unique match');
assert.equal(context.status({status:'ambiguous'}, tEn), 'Ambiguous name');
assert.equal(context.status({status:'missing'}, tEn), 'Output missing');
assert.equal(context.dimensions(null, tEn), 'Unknown dimensions');
assert.equal(context.dimensions(resolveDeck('primary','DP-3',[{...a,width:0}]).target, tEn), '? × 720 (reported by Qt)');
assert.equal(context.scanStatus({connected:2,unknownModels:0,unavailable:0}, recognized, tEn), 'Edge recognized: DP-7');
assert.equal(context.scanStatus({connected:0,unknownModels:0,unavailable:0}, {status:'missing',target:null}, tEn), 'No display detected by Qt.');
assert.equal(context.scanStatus({connected:1,unknownModels:1,unavailable:0}, {status:'missing',target:null}, tEn), 'Edge unconfirmed: some model information is unavailable.');
assert.equal(context.scanStatus({connected:1,unknownModels:0,unavailable:0}, {status:'missing',target:null}, tEn), 'No XENEON EDGE detected among models reported by Qt.');
assert.equal(context.sourceLabel('ok', tEn), 'Available');
assert.equal(context.sourceLabel('partial', tEn), 'Partial');
assert.equal(context.sourceLabel('unavailable', tEn), 'Unavailable');
assert.equal(context.sourceLabel('missing', tEn), 'Not found');
assert.equal(context.sourceLabel('timeout', tEn), 'Timed out');
assert.equal(context.sourceLabel('error', tEn), 'Error');
assert.equal(context.sourceLabel('mismatch', tEn), 'Different identity');
assert.equal(context.sourceLabel('unsupported', tEn), 'Unavailable for this session');
assert.equal(context.sourceLabel('other', tEn), 'Not queried');
assert.equal(context.valueLabel('', tEn), 'Unknown');
assert.equal(context.modeLabel(null, tEn), 'Unknown');
assert.equal(context.metric(null, '×', tEn), 'Unknown');
const enChoices = context.modeChoices([nativeMode, altMode], nativeMode.id, tEn);
assert.match(enChoices[0].label, /current · preferred/);
const enVcpOpts = JSON.parse(JSON.stringify(context.choiceFeatureOptions(colour, tEn)));
assert.deepEqual(enVcpOpts, [{value:'01', label:'0x01'}, {value:'05', label:'0x05 · current'}]);
for (const [code, enName, frName] of [
    ['10','Brightness','Luminosité'], ['12','Contrast','Contraste'], ['13','Backlight','Rétroéclairage'],
    ['16','Red gain','Gain rouge'], ['18','Green gain','Gain vert'], ['1A','Blue gain','Gain bleu'],
    ['6B','White backlight','Rétroéclairage blanc'], ['87','Sharpness','Netteté'],
    ['14','Color preset','Préréglage couleur'], ['60','Video input','Entrée vidéo']
]) {
    assert.equal(context.featureLabel({code, label:frName}, tEn), enName);
    assert.equal(context.featureLabel({code, label:frName}, tFr), frName);
}
assert.equal(context.featureLabel({code:'FF', label:'VCP FF'}, tEn), 'VCP FF');

const enOtherInfo = JSON.parse(JSON.stringify(screenInformationRows(mixedDesc.rows[1], {cols: 64, rows: 36}, tEn)));
assert.equal(enOtherInfo.identity.find(r => r.label === 'Connector').value, 'DP-1');
assert.equal(enOtherInfo.identity.find(r => r.label === 'Model (Qt)').value, 'Not provided');
assert.equal(enOtherInfo.identity.find(r => r.label === 'Interaction type').value, 'Standard display (non-touch · mouse)');
assert.equal(enOtherInfo.characteristics.find(r => r.label === 'Dimensions (Qt)').value, '1920 × 1080 px');
assert.equal(enOtherInfo.characteristics.find(r => r.label === 'Adapted Deck grid').value, '64 × 36 (1280 × 720 logical px)');

const enFullRows = informationRows(recognized.target, {
    modes:[nativeMode], currentMode:nativeMode.id, manufacturer:'Fixture',
    physicalMm:[360,110], logicalSize:[2560,720], position:[0,1800], scale:1,
    transform:'Normal', vrrSupported:true, vrrEnabled:false, maxBpc:8
}, {manufacturerId:'CRX', productCode:12345, binarySerial:42, year:2011, week:23,
    version:'1.4', digital:true, validExtensions:1, extensionCount:1, gamma:2.2},
    {bus:8,connector:'card1-DP-7',vcpVersion:'2.2'}, tEn);
assert.equal(enFullRows.identity.find(r => r.label === 'Declared manufacturer').value, 'Fixture');
assert.equal(enFullRows.identity.find(r => r.label === 'Serial number').value, 'fixture · Qt');
assert.equal(enFullRows.identity.find(r => r.label === 'Declared manufacture').value, '2011 · week 23');
assert.equal(enFullRows.identity.find(r => r.label === 'EDID').value, '1.4 · digital');
assert.equal(enFullRows.characteristics.find(r => r.label === 'Current & preferred mode').value, '2560 × 720 @ 60.266 Hz');
assert.equal(enFullRows.characteristics.find(r => r.label === 'Physical size').value, '360 × 110 mm');
assert.equal(enFullRows.characteristics.find(r => r.label === 'VRR').value, 'Supported · disabled');
assert.equal(enFullRows.characteristics.find(r => r.label === 'Maximum depth').value, '8 bits/channel');
const enQtOnlyRows = informationRows(recognized.target, null, null, null, tEn);
assert.ok(enQtOnlyRows.missing.includes('Current mode (compositor)'));
assert.ok(enQtOnlyRows.missing.includes('Declared manufacturer'));

// Custom display label helpers
assert.equal(context.cleanDisplayLabel('  Mon   Deck \n '), 'Mon Deck');
assert.equal(context.cleanDisplayLabel('a'.repeat(80)).length, 48);
assert.equal(context.displayLabel('DP-1', {'DP-1': {label: 'Bureau'}}), 'Bureau');
assert.equal(context.displayLabel('DP-1', {'DP-1': {label: 'DP-1'}}), '');
assert.equal(context.displayTitle('DP-1', {'DP-1': {label: 'Bureau'}}), 'Bureau');
assert.equal(context.displayTitle('DP-1', {}), 'DP-1');
assert.equal(context.displayConfig('DP-1', {'DP-1': {enabled: true, label: 'Bureau'}}).label, 'Bureau');
console.log('PASS Devices: localisation complète EN/FR de Devices.js (statuts, sources, modes, VCP, fiches techniques) + renommage.');
