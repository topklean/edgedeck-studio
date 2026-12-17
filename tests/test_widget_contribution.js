'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const host = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname, '../widgets/WidgetContribution.js'), 'utf8'), host);
const layout = require('./helpers/layout')();
const widget = {kind:'demo_meter', view:'ui/View.qml', preview:'Preview.qml'};
const plugin = {apiVersion:1, id:'demo', services:['metrics'], widgets:[widget]};
const registry = {apiVersion:1, plugins:[plugin], errors:{other:'missing-view'}};
const resolve = (data, surface='deck') => host.resolveWidget(data, widget.kind, surface);
const deck = resolve(registry), preview = resolve(registry, 'preview');
assert.equal(deck.path, 'plugins/demo/ui/View.qml');
assert.equal(preview.path, 'plugins/demo/Preview.qml');
for (const spec of layout.catalog)
    assert.equal(host.resolveWidget(registry, spec.kind, 'deck'), null);
for (const invalid of [null, {}, {...registry,apiVersion:2}, {...registry,plugins:[plugin,plugin]}])
    assert.equal(resolve(invalid), null);
for (const view of ['../View.qml','/tmp/View.qml','file:///View.qml','ui//View.qml','a.js',null])
    assert.equal(resolve({...registry,plugins:[{...plugin,widgets:[{...widget,view}]}]}), null);
assert.equal(resolve({...registry,plugins:[{...plugin,id:'..'}]}), null);
assert.equal(resolve(registry, 'drawer'), null);
assert.equal(resolve({...registry,plugins:[{...plugin,widgets:[{...widget,preview:undefined}]}]}, 'preview'), null);
const snapshots = {metrics:{cpu:23}, stream:{title:'private'}};
const instance = {wid:'a',kind:widget.kind,active:true,settings:{color:'blue'},store:{},root:{}};
const theme = {bg:'#000'};
const first = host.widgetContext(deck,instance,theme,snapshots);
const second = host.widgetContext(deck,{...instance,wid:'b',active:false},theme,snapshots);
assert.deepEqual(Object.keys(first).sort(), ['active','kind','preview','services','settings','theme','wid']);
assert.deepEqual(Object.keys(first.services), ['metrics']);
assert.equal(first.active,true);
assert.equal(second.active,false);
assert.equal(second.wid,'b');
first.services.metrics.cpu = 0;
first.settings.color = 'red';
first.theme.bg = '#fff';
assert.equal(second.settings.color,'blue');
assert.equal(instance.settings.color,'blue');
assert.equal(snapshots.metrics.cpu,23);
assert.equal(theme.bg,'#000');
assert.equal(host.widgetContext(preview,instance,theme,snapshots).active,false);
assert.equal(host.widgetContext(deck,instance,theme,{}),null);
for (const definition of [deck,preview]) {
    for (const key of ['metrics','stream']) {
        for (const value of [null, [], 42, true, 'invalid'])
            assert.equal(host.widgetContext({...definition,services:[key]},instance,theme,{[key]:value}),null);
    }
}
assert.equal(host.widgetContext({...deck,services:['audio']},instance,theme,snapshots),null);
assert.equal(host.widgetContext(deck,{...instance,wid:''},theme,snapshots),null);
assert.equal(host.widgetContext(deck,{...instance,kind:'video'},theme,snapshots),null);
assert.throws(()=>layout.validate({...layout.defaultConfig(),widgets:[
    {wid:'a',pid:'page-1',kind:widget.kind,gx:0,gy:0,gw:4,gh:4}
]}),/Widget invalide/);
console.log('M02: resolution, isolated snapshots, passive preview and schema guard PASS');

// Exercise M01's real JSON output, including a rejected sibling. No QML execution.
const {execFileSync} = require('node:child_process');
const fixture = `
import json
from pathlib import Path
from tempfile import TemporaryDirectory
from core.plugin_registry import discover

with TemporaryDirectory() as tmp:
    root = Path(tmp)
    for name in ('valid', 'missing'):
        folder = root / name
        folder.mkdir()
        data = dict(id=name, name=name, apiVersion=1, version='1.0.0', services=['stream'],
                    widgets=[dict(kind=name, name=name, category='test', view='Display.qml',
                                  w=6, h=3, mw=1, mh=1)])
        (folder / 'plugin.json').write_text(json.dumps(data))
    (root / 'valid' / 'Display.qml').write_text('deliberately inert')
    print(json.dumps(discover(root)))
`;
const actual = JSON.parse(execFileSync('python3',['-B','-c',fixture],
    {cwd:path.resolve(__dirname,'..'), encoding:'utf8'}));
assert.deepEqual(actual.errors,{missing:'missing-view'});
assert.equal(host.resolveWidget(actual,'missing','deck'),null);
const valid = host.resolveWidget(actual,'valid','deck');
assert.equal(valid.path,'plugins/valid/Display.qml');
const ctx = host.widgetContext(valid,{wid:'x',kind:'valid',active:true},{},{stream:{viewers:10}});
assert.equal(ctx.services.stream.viewers,10);
assert.deepEqual(Object.keys(ctx.services),['stream']);
console.log('M01 -> M02: real registry with accepted and rejected contributions PASS');

const adapter = fs.readFileSync(path.join(__dirname, '../widgets/WidgetHost.qml'), 'utf8');
assert.match(adapter, /nativeKind: !!Layout\.spec\(kind\)/);
assert.match(adapter, /active: host\.nativeKind/);
assert.match(adapter, /active: !host\.nativeKind && !host\.frameless/);
assert.match(adapter, /registry: host\.contributionRegistry/);
assert.ok(!adapter.includes('demo_meter'));
const sample = JSON.parse(execFileSync('python3', ['-B', '-c',
    'import json; from pathlib import Path; from core.plugin_registry import discover; print(json.dumps(discover(Path("tests/fixtures/plugins"))))'],
    {cwd:path.resolve(__dirname,'..'), encoding:'utf8'}));
assert.deepEqual(sample.errors, {});
for (const surface of ['deck', 'preview'])
    assert.equal(resolve(sample, surface).path, 'plugins/demo/View.qml');
