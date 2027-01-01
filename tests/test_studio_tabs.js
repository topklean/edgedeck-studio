'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const {execFileSync} = require('node:child_process');
const read = file => fs.readFileSync(__dirname + '/../studio/' + file, 'utf8');
const tabs = vm.runInNewContext(read('StudioTabs.js') + '\ncontributions');
const registry = JSON.parse(execFileSync('python3', ['-B','-c',
    'import json; from pathlib import Path; from core.plugin_registry import discover; print(json.dumps(discover(Path("tests/fixtures/plugins"))))'],
    {cwd:__dirname+'/..', encoding:'utf8'}));
assert.deepEqual(registry.errors, {});
assert.equal(tabs(registry)[0].path, 'plugins/panel/Page.qml');
const panel = registry.plugins.find(p => p.id==='panel');
const sample = panel.studioTabs[0];
function resolve(tab, services=[]) {
    return tabs({apiVersion:1, plugins:[panel, { ...panel, id:'other', services, studioTabs:[tab] }]});
}
for (const id of ['pages','global','drawer','accounts','sample','../escape'])
    assert.equal(resolve({...sample,id}).length,0);
for (const view of ['../Page.qml','file:///Page.qml','bad.js','x//Page.qml'])
    assert.equal(resolve({...sample,id:'other',view}).length,0);
for (const order of [-1,1.5,'1',2147483648])
    assert.equal(resolve({...sample,id:'other',order}).length,0);
assert.equal(resolve({...sample,id:'alpha'})[0].id,'alpha');
assert.equal(resolve({...sample,id:'alpha',order:11})[0].id,'sample');
assert.equal(resolve({...sample,id:'alpha'},['audio'])[0].path,'');
assert.equal(tabs({...registry,apiVersion:2}).length,0);
const header=read('StudioHeader.qml'), win=read('StudioWindow.qml');
assert.deepEqual(Array.from(header.matchAll(/tabId: "([^"]+)"/g),m=>m[1]),['global','pages','macros','drawer','accounts']);
assert.match(header,/tabId: modelData.id/);
assert.match(win,/selected: studioHeader.currentId === modelData.id/);
assert.match(win,/contributions = Tabs.contributions\(data\)/);
assert.doesNotMatch(win+header,/sample|Page\.qml/);
console.log('M01 → M03 : découverte, ordre, rejet et branchement par ID PASS');
