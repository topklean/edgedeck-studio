'use strict';
// Regression for the real style bindings, not a Qt render test.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const {Tokens, expandDesign} = require('./helpers/design_tokens');
const root = path.join(__dirname,'..');
const read = f => fs.readFileSync(path.join(root,f),'utf8');
let count=0;
function eq(a,b,msg){assert.equal(a,b,msg);count++;}
function ok(v,msg){assert.ok(v,msg);count++;}
function has(s,x){ok(s.includes(x),x);}
// Freeze the reference visual defaults, not user-configurable monitor values.
const expected = {widgetRadius:7,sectionRadius:8,cardRadius:12,buttonRadius:8,compactRadius:4,menuRadius:6,settingsRadius:10,avatarRadius:5,borderWidth:1,
    toolbarWidth:472,toolbarHeight:48,toolbarRadius:12,toolbarPadding:4,toolbarSpacing:4,toolbarOpacity:.9,toolbarBorderOpacity:.65,iconButtonSize:40,iconSize:20,
    selectorAvatarSize:30,selectorFont:18,favoriteRowHeight:36,favoriteAvatarSize:24,favoriteFont:16,favoriteSpacing:6,offlineNameOpacity:.65,offlineAvatarOpacity:.5,liveColor:'#56d6a0',
    fadeMs:180,drawerMs:220,drawerRadius:18,drawerRim:3,drawerCloseRadius:9,rimRadius:12,rimThickness:2,audioCoqueRadius:14,audioStripRadius:5,
    audioCoqueStripRadius:9,audioHandleRadius:4,audioCoqueHandleRadius:6,audioHandleWidth:34,audioHandleHeight:20,audioTrackWidth:7,audioTrackRadius:4,progressRadius:3,
    studioHeadingFont:15,studioSmallFont:12,studioTabRadius:6,studioTabMinRadius:5, chatKeyboardHeight:162, chatKeyboardOpacity:.60, chatKeyboardKeyOpacity:.88, studioAudioOptionHeight:44, studioAudioOptionFont:13, studioAudioMaxRows:7,studioTrackRowHeight:44,studioTrackIndicatorSize:24,studioTrackFont:15};
for(const [k,v] of Object.entries(expected)) eq(Tokens[k],v,k);
const layout = vm.createContext({}); require('./helpers/layout')(layout);
eq(layout.themes.length,16);
// All palette roles and original-theme overrides remain identical to v0.4.0.
for(const theme of [null,undefined,...layout.themes]) for(const role of Object.keys(layout.themes[0]).filter(k=>k!=='name')) {
    const original='#123456';
    eq(Tokens.shade(theme,original,role),!theme||theme.name==='EdgeDeck Original'?original:theme[role],role);
}
for(const f of ['pages/VideoPage.qml','pages/SystemPage.qml','pages/TwitchPage.qml','pages/FavoritesPage.qml','components/MetricCard.qml']) has(read(f),'return Tokens.shade(theme, original, role)');
const face=read('design/EdgeButtonFace.qml');
const colorExpr=face.match(/^    color: (.+)$/m)[1];
const button=Function('selectedFirst','selected','pressed','selectedColor','pressedColor','restColor','return ('+colorExpr+')');
for(const selectedFirst of [true,false]) for(const selected of [true,false]) for(const pressed of [true,false]) {
    const old=selectedFirst?(selected?'selected':pressed?'pressed':'normal'):(pressed?'pressed':selected?'selected':'normal');
    eq(button(selectedFirst,selected,pressed,'selected','pressed','normal'),old,'button state precedence');
}
const textButton=read('modules/twitch/DeckButton.qml'),iconButton=read('modules/twitch/DeckIconButton.qml'),drawer=read('core/WidgetDrawer.qml');
for(const q of [textButton,iconButton,drawer]) has(q,'background: Design.EdgeButtonFace {');
for(const x of ['selectedFirst: true','selected: control.selectedMode','pressed: control.down','selectedColor: page.shade("#63e6e2","accent")','pressedColor: page.shade("#334762","border")','faceTone: page.shade("#253248","surface")','property real faceOpacity: 1','faceTone.a * faceOpacity','normalColor: control.translucentFace','strokeColor: control.activeFocus'])has(textButton,x);
for(const x of ['selected: iconControl.selectedMode','pressed: iconControl.down','normalColor: "transparent"','selectedColor: page.shade("#23454e","surface")','strokeWidth: iconControl.activeFocus ? 1 : 0','source: page.iconSource(iconControl.glyph)'])has(iconButton,x);
ok(!iconButton.includes('selectedFirst: true'),'icon pressed takes precedence');
const track=read('design/EdgeSliderTrack.qml');
const widthFn=Function('track','parent','return ('+track.match(/^        width: (.+)$/m)[1]+')');
const heightFn=Function('track','parent','return ('+track.match(/^        height: (.+)$/m)[1]+')');
for(const vertical of [false,true])for(const w of [7,30,112])for(const h of [5,24,80,300])for(let i=0;i<=100;i++){
    const fraction=i/100, parent={width:w,height:h};
    eq(widthFn({vertical,fraction},parent),vertical?w:w*fraction,'fill width');
    eq(heightFn({vertical,fraction},parent),vertical?h*fraction:h,'fill height');
}
const audio=read('widgets/AudioMixer.qml');
for(const x of ['Design.EdgeSliderTrack {','vertical: true','fraction: fader.level','Design.EdgeSliderHandle {','markColor: mixer.theme.sliderStyle === "muted" ? mixer.theme.bg : mixer.theme.panel','height - handleHeight','SwipeLogic.faderLevel(y, height, handleHeight)','onReleased: mouse =>','if (axis === 0) fader.setAt(mouse.y)'])has(audio,x);
const swipe=vm.createContext({});vm.runInContext(read('core/Swipe.js'),swipe);
for(const handleHeight of [12,20,28,40])for(const height of [48,70,100,320])for(let i=0;i<=100;i++){
    const y=handleHeight/2+(height-handleHeight)*(1-i/100);
    eq(swipe.faderLevel(y,height,handleHeight),i/100,'volume matches visual travel');
    if(handleHeight===20)eq(swipe.faderLevel(y,height),i/100,'historical default');
}
for(const handleHeight of [20,21,30,NaN,-1,Infinity])eq(swipe.faderLevel(10,20,handleHeight),0,'invalid or too small track guard');
eq(swipe.faderLevel(10,20),0,'historical too small track guard');
eq(swipe.faderLevel(NaN,100,20),0,'invalid coordinate guard');
has(read('widgets/MetricWidget.qml'),'Design.EdgeSliderTrack {');
has(read('widgets/MetricWidget.qml'),'fraction: Math.max(0,Math.min(1,tile.fraction))');
has(drawer,'radius:Tokens.drawerRadius');has(drawer,'corner:Tokens.drawerRadius; thickness:Tokens.drawerRim');
has(drawer,'duration:Math.round(Tokens.drawerMs*drawer.store.globalSettings.animationPercent/100)');
has(drawer,'coqueStyle:true; frameless:true');
for(const file of ['MonitorWidget','MonitorSummary']){
    const q=read('widgets/'+file+'.qml');
    const radius=Function('Tokens','options','return ('+q.match(/^    radius: (.+)$/m)[1]+')');
    for(const n of [undefined,0,1,7,18,40])eq(radius(Tokens,{monitorRadius:n}),n===undefined?7:n,'user radius override');
}
for(const file of fs.readdirSync(path.join(root,'design')).filter(x=>x.endsWith('.qml'))){
    const q=read('design/'+file);
    ok(!/\b(MouseArea|TapHandler|DragHandler|PinchHandler|MultiPointTouchArea|Process|Timer)\s*\{/.test(q),file+' visual only');
}
// Verify imports, token names and exported visual types against actual files.
function scan(dir){
    for(const ent of fs.readdirSync(path.join(root,dir),{withFileTypes:true})){
        const f=path.join(dir,ent.name);if(ent.isDirectory()){scan(f);continue;}
        if(!f.endsWith('.qml'))continue;
        const q=read(f);if(!q.includes('Tokens.')&&!q.includes('Design.'))continue;
        expandDesign(q);
        if(q.includes('Tokens.')){
            const m=q.match(/^import\s+"([^"\n]*Tokens\.js)"\s+as Tokens$/m);ok(m,f+' token import');
            eq(path.resolve(root,path.dirname(f),m[1]),path.join(root,'design','Tokens.js'),f+' token path');
        }
        if(q.includes('Design.')){
            const m=q.match(/^import\s+"([^"\n]*design)"\s+as Design$/m);ok(m,f+' design import');
            eq(path.resolve(root,path.dirname(f),m[1]),path.join(root,'design'),f+' design path');
            for(const use of q.matchAll(/\bDesign\.(\w+)\s*\{/g))ok(fs.existsSync(path.join(root,'design',use[1]+'.qml')),f+' '+use[1]);
        }
        ok(!/\banchors\s*\{[^{}]*\}\s*;/.test(q),f+' grouped anchors syntax guard');
    }
}
for(const dir of ['design','components','modules','pages','core','studio','widgets'])scan(dir);
console.log(`${count} checks design tokens, palette, button states, fader geometry, imports and isolation (static/JS, not QML runtime)`);
