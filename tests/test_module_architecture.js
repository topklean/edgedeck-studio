'use strict';
// Regression for the actual module assembly and the editor commit contract.
// This is intentionally a static/JS harness, not a QML compiler.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const {read, twitchFiles, twitchSources} = require('./helpers/module_sources');
const root = path.join(__dirname, '..');
let count = 0;
function ok(value, message) { assert.ok(value, message); count++; }
function eq(a, b, message) { assert.deepEqual(a, b, message); count++; }
function has(source, fragment) { ok(source.includes(fragment), fragment); }
const page = read('pages/FavoritesPage.qml');
const assembly = {
    TwitchPlayerView: 'playerPane', TwitchToolbar: 'toolbar',
    TwitchSettings: 'toolbarDetails', TwitchFavorites: 'favoritesMenu',
    TwitchChat: 'chatPane'
};
has(page, 'import "../modules/twitch" as Twitch');
for (const [component, id] of Object.entries(assembly)) {
    const source = read(`modules/twitch/${component}.qml`);
    has(source, 'required property var page');
    has(source, `id: ${id}`);
    eq((page.match(new RegExp(`Twitch\\.${component}\\s*\\{`, 'g')) || []).length, 1, component);
    has(page, `Twitch.${component} { id: ${id}; page: parent }`);
}
// Aliases preserve the original controller object references, not copies.
const aliases = {
    TwitchPlayerView: {video:'output: video',videoPan:'panGesture: videoPan',videoPinch:'pinchHandler: videoPinch'},
    TwitchToolbar: {chooser:'chooserControl: chooser',playButton:'playControl: playButton',muteButton:'muteControl: muteButton',zoomButton:'zoomControl: zoomButton',chatButton:'chatControl: chatButton',detailsButton:'detailsControl: detailsButton',toolbarBackground:'backgroundArea: toolbarBackground'},
    TwitchSettings: {login:'loginField: login',qualityBox:'qualityControl: qualityBox',volume:'volumeControl: volume'},
    TwitchChat: {chatGestures:'gestures: chatGestures'}
};
for (const [component, links] of Object.entries(aliases)) {
    const source = read(`modules/twitch/${component}.qml`);
    for (const [local, exported] of Object.entries(links)) {
        has(source, `property alias ${exported}`);
        has(page, `property alias ${local}: ${assembly[component]}.${exported.split(':')[0]}`);
        ok(new RegExp(`\\bid:\\s*${exported.split(': ')[1]}\\b`).test(source), exported);
    }
}
for (const alias of ['stateWorker: favorites.stateWorker','audioController: audio','mediaController: playback.mediaController','volumePreferences: audioPrefs','chatMessages: chat.chatMessages','toolbarItem: toolbar']) has(page, 'property alias '+alias);
const all = twitchSources();
for (const [type, n] of [['MediaPlayer',1],['RoutedAudioOutput',1],['VideoOutput',1],['Process',5],['ListModel',1],['PinchHandler',1],['ChatGesture',1]])
    eq((all.match(new RegExp(`\\b${type}\\s*\\{`,'g'))||[]).length, n, type);
const playback = read('modules/twitch/TwitchPlaybackController.qml');
eq((page.match(/Twitch\.TwitchPlaybackController {/g)||[]).length,1);
has(playback,'videoOutput: video');
has(playback,'audioOutput: controller.audio');
has(page,'audio: page.audioController');
has(page,'video: page.video');
assert.doesNotMatch(playback,/\bpage\.|chatProc|stateProc/);
has(playback, 'target: controller.waitingForFrame ? video.videoSink : null');
has(page, 'Qt.resolvedUrl("icons/"');
for (const comp of ['DeckButton','DeckIconButton','ProfileAvatar']) has(read('modules/twitch/'+comp+'.qml'), 'required property var page');
for (const [file, context] of [['TwitchToolbar','toolbar'],['TwitchSettings','toolbarDetails'],['TwitchFavorites','favoritesMenu']]) {
    const source = read('modules/twitch/'+file+'.qml');
    const instances = [...source.matchAll(/\b(?:DeckButton|DeckIconButton|ProfileAvatar)\s*\{/g)];
    ok(instances.length > 0, file);
    for (const match of instances) ok(source.slice(match.index).match(new RegExp(`^\\w+\\s*\\{\\s*page: ${context}\\.page`)), file+' explicit control context');
}
// Studio retains the fixed tabs, palette, wheel capture, dialogs and editor.
const win = read('studio/StudioWindow.qml'), editor = read('studio/StudioPages.qml');
const header=read('studio/StudioHeader.qml');
has(header,'component StudioTab: T.TabButton');
has(header,'onClicked: studioHeader.pagesClicked()');
has(header,'readonly property alias currentIndex: studioTabs.currentIndex');
for (const type of ['StudioHeader','StudioZoomController','StudioPreferences','StudioTheme'])
    eq(win.split(type+' {').length-1,1,type);
for (const token of ['onPagesClicked: selectionFocus.restore()', 'studioZoom.handleWheel(event)', 'id: studioWheelCapture','visible:win.pagesTab','StudioPages {','win: studioRoot.windowContext','viewportHeight: zoomedUi.height','onDeletePageRequested: win.requestDeletion("page", win.store.currentPage)','onResetRequested: resetDialog.open()']) has(win, token);
for (const type of ['StudioPageList','StudioCanvasCatalog','StudioWidgetProperties']) {
    ok(new RegExp(type + "\\s*\\{[\\s\\S]{0,60}?\\bwin: editorPage\\.win").test(editor), type + " explicit editor context");
    has(read('studio/'+type+'.qml'), 'required property var win');
}
has(read('studio/StudioPageList.qml'), 'onClicked:listPanel.deletePageRequested()');
has(editor, 'onDeletePageRequested: editorPage.deletePageRequested()');
has(editor, 'signal resetRequested()');
has(read('studio/StudioCanvasCatalog.qml'), 'StudioWidgetGalleryDialog {');
has(read('studio/StudioCanvasCatalog.qml'), 'active: win.pagesTab && block.visible && block.graphical && win.visible');
const props = read('studio/StudioWidgetProperties.qml');
for (const role of ['gx','gy','gw','gh','fontSize','label','path']) has(props, 'roleName:"'+role+'"');
for (const match of props.matchAll(/\bStudio(?:GeoField|PropertyInput)\s*\{/g)) ok(props.slice(match.index).match(/^\w+\s*\{\s*win: propertiesPanel\.win/), 'editor context');
has(read('studio/StudioGeoField.qml'), 'win: field.win');
// Simulate actual input commit/restore functions on a mock shared store.
const input = read('studio/StudioPropertyInput.qml');
function fn(name) {
    const start = input.indexOf('    function '+name+'('), end = input.indexOf('\n    }',start);
    ok(start >= 0 && end > start,name); return input.slice(start,end+6);
}
const EditLogic = vm.createContext({}); vm.runInContext(read('core/PropertyEdit.js'), EditLogic);
let calls=[]; const widget={gx:2,gy:3,gw:4,gh:5,label:'old'};
const ctx=vm.createContext({EditLogic,dirty:true,editingId:'wid',text:'12',roleName:'gx',numeric:true,low:0,high:63,modelValue:2,boundToWidget:true,
    win:{store:{selectedWidget:'wid',status:'',widget:id=>id==='wid'?widget:null,setGeometry:(...args)=>calls.push(args),setOption:(...args)=>calls.push(args)}}});
vm.runInContext(fn('restore')+'\n'+fn('finish'),ctx);
ctx.finish(); eq(calls,[['wid',12,3,4,5,true]]); eq(ctx.dirty,false); eq(ctx.text,'2');
ctx.finish(); eq(calls.length,1);
Object.assign(ctx,{dirty:true,text:'9.5'}); ctx.finish(); eq(calls.length,1); ok(ctx.win.store.status.startsWith('Valeur invalide')); eq(ctx.text,'2');
Object.assign(ctx,{dirty:true,text:'8'}); ctx.win.store.selectedWidget='different';ctx.finish();eq(calls.length,1);eq(ctx.text,'2');
ctx.win.store.selectedWidget='wid';Object.assign(ctx,{dirty:true,text:'new',numeric:false,roleName:'label',modelValue:'old'});ctx.finish();eq(calls[1],['wid','label','new']);eq(ctx.text,'old');
for(const fragment of ['onModelValueChanged: if (boundToWidget && !dirty) restore()','onEditingFinished: finish()','Keys.onEscapePressed:', 'function onSelectedWidgetChanged()']) has(input,fragment);
// Verify relative imports in moved files and the known grouped-anchor syntax guard.
const studioFiles = fs.readdirSync(path.join(root,'studio')).filter(x=>x.startsWith('Studio') && x.endsWith('.qml')).map(x=>'studio/'+x);
for(const f of [...twitchFiles,...studioFiles]) {
    const s=read(f);
    ok(!/\banchors\s*\{[^{}]*\}\s*;/.test(s), f+' invalid anchors separator');
    for(const match of s.matchAll(/^import\s+"([^"\n]+)"/gm)) ok(fs.existsSync(path.resolve(root,path.dirname(f),match[1])),f+' '+match[1]);
}
console.log(`${count} checks module assembly, aliases, single instances, editor commits and relative imports (static/JS, not QML runtime)`);
const controllerSource = read('modules/twitch/TwitchFavoritesController.qml');
assert.equal((page.match(/Twitch\.TwitchFavoritesController {/g)||[]).length,1);
assert.equal((controllerSource.match(/: Process {/g)||[]).length,0);
const serviceSource = read('modules/twitch/TwitchFavoritesService.qml');
assert.equal((serviceSource.match(/: Process {/g)||[]).length,2);
assert.equal((read('shell.qml').match(/Twitch\.TwitchFavoritesService \{/g)||[]).length,1);
has(read('widgets/WidgetHost.qml'),'readonly property var resolvedFavorites:');
has(read('widgets/WidgetHost.qml'),'sharedFavorites:host.resolvedFavorites');
has(page,'sharedState: page.sharedFavorites');
has(page,'selected: page.playbackChannel');
has(page,'selected: page.chatChannel');
has(read('modules/twitch/ChatComposer.qml'),'channel: page.chatChannel');
assert.doesNotMatch(controllerSource,/\bpage\.|MediaPlayer|VideoOutput|import QtQuick/);
for (const key of ['selected','channels','profiles','orderedChannels','notice','profileStatusValid'])
    has(page,'property alias '+key+': favorites.'+key);
