'use strict';
const assert = require('node:assert/strict');
const vm = require('node:vm');
const {execFileSync} = require('node:child_process');
const {read} = require('./helpers/module_sources');
const surface = read('lab/LabSurface.qml');
const snapshots = vm.runInNewContext(surface.match(/snapshots: (\(\{[\s\S]*?\}\))/)[1]);
const widget = vm.createContext({});
vm.runInContext(read('widgets/WidgetContribution.js'), widget);
const tabs = vm.runInNewContext(read('studio/StudioTabs.js')+'\ncontributions');
const [active, preview, tab] = JSON.parse(execFileSync('python3',['-B','-c',`
import json
from scripts.lab import ROOT, select
root = ROOT / 'tests/fixtures'
print(json.dumps([select(root, mode, 'demo_meter') for mode in ('widget','preview')]
                 + [select(root, 'tab', 'sample')]))
`], {cwd:__dirname+'/..',encoding:'utf8'}));
assert.equal(tabs(tab.registry)[0].path,'plugins/panel/Page.qml');
assert.equal(tabs(active.registry).length,0);
for (const config of [active,preview]) {
    const passive = config.mode === 'preview';
    const def = widget.resolveWidget(config.registry,config.key,passive ? 'preview':'deck');
    assert.equal(def.path,'plugins/demo/View.qml');
    const instance = {wid:'lab-1',kind:config.key,active:true};
    const context = widget.widgetContext(def,instance,{},snapshots);
    assert.equal(context.active,!passive);
    assert.equal(context.preview,passive);
    assert.deepEqual(Object.keys(context.services),['metrics']);
    assert.equal(context.services.metrics.cpu,42);
    context.services.metrics.cpu = 10;
    assert.equal(snapshots.metrics.cpu,42);
    const stream = widget.widgetContext({...def,services:['stream']},instance,{},snapshots);
    assert.deepEqual(Object.keys(stream.services),['stream']);
    assert.equal(stream.services.stream.viewers,17);
}
// Evaluate the actual loader URL expressions with directory URLs normalized
// by Qt either with or without a trailing slash (production root or fixtures).
for (const [file, path] of [['widgets/ContributionHost.qml','plugins/demo/View.qml'],
                            ['studio/StudioTabHost.qml','plugins/panel/Page.qml']]) {
    const [, expression] = read(file).match(/setSource\(([^\n]+), \{/);
    for (const root of ['file:///tmp/edge%20deck', 'file:///tmp/edge%20deck/tests/fixtures']) {
        for (const suffix of ['', '/']) {
            const url = vm.runInNewContext(expression, {
                host: {projectRoot: root + suffix, definition: {path}}
            });
            assert.equal(url, root + '/' + path);
        }
    }
}
assert.doesNotMatch(surface + read('lab.qml'), /\b(?:Process|DashboardStore|MediaPlayer|TwitchAccount|AudioService|DashboardCollectors)\s*\{/);
console.log('Lab: M01 selection, M02 projections, M03 tab and passive preview PASS (simulated)');
