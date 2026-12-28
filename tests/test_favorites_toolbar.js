'use strict';
// Logic of the actual QML functions and bindings, not a Qt/Wayland event test.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const read = f => fs.readFileSync(path.join(__dirname, '..', f), 'utf8');
const {Tokens} = require('./helpers/design_tokens');
const qml = require('./helpers/design_tokens').expandDesign(require('./helpers/module_sources').twitchSources()), gesture = read('core/VideoPanGesture.qml');
let checks = 0;
function eq(a,b) { assert.deepEqual(a,b); checks++; }
function ok(v,msg) { assert.ok(v,msg); checks++; }
function has(source,fragment) { ok(source.includes(fragment),fragment); }
function fn(source,name) {
    const start=source.indexOf('    function '+name+'(');
    ok(start>=0,name);
    const end=source.indexOf('\n    }',start);
    ok(end>start,name);
    return source.slice(start,end+6);
}
function binding(source, name, ctx) {
    const match=source.match(new RegExp('readonly property bool '+name+': ([\\s\\S]*?)(?=\\n    (?:readonly property|property|function|Timer|Connections|on[A-Z]))'));
    ok(match,name);
    Object.defineProperty(ctx,name,{get:()=>vm.runInContext(match[1],ctx)});
}
const button=()=>({down:false});
let closes=0, timerRunning=false, restarts=0;
const ui=vm.createContext({twitchToolbarEnabled:true,twitchToolbarPreview:null,toolbarConfigReady:true,activePage:true,chatVisible:true,toolbarRevealed:true,toolbarDetailsOpen:false,favoritesOpen:false,
    navigation:{inOverview:false}, qualityBox:{popup:{visible:false,close(){this.visible=false;closes++}}},login:{activeFocus:false,focus:false},volume:{pressed:false},
    chooser:button(),playButton:button(),muteButton:button(),zoomButton:button(),chatButton:button(),detailsButton:button(),
    videoPan:{tracking:false},videoPinch:{active:false},splitDrag:{pressed:false},hiddenChatNavigation:{dragging:false},toolbarBackground:{pressed:false},toolbar:{movePressed:false,chatAnchored:false},
    toolbarTimeout:{restart(){timerRunning=true;restarts++},stop(){timerRunning=false}}});
for (const name of ['toolbarPinned','toolbarShown','toolbarBusy','toolbarAutoHide']) binding(qml,name,ui);
vm.runInContext(['closeToolbarDetails','toggleToolbarDetails','videoTapped','expireToolbar','syncToolbarTimeout','refreshToolbarAppearance'].map(n=>fn(qml,n)).join('\n'),ui);
// Both chat modes must auto-hide unless explicitly docked.
for (const chatVisible of [true,false]) {
    Object.assign(ui,{chatVisible,toolbarRevealed:true});
    eq(ui.toolbarShown,true); eq(ui.toolbarAutoHide,true);
    ui.syncToolbarTimeout(); eq(timerRunning,true);
    ui.expireToolbar(); eq(ui.toolbarRevealed,false); eq(ui.toolbarShown,false);
    ui.syncToolbarTimeout(); eq(timerRunning,false);
    ui.videoTapped(); eq(ui.toolbarShown,true); eq(ui.toolbarAutoHide,true);
    ui.syncToolbarTimeout(); eq(timerRunning,true);
    ui.videoTapped(); eq(ui.toolbarShown,false);
    ui.syncToolbarTimeout(); eq(timerRunning,false);
    ui.videoTapped(); eq(ui.toolbarShown,true);
    // Every real interaction guard pauses expiry and re-arms a full delay.
    for (const [object,prop] of [['chooser','down'],['playButton','down'],['muteButton','down'],['zoomButton','down'],['chatButton','down'],['detailsButton','down'],['volume','pressed'],['videoPan','tracking'],['videoPinch','active'],['splitDrag','pressed'],['hiddenChatNavigation','dragging'],['toolbarBackground','pressed'],['toolbar','movePressed']]) {
        ui[object][prop]=true; eq(ui.toolbarBusy,true); eq(ui.toolbarAutoHide,false); ui.syncToolbarTimeout(); eq(timerRunning,false); ui.expireToolbar(); eq(ui.toolbarShown,true);
        const previous=restarts;
        ui[object][prop]=false; eq(ui.toolbarAutoHide,true); ui.syncToolbarTimeout(); eq(timerRunning,true); eq(restarts,previous+1);
    }
    // Stale text-field focus outside a closed menu cannot prevent expiry.
    ui.login.activeFocus=true; eq(ui.toolbarAutoHide,true); ui.login.activeFocus=false;
    ui.qualityBox.popup.visible=true; eq(ui.toolbarAutoHide,false); ui.expireToolbar(); eq(ui.toolbarShown,true); ui.qualityBox.popup.visible=false;
    ui.favoritesOpen=true; eq(ui.toolbarAutoHide,false); ui.expireToolbar(); eq(ui.toolbarShown,true);
    ui.videoTapped(); eq(ui.favoritesOpen,false); eq(ui.toolbarShown,true); eq(ui.toolbarAutoHide,true);
    ui.toggleToolbarDetails(); eq(ui.toolbarDetailsOpen,true); eq(ui.toolbarAutoHide,false); ui.expireToolbar(); eq(ui.toolbarShown,true);
    ui.qualityBox.popup.visible=true; ui.login.focus=true; ui.videoTapped(); eq(ui.toolbarDetailsOpen,false); eq(ui.qualityBox.popup.visible,false); eq(ui.login.focus,false); eq(ui.toolbarAutoHide,true);
    ui.navigation.inOverview=true; eq(ui.toolbarShown,false); ui.syncToolbarTimeout(); eq(timerRunning,false); ui.videoTapped(); eq(ui.toolbarRevealed,true);
    ui.navigation.inOverview=false; ui.activePage=false; eq(ui.toolbarShown,false); ui.videoTapped(); eq(ui.toolbarRevealed,true);
    ui.activePage=true; ui.expireToolbar(); eq(ui.toolbarShown,false); ui.videoTapped(); eq(ui.toolbarShown,true);
}
// Only explicit chat docking disables the cooldown, not chat visibility alone.
Object.assign(ui,{activePage:true,chatVisible:true,toolbarRevealed:true});
ui.toolbar.chatAnchored=true;
eq(ui.toolbarPinned,true); eq(ui.toolbarShown,true); eq(ui.toolbarAutoHide,false);
ui.syncToolbarTimeout(); eq(timerRunning,false); ui.expireToolbar(); ui.videoTapped(); eq(ui.toolbarShown,true);
ui.toolbarRevealed=false; eq(ui.toolbarShown,true);
ui.navigation.inOverview=true; eq(ui.toolbarShown,false); ui.navigation.inOverview=false;
ui.activePage=false; eq(ui.toolbarShown,false); ui.activePage=true;
ui.chatVisible=false; ui.toolbarRevealed=true; eq(ui.toolbarPinned,false); eq(ui.toolbarAutoHide,true);
ui.syncToolbarTimeout(); eq(timerRunning,true); ui.expireToolbar(); eq(ui.toolbarShown,false);
ui.chatVisible=true; eq(ui.toolbarPinned,true); eq(ui.toolbarShown,true); eq(ui.toolbarAutoHide,false);
ui.toolbar.movePressed=true; ui.toolbar.chatAnchored=false; ui.toolbarRevealed=true;
eq(ui.toolbarAutoHide,false); ui.toolbar.movePressed=false; eq(ui.toolbarAutoHide,true);
ui.syncToolbarTimeout(); eq(timerRunning,true); ui.expireToolbar(); eq(ui.toolbarShown,false);
has(qml,'onToolbarPinnedChanged: toolbarRevealed = true');
// Evaluate the actual placement/menu helpers, including the global gesture strip.
const bar=read('modules/twitch/TwitchToolbar.qml');
const geo=vm.createContext({Tokens,page:{width:1280,height:360,videoPaneWidth:850,chatPaneWidth:406,chatVisible:true,scale:1,navigation:{topGestureStripHeight:18},mapFromItem:(_,x,y)=>({x,y})}, width:472,height:48, manuallyPositioned:false,chatAnchored:false,manualX:0,manualY:0});
vm.runInContext(['clampPosition','moveTo','canAnchorChat','finishMove','menuWidth','menuX','openFavorites','menuAbove','menuHeight','menuY'].map(n=>fn(bar,n)).join('\n'),geo);
Object.defineProperty(geo.page,'toolbarPinned',{get:()=>geo.chatAnchored&&geo.page.chatVisible});
Object.defineProperty(geo,'metrics',{get:()=>Tokens.twitchToolbarLayout(geo.page.width,geo.page.chatPaneWidth,geo.page.toolbarPinned)});
Object.defineProperty(geo,'width',{get:()=>geo.metrics.width});
Object.defineProperty(geo,'height',{get:()=>geo.metrics.height});
for(const name of ['minX','maxX','maxY','gestureBottom','minY','dockY','chatLeft','menuSpaceAbove','menuSpaceBelow','x','y']) {
    const line=bar.match(new RegExp('^    (?:readonly property real )?'+name+': (.+)$','m'));
    ok(line,name);
    const expr=line[1]==='{' ? '(function() '+bar.slice(line.index+line[0].length-1,bar.indexOf('\n    }',line.index)+6)+')()' : line[1];
    Object.defineProperty(geo,name,{get:()=>vm.runInContext(expr,geo)});
}
eq(geo.x,189); eq(geo.y,22);
for(const w of [480,600,850,1280,2560]) for(const h of [100,180,360,720]) for(const strip of [0,18,40]) {
    Object.assign(geo.page,{width:w,height:h,videoPaneWidth:w*.65}); geo.page.navigation.topGestureStripHeight=strip;
    for(const dx of [-100,0,w/2,w,w+500]) for(const dy of [-100,0,h/2,h,h+500]) {
        geo.moveTo(dx,dy); ok(geo.x>=geo.minX&&geo.x<=geo.maxX); ok(geo.y>=geo.minY&&geo.y<=geo.maxY);
        ok(geo.x+geo.width<=w); ok(geo.y+geo.height<=h);
        for(const desired of [42,140,600]) {
            const y=geo.menuY(desired), height=geo.menuHeight(desired);
            ok(height>=0&&height<=desired);
            if(height>0) { ok(y>=geo.minY && y+height<=h-8); ok(y+height<=geo.y-4 || y>=geo.y+geo.height+4); }
        }
    }
}
Object.assign(geo.page,{width:1280,height:360,videoPaneWidth:850}); geo.page.navigation.topGestureStripHeight=18;
geo.moveTo(500,800); eq(geo.y,304); eq(geo.menuAbove(150),true); eq(geo.menuY(150),150);
geo.moveTo(200,20); eq(geo.y,22); eq(geo.menuAbove(150),false); eq(geo.menuY(150),74);
// Real docking geometry: top band, sufficient overlap, visible chat, bounded snap.
for (const w of [480,850,1280,2560]) for (const chatWidth of [100,180,290,406]) {
    if(chatWidth>=w) continue;
    Object.assign(geo.page,{width:w,height:360,chatPaneWidth:chatWidth,chatVisible:true});
    geo.moveTo(w,geo.minY+24); eq(geo.canAnchorChat(),true); geo.finishMove(); eq(geo.chatAnchored,true);
    eq(geo.y,geo.dockY); ok(geo.x>=geo.minX&&geo.x<=geo.maxX); ok(geo.x+geo.width<=w);
    geo.page.chatPaneWidth=chatWidth/2; eq(geo.y,geo.dockY); ok(geo.x>=w-geo.page.chatPaneWidth&&geo.x+geo.width<=w);
    geo.page.chatPaneWidth=chatWidth;
    geo.moveTo(w,geo.minY+25); eq(geo.chatAnchored,false); eq(geo.canAnchorChat(),false); geo.finishMove(); eq(geo.chatAnchored,false);
    geo.page.chatVisible=false; geo.moveTo(w,geo.minY); eq(geo.canAnchorChat(),false); geo.finishMove(); eq(geo.chatAnchored,false);
}
Object.assign(geo.page,{width:1280,chatPaneWidth:406,chatVisible:true});
geo.moveTo(100,geo.minY); eq(geo.canAnchorChat(),false); geo.finishMove(); eq(geo.chatAnchored,false);
geo.moveTo(805,geo.minY); eq(geo.canAnchorChat(),true); geo.finishMove(); eq(geo.chatAnchored,true);
geo.moveTo(100,geo.minY); eq(geo.chatAnchored,false);
// Responsive layout: exercise real Tokens helper and the actual x binding on split changes.
for (const widgetWidth of [60,100,180,290,480,600,850,1280,2560]) {
    Object.assign(geo.page,{width:widgetWidth,height:360,chatVisible:true,videoPaneWidth:widgetWidth*.65});
    geo.chatAnchored=true;
    for (let chatWidth=1;chatWidth<=widgetWidth;chatWidth+=1) {
        geo.page.chatPaneWidth=chatWidth;
        const m=geo.metrics, available=Math.min(472,chatWidth-2*Math.min(8,chatWidth/10));
        ok(m.width<=472 && m.width<=available+1e-8);
        ok(geo.x>=widgetWidth-chatWidth-1e-8 && geo.x+m.width<=widgetWidth+1e-8);
        ok(m.button>0 && m.button<=40); ok(m.height>0 && m.height<=48);
        ok(Math.abs(2*m.padding+m.grip+5*m.button+(m.compact?5:6)*m.spacing+m.selector-m.width)<1e-8);
        eq(m.compact,available<370);
        if(m.compact) eq(m.selector,0); else ok(m.selector>=110);
        const menuW=geo.menuWidth(340), menuX=geo.menuX(340);
        ok(menuW>=0&&menuW<=340&&menuX>=0&&menuX+menuW<=widgetWidth);
    }
    geo.page.chatVisible=false;
    eq(geo.metrics.width,Tokens.twitchToolbarLayout(widgetWidth,0,false).width);
    geo.page.chatVisible=true; geo.chatAnchored=false;
    eq(geo.metrics.width,Tokens.twitchToolbarLayout(widgetWidth,0,false).width);
}
Object.assign(geo.page,{width:1280,chatPaneWidth:180,chatVisible:true}); geo.chatAnchored=true;
eq(geo.metrics.compact,true); ok(geo.metrics.button<40);
geo.page.chatPaneWidth=272; eq(geo.metrics.width,256); eq(geo.metrics.button,40); eq(geo.metrics.compact,true);
geo.page.chatPaneWidth=386; eq(geo.metrics.width,370); eq(geo.metrics.compact,false); eq(geo.metrics.selector,110);
geo.page.chatPaneWidth=800; eq(geo.metrics.width,472); eq(geo.metrics.selector,212);
geo.page.chatPaneWidth=180; geo.moveTo(100,geo.minY); eq(geo.chatAnchored,false); eq(geo.metrics.width,472); eq(geo.metrics.compact,false);
let refreshed=0, closed=0; geo.page.favoritesOpen=false; geo.page.closeToolbarDetails=()=>closed++; geo.page.refreshProfiles=()=>refreshed++;
geo.openFavorites(); eq(geo.page.favoritesOpen,true); eq(refreshed,1); eq(closed,1);
geo.openFavorites(); eq(geo.page.favoritesOpen,false); eq(refreshed,2);
for (const fragment of ['visible: !toolbar.compact','enabled: visible && page.canUpdateFavorites','onCompactChanged: if (compact) page.favoritesOpen = false','width: toolbar.metrics.grip; height: toolbar.metrics.button','anchors.centerIn: parent; spacing: toolbar.metrics.spacing']) has(bar,fragment);
eq((bar.match(/width: toolbar.metrics.button; height: width/g)||[]).length,5);
for (const f of ['TwitchFavorites','TwitchSettings']) {const src=read('modules/twitch/'+f+'.qml');has(src,'x: toolbar.menuX(340)');has(src,'width: toolbar.menuWidth(340)');}
has(read('modules/twitch/TwitchSettings.qml'),'visible: toolbar.compact');has(read('modules/twitch/TwitchSettings.qml'),'onClicked: toolbar.openFavorites()');
has(bar,'if (moved) toolbar.finishMove()'); has(bar,'onCanceled: moved = false');
for(const f of ['TwitchFavorites','TwitchSettings']) {const src=read('modules/twitch/'+f+'.qml');has(src,'y: toolbar.menuY(desiredHeight)');has(src,'height: toolbar.menuHeight(desiredHeight)');}
for(const fragment of ['readonly property bool movePressed: moveGrip.pressed','mapToItem(page, mouse.x, mouse.y)','toolbar.moveTo(p.x - grabOffset.x, p.y - grabOffset.y)','preventStealing: false','Accessible.name: toolbar.tr("twitch.toolbar.moveAccessible", null, "Déplacer la barre Twitch")']) has(bar,fragment);
has(read('modules/twitch/TwitchChat.qml'),'page.toolbarShown && (page.toolbarPinned || toolbar.y <= toolbar.minY + 8)');
// Docking is flush; global hit-testing is tested separately.
Object.assign(geo.page,{width:1280,height:360,chatPaneWidth:800,chatVisible:true});
geo.chatAnchored=true; geo.page.navigation.topGestureStripHeight=18;
eq(geo.dockY,0); eq(geo.y,0); eq(geo.minY,22);
for (const strip of [0,4,8,18,40]) for (const offset of [-120,-20,0,8]) for (const zoom of [.5,1,2]) for (const chatWidth of [60,180,290,316,430,800]) {
    geo.page.navigation.topGestureStripHeight=strip;
    geo.page.mapFromItem=(_,x,y)=>({x,y:(y-offset)/zoom});
    geo.page.chatPaneWidth=chatWidth;
    ok(geo.y>=0&&geo.y+geo.height<=geo.page.height);
    ok(geo.y<=geo.minY);
    eq(geo.y,0);
}
geo.page.mapFromItem=(_,x,y)=>({x,y}); geo.page.navigation.topGestureStripHeight=18;
geo.page.chatVisible=false; eq(geo.y,geo.minY); geo.page.chatVisible=true; eq(geo.y,geo.dockY);
for (const maxY of [0,.5,1,5,50]) for (const strip of [-10,0,18,40]) for (const pad of [0,1,4]) {
    const y=Tokens.twitchToolbarDockY(strip,pad,maxY); ok(y>=0&&y<=maxY);
}
const chat=read('modules/twitch/TwitchChat.qml');
const clearance=Function('page','toolbar','chatPane','parent','return '+chat.match(/readonly property real toolbarClearance: (.*)/)[1]);
for(const shown of [false,true])for(const pinned of [false,true])for(const overlaps of [false,true]){
    const page={toolbarShown:shown,toolbarPinned:pinned};
    const toolbar={y:pinned?0:22,minY:22,x:overlaps?100:0,width:60,height:48};
    eq(clearance(page,toolbar,{x:100},{y:8}),shown&&overlaps?toolbar.y+48+(pinned?1:4)-8:0);
}
has(bar,'border.width: Tokens.twitchToolbarBorderWidth(page)');
// The outside dismissal layer sits above the toolbar but below both menus.
const rawPage=read('pages/FavoritesPage.qml'), settings=read('modules/twitch/TwitchSettings.qml');
const dismiss=rawPage.match(/MouseArea \{\s*id: detailsDismissArea([\s\S]*?)\n    \}/)[1];
const dismissZ=Number(dismiss.match(/z: (\S+)/)[1]);
ok(dismissZ>Number(bar.match(/\n    z: (\S+)/)[1]));
ok(dismissZ<Number(settings.match(/z: (\S+)/)[1]));
has(dismiss,'anchors.fill: parent');has(dismiss,'enabled: visible');has(dismiss,'onClicked: page.closeToolbarDetails()');
const dismissVisible=Function('page','return '+dismiss.match(/visible: (.*)/)[1]);
for(const shown of [false,true])for(const open of [false,true])eq(dismissVisible({toolbarShown:shown,toolbarDetailsOpen:open}),shown&&open);
const outsideTap=Function('page',dismiss.match(/onClicked: (.*)/)[1]);
for(const pinned of [false,true]) {
    Object.assign(ui,{activePage:true,chatVisible:true,toolbarRevealed:true,toolbarDetailsOpen:true,favoritesOpen:false});
    ui.navigation.inOverview=false;ui.toolbar.chatAnchored=pinned;ui.qualityBox.popup.visible=true;ui.login.focus=true;
    ui.syncToolbarTimeout();eq(timerRunning,false);outsideTap(ui);eq(ui.toolbarDetailsOpen,false);eq(ui.qualityBox.popup.visible,false);eq(ui.login.focus,false);
    eq(ui.toolbarShown,true);ui.syncToolbarTimeout();eq(timerRunning,!pinned);ui.expireToolbar();eq(ui.toolbarShown,pinned);
}
// Configuration changes reveal and renew the delay; a disabled bar cannot reappear.
for (const pinned of [false,true]) {
    Object.assign(ui,{activePage:true,chatVisible:true,toolbarRevealed:false,toolbarDetailsOpen:false,favoritesOpen:false,twitchToolbarEnabled:true,twitchToolbarPreview:null});
    ui.navigation.inOverview=false; ui.toolbar.chatAnchored=pinned;
    ui.refreshToolbarAppearance();eq(ui.toolbarShown,true);eq(timerRunning,!pinned);
    const before=restarts;ui.refreshToolbarAppearance();eq(restarts,before+(pinned?0:1));
    ui.twitchToolbarPreview=25;ui.refreshToolbarAppearance();eq(timerRunning,false);ui.expireToolbar();eq(ui.toolbarShown,true);
    ui.twitchToolbarPreview=null;ui.refreshToolbarAppearance();eq(timerRunning,!pinned);
    ui.toolbarDetailsOpen=true;ui.favoritesOpen=true;ui.qualityBox.popup.visible=true;ui.twitchToolbarEnabled=false;
    ui.refreshToolbarAppearance();eq(ui.toolbarShown,false);eq(timerRunning,false);eq(ui.toolbarDetailsOpen,false);eq(ui.favoritesOpen,false);eq(ui.qualityBox.popup.visible,false);
    ui.videoTapped();eq(ui.toolbarShown,false);eq(ui.toolbarRevealed,false);
    ui.refreshToolbarAppearance();eq(ui.toolbarShown,false);
    ui.twitchToolbarEnabled=true;ui.refreshToolbarAppearance();eq(ui.toolbarShown,true);eq(timerRunning,!pinned);
    ui.expireToolbar();eq(ui.toolbarShown,pinned);
}
for(const signal of ['TwitchToolbarEnabled','TwitchToolbarShowBorder','TwitchToolbarOpacity','TwitchToolbarPreview','Theme','LatencyProfile'])has(qml,'on'+signal+'Changed: refreshToolbarAppearance()');
// Pointer priority only in mapped dock rectangles, with a continuous narrow edge.
const Drawer=vm.createContext({});vm.runInContext(read('core/Drawer.js'),Drawer);
for(const w of [480,1280,2560])for(const h of [0,2,18,40])for(const left of [0,w/2,w-100])for(const rw of [30,100,300]){
    const docks=[{x:left,y:0,width:rw,height:48}];
    for(const x of [-1,0,left,left+rw/2,left+rw,w-1,w])for(const y of [-1,0,2,3,10,17,39,40]){
        const expected=x>=0&&x<w&&y>=0&&y<h&&(y<3||x<left||x>=left+rw);
        eq(Drawer.topGestureAllows({x,y},w,h,docks),expected);
        eq(Drawer.topGestureAllows({x,y},w,h,[]),x>=0&&x<w&&y>=0&&y<h);
    }
}
for(const w of [480,1280,2560]){
    eq(Drawer.overviewButtonX(w,[]),w-31);
    eq(Drawer.overviewButtonX(w,[{x:w-200,y:0,width:192,height:48}]),w-231);
    eq(Drawer.overviewButtonX(w,[{x:w-200,y:40,width:192,height:48}]),w-31);
}
const shell=read('shell.qml'), deckCanvas=read('core/DeckCanvas.qml');has(shell,'DeckCanvas {');has(deckCanvas,'containmentMask: topGestureMask');eq((deckCanvas.match(/containmentMask: topGestureMask/g)||[]).length,2);
has(deckCanvas,'bar.mapToItem(canvas,0,0,bar.width,bar.height)');has(deckCanvas,'!view.toolbarShown || !view.toolbarPinned');
// Actual profileLive helper: only confirmed live, never truthy strings or inherited keys.
Object.assign(ui,{profiles:{a:{live:true},b:{live:false},c:{live:'true'}},profileStatusValid:true});
vm.runInContext(fn(read('modules/twitch/TwitchFavoritesState.qml'),'profileLive'),ui);
eq(ui.profileLive('a'),true); for(const key of ['b','c','missing','constructor']) eq(ui.profileLive(key),false);
ui.profileStatusValid=false; eq(ui.profileLive('a'),false);
// Actual release path: taps only, including a sub-threshold motion; cancellation, axis lock,
// pan at the boundary, rejected swipe, pinch and long press do not activate controls.
const Pan=vm.createContext({}); vm.runInContext(read('core/VideoPan.js'),Pan);
const SwipeLogic=vm.createContext({}); vm.runInContext(read('core/Swipe.js'),SwipeLogic);
let taps=0,ended=0,canceled=0;
const g=vm.createContext({Pan,SwipeLogic,Qt:{point:(x,y)=>({x,y})},navigation:{beginSwipe:()=>true,moveSwipe(){},endSwipe(){ended++},cancelSwipe(){canceled++}},
    xLimit:0,yLimit:45,offsetX:0,offsetY:0,origin:{x:0,y:0},previous:{x:0,y:0},tracking:false,tapCandidate:false,pinching:false,axis:0,mode:'pending',ownsSwipe:false,
    mapped:m=>({x:m.x,y:m.y}),tapped:()=>taps++});
vm.runInContext(['updateGesture','finishGesture','releaseGesture'].map(n=>fn(gesture,n)).join('\n'),g);
function start() { Object.assign(g,{tracking:true,tapCandidate:true,pinching:false,axis:0,mode:'pending',ownsSwipe:false,origin:{x:0,y:0},previous:{x:0,y:0}}); }
start(); g.releaseGesture({x:0,y:0}); eq(taps,1);
start(); g.releaseGesture({x:3,y:2}); eq(taps,2);
start(); g.updateGesture({x:0,y:30}); g.releaseGesture({x:0,y:0}); eq(taps,2); eq(ended,0);
start(); g.releaseGesture({x:20,y:0}); eq(taps,2); eq(ended,1);
start(); g.updateGesture({x:20,y:0}); g.finishGesture(true); g.releaseGesture({x:0,y:0}); eq(taps,2); eq(canceled,1);
start(); g.pinching=true; g.finishGesture(true); g.releaseGesture({x:0,y:0}); eq(taps,2);
start(); g.tapCandidate=false; g.releaseGesture({x:0,y:0}); eq(taps,2);
start(); g.xLimit=40; g.offsetX=40; g.releaseGesture({x:100,y:0}); eq(taps,2); eq(g.offsetX,40);
start(); g.xLimit=0; g.yLimit=0; g.navigation.beginSwipe=()=>false; g.releaseGesture({x:100,y:0}); eq(taps,2);
// Wiring and geometry: five 40-px buttons plus selector fit the 472 x 48 overlay.
for (const fragment of ['interval: 1500; repeat: false','onToolbarAutoHideChanged: syncToolbarTimeout()','if (toolbarAutoHide) toolbarTimeout.restart()','else toolbarTimeout.stop()','onTriggered: page.expireToolbar()',
    'onChatVisibleChanged: toolbarRevealed = true','onTapped: page.videoTapped()', 'width: metrics.width; height: metrics.height',
    'implicitWidth: 40','implicitHeight: 40','width: Tokens.iconSizeFor(page.theme, 20, Math.min(parent.width,parent.height)); height: width','duration: 180','enabled: page.toolbarShown','visible: opacity > 0',
    'width: page.videoPaneWidth','anchors { left: parent.left; top: parent.top; bottom: parent.bottom }','onClicked: page.setChatVisible(!page.chatVisible)',
    'page.updateState("add", login.text)','page.requestFavoriteRemoval(page.selected)','page.updateState("select", modelData)',
    'page.startPlayback(true)','page.saveVolume(value)','audioPrefs.sync()','page.light = !page.light',
    'model: page.orderedChannels','id: hiddenChatNavigation','SwipeSurface { id: navigationSurface; navigation: page.navigation }',
    'page.navigation.topGestureStripHeight','onInOverviewChanged()','enabled: page.activePage && playerPane.videoReady']) has(qml,fragment);
ok(!qml.includes('immersionButton') && !qml.includes('setImmersion'));
for(const fragment of ['onPinchingChanged: if (pinching) finishGesture(true)','onCanceled: finishGesture(true)','onPressAndHold: tapCandidate = false','onReleased: mouse => releaseGesture(mouse)']) has(gesture,fragment);
const rowWidth=472-8-6*4-5*40-28; ok(rowWidth>=110); eq(48-8,40);
for(const glyph of ['panel-close','panel-open','more','chevron-up','chevron-down']) for(const folder of ['pages/icons','pages/icons/dark']) has(read(folder+'/'+glyph+'.svg'),'<svg');
has(deckCanvas,'height: canvas.topGestureStripHeight');
console.log(`${checks} checks floating favorites toolbar (state, guards, taps, geometry, resources and static QML wiring; no runtime)`);
