'use strict';
// Exercise the actual service's JS expressions, not a second implementation.
// This harness is not a QML engine or a PipeWire integration test.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const read = f => fs.readFileSync(__dirname + '/../' + f, 'utf8');
const shell = read('shell.qml');
const service = read('modules/audio/AudioService.qml');
const A = vm.createContext({});
vm.runInContext(read('core/Audio.js'), A);
let count = 0;
function eq(a, b, message) { assert.equal(a, b, message); count++; }
function ok(v, message) { assert.ok(v, message); count++; }
function has(s, t) { ok(s.includes(t), t); }
const discovery = service.match(/readonly property var trackedAudioNodes: \{([\s\S]*?)\n    \}/)[1];
const discover = Function('Pipewire', discovery);
const candidate = service.match(/readonly property var audioCandidates: ([^\n]+)/)[1];
const filter = Function('AudioLogic', 'trackedAudioNodes', 'return ' + candidate);
const sync = service.match(/function syncAudioNodes\(\) \{[\s\S]*?\n    \}/)[0];
const key = service.match(/function audioKey\(node\) \{[^\n]*\}/)[0];
const c = vm.createContext({AudioLogic: A, audioNodes: [], audioCandidates: []});
vm.runInContext(sync + '\n' + key, c);
const apply = nodes => {
    const tracked = discover({nodes:{values:nodes}});
    c.audioCandidates = filter(A, tracked);
    c.syncAudioNodes();
    return tracked;
};
const out = {id: 1, name: 'hw', isSink: true, isStream: false, audio: {volume: .42, muted: false}};
const input = {id: 2, name: 'mic', isSink: false, isStream: false, audio: {volume: .7, muted: true}};
const app = {id: 3, name: 'player', isSink: false, isStream: true, ready: false, audio: {volume: .5, muted: false}};
const monitor = {id: 4, name: 'quickshell-peak-monitor', isSink: true, isStream: true, ready: false, audio: {}};
const aux = {id: 5, name: 'aux', isSink: true, isStream: false, audio: {channels:[4096,4097], volume:.6, muted:false}};
const empty = c.audioNodes;
apply([]); eq(c.audioNodes, empty, 'empty model must be stable');
const tracked = apply([null, {audio:null}, {}, out, input, app, monitor, aux]);
eq(tracked.length, 5); eq(tracked[2], app, 'track unready streams before filtering'); eq(tracked[3], monitor);
eq(c.audioNodes.length, 3); eq(c.audioNodes[0], out); eq(c.audioNodes[1], input); eq(c.audioNodes[2], aux);
const initial = c.audioNodes;
monitor.ready = true; apply([out,input,app,monitor,aux]); eq(c.audioNodes, initial, 'ready monitor must not reset delegates');
apply([out,input,app,aux]); eq(c.audioNodes, initial, 'monitor removal must not reset delegates');
app.ready = true; apply([out,input,app,aux]); eq(c.audioNodes.length, 4); eq(c.audioNodes[2], app);
const ready = c.audioNodes;
app.audio.volume = .8; apply([out,input,app,aux]); eq(c.audioNodes, ready, 'volume change must preserve array identity'); eq(c.audioNodes[2].audio.volume, .8);
app.audio.muted = true; apply([out,input,app,aux]); eq(c.audioNodes, ready); eq(c.audioNodes[2].audio.muted, true);
apply([input,out,app,aux]); eq(c.audioNodes[0], input); ok(c.audioNodes !== ready, 'order changes must propagate');
const replacement = {...out,id:42,audio:{...out.audio}};
apply([input,replacement,app,aux]); eq(c.audioNodes[1], replacement, 'new object with same key must replace stale reference');
eq(c.audioKey(out), c.audioKey(replacement)); eq(c.audioKey(out),'out:hw'); eq(c.audioKey(input),'in:mic'); eq(c.audioKey(app),'app:player');
eq(c.audioKey({...app,isSink:true}),'capture:player'); eq(out.audio.volume,.42); eq(input.audio.muted,true); eq(aux.audio.volume,.6);
apply([]); eq(c.audioNodes.length,0); const disconnected = c.audioNodes; apply([]); eq(c.audioNodes,disconnected);
apply([replacement]); eq(c.audioNodes[0], replacement, 'reconnect must restore catalogue');
// Static wiring / single owner. No fake Qt or hardware success is inferred.
has(shell, 'import "modules/audio" as Audio');
eq((shell.match(/\bAudio\.AudioService\s*\{/g)||[]).length,1);
has(shell,'property alias audioNodes: audioService.audioNodes');
has(shell,'function audioKey(node) { return audioService.audioKey(node) }');
ok(!/Pipewire\.nodes|PwObjectTracker|AudioLogic\.mixerNodes/.test(shell),'no second tracker in shell');
eq((service.match(/\bPwObjectTracker\s*\{/g)||[]).length,1);
has(service,'objects: audioService.trackedAudioNodes'); has(service,'onAudioCandidatesChanged: syncAudioNodes()'); has(service,'Component.onCompleted: syncAudioNodes()');
for(const f of ['widgets/WidgetHost.qml','core/WidgetDrawer.qml','studio/DrawerSettings.qml','studio/StudioWidgetProperties.qml']) has(read(f),'service.audioNodes');
has(read('widgets/WidgetHost.qml'),'keyFor:host.service.audioKey');
has(read('studio/StudioWidgetProperties.qml'),'service.audioKey(modelData)');
console.log(count + ' assertions service audio : decouverte, identites, ready, moniteurs, hotplug simule et facade statique');
