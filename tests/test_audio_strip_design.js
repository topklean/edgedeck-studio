'use strict';
const assert = require('node:assert/strict'), fs = require('node:fs'), vm = require('node:vm');
const read = f => fs.readFileSync(__dirname+'/../'+f,'utf8');
function load(f){const c=vm.createContext({});vm.runInContext(read(f),c);return c;}
const L=require('./helpers/layout')(), A=load('core/Audio.js'), T=load('design/Tokens.js');
let n=0;function eq(a,b){assert.equal(a,b);n++;}function has(f,t){assert.ok(read(f).includes(t),f+': '+t);n++;}
let old=L.defaultConfig();delete old.globalSettings.audioStripWidth;
eq(L.validate(old).globalSettings.audioStripWidth,0);
for(const v of [undefined,null,NaN,Infinity,'90',{},[],false,0])eq(L.globalOption('audioStripWidth',v),0);
for(const [v,w] of [[-1,70],[69,70],[70,70],[99.7,100],[150,150],[151,150]])eq(L.globalOption('audioStripWidth',v),w);
for(let v=70;v<=150;v++){
  const cfg=L.defaultConfig();cfg.globalSettings.audioStripWidth=v;cfg.globalSettings.drawerAudioSelection='["out:browser"]';
  const saved=L.validate(JSON.parse(JSON.stringify(cfg)));
  eq(saved.schemaVersion,1);eq(saved.globalSettings.audioStripWidth,v);eq(saved.globalSettings.drawerAudioSelection,'["out:browser"]');
  for(const w of [0,70,200,500,1180,2560])for(const count of [0,1,2,6,13,64]){
    const historic=Math.max(70,Math.min(112,(w-5*Math.max(0,count-1))/Math.max(1,count)));
    eq(T.audioStripWidth({},w,count),historic);eq(T.audioStripWidth({audioStripWidth:0},w,count),historic);
    eq(T.audioStripWidth({audioStripWidth:v},w,count),v);
    const content=Math.max(w,v*count+Math.max(0,count-1)*5);
    eq(A.scrollOffset(999999,0,content,w),content-w);
    eq(A.scrollOffset(0,999,content,w),0);
  }
}
for(const theme of L.themes)for(const weight of ['original','thin','bold'])for(const color of ['accent','text','muted'])for(const glyph of ['volume-on','volume-off']){
  const app={...theme,iconWeight:weight,iconColor:color};
  assert.ok(fs.existsSync(__dirname+'/../pages/icons/'+T.iconPath(app,glyph)));n++;
  eq(T.iconInk(app,theme.text),theme[color]);
}
const mixer=read('widgets/AudioMixer.qml');
const action=mixer.match(/onClicked: if \(strip\.usable\) strip\.node\.audio\.muted = !strip\.node\.audio\.muted/)[0].replace('onClicked: ','');
for(const usable of [true,false])for(const muted of [true,false]){
 const audio={muted,volume:.66};vm.runInNewContext(action,{strip:{usable,node:{audio}}});eq(audio.muted,usable?!muted:muted);eq(audio.volume,.66);
}
for(const token of ['width: Tokens.audioStripWidth(mixer.theme, scroll.width, mixer.visibleNodes.length, strips.spacing)','AudioMuteButton {','muted: strip.usable && strip.node.audio.muted','enabled: strip.usable','Layout.preferredHeight: 28','onContentWidthChanged: contentX = AudioLogic.scrollOffset','onWidthChanged: contentX = AudioLogic.scrollOffset','interactive: mixer.frameless && contentWidth > width + 1'])has('widgets/AudioMixer.qml',token);
for(const token of ['control.muted ? "volume-off" : "volume-on"','Accessible.name: actionLabel','hoverEnabled: true','Design.EdgeButtonFace','Tokens.iconSizeFor','muted ? "muted"','pressed: control.down'])has('widgets/AudioMuteButton.qml',token);
for(const token of ['from: 70; to: 150; stepSize: 1','onMoved: if (!pressed) settings.store.setGlobal("audioStripWidth", Math.round(value))','onPressedChanged: if (!pressed && enabled) settings.store.setGlobal("audioStripWidth", Math.round(value))','onClicked: settings.store.setGlobal("audioStripWidth",0)','stripWidth:stripWidthSlider.value','audioStripWidth:0'])has('studio/AppearanceSettings.qml',token);
has('studio/StudioAudioPreview.qml','width: sample.stripWidth');
has('studio/StudioAudioPreview.qml','Widgets.AudioMuteButton');
has('studio/StudioAudioPreview.qml','onClicked:strip.muted=!strip.muted');
has('core/DashboardStore.qml','audioStripWidth:globalSettings.audioStripWidth');
console.log(n+' assertions largeur audio, migration, bornes du scroll, icones et action mute (JS/statique)');
