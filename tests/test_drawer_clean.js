'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const {Tokens} = require('./helpers/design_tokens');
const read = f => fs.readFileSync(__dirname + '/../' + f, 'utf8');
let count = 0;
function ok(v, msg) { assert.ok(v, msg); count++; }
function eq(a, b, msg) { assert.equal(a, b, msg); count++; }
const drawer = read('core/WidgetDrawer.qml');
const host = read('widgets/WidgetHost.qml');
const audio = read('widgets/AudioMixer.qml');
const studio = read('studio/StudioWindow.qml');
const globals = read('studio/GlobalSettings.qml');
// Assert the new appearance without weakening the gesture and geometry tests.
ok(!drawer.includes('ACCÈS RAPIDE'), 'Drawer title removed');
ok(drawer.includes('coqueStyle:true; frameless:true'), 'Drawer content opts out of borders');
eq((drawer.match(/Components\.CoqueRim\s*\{/g) || []).length, 1, 'Only outer drawer rim');
ok(drawer.includes('width:44; height:4') && drawer.includes('closing:true'), 'Handle and close gesture retained');
ok(host.includes('property bool frameless: false'), 'Page host default unchanged');
ok(audio.includes('property bool frameless: false'), 'Page Audio default unchanged');
ok(audio.includes('color: Tokens.widgetFill(theme, theme.panel, frameless)'), 'Transparent mixer background in drawer');
ok(audio.includes('border.width: Tokens.widgetBorder(theme, 1, frameless)'), 'Mixer outer border disabled only in drawer');
ok(audio.includes('visible: !mixer.frameless; text: mixer.tr("widget.audio.title", { count: mixer.visibleNodes.length }, "MIXEUR AUDIO'), 'Page Audio title preserved, drawer title hidden');
ok(audio.includes('border.width: mixer.frameless ? 0 : 1'), 'Track borders suppressed only in drawer');
ok(!audio.includes('CoqueRim'), 'No decorative inner rims');
// The drawer never reserves a row for arrows; page arrows still appear on overflow.
const condition = audio.match(/RowLayout \{\s*Layout.fillWidth: true\s*visible: ([^\n]+)/)[1];
const visible = Function('mixer', 'return (' + condition + ')');
const arrowConditions = [...audio.matchAll(/visible: (!mixer\.frameless && scroll\.contentWidth > scroll\.width \+ 1)/g)];
eq(arrowConditions.length,2,'Both page navigation buttons retained');
for (const frameless of [false,true]) for (const width of [70,320,984]) for (const extra of [0,1,2,70]) {
    eq(visible({frameless}), !frameless, 'Header is page-only');
    for (const match of arrowConditions) eq(Function('mixer','scroll','return ('+match[1]+')')({frameless},{width,contentWidth:width+extra}), !frameless && extra>1, 'Arrows are page-only and require overflow');
}
for (const name of ['prevButton','nextButton']) ok(audio.includes('id: '+name), 'Page navigation retained');
ok(audio.includes('ScrollBar.horizontal: ScrollBar') && audio.includes('interactive: true'), 'Scrollbar retained');
// All compatible widget kinds keep their outer frame outside the drawer only.
for (const name of ['MetricWidget','MonitorWidget','MonitorSummary','MediaWidget','AudioMixer']) {
    ok(host.includes(name+' { frameless:host.frameless'), name+' receives drawer flag');
    ok(read('widgets/'+name+'.qml').includes('property bool frameless: false'),name+' default keeps normal page appearance');
}
ok(host.includes('border.width:Tokens.widgetBorder(host.theme, 1, host.frameless)'), 'Image widget');
for(const name of ['MonitorWidget','MonitorSummary']) {
    const source=read('widgets/'+name+'.qml');
    const expr=source.match(/border\.width: (frameless[^\n]+)/)[1];
    const border=Function('frameless','options','Tokens','return ('+expr+')');
    for (const f of [true,false]) for (const n of [undefined,0,1,4]) eq(border(f,{monitorBorderWidth:n},Tokens),f?0:n===undefined?1:n,'Monitor border override confined to drawer');
}
ok(read('widgets/MediaWidget.qml').includes('frameless:widget.frameless; media:'), 'Single MPRIS control outer border');
ok(read('widgets/MediaWidget.qml').includes('border.width:Tokens.widgetBorder(widget.theme, 1, widget.frameless)'), 'Grouped MPRIS outer border');
ok(read('widgets/MediaButton.qml').includes('border.width: frameless ? 0 : 1'), 'MediaButton page border defaults preserved');
ok(read('widgets/MetricWidget.qml').includes('border.width: Tokens.widgetBorder(theme, 1, frameless)'), 'Metric root border');
// Exactly one Studio panel per tab, scroll reset even between pages and drawer.
for(const [prop,index] of [['pagesTab',0],['globalTab',1],['drawerTab',2],['accountsTab',3]]) {
    const expr=studio.match(new RegExp('readonly property bool '+prop+': ([^\\n]+)'))[1];
    const enabled=Function('studioHeader','return ('+expr+')');
    const ids=['pages','global','drawer','accounts','extra'];
    ids.forEach((currentId,i)=>eq(enabled({currentId,currentIndex:4-i}),i===index,prop));
}
ok(studio.includes('visible:win.pagesTab') && studio.includes('visible:win.globalTab') && studio.includes('visible:win.drawerTab') && studio.includes('visible:win.accountsTab'), 'Four exclusive panels');
ok(read('studio/StudioCanvasCatalog.qml').includes('active: win.pagesTab && block.visible && block.graphical && win.visible'), 'Page previews disabled on both settings tabs');
ok(studio.includes('target:studioHeader; function onCurrentIdChanged(){studioViewport.contentX=0;studioViewport.contentY=0}'), 'All tab changes reset scroll');
ok(read('studio/StudioHeader.qml').includes('component StudioTab: T.TabButton'), 'StudioHeader tab component present');
ok(!globals.includes('setGlobal("overlayWidget"'), 'No duplicated drawer selector');
const settings=read('studio/DrawerSettings.qml');
ok(settings.includes('panel.store.revision; return panel.store.overlayChoices()'), 'Reactive selection model');
ok(settings.includes('onActivated: panel.store.setGlobal("overlayWidget", currentValue)'), 'Existing persistent setter reused');
const expr=settings.match(/currentIndex: ([^\n]+)/)[1];
const choices=[{value:'audio'},{value:'off'},{value:'widget:123'}];
for (const [value,index] of [['audio',0],['off',1],['widget:123',2],['widget:deleted',0]]) {
    eq(Function('panel','return ('+expr+')')({overlayChoices:choices,store:{globalSettings:{overlayWidget:value}}}),index,'Existing selection/fallback');
}
ok(globals.includes('panel.store.resetGlobals()') && globals.includes('le choix du tiroir'), 'Existing global reset semantics retained and explained');
// Targeted syntax check for grouped anchors, including the previous launch bug.
for (const name of ['core/WidgetDrawer.qml','studio/StudioWindow.qml','studio/GlobalSettings.qml','studio/DrawerSettings.qml','widgets/AudioMixer.qml','widgets/WidgetHost.qml']) {
    ok(!/\banchors\s*\{[^{}]*\}\s*;/.test(read(name)),name+' grouped anchors syntax guard');
}
console.log(count+' assertions simplified drawer, frameless page isolation and four tabs (logic/static QML; no runtime)');
