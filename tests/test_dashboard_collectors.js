'use strict';
const assert = require('node:assert/strict');
const vm = require('node:vm');
const {read} = require('./helpers/module_sources');
const src = read('core/DashboardCollectors.qml');
const warnings = [];
const ctx = vm.createContext({needsSystem:false, needsTwitch:false, console:{warn: s => warnings.push(s)}});
for (const [,name,value] of src.matchAll(/property var (\w+): (.+)/g))
    ctx[name] = vm.runInContext(value, ctx);
for (const [fn] of src.matchAll(/function \w+\(.*?\) \{[\s\S]*?\n    \}/g))
    vm.runInContext(fn, ctx);
assert.equal(ctx.stream.status,'loading');
assert.equal(ctx.stream.message,'Connexion au collecteur…');
assert.equal(Object.keys(ctx.metrics).length,0);
assert.equal(ctx.cpuHistory.length,0);
for (let cpu=0; cpu<=60; cpu++) {
    ctx.acceptSystemLine(JSON.stringify({cpu}));
    assert.equal(ctx.metrics.cpu,cpu);
    assert.equal(ctx.cpuHistory.at(-1),cpu);
}
ctx.acceptSystemLine('{"cpu":null}');
ctx.acceptSystemLine('{"temp":23}');
assert.deepEqual([...ctx.cpuHistory], Array.from({length:60},(_,i)=>i+1));
ctx.acceptSystemLine('{');
assert.equal(ctx.metrics.temp,23);
ctx.acceptTwitchLine('{"viewers":42}');
ctx.acceptTwitchLine('invalid');
assert.equal(ctx.stream.viewers,42);
assert.equal(warnings.length,2);
const lastMetrics = ctx.metrics, lastStream = ctx.stream;
const lastHistory = ctx.cpuHistory;
for (const invalid of ['null', '[]', '42', 'true', '"text"']) {
    ctx.acceptSystemLine(invalid);
    ctx.acceptTwitchLine(invalid);
    assert.equal(ctx.metrics,lastMetrics);
    assert.equal(ctx.stream,lastStream);
}
for (const invalid of ['{"cpu":"42"}', '{"cpu":{}}', '{"cpu":1e999}']) {
    ctx.acceptSystemLine(invalid);
    assert.equal(ctx.metrics,lastMetrics);
}
assert.equal(ctx.cpuHistory,lastHistory);
assert.equal(warnings.length,15);
ctx.acceptSystemLine('{"error":"Collecte système indisponible","monitor":{}}');
assert.ok(ctx.metrics.error);
ctx.acceptTwitchLine('{"status":"error","message":"Indisponible"}');
assert.equal(ctx.stream.status,'error');
ctx.acceptSystemLine('{"temp":23}');
ctx.acceptTwitchLine('{"viewers":42}');
function worker() {
    return {writes:0, state:false, get running(){return this.state},
        set running(v){this.writes++; this.state=v}};
}
const sys = ctx.sysProc = worker(), twitch = ctx.twitchProc = worker();
function change(name, value) {
    ctx['needs'+name] = value;
    vm.runInContext(src.match(new RegExp('onNeeds'+name+'Changed: (.+)'))[1],ctx);
}
ctx.checkCollectors();
assert.equal(sys.writes+twitch.writes,0);
change('System',true);
ctx.checkCollectors();
assert.equal(sys.writes,1);
assert.equal(twitch.running,false);
change('Twitch',true);
sys.state = twitch.state = false;
ctx.checkCollectors();
assert.ok(sys.running && twitch.running);
change('System',false);
ctx.checkCollectors();
assert.ok(!sys.running && twitch.running);
change('Twitch',false);
ctx.checkCollectors();
assert.ok(!sys.running && !twitch.running);
change('System',true);
assert.equal(ctx.metrics.temp,23);
console.log('Collector parsers and simulated process transitions PASS');
