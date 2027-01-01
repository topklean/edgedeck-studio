'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const read = f => fs.readFileSync(__dirname+'/../studio/'+f,'utf8');
const palette = vm.createContext({});
vm.runInContext(read('StudioPalette.js').replace(/^\.pragma library/,'') ,palette);
const {themes} = require('./helpers/layout')();
const original = JSON.stringify(themes);
const choices = palette.choices(themes);
assert.equal(choices.length, 17);
assert.equal(new Set(choices.map(c=>c.id)).size,17);
assert.equal(choices[0].id,'studio-minimal');
assert.equal(choices[8].id,'arctic-light');
assert.equal(choices[9].id,'dracula');
assert.equal(choices[16].id,'github-light');
const reversed = palette.choices([...themes].reverse());
for (const choice of choices) {
    const ink = palette.resolve(choice.palette);
    assert.equal(reversed.find(c=>c.id===choice.id).palette,choice.palette);
    assert.ok(Object.isFrozen(ink));
    for (const role of ['bg','panel','surface','border','accent','text','muted','secondary',
                         'selected','hover','pressed','focus','disabled','danger','dangerText','dangerPressed'])
        assert.match(ink[role],/^#[a-f0-9]{6}$/i);
    for (const background of ['bg','panel','surface','selected','hover']) {
        for (const label of ['text','accentText'])
            assert.ok(palette.contrast(ink[label],ink[background])>=4.5,choice.name+' '+label+' '+background);
    }
    for (const background of ['bg','panel','surface'])
        assert.ok(palette.contrast(ink.muted,ink[background])>=4.5,choice.name+' muted');
    assert.ok(palette.contrast(ink.dangerText,ink.danger)>=4.5);
    assert.ok(palette.contrast(ink.dangerText,ink.dangerPressed)>=4.5);
    assert.equal(ink.widgetShape,undefined);
    assert.equal(ink.bg,choice.palette.bg);
}
assert.equal(JSON.stringify(themes),original);
const pane={parent:{studioThemeScope:{colors:palette.resolve(themes[1])}}};
const child={parent:pane};
assert.equal(palette.forItem(child).bg,themes[1].bg);
pane.parent={studioThemeScope:{colors:palette.resolve(themes[7])}};
assert.equal(palette.forItem(child).bg,themes[7].bg);
pane.parent=null;
assert.equal(palette.forItem(child).bg,'#0e1018');
for (const file of fs.readdirSync(__dirname+'/../studio').filter(f=>f.endsWith('.qml')))
    assert.ok(!read(file).includes('StudioPalette.colors'),file);
assert.match(read('StudioWindow.qml'),/studioThemeScope: editorTheme/);
assert.match(read('StudioWindow.qml'),/theme: editorTheme.colors/);
assert.match(read('StudioThemeSettings.qml'),/enabled: !screenSettings.controller.following/);
assert.match(read('StudioPreferences.qml'),/property string themeId: "studio-minimal"/);
assert.match(read('StudioPreferences.qml'),/property bool followDashboardTheme: false/);
assert.doesNotMatch(read('StudioTheme.qml'),/store\.setTheme|store\.save/);
console.log('Studio themes: stable IDs, contrast, isolation, fallback and wiring PASS');

// Validate the same state precedence used by StudioControlBackground.
let cases = 0;
for (const choice of choices) {
    const ink = palette.resolve(choice.palette);
    assert.ok(palette.contrast(ink.onAccent, ink.accent) >= 4.5, choice.name);
    for (const bg of ['panel','surface','selected','hover','pressed','bg']) {
        assert.ok(palette.contrast(ink.focus, ink[bg]) >= 3, choice.name+' focus '+bg);
        assert.ok(palette.contrast(ink.disabled, ink[bg]) >= 4.5, choice.name+' disabled '+bg);
    }
    for (let mask=0;mask<32;mask++) {
        const [enabled,down,selected,hovered,flat]=[1,2,4,8,16].map(bit=>!!(mask&bit));
        const fill = palette.controlFill(ink,enabled,down,selected,hovered,flat);
        if (!enabled)
            assert.equal(fill,palette.controlFill(ink,false,false,selected,false,flat));
        if (enabled && down) assert.equal(fill,ink.pressed);
        else if (selected) assert.equal(fill,ink.selected);
        else if (enabled && hovered) assert.equal(fill,ink.hover);
        else assert.equal(fill,flat?'transparent':ink.surface);
        const label=!enabled?ink.disabled:selected?ink.accentText:ink.text;
        assert.ok(palette.contrast(label,fill==='transparent'?ink.panel:fill)>=4.5,choice.name+' '+mask);
        cases++;
    }
}
for (const name of ['Button','NavButton','TrackCheckBox','ThemeSettings','AudioRoute','PropertyInput'])
    assert.match(read('Studio'+name+'.qml'),/background:\s*StudioControlBackground\s*\{/);
assert.match(read('StudioFold.qml'),/StudioPalette\.controlFill\(section\.editorColors,/);
assert.match(read('StudioFold.qml'),/section\.editorColors\.focus/);
const face=read('StudioControlBackground.qml');
assert.match(face,/border.width: showFocus \? 2/);
assert.doesNotMatch(face,/MouseArea|TapHandler|Keys\.|onClicked|store\./);
assert.equal(JSON.stringify(themes),original);
console.log(cases+' Studio control states and nine palette contrasts PASS');
