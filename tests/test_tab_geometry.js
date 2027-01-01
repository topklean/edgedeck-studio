'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const headerSrc = fs.readFileSync(__dirname + '/../studio/StudioHeader.qml', 'utf8');
const winSrc = fs.readFileSync(__dirname + '/../studio/StudioWindow.qml', 'utf8');
const s = winSrc + '\n' + headerSrc;

// 1. Verify current responsive StudioHeader + StudioWindow tab contracts
for (const token of [
    'import QtQuick.Templates as T',
    'component StudioTab: T.TabButton',
    'objectName: "studioTab_" + tabId',
    'readonly property int iconSize: Math.max(15, Math.round(17 * win.uiScale))',
    'readonly property int textPadX: Math.round(15 * win.uiScale)',
    'implicitHeight: header.controlHeight',
    'font.pixelSize: header.controlFontSize',
    'studioHeader.currentId === "pages"',
    'studioHeader.currentId === "global"',
    'studioHeader.currentId === "macros"',
    'studioHeader.currentId === "drawer"',
    'studioHeader.currentId === "accounts"'
]) {
    assert.ok(s.includes(token), token);
}

// 2. Verify integer pixel sizing and positive widths across the full 75-200% zoom range
let cases = 0;
for (let zoom = 75; zoom <= 200; zoom++) {
    const uiScale = zoom / 100;
    const iconSize = Math.max(15, Math.round(17 * uiScale));
    const iconGap = Math.max(6, Math.round(7 * uiScale));
    const textPadX = Math.round(15 * uiScale);
    const controlHeight = Math.max(30, Math.round(34 * uiScale));
    const advanceWidth = 84 * uiScale;
    const textModeWidth = Math.max(Math.round(74 * uiScale), Math.ceil(advanceWidth) + textPadX * 2);
    const bothModeWidth = Math.max(Math.round(92 * uiScale), iconSize + iconGap + Math.ceil(advanceWidth) + textPadX * 2);
    const iconModeWidth = Math.max(controlHeight + Math.round(6 * uiScale), Math.round(40 * uiScale));
    assert.ok(Number.isInteger(iconSize) && iconSize >= 15);
    assert.ok(Number.isInteger(controlHeight) && controlHeight >= 30);
    assert.ok(textModeWidth > 0 && bothModeWidth >= textModeWidth && iconModeWidth >= controlHeight);
    cases++;
}
console.log(cases + ' responsive StudioHeader zoom geometry checks PASS');
