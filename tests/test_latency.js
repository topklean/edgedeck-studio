'use strict';
const assert = require('node:assert/strict'), fs=require('node:fs'), vm=require('node:vm'), path=require('node:path');
const root=path.join(__dirname,'..');
const L=vm.createContext({}); require('./helpers/layout')(L);
let count=0;
function eq(a,b){assert.deepEqual(a,b);count++}
const cfg=L.defaultConfig();cfg.widgets.push({...L.findFree('favorites',[]),wid:'fav',pid:'page-1',kind:'favorites'});
for(const [input,expected] of [[undefined,'low'],[null,'low'],['stable','stable'],['low','low'],['ultra','ultra'],['bad','low'],[{},'low'],[0,'low']]){
  cfg.widgets[0].latencyProfile=input;
  const validated=L.validate(JSON.parse(JSON.stringify(cfg)));
  eq(validated.widgets[0].latencyProfile,expected);
  eq(L.validate(JSON.parse(JSON.stringify(validated))).widgets[0].latencyProfile,expected);
  eq(validated.widgets[0].gw,64);eq(validated.widgets[0].gh,18);
}
const read=f=>fs.readFileSync(path.join(root,f),'utf8');
const qml=read('modules/twitch/TwitchPlaybackController.qml');
assert.match(qml,/playbackOptions\.playbackIntent: controller\.appliedLatencyProfile === "stable" \? PlaybackOptions\.Playback : PlaybackOptions\.LowLatencyStreaming/); count++;
assert.match(qml,/playbackOptions\.probeSize: controller\.appliedLatencyProfile === "ultra" \? 524288 : controller\.appliedLatencyProfile === "low" && controller\.retryCount === 0 \? 1048576 : -1/);count++;
assert.match(qml,/target: controller\.waitingForFrame \? video\.videoSink : null/);count++;
assert.match(qml,/function onVideoFrameChanged\(\) \{ controller\.firstFrame\(\) \}/);count++;
assert.match(read('modules/twitch/TwitchChatController.qml'),/readonly property string desiredChat: \(visited \|\| activePage \|\| wantPlayback\)/);count++;
assert.match(read('shell.qml'),/DeckCanvas\s*\{/);count++;
assert.match(read('core/DeckCanvas.qml'),/latencyProfile:widget\.latencyProfile/);count++;
assert.match(read('widgets/WidgetHost.qml'),/latencyProfile:host\.latencyProfile/);count++;
assert.match(read('core/DashboardStore.qml'),/latencyProfile:x\.latencyProfile/);count++;
assert.match(read('studio/StudioWidgetProperties.qml'),/setOption\(win\.selected\.wid, "latencyProfile", profiles\[currentIndex\]\)/);count++;
console.log(`${count} checks passed (profile validation, config roundtrip and static wiring).`);

// Exercise the controller functions with process, timer and player doubles.
const timer=()=>({running:false,stop(){this.running=false},restart(){this.running=true}});
function controller(profile){
  const c=vm.createContext({latencyProfile:profile,selected:'test',quality:'best',script:'worker',
    wantPlayback:false, generation:0, resettingPlayer:false, resolveProc:{running:false},
    resolveSoon:timer(),resolveTimeout:timer(),playbackTimeout:timer(),retry:timer(),
    audio:{},player:{stop(){this.stopped=true}},timing(){}});
  vm.runInContext(qml.slice(qml.indexOf('function tr('),qml.indexOf('property string actualQuality:')),c);
  vm.runInContext(qml.slice(qml.indexOf('function stopPlayback()'),qml.indexOf('readonly property Timer resolveSoonTimer')),c);
  c.startPlayback();
  return c;
}
for(const profile of ['stable','low','ultra']){
    const c=controller(profile);
    eq(c.resolveProc.command[3],profile==='stable'?'resolve':'relay');
    c.retryPlayback('failure');
    eq(c.resolveProc.running,false);
    eq(c.resolvingGeneration,-1);
    if(profile==='stable') {eq(c.retry.running,true);continue}
    eq(c.directFallback,true);
    eq(c.resolveSoon.running,true);
    c.resolveStream();
    eq(c.resolveProc.command[3],'resolve');
    c.retryPlayback('failure');
    eq(c.retryCount,1);
    c.selected='next';
    c.startPlayback();
    eq(c.resolveProc.command[3],'relay');
    eq(c.resolveProc.command[4],'next');
    c.stopPlayback();
    eq(c.resolveProc.running,false);
    eq(c.wantPlayback,false);
    eq(c.directFallback,false);
    eq(c.retry.running,false);
}
console.log('Streamlink selection, fallback, retry, channel change and stop PASS');

// Exercise the actual parser and frame callbacks without a network or decoder.
function simulate(){
    const c=controller('low');
    c.controller=c;
    c.plays=0; c.confirmed=0;
    c.player.play=()=>c.plays++;
    c.video={clearOutput(){},videoSink:{videoSize:{width:0,height:0}}};
    c.frameConfirmed=()=>c.confirmed++;
    c.videoDiagnostic=()=>{};
    const parser=qml.match(/onRead: (line => \{[\s\S]*?\n            \})/);
    const frame=qml.match(/function firstFrame\(\) \{[\s\S]*?\n    \}/);
    vm.runInContext('this.receive='+parser[1]+';\n'+frame[0],c);
    return c;
}
const response=JSON.stringify({ok:true,relay:true,url:'mock',quality:'720p'});
{
    const c=simulate();
    c.receive(response); c.receive(response);
    eq(c.plays,1);
    eq(c.playbackTimeout.running,true);
    c.receive('{"event":"rate","bps":1234}');
    eq(c.relayBps,1234);
    c.firstFrame();
    eq(c.confirmed,0);
    c.video.videoSink.videoSize={width:1920,height:1080};
    c.firstFrame(); c.firstFrame();
    eq(c.confirmed,1);
    eq(c.playbackTimeout.running,false);
    c.stopPlayback(); c.receive(response);
    eq(c.plays,1);
    eq(c.relayBps,0);
}
{
    const c=simulate();
    c.receive('bad json');
    eq(c.directFallback,true);
    c.receive(response);
    eq(c.plays,0);
    for(const seconds of [5,10,15]){
        c.resolveStream();
        c.retryPlayback('lost');
        eq(c.retry.interval,seconds*1000);
        c.retry.stop();
    }
    c.resolveStream(); c.retryPlayback('lost');
    eq(c.wantPlayback,false);
    eq(c.retry.running,false);
}
console.log('Streamlink parser, first frame, late events and retry limits PASS');
