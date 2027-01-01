'use strict';
const assert = require('node:assert/strict');
const vm = require('node:vm');
const {read} = require('./helpers/module_sources');
const src = read('core/DashboardCollectors.qml');
const warnings = [];
const commandEvents = [];
const ctx = vm.createContext({needsSystem:false, needsTwitch:false, needsObs:false, useCoreObs:false, useCoreMonitor:false, coreDaemon:null, obsBusy:false, obsCommandError:"", obsCommandFinished:(ok, message) => commandEvents.push({ok, message}), console:{warn: s => warnings.push(s)}});
for (const [fn] of src.matchAll(/^    function \w+\([^)]*\) \{[\s\S]*?\n    \}/gm))
    vm.runInContext(fn, ctx);
for (const [,name,value] of src.matchAll(/property var (\w+): (.+)/g))
    ctx[name] = vm.runInContext(value, ctx);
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
ctx.acceptObsLine('{"status":"live","obs_connected":true,"streaming":true,"bitrate_kbps":6000,"fps":60,"scenes":["Intro","Jeu"],"current_scene":"Jeu","scene_items":{"Jeu":[{"id":12,"name":"Webcam","enabled":true}]},"source_filters":{"Webcam":[{"name":"Flou","enabled":true,"kind":"blur"}]}}');
ctx.acceptObsLine('invalid');
assert.equal(ctx.obs.bitrate_kbps,6000);
assert.equal(ctx.obs.fps,60);
assert.deepEqual([...ctx.obs.scenes],['Intro','Jeu']);
assert.equal(warnings.length,3);
const lastMetrics = ctx.metrics, lastStream = ctx.stream, lastObs = ctx.obs;
const lastHistory = ctx.cpuHistory;
for (const invalid of ['null', '[]', '42', 'true', '"text"']) {
    ctx.acceptSystemLine(invalid);
    ctx.acceptTwitchLine(invalid);
    ctx.acceptObsLine(invalid);
    assert.equal(ctx.metrics,lastMetrics);
    assert.equal(ctx.stream,lastStream);
    assert.equal(ctx.obs,lastObs);
}
for (const invalid of ['{"cpu":"42"}', '{"cpu":{}}', '{"cpu":1e999}']) {
    ctx.acceptSystemLine(invalid);
    assert.equal(ctx.metrics,lastMetrics);
}
for (const invalid of ['{"bitrate_kbps":"6000"}', '{"bitrate_kbps":1e999}', '{"fps":"60"}', '{"fps":1e999}', '{"scenes":"bad"}', '{"scenes":[1]}', '{"scene_items":[]}', '{"scene_items":{"Jeu":"bad"}}', '{"scene_items":{"Jeu":[{"id":"x","name":"Webcam","enabled":true}]}}', '{"source_filters":[]}', '{"source_filters":{"Webcam":"bad"}}', '{"source_filters":{"Webcam":[{"name":"Flou","enabled":"yes"}]}}']) {
    ctx.acceptObsLine(invalid);
    assert.equal(ctx.obs,lastObs);
}
assert.equal(ctx.cpuHistory,lastHistory);
assert.equal(warnings.length,33);
const sentObs = [];
ctx.obsProc = {running:true, write(s){sentObs.push(JSON.parse(s));}};
assert.equal(ctx.switchObsScene(''),false);
// Already-active scene must not send a command.
assert.equal(ctx.switchObsScene('Jeu'),false);
assert.equal(ctx.obsBusy,false);
assert.equal(sentObs.length,0);
assert.equal(ctx.switchObsScene('Intro'),true);
assert.equal(ctx.obsBusy,true);
assert.deepEqual(sentObs[0],{action:'set_scene',scene:'Intro'});
assert.equal(ctx.switchObsScene('Pause'),false);
ctx.acceptObsLine('{"type":"obs_command","ok":true,"current_scene":"Intro"}');
assert.equal(ctx.obs.current_scene,'Intro');
assert.equal(ctx.obsCommandError,'');
assert.equal(ctx.obsBusy,false);
assert.equal(ctx.switchObsScene('Missing'),true);
ctx.acceptObsLine('{"type":"obs_command","ok":false,"message":"Refusé"}');
assert.equal(ctx.obsCommandError,'Refusé');
assert.equal(ctx.obsBusy,false);
assert.equal(ctx.setObsSceneItem('','Webcam',false),false);
assert.equal(ctx.setObsSceneItem('Jeu','',false),false);
assert.equal(ctx.setObsSceneItem('Jeu','Webcam','yes'),false);
assert.equal(ctx.setObsSceneItem('Jeu','Webcam',false),true);
assert.equal(ctx.obsBusy,true);
assert.deepEqual(sentObs.at(-1),{action:'set_scene_item',scene:'Jeu',source:'Webcam',enabled:false});
ctx.acceptObsLine('{"type":"obs_command","ok":true,"scene":"Jeu","source":"Webcam","item_id":12,"enabled":false}');
assert.equal(ctx.obs.scene_items.Jeu[0].enabled,false);
assert.equal(ctx.obsBusy,false);
assert.equal(ctx.toggleObsSceneItem('Jeu','Webcam'),true);
assert.equal(ctx.obsBusy,true);
assert.deepEqual(sentObs.at(-1),{action:'toggle_scene_item',scene:'Jeu',source:'Webcam'});
ctx.acceptObsLine('{"type":"obs_command","ok":true,"scene":"Jeu","source":"Webcam","item_id":12,"enabled":true}');
assert.equal(ctx.obs.scene_items.Jeu[0].enabled,true);
assert.equal(ctx.obsBusy,false);
assert.equal(ctx.setObsSourceFilter('','Flou',false),false);
assert.equal(ctx.setObsSourceFilter('Webcam','',false),false);
assert.equal(ctx.setObsSourceFilter('Webcam','Flou','no'),false);
assert.equal(ctx.setObsSourceFilter('Webcam','Flou',false),true);
assert.equal(ctx.obsBusy,true);
assert.deepEqual(sentObs.at(-1),{action:'set_source_filter',source:'Webcam',filter:'Flou',enabled:false});
ctx.acceptObsLine('{"type":"obs_command","ok":true,"source":"Webcam","filter":"Flou","enabled":false}');
assert.equal(ctx.obs.source_filters.Webcam[0].enabled,false);
assert.equal(ctx.obsBusy,false);
assert.equal(ctx.toggleObsSourceFilter('Webcam','Flou'),true);
assert.equal(ctx.obsBusy,true);
assert.deepEqual(sentObs.at(-1),{action:'toggle_source_filter',source:'Webcam',filter:'Flou'});
ctx.acceptObsLine('{"type":"obs_command","ok":true,"source":"Webcam","filter":"Flou","enabled":true}');
assert.equal(ctx.obs.source_filters.Webcam[0].enabled,true);
assert.equal(ctx.obsBusy,false);
assert.equal(commandEvents.length,6);
assert.equal(commandEvents.at(-1).ok,true);
ctx.needsObs = true;
assert.equal(ctx.reconnectObs(),true);
assert.deepEqual(sentObs.at(-1),{action:'reconnect'});
ctx.needsObs = false;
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
const sys = ctx.sysProc = worker(), twitch = ctx.twitchProc = worker(), obs = ctx.obsProc = worker();
function change(name, value) {
    ctx['needs'+name] = value;
    vm.runInContext(src.match(new RegExp('onNeeds'+name+'Changed: (\\{[\\s\\S]*?\\n    \\}|.+)'))[1],ctx);
}
ctx.checkCollectors();
assert.equal(sys.writes+twitch.writes+obs.writes,0);
change('System',true);
ctx.checkCollectors();
assert.equal(sys.writes,1);
assert.equal(twitch.running,false);
assert.equal(obs.running,false);
change('Twitch',true);
change('Obs',true);
sys.state = twitch.state = obs.state = false;
ctx.checkCollectors();
assert.ok(sys.running && twitch.running && obs.running);
change('System',false);
ctx.checkCollectors();
assert.ok(!sys.running && twitch.running && obs.running);
change('Twitch',false);
change('Obs',false);
ctx.checkCollectors();
assert.ok(!sys.running && !twitch.running && !obs.running);
change('System',true);
assert.equal(ctx.metrics.temp,23);
console.log('Collector parsers and simulated process transitions PASS');
