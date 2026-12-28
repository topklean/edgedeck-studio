'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.resolve(__dirname, '..');
const read = f => fs.readFileSync(path.join(root, f), 'utf8');

let count = 0;
function ok(v, m) { assert.ok(v, m); count++; }

// 1. Policy updated in AGENTS.md
const agents = read('AGENTS.md');
ok(!agents.includes('aperçus Studio strictement passifs'), 'AGENTS.md no longer mandates static-only Studio previews');
ok(agents.includes('aperçus Studio en direct lecture seule'), 'AGENTS.md documents live read-only Studio previews');

// 2. Preference & Window toggle wiring
const prefs = read('studio/StudioPreferences.qml');
ok(prefs.includes('property alias canvasLivePreview: settings.canvasLivePreview'), 'StudioPreferences exposes canvasLivePreview');
ok(prefs.includes('property bool canvasLivePreview: true'), 'canvasLivePreview defaults to true');

const win = read('studio/StudioWindow.qml');
ok(win.includes('property alias canvasLivePreview: studioPrefs.canvasLivePreview'), 'StudioWindow forwards canvasLivePreview');

// 3. StudioCanvasCatalog live read-only preview wiring + toolbar toggle
const catalog = read('studio/StudioCanvasCatalog.qml');
for (const token of [
    'objectName: "canvasLivePreviewButton"',
    'iconFile: "eye.svg"',
    'readonly property bool livePreviewEnabled: !win || win.canvasLivePreview !== false',
    'readonly property bool livePreviewActive: livePreviewEnabled && !!(win && win.visible && win.pagesTab)',
    'readonly property bool graphical: canvasPanel.livePreviewEnabled && !!widgetSpec',
    'active: win.pagesTab && block.visible && block.graphical && win.visible',
    'enabled:false',
    'obs:win.service.obs',
    'obsMacro:win.service.obsMacro',
    'audioNodes:win.service.audioNodes; peakBroker:win.service.audioPeakBroker || null',
    'id:audioMixerPreview',
    'musicService:win.service.musicService',
    'id:mediaMirrorPreview',
    'StudioMediaMirrorPreview {',
    'id:chatPreview',
    'id:twitchPagePreview',
    'id:systemPagePreview',
    'id:imagePreview',
    'id:basicMetricPreview'
]) ok(catalog.includes(token), 'StudioCanvasCatalog live preview wiring: ' + token);

// 4. Lightweight mirror for full-page video/Twitch players (never duplicates MediaPlayer/VideoOutput)
const mirror = read('studio/StudioMediaMirrorPreview.qml');
ok(!mirror.includes('MediaPlayer'), 'StudioMediaMirrorPreview never instantiates MediaPlayer');
ok(!mirror.includes('VideoOutput'), 'StudioMediaMirrorPreview never instantiates VideoOutput');
ok(!mirror.includes('TwitchPlayerView'), 'StudioMediaMirrorPreview never instantiates TwitchPlayerView');
ok(!/font\.pixelSize\s*:\s*\d+\.\d+/.test(mirror), 'StudioMediaMirrorPreview has integer font.pixelSize only');
ok(fs.existsSync(path.join(root, 'studio/icons/actions/eye.svg')), 'eye.svg toolbar icon exists');
ok(fs.existsSync(path.join(root, 'studio/icons/actions/canvas-maximize.svg')), 'canvas-maximize.svg exists');
ok(fs.existsSync(path.join(root, 'studio/icons/actions/canvas-restore.svg')), 'canvas-restore.svg exists');

// 5. Maximize canvas preview mode (fills Studio window, keeps only top toolbar)
ok(win.includes('property bool canvasMaximized: false'), 'StudioWindow exposes canvasMaximized');
ok(catalog.includes('objectName: "canvasMaximizeButton"'), 'StudioCanvasCatalog exposes maximize/restore button');
const pagesQml = read('studio/StudioPages.qml');
ok(pagesQml.includes('visible: !editorPage.canvasMaximized'), 'StudioPages hides side columns when canvasMaximized');

console.log(`${count} assertions Studio live Deck-synced preview (read-only, toggle, no duplicate player) PASS`);
