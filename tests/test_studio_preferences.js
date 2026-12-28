'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const read = p => fs.readFileSync(__dirname + '/../' + p, 'utf8');
const prefs = read('studio/StudioPreferences.qml');
const window = read('studio/StudioWindow.qml');
const canvas = read('studio/StudioCanvasCatalog.qml');
let count = 0;
function eq(a, b) { assert.equal(a,b); count++; }
function ok(v) { assert.ok(v); count++; }
const body = prefs.match(/function settingsUrl\(path\) \{[\s\S]*?\n    \}/)[0];
const scope = vm.createContext({Qt:{resolvedUrl: s => new URL(s,'file:///project/studio/StudioPreferences.qml').href}});
vm.runInContext(body, scope);
for (const [path, url] of [
    ['/home/user/.config/edge-deck-studio/dashboard.json','file:///home/user/.config/edge-deck-studio/studio.ini'],
    ['/tmp/prefs # % é/dashboard.json','file:///tmp/prefs%20%23%20%25%20%C3%A9/studio.ini'],
    ['/tmp/literal%20/dashboard.json','file:///tmp/literal%2520/studio.ini'],
    ['relative config/dashboard.json','file:///project/relative%20config/studio.ini'],
    ['/tmp/dashboard.json/nested/dashboard.json','file:///tmp/dashboard.json/nested/studio.ini'],
    ['/home/user/.config/edge-deck-studio/profiles/principal/displays/DP-1.json','file:///home/user/.config/edge-deck-studio/profiles/principal/studio.ini']
]) eq(scope.settingsUrl(path), url);
for (const token of ['required property string configPath','location: prefs.settingsUrl(prefs.configPath)','category: "Studio"','property int zoomPercent: 125','property string zoomWheelModifier: "ctrl"','property int hoverActionsDelayMs: 2000','property alias zoomPercent: settings.zoomPercent','property alias zoomWheelModifier: settings.zoomWheelModifier','property alias hoverActionsDelayMs: settings.hoverActionsDelayMs']) ok(prefs.includes(token));
ok(/StudioPreferences\s*\{\s*id: studioPrefs\s*configPath: win.store.configPath/.test(window));
ok(!window.includes('Core.Settings'));
const expr = canvas.match(/readonly property bool graphical: ([^\n]+)/)[1];
for (const widgetSpec of [undefined,null]) {
    const result = vm.runInNewContext(expr,{canvasPanel:{livePreviewEnabled:true},widgetSpec});
    eq(result,false); eq(typeof result,'boolean');
}
for (const widgetSpec of [{monitor:true},{summary:true},{media:true},{kind:'twitch_favorites'},{kind:'clock'}]) {
    const on = vm.runInNewContext(expr,{canvasPanel:{livePreviewEnabled:true},widgetSpec});
    eq(on,true); eq(typeof on,'boolean');
    const off = vm.runInNewContext(expr,{canvasPanel:{livePreviewEnabled:false},widgetSpec});
    eq(off,false); eq(typeof off,'boolean');
}
console.log(`${count} assertions Studio preferences URL, boolean and wiring OK`);
