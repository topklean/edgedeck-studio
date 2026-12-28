'use strict';
const assert=require('node:assert/strict'), vm=require('node:vm');
const {read}=require('./helpers/module_sources');
const {execFileSync}=require('node:child_process');
const env=vm.createContext({});
vm.runInContext(read('modules/twitch/PlaybackStats.js'),env);
const page={mediaController:{bufferProgress:0.72,metaData:{
    value:k=>({15:5000000,17:59.94,27:{width:1920,height:1080}})[k],
    stringValue:k=>({14:'AAC',16:'H264'})[k]
}},sourceStarted:2000,frameStarted:4250,attemptStarted:1500,wantPlayback:true,
widgetId:'w1',quality:'best',appliedLatencyProfile:'low',retryCount:0};
function sample(){
    return Object.fromEntries(env.read(page,{contentRect:{width:960,height:540}},
        {width:960,height:600},5000,58.8,{width:1200,height:600}));
}
const s=sample();
assert.equal(s['Résolution de téléchargement'],'1920 × 1080');
assert.equal(s['Résolution de rendu'],'960 × 540');
assert.equal(s['Résolution de la fenêtre'],'1200 × 600');
assert.equal(s['FPS reçues / nominales'],'58.8 / 59.9');
assert.equal(s['Codecs'],'H264 / AAC');
assert.equal(s['Mémoire tampon'],'72 %');
assert.equal(s['Débit vidéo déclaré'],'5.00 Mbit/s');
assert.equal(s['Recherche du flux'],'0.50 s');
assert.equal(s['Connexion → première image'],'2.25 s');
assert.equal(s['Démarrage total · essai 1'],'2.75 s');
for(const label of ['Images perdues','Latence diffuseur','Estimation de la bande passante',
    'Débit de téléchargement','Identifiant de la session de jeu'])assert.equal(s[label],'n/d');
page.frameStarted=0;
page.loggedLoaded=true;
page.playingStarted=2500;
const waiting=sample();
assert.equal(waiting['Lecture Qt → première image'],'2.50 s');
assert.equal(waiting['Mémoire tampon'],'72 %');
assert.equal(waiting['Codecs'],'H264 / AAC');
assert.equal(waiting['Résolution de téléchargement'],'1920 × 1080');
assert.equal(waiting['FPS reçues / nominales'],'n/d / 59.9');
assert.equal(waiting['Résolution de rendu'],'n/d');
assert.equal(waiting['Démarrage total · essai 1'],'3.50 s …');
page.wantPlayback=false;
for(const k of ['HLS','Mémoire tampon','Codecs','Résolution de téléchargement','Recherche du flux'])
    assert.equal(sample()[k],'n/d');
const input=["[hls @ 0x123] Opening 'https://example.invalid/a.ts' for reading",
    "[https @ 0x123] Opening 'https://example.invalid/b.ts' for reading",
    "[https @ 0x123] Opening '[URL masquée]' for reading",
    "[http @ 0x123] Opening 'http://example.invalid/c.ts' for reading",
    "[hls @ 0x123] Failed to open 'https://example.invalid/segment'",
    "unrelated warning", "[EdgeDeck latency] first_video_frame"].join('\n');
const output=execFileSync('sed',['-uE','-f',require('path').join(__dirname,'../scripts/hls-console.sed')],{input,encoding:'utf8'});
assert.equal(output,"[hls @ 0x123] Failed to open '[URL masquée]'\nunrelated warning\n[EdgeDeck latency] first_video_frame");
assert.match(read('launch.sh'),/hls-console\.sed/);
assert.match(read('modules/twitch/TwitchPlaybackController.qml'),/videoStatus = (?:tr\("twitch\.playback\.resolving", null, )?"Recherche du flux…"(?:\))?\s+resolveStream\(\)/);
assert.doesNotMatch(read('modules/twitch/TwitchStats.qml'),/MediaPlayer\s*\{|\.source\b|\.url\b/);

page.wantPlayback=true;
page.relayActive=true;
page.relayBps=4567000;
assert.equal(sample()['Débit vers Qt'],'4.57 Mbit/s');
assert.equal(sample().Transport,'Streamlink · 2 segments');
page.relayActive=false;
page.directFallback=true;
assert.equal(sample().Transport,'HLS direct · repli');
assert.equal(sample()['Débit vers Qt'],'n/d');

const local=execFileSync('sed',['-uE','-f',require('path').join(__dirname,'../scripts/hls-console.sed')],
    {input:'Input from http://127.0.0.1:12345/'+'a'.repeat(48)+'.ts',encoding:'utf8'});
assert.equal(local,'Input from [relais local]');
console.log('Playback stats, guarded timings, relay rate and console PASS');
const panel=read('modules/twitch/TwitchStats.qml');
const geometry=vm.createContext({limitX:448,limitY:182,preferredX:0,preferredY:0});
vm.runInContext(panel.match(/function place\(px, py\) \{[\s\S]*?\n    \}/)[0],geometry);
for (const [x,y,a,b] of [[-60,-40,0,0],[900,500,448,182],[120,130,120,130]]) {
    geometry.place(x,y);
    assert.equal(geometry.preferredX,a);
    assert.equal(geometry.preferredY,b);
}
assert.equal((panel.match(/font.pixelSize: 18/g)||[]).length,3);
console.log('Stats panel clamping and type size PASS');
// The scale can live on the dashboard canvas even when page.scale is 1.
vm.runInContext(panel.match(/function sceneScale\(item\) \{[\s\S]*?\n    \}/)[0],geometry);
const canvas={scale:2,parent:null};
const widget={scale:1,parent:canvas};
geometry.pane={scale:1,parent:widget,width:854,height:360};
geometry.width=544;
geometry.height=288;
for(const [outer,inner,scale,x,y] of [[2,1,2,582,216],[1,1,1,310,72],[2,0.5,1,310,72]]) {
    canvas.scale=outer;
    widget.scale=inner;
    for(const key of ['viewScale','limitX','limitY']){
        const expr=panel.split('readonly property real '+key+': ')[1].split('\n')[0];
        geometry[key]=vm.runInContext(expr,geometry);
    }
    assert.equal(geometry.viewScale,scale);
    geometry.place(5000,5000);
    assert.equal(geometry.preferredX,x);
    assert.equal(geometry.preferredY,y);
    assert.equal(x*scale+geometry.width,geometry.pane.width*scale);
    assert.equal(y*scale+geometry.height,geometry.pane.height*scale);
}
console.log('Nested canvas and widget scales, exact right and bottom bounds PASS');
