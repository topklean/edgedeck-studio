// Targeted regression for the grouped-property separator rejected by QML in v0.3.9.
// This is not a general QML parser.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const drawer = fs.readFileSync(path.join(__dirname, '..', 'core/WidgetDrawer.qml'), 'utf8');
const invalidGroup = /\banchors\s*\{[^{}]*\}\s*;/;
const oldHeader = 'id: header; anchors {left:parent.left;right:parent.right;top:parent.top; margins:6}; height:36';
assert.match(oldHeader, invalidGroup, 'Regression fixture must detect the reported error');
assert.doesNotMatch(drawer, invalidGroup, 'QML anchors group must not be followed by a semicolon');
assert.match(drawer, /id:\s*header\s+anchors\s*\{\s*left:\s*parent\.left\s+right:\s*parent\.right\s+top:\s*parent\.top\s+margins:\s*6\s*\}\s+height:\s*36\b/, 'Header anchor geometry must be preserved');
console.log('3 assertions: targeted QML grouped-property regression OK (not a QML parser)');
