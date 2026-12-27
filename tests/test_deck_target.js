'use strict';
const assert = require('node:assert/strict');
const vm = require('node:vm');
const {read} = require('./helpers/module_sources');
const layout = require('./helpers/layout')();
const api = vm.createContext({});
vm.runInContext(read('core/DeckTarget.js'), api);
const {resolveDeck} = api;
const shell = read('shell.qml');

// Execute the production binding bodies on synthetic screens, without loading QML.
function binding(name) {
    const body = shell.match(new RegExp('property var '+name+': \\{([\\s\\S]*?)\\n    \\}'));
    assert.ok(body, name);
    return new vm.Script('(function(){'+body[1]+'})()');
}
const targets = binding('targets'), editor = binding('editorScreen');
const root = {outputName:'DP-3', studioOutput:'DP-1', isDeckOutputEnabled(name){return name===this.outputName}, isDisplayFullscreen(){return true}};
const native = vm.createContext({root, profileManager:{revision:0}, Quickshell:{screens:[]}});
assert.match(shell, /Quickshell\.env\("EDGE_OUTPUT"\) \|\| "DP-3"/);
assert.match(shell, /Quickshell\.env\("EDGE_STUDIO_OUTPUT"\) \|\| "DP-1"/);
assert.match(read('core/DeckCanvas.qml'), /id:canvas\s+width:canvasRoot\.deckStore\.canvasCols\*20; height:canvasRoot\.deckStore\.canvasRows\*20/);
assert.match(shell, /Variants\s*\{\s*model:\s*root\.targets\.filter\([\s\S]*?PanelWindow/);
const edge = Object.freeze({name:'DP-3', width:2560, height:720, touch:true, privateHandle:{}});
const studio = Object.freeze({name:'DP-1', width:1920, height:1080});
const other = Object.freeze({name:'HDMI-A-1'});
function check(screens, status, expected, studioScreen) {
    native.Quickshell.screens = Object.freeze(screens);
    const deck = resolveDeck('primary', root.outputName, screens);
    assert.equal(deck.id, 'primary');
    assert.equal(deck.outputName, root.outputName);
    assert.equal(deck.status, status);
    assert.equal(deck.canvas.width, layout.COLS * 20);
    assert.equal(deck.canvas.height, layout.ROWS * 20);
    const actual = targets.runInContext(native);
    assert.equal(actual.length, expected ? 1 : 0);
    if (expected) {
        assert.equal(actual[0], expected);
        assert.equal(deck.target.name, expected.name);
    } else assert.equal(deck.target, null);
    assert.equal(editor.runInContext(native), studioScreen);
    return deck;
}
check([], 'missing', null, null);
check([other,studio], 'missing', null, studio);
check([edge], 'resolved', edge, null);
const first = check([other,edge,studio], 'resolved', edge, studio);
assert.deepEqual(JSON.parse(JSON.stringify(first.target)), {
    kind:'screen', name:'DP-3', capabilities:{width:2560,height:720,touch:null}
});
check([edge,other,{...edge,width:800}], 'ambiguous', null, other);
check([studio,{...edge,name:'dp-3'}], 'missing', null, studio);
const replacement = {...edge,width:1280,height:360};
const next = check([studio,replacement,other], 'resolved', replacement, studio);
assert.equal(next.target.capabilities.width,1280);
assert.equal(first.target.capabilities.width,2560);
next.canvas.width=1;
assert.equal(first.canvas.width,1280);
root.outputName='DP-1';
check([studio,edge], 'resolved', studio, edge);
const secondary=resolveDeck('secondary','DP-3',[studio,edge]);
assert.equal(secondary.id,'secondary');
assert.equal(secondary.target.name,'DP-3');
for (const value of [undefined,null,0,-1,Infinity,NaN,1.5,'720',true]) {
    const caps=resolveDeck('primary','DP-3',[null,{...edge,width:value}]).target.capabilities;
    assert.equal(caps.width,null);
    assert.equal(caps.height,720);
}
for (const bad of [null,undefined,'','  ',42,{},[]]) {
    assert.equal(resolveDeck(bad,'DP-3',[edge]),null);
    assert.equal(resolveDeck('primary',bad,[edge]),null);
}
assert.equal(resolveDeck('primary','DP-3',{}),null);
console.log('Deck target snapshots and simulated shell screen bindings PASS');

// Exhaust all ordered lists up to four outputs, including duplicate names.
let cases = 0;
const names = ['DP-1','DP-3','HDMI-A-1'];
function compareOutputs(screens) {
    native.Quickshell.screens = screens;
    for (const name of names) {
        root.outputName = name;
        const result = resolveDeck('primary', name, screens);
        const matches = screens.filter(screen => screen.name === name);
        const selected = targets.runInContext(native);
        assert.equal(result.status, matches.length === 0 ? 'missing' :
            matches.length === 1 ? 'resolved' : 'ambiguous');
        assert.equal(selected.length, result.target ? 1 : 0);
        if (result.target) {
            assert.equal(selected[0], matches[0]);
            assert.equal(result.target.capabilities.width, selected[0].width);
        }
        cases++;
    }
    if (screens.length < 4)
        for (const name of names)
            compareOutputs(screens.concat({name, width:1000+screens.length, height:720}));
}
compareOutputs([]);
assert.equal(cases,363);
console.log(cases+' simulated comparisons against shell targets PASS');
