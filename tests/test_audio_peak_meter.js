'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const read=f=>fs.readFileSync(__dirname+'/../'+f,'utf8');
function load(f){const c=vm.createContext({});vm.runInContext(read(f),c);return c;}
const A=load('core/Audio.js'), T=load('design/Tokens.js'), L=require('./helpers/layout')();
let n=0;function eq(a,b){assert.equal(a,b);n++;}function has(f,t){assert.ok(read(f).includes(t),f+': '+t);n++;}
let old=L.defaultConfig();delete old.globalSettings.audioPeakMeter;
eq(L.validate(old).globalSettings.audioPeakMeter,true);
for(const v of [undefined,null,0,1,'false',{},[]])eq(L.globalOption('audioPeakMeter',v),true);
for(const v of [true,false]){let c=L.defaultConfig();c.globalSettings.audioPeakMeter=v;c.globalSettings.drawerAudioOrder='["out:a"]';let saved=L.validate(JSON.parse(JSON.stringify(c)));eq(saved.schemaVersion,1);eq(saved.globalSettings.audioPeakMeter,v);eq(saved.globalSettings.drawerAudioOrder,'["out:a"]');}
for(const p of [undefined,null,NaN,Infinity,-1,0,.001,.0199,'0.5']){eq(T.audioPeakLevel(p),0);eq(T.audioPeakSegments(p),0);}
for(let i=0;i<=2000;i++){
 const p=i/1000;const level=p<.02?0:Math.min(1,p);
 eq(T.audioPeakLevel(p),level);eq(T.audioPeakSegments(p),Math.ceil(level*14));
}
for(let i=0;i<14;i++)eq(T.audioPeakInk(i),i===13?'#ef6667':i>=10?'#e6be65':'#61c997');
for(const h of [1,8,24,40,120,240]){
 const gap=Math.min(2,h/(14*3)),seg=(h-13*gap)/14;
 assert.ok(seg>=0);n++;eq(Math.round((14*seg+13*gap)*1e6),h*1e6);
}
eq(48+T.audioMeterWidth+T.audioMeterGap<=70-8,true);
const out={id:1,isStream:false,isSink:true,ready:true,name:'browser',audio:{volume:1,muted:false}};
const app={id:2,isStream:true,isSink:false,ready:true,name:'player',audio:{volume:.5,muted:false}};
const realCapture={id:3,isStream:true,isSink:true,ready:true,name:'recorder',audio:{volume:.5,muted:false},properties:{'application.name':'Quickshell'}};
const monitor={id:4,isStream:true,isSink:true,ready:true,name:'quickshell',audio:{},properties:{'application.name':'Quickshell Peak Detect','stream.monitor':'true'}};
const monitorPending={...monitor,ready:false,properties:undefined};
const monitorNamed={...monitor,name:'quickshell-peak-monitor',properties:undefined};
const monitorProps={...monitor,properties:{'media.category':'Monitor','media.name':'Peak detect','stream.monitor':true}};
for(const item of [monitor,monitorNamed,monitorProps])eq(A.isPeakMonitor(item),true);
for(const item of [out,app,realCapture,null])eq(A.isPeakMonitor(item),false);
const baseline=[out,app,realCapture];
for(const extra of [monitor,monitorPending,monitorNamed,monitorProps,null,{audio:null}])eq(A.sameNodes(A.mixerNodes([...baseline,extra]),baseline),true);
eq(A.sameNodes(A.mixerNodes([app,out]),baseline),false);
eq(A.sameNodes(A.mixerNodes([out,app]),[out,app]),true);
// Evaluate the actual audio service update function to ensure internal monitor discovery
// cannot replace the array and therefore restart Repeater delegates.
const sync=read('modules/audio/AudioService.qml').match(/function syncAudioNodes\(\) \{[\s\S]*?\n    \}/)[0];
const c=vm.createContext({AudioLogic:A,audioNodes:baseline,audioCandidates:A.mixerNodes([...baseline,monitor])});vm.runInContext(sync,c);c.syncAudioNodes();eq(c.audioNodes,baseline);
c.audioCandidates=A.mixerNodes([out,realCapture]);c.syncAudioNodes();eq(c.audioNodes,c.audioCandidates);
// Exercise the exact binding for lifecycle: hidden, disabled, muted, inactive and offscreen all stop capture.
const expr=read('widgets/AudioMixer.qml').match(/readonly property bool monitorActive: ([^\n]+)/)[1];
const active=Function('mixer','inViewport','strip','faderGroup','return '+expr);
for(let bits=0;bits<256;bits++){
 const b=i=>!!(bits&(1<<i));
 eq(active({showPeakMeter:b(0),peakActive:b(1),visible:b(2),enabled:b(3)},b(4),{usable:b(5),node:{audio:{muted:!b(6)}}},{monitorCompatible:b(7)}),bits===255);
}
for(const token of ['import Quickshell.Services.Pipewire','PwNodePeakMonitor {','enabled: faderGroup.monitorActive && (!mixer.peakBroker || peakTap.grantedNode===strip.node)','node: mixer.peakBroker ? peakTap.grantedNode : (faderGroup.monitorCompatible ? strip.node : null)','AudioLogic.peakValues(faderGroup.sharedMonitor.channels, faderGroup.sharedMonitor.peaks, mode','Design.EdgeStereoMeter {','width: 48; height: faderGroup.height','height: fader.travel','anchors.fill: parent'])has('widgets/AudioMixer.qml',token);
for(const token of ['Tokens.audioPeakSegments','Tokens.audioPeakInk','Behavior on displayedLevel','receiving ? Tokens.audioPeakSegments'])has('design/EdgeAudioMeter.qml',token);
assert.ok(!/MouseArea|TapHandler|DragHandler/.test(read('design/EdgeAudioMeter.qml')));n++;
has('widgets/WidgetHost.qml','peakActive:host.activePage');has('modules/audio/AudioService.qml','objects: audioService.trackedAudioNodes');has('modules/audio/AudioService.qml','onAudioCandidatesChanged: syncAudioNodes()');has('core/DashboardStore.qml','audioPeakMeter:globalSettings.audioPeakMeter');has('studio/AppearanceSettings.qml','setGlobal("audioPeakMeter", checked)');
// Numeric enum fixtures represent channel identities, not channel count. Test the actual QML guard.
const enumValues={Mono:2,FrontLeft:3,FrontRight:4};
const compatibleExpr=read('widgets/AudioMixer.qml').match(/readonly property bool monitorCompatible: ([^\n]+)/)[1];
const compatible=Function('strip','AudioLogic','PwAudioChannel','return '+compatibleExpr);
const nodeExpr=read('widgets/AudioMixer.qml').match(/node: (faderGroup.monitorCompatible [^\n]+)/)[1];
const monitorNode=Function('strip','faderGroup','return '+nodeExpr);
const grantExpr=read('widgets/AudioMixer.qml').match(/enabled: (faderGroup.monitorActive &&[^\n]+)/)[1];
const granted=Function('strip','faderGroup','mixer','peakTap','return '+grantExpr);
const grantNodeExpr=read('widgets/AudioMixer.qml').match(/node: (mixer.peakBroker \?[^\n]+)/)[1];
const nativeNode=Function('strip','faderGroup','mixer','peakTap','return '+grantNodeExpr);
for (const active of [true,false]) for (const broker of [null,{}]) for (const owns of [true,false]) {
 const strip={node:out},group={monitorActive:active,monitorCompatible:true},mixer={peakBroker:broker},tap={grantedNode:owns?out:null};
 eq(granted(strip,group,mixer,tap),active&&(!broker||owns));
 eq(nativeNode(strip,group,mixer,tap),broker?tap.grantedNode:out);
}
for(const [channels,wanted] of [[undefined,false],[null,false],[[],false],[[2],true],[[3,4],true],[[4,3],true],[[4096,4097,4098,4099],false],[[4096],false],[[4096,4097],false],[[3,4096],false],[[3],false],[[4],false],[[3,3],false],[[0],false],[[1],false],[[3,4,5,6,7,8],false],[["3","4"],false]]) {
 const node={audio:{channels,volume:0.73,muted:false}};
 const strip={usable:true,node};
 eq(compatible(strip,A,enumValues),wanted);
 eq(monitorNode(strip,{monitorCompatible:wanted}),wanted?node:null);
 eq(active({showPeakMeter:true,peakActive:true,visible:true,enabled:true},true,strip,{monitorCompatible:wanted}),wanted);
 eq(node.audio.volume,.73);eq(node.audio.muted,false);
}
eq(compatible({usable:false,node:null},A,enumValues),false);
eq(A.peakChannelsSupported([3,4],undefined,3,4),false);
eq(A.peakChannelsSupported([3,4],2,3,3),false);
has('widgets/AudioMixer.qml','mode: faderGroup.monitorCompatible ? strip.node.audio.channels.length : 0');
has('widgets/AudioMixer.qml','levels: active && faderGroup.sharedMonitor ? AudioLogic.peakValues');
for(const token of ['mode === 0 || (active && !validSample)','meter.levels[channel.index]','receiving: meter.active && meter.validSample','mode === 1 ? "M"','Tokens.audioMeterChannelWidth'])has('design/EdgeStereoMeter.qml',token);
eq(T.audioMeterSegments,14);eq(T.audioMeterWidth,2*T.audioMeterChannelWidth+T.audioMeterChannelGap);
for(const [channels,peaks,mode,want] of [
 [[3,4],[.9,.2],2,[.9,.2]],[[4,3],[.2,.9],2,[.9,.2]],[[3,4],[0,.8],2,[0,.8]],[[3,4],[.8,0],2,[.8,0]],[[2],[.4],1,[.4]],[[2],[0],1,[0]],
 [[3,4],[.7],2,[]],[[3,4],[.7,.2,.1],2,[]],[[3,4],[NaN,.2],2,[]],[[3,4],[.5,-1],2,[]],[[3,4],[.5,Infinity],2,[]],[[3,4],[".5",.2],2,[]],[[4,3],[.3,.8],1,[]],[[2],[.5],2,[]],[[3,3],[.3,.8],2,[]],[[4096,4097],[.3,.8],2,[]],[[],[],0,[]],[null,null,2,[]]
])eq(JSON.stringify(A.peakValues(channels,peaks,mode,2,3,4)),JSON.stringify(want));
for(const [channels,peaks,mode,vol,want] of [
 [[3,4],[.8,.4],2,1,[.8,.4]],[[3,4],[.8,.4],2,.5,[.4,.2]],[[3,4],[.8,.4],2,0,[0,0]],[[3,4],[.8,.4],2,1.5,[.8,.4]],[[3,4],[.8,.4],2,-0.2,[0,0]],
 [[4,3],[.2,.8],2,.5,[.4,.1]],[[2],[.8],1,.25,[.2]],[[2],[.8],1,0,[0]],[[3,4],[.8,.4],2,NaN,[]],[[3,4],[.8,.4],2,Infinity,[]],[[3,4],[.8,.4],2,"0.5",[]]
])eq(JSON.stringify(A.peakValues(channels,peaks,mode,2,3,4,vol)),JSON.stringify(want));
has('widgets/AudioMixer.qml','PwAudioChannel.FrontRight, fader.level)');
has('modules/audio/waveform/AudioWaveformWidget.qml','PwAudioChannel.FrontRight,node.audio.volume)');
has('studio/StudioAudioPreview.qml','.map(v => v * strip.fraction)');
for(const [channels,mode] of [[[2],1],[[3,4],2],[[4,3],2],[[4096,4097],0],[[],0]])eq(A.peakMode(channels,2,3,4),mode);
eq((read('widgets/AudioMixer.qml').match(/PwNodePeakMonitor\s*\{/g)||[]).length,1);
// Unsupported tracks remain visible and reorderable; the guard is only for capture.
const aux={...out,name:'aux-virtual',audio:{channels:[4096,4097,4098,4099],volume:.7,muted:false}};
eq(A.mixerNodes([aux])[0],aux);eq(A.visible([aux],'[]',true,true,true,'')[0],aux);
console.log(n+' assertions vumetres: niveaux, segments, filtrage des flux internes, cycle de vie, configuration et raccordements statiques');
