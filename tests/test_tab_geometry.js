'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const s = require('./helpers/design_tokens').expandDesign(fs.readFileSync(__dirname + '/../studio/StudioWindow.qml', 'utf8') + fs.readFileSync(__dirname + '/../studio/StudioHeader.qml', 'utf8'));
for (const token of ['import QtQuick.Templates as T', 'component StudioTab: T.TabButton', 'anchors.fill: tab', 'topLeftRadius: Math.max(5, Math.round(6 * win.uiScale))', 'topRightRadius: topLeftRadius', 'bottomLeftRadius: 0', 'bottomRightRadius: 0', 'topMargin: 2; bottomMargin: 1; leftMargin: 4', 'contentHeight: availableHeight', 'anchors.fill: studioTabs', 'model: studioTabs.contentModel', 'height: studioTabs.height', 'topMargin: 0; rightMargin: 10', 'font.pixelSize: Math.min(Math.round(15 * win.uiScale)', 'studioHeader.currentId === "pages"', 'studioHeader.currentId === "global"', 'studioHeader.currentId === "drawer"', 'studioHeader.currentId === "accounts"']) assert.ok(s.includes(token), token);
const evalExpr = (start, env) => {
  const line = s.split('\n').find(l => l.trim().startsWith(start));
  assert.ok(line, start);
  const expression = line.trim().slice(line.trim().indexOf(':')+1).trim();
  return Function(...Object.keys(env), 'return ('+expression+')')(...Object.values(env));
};
let cases=0;
for(let zoom=75;zoom<=200;zoom++) for(const actionsHeight of [24,32,40,48]) for(const windowWidth of [900,1000,1400,1920,2560,3200]) {
  const win={uiScale:zoom/100}, headerActions={implicitHeight:actionsHeight,x:windowWidth-250}, x=windowWidth>=1250 && zoom<=150 ? 175 : 4;
  const header=evalExpr('height: Math.max(Math.round(40', {win,headerActions});
  const tabHeight=header-2-1;
  const extraSpace=0;
  const width=evalExpr('width: Math.max(0, Math.min(Math.round(680', {win,headerActions,x,extraSpace});
  const spacing=4;
  const tabSpace=evalExpr('readonly property real tabSpace:', {width,spacing,extraSpace});
  const studioTabs={width,spacing,tabSpace};
  const globalTab=evalExpr('width: Math.floor(studioTabs.tabSpace * 0.20)', {studioTabs});
  const pagesTab=evalExpr('width: Math.floor(studioTabs.tabSpace * 0.34)', {studioTabs});
  const drawer=globalTab;
  const right=evalExpr('width: Math.max(0, studioTabs.tabSpace', {studioTabs});
  const radius=evalExpr('topLeftRadius:', {win});
  assert.equal(2+tabHeight,header-1);
  assert.ok(globalTab>0 && pagesTab>0 && drawer>0 && right>0);
  assert.equal(globalTab+pagesTab+drawer+right+3*spacing,width);
  assert.ok(x+width+12<=headerActions.x);
  assert.ok(radius>=5 && radius<=tabHeight/2);
  for (const n of [1,5]) {
    const extraSpace=n*(Math.round(160*win.uiScale)+spacing);
    const expanded=evalExpr('width: Math.max(0, Math.min(Math.round(680',{win,headerActions,x,extraSpace});
    const space=evalExpr('readonly property real tabSpace:',{width:expanded,spacing,extraSpace});
    assert.ok(space>0 && space+4*spacing<expanded && expanded+x+12<=headerActions.x);
  }
  cases++;
}
assert.equal((s.match(/^        StudioTab\s*\{/gm)||[]).length,4);
assert.equal((s.match(/width: Math.floor\(studioTabs.tabSpace \* 0.20\)/g)||[]).length,2);
assert.equal((s.match(/width: Math.floor\(studioTabs.tabSpace \* 0.34\)/g)||[]).length,1);
assert.ok(s.indexOf('tabId: "global"') < s.indexOf('tabId: "pages"'), 'Global tab precedes Pages & widgets');
for (const file of ['studio/GlobalSettings.qml', 'studio/AppearanceSettings.qml', 'studio/DrawerSettings.qml', 'studio/AccountSettings.qml']) {
  const src = fs.readFileSync(__dirname + '/../' + file, 'utf8');
  assert.doesNotMatch(src, /(^|[^.\w])ComboBox\s*\{/m, file + ' must use themed StudioComboBox');
}
console.log(cases+' simulated four-tab geometries, Global-first order and themed ComboBox wiring OK');
