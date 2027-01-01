'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.join(__dirname, '..');
const read = f => fs.readFileSync(path.join(root, f), 'utf8');

const logic = vm.createContext({});
vm.runInContext(read('studio/ColorPickerLogic.js').replace(/^\.pragma library/, ''), logic);

const plain = x => JSON.parse(JSON.stringify(x));
let count = 0;
const eq = (a, b, msg) => { assert.deepEqual(plain(a), plain(b), msg); count++; };
const ok = (v, msg) => { assert.ok(v, msg); count++; };

// 1. Hex normalization (#rgb, #rrggbb, missing #, invalid)
eq(logic.normalizeHex('#ABC'), '#aabbcc', 'short #rgb expanded');
eq(logic.normalizeHex('63E6E2'), '#63e6e2', 'missing # added');
eq(logic.normalizeHex('  #123456 '), '#123456', 'trimmed');
eq(logic.normalizeHex(''), '', 'empty');
eq(logic.normalizeHex('#12345'), '', 'invalid length rejected');
eq(logic.normalizeHex('not-a-color'), '', 'invalid string rejected');

// 2. RGB <-> Hex round-trips
eq(logic.hexToRgb('#ff8000'), { r: 255, g: 128, b: 0 });
eq(logic.rgbToHex(255, 128, 0), '#ff8000');
eq(logic.rgbToHex(-10, 300, 127.6), '#00ff80', 'clamped RGB bytes');

// 3. HSV <-> Hex round-trips across primaries, grays, and theme colors
const samples = ['#000000', '#ffffff', '#ff0000', '#00ff00', '#0000ff', '#ffff00', '#00ffff', '#ff00ff', '#63e6e2', '#8552f5', '#286983', '#1e1f29'];
for (const hex of samples) {
    const hsv = logic.hexToHsv(hex);
    const back = logic.hsvToHex(hsv.h, hsv.s, hsv.v);
    eq(back, hex, 'HSV round-trip ' + hex);
}
eq(logic.hsvToHex(360, 1, 1), '#ff0000', 'hue wrap 360');
eq(logic.hsvToHex(-60, 1, 1), '#ff00ff', 'negative hue wrap');

// 4. Static wiring check: all 7 Studio/module views expose the shared visual picker
const wiredFiles = [
    ['studio/StudioThemeEditorDialog.qml', 'StudioColorField'],
    ['studio/MonitorProperties.qml', 'StudioColorField'],
    ['studio/StudioGroupFrameProperties.qml', 'StudioColorPickerPopup'],
    ['studio/StudioMusicPlayerProperties.qml', 'StudioColorPickerPopup'],
    ['studio/StudioPluginActionProperties.qml', 'StudioColorPickerPopup'],
    ['modules/streamdeck/StreamDeckPagesEditor.qml', 'Studio.StudioColorPickerPopup'],
    ['studio/StudioMacroNodeCanvas.qml', 'StudioColorPickerPopup']
];
for (const [file, token] of wiredFiles) {
    ok(read(file).includes(token), file + ' wired with ' + token);
}

// 5. Isolation check: no direct StudioPalette.colors in new components
for (const file of ['studio/StudioColorPickerPopup.qml', 'studio/StudioColorField.qml']) {
    ok(!read(file).includes('StudioPalette.colors'), file + ' uses StudioPalette.forItem');
}

console.log('Visual color picker logic & 7-view wiring: ' + count + ' assertions PASS');
