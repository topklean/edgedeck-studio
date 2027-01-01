'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.join(__dirname, '..');
const read = f => fs.readFileSync(path.join(root, f), 'utf8');

let count = 0;
const ok = (v, msg) => { assert.ok(v, msg); count++; };

// 1. StudioDialogDragHandle invariants
const handleSrc = read('studio/StudioDialogDragHandle.qml');
ok(handleSrc.includes('function recenter()'), 'drag handle exposes recenter()');
ok(handleSrc.includes('function onAboutToShow()'), 'drag handle recenters on open');
ok(handleSrc.includes('onDoubleClicked: recenter()'), 'double-click recenters');
ok(handleSrc.includes('mapToItem(containerItem, mouse.x, mouse.y)'), 'zoom-safe overlay coordinates');
ok(!handleSrc.includes('StudioPalette.colors'), 'drag handle has no hardcoded palette');

// 2. All 8 Studio popup/dialog files use StudioDialogDragHandle and no longer lock position with anchors.centerIn: Overlay.overlay
const studioDialogs = [
    'studio/StudioColorPickerPopup.qml',
    'studio/StudioThemeEditorDialog.qml',
    'studio/StudioProfileDialog.qml',
    'studio/StudioProfileTransferDialog.qml',
    'studio/StudioPageIconDialog.qml',
    'studio/StudioAppPickerDialog.qml',
    'studio/StudioDeviceArtworkDialog.qml'
];
for (const file of studioDialogs) {
    const src = read(file);
    ok(src.includes('StudioDialogDragHandle'), file + ' embeds StudioDialogDragHandle');
    ok(!src.includes('anchors.centerIn: Overlay.overlay'), file + ' does not lock x/y via anchors.centerIn: Overlay.overlay');
}

// 3. Inline Studio confirmation/manager dialogs use StudioDialogDragHandle
for (const file of ['studio/StudioWindow.qml', 'studio/GlobalSettings.qml', 'studio/AccountSettings.qml']) {
    const src = read(file);
    ok(src.includes('StudioDialogDragHandle'), file + ' inline dialogs use StudioDialogDragHandle');
}

// 4. Core DeletionDialog stays decoupled from studio/ and supports recenter + drag
const delSrc = read('core/DeletionDialog.qml');
ok(!delSrc.includes('StudioDialogDragHandle'), 'core/DeletionDialog does not depend on studio/');
ok(!delSrc.includes('anchors.centerIn: parent\n    width:'), 'DeletionDialog no longer locks x/y via anchors.centerIn');
ok(delSrc.includes('function recenter()') && delSrc.includes('onAboutToShow:'), 'DeletionDialog recenters on open');
ok(delSrc.includes('onDoubleClicked: box.recenter()'), 'DeletionDialog double-click recenters');

console.log('Draggable dialogs & auto-recenter contracts: ' + count + ' assertions PASS');
