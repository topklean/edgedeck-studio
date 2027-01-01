'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.join(__dirname, '..');
const L = require('./helpers/layout')();

function loadModule(relPath) {
    const src = fs.readFileSync(path.join(root, relPath), 'utf8').replace(/^\.pragma library\s*/m, '');
    const ctx = vm.createContext({ Math, Number, String, Array, Object, JSON, RegExp });
    vm.runInContext(src, ctx);
    return ctx;
}

const M = loadModule('widgets/MusicPlayer.js');
const R = loadModule('modules/audio/AudioRouting.js');
const SC = loadModule('studio/StudioCatalog.js');

let checks = 0;
const norm = v => v === undefined ? undefined : JSON.parse(JSON.stringify(v));
function eq(a, b, msg) { assert.deepEqual(norm(a), norm(b), msg); checks++; }
function ok(v, msg) { assert.ok(v, msg); checks++; }

// 1. Catalogue, overlay & audio routing integration
const spec = L.spec('music_player');
ok(spec, 'music_player exists in LayoutCatalog');
eq(spec.group, 'Multimédia');
eq(spec.name, 'Lecteur de musique');
eq(L.integratedAudio('music_player'), true, 'music_player supports integrated audio routing');
eq(L.overlayEligible('music_player'), false, 'music_player excluded from overlay drawer');
eq(SC.styleLabel(spec), 'Lecteur audio');

// Routing instances recognize music_player
const fakeModel = {
    rows: [
        { wid: 'w1', pid: 'p1', kind: 'music_player', label: 'Ma Musique', audioDeviceId: 'text:alsa_out' },
        { wid: 'w2', pid: 'p1', kind: 'clock', label: 'Horloge', audioDeviceId: 'text:ignored' }
    ],
    get count() { return this.rows.length; },
    get(i) { return this.rows[i]; }
};
const instances = R.playerInstances(fakeModel);
eq(instances.length, 1);
eq(instances[0].role, 'music');
eq(instances[0].wid, 'w1');
eq(R.resolveTarget(instances, 'music'), { ok: true, wid: 'w1', role: 'music' });
eq(R.resolveTarget([], 'music'), { ok: false, error: 'no-instance' });
eq(R.requestsFromModel(fakeModel)['widget:w1'], 'text:alsa_out');

// Schema-1 validation preserves audioDeviceId on music_player
const cfg = L.defaultConfig();
cfg.widgets.push(Object.assign({ wid: 'mp1', pid: 'page-1', kind: 'music_player', path: '/home/user/Music', audioDeviceId: 'text:sink-1' }, L.findFree('music_player', [])));
const validated = L.validate(cfg);
eq(validated.widgets[0].kind, 'music_player');
eq(validated.widgets[0].audioDeviceId, 'text:sink-1');
eq(validated.widgets[0].path, '/home/user/Music');

// 2. M04 contract & preferences normalization
const defaults = JSON.parse(M.preferences('{}'));
eq(defaults.continueOffPage, true);
eq(defaults.showPlaylist, true);
eq(defaults.showFormatBadge, true);
eq(defaults.waveformMode, 'both');
eq(defaults.waveformStyle, 'capsule');
eq(defaults.repeatMode, 'all');
eq(defaults.shuffle, false);
eq(defaults.volume, 75);
eq(defaults.splitRatio, 0.56);
eq(defaults.activePlaylist, '');
eq(defaults.sortMode, 'custom');
eq(defaults.viewMode, 'tracks');
eq(defaults.resumeSession, true);
eq(defaults.extraFolders, []);
eq(defaults.excludedFolders, []);
eq(defaults.useDefaultMusicDir, true);

const custom = JSON.parse(M.preferences(JSON.stringify({
    continueOffPage: false,
    waveformMode: 'track',
    waveformStyle: 'aurora',
    repeatMode: 'one',
    shuffle: true,
    volume: 140,
    splitRatio: 0.68,
    activePlaylist: 'managed:Chill.m3u8',
    sortMode: 'lossless',
    viewMode: 'albums',
    resumeSession: false
})));
eq(custom.continueOffPage, false);
eq(custom.waveformMode, 'track');
eq(custom.waveformStyle, 'aurora');
eq(custom.repeatMode, 'one');
eq(custom.shuffle, true);
eq(custom.volume, 100);
eq(custom.splitRatio, 0.68);
eq(custom.activePlaylist, 'managed:Chill.m3u8');
eq(custom.sortMode, 'lossless');
eq(custom.viewMode, 'albums');
eq(custom.resumeSession, false);

// Invalid M04 values rejected cleanly
eq(M.contract.kind, 'music_player');
eq(M.contract.rules.waveformMode('invalid'), undefined);
eq(M.contract.rules.waveformStyle('sparkle'), undefined);
eq(M.contract.rules.repeatMode('forever'), undefined);
eq(M.contract.rules.sortMode('random_bad'), undefined);
eq(M.contract.rules.sortMode('artist'), 'artist');
eq(M.cycleSortMode('custom'), 'title');
eq(M.cycleSortMode('lossless'), 'custom');
eq(M.sortModeShortLabel('lossless'), 'Lossless');
eq(M.contract.rules.volume(NaN), undefined);
eq(M.contract.rules.splitRatio(NaN), undefined);
eq(M.contract.rules.splitRatio(0.95), 0.78);
eq(M.contract.rules.splitRatio(0.10), 0.28);
eq(M.contract.rules.activePlaylist('bad\x00name'), undefined);
eq(M.contract.rules.volume(42.6), 43);
eq(M.cycleWaveformStyle('capsule'), 'soundwave');
eq(M.cycleWaveformStyle('line'), 'capsule');

// M04 roundtrip via Layout.pluginSetting / changePluginSetting
const preserved0 = L.readDashboard(JSON.stringify(validated)).preserved;
const preserved1 = L.changePluginSetting(preserved0, 'mp1', 'music_player', M.contract, 'waveformStyle', 'line');
eq(L.pluginSetting(preserved1, 'mp1', 'music_player', M.contract, 'waveformStyle'), 'line');

// 3. Playback helpers: formatTime, filterTracks, shuffle, next/previous, seek
eq(M.formatTime(0), '0:00');
eq(M.formatTime(65000), '1:05');
eq(M.formatTime(3661000), '1:01:01');
eq(M.formatTime(-5), '0:00');

const sampleTracks = M.demoTracks();
eq(M.filterTracks(sampleTracks, '').length, 4);
eq(M.filterTracks(sampleTracks, 'flac').length, 1);
eq(M.filterTracks(sampleTracks, 'WAV studio').length, 1);
eq(M.filterTracks(sampleTracks, 'zzz-none').length, 0);

eq(M.cycleRepeat('none'), 'all');
eq(M.cycleRepeat('all'), 'one');
eq(M.cycleRepeat('one'), 'none');

const order = M.buildShuffleOrder(5, 2, () => 0.4);
eq(order.length, 5);
eq(order[0], 2);
eq(new Set(order).size, 5);

// Next track logic
eq(M.nextTrackIndex(0, 4, 'none', false, [], true), 1);
eq(M.nextTrackIndex(3, 4, 'none', false, [], true), -1);
eq(M.nextTrackIndex(3, 4, 'all', false, [], true), 0);
eq(M.nextTrackIndex(2, 4, 'one', false, [], true), 2);
eq(M.nextTrackIndex(2, 4, 'one', false, [], false), 3);
eq(M.nextTrackIndex(2, 5, 'all', true, [2, 4, 0, 3, 1], true), 4);

// Previous track logic (standard >3s restarts current track)
eq(M.previousTrackAction(2, 4500, 4, 'all', false, []), { index: 2, restart: true });
eq(M.previousTrackAction(2, 1200, 4, 'all', false, []), { index: 1, restart: false });
eq(M.previousTrackAction(0, 500, 4, 'all', false, []), { index: 3, restart: false });
eq(M.previousTrackAction(0, 500, 4, 'none', false, []), { index: 0, restart: true });

// Seek computation
eq(M.computeSeekPosition(50, 200, 120000), 30000);
eq(M.computeSeekPosition(-10, 200, 120000), 0);
eq(M.computeSeekPosition(999, 200, 120000), 120000);

// Drag-and-drop reorderTracks keeps playing track index synchronized
const r1 = M.reorderTracks(['a', 'b', 'c', 'd'], 3, 1, 3);
eq(r1, { tracks: ['a', 'd', 'b', 'c'], currentIndex: 1, changed: true });
const r2 = M.reorderTracks(['a', 'b', 'c', 'd'], 0, 2, 1);
eq(r2, { tracks: ['b', 'c', 'a', 'd'], currentIndex: 0, changed: true });
const r3 = M.reorderTracks(['a', 'b', 'c', 'd'], 2, 0, 1);
eq(r3, { tracks: ['c', 'a', 'b', 'd'], currentIndex: 2, changed: true });
eq(M.reorderTracks(['a', 'b'], 1, 1, 0).changed, false);
eq(M.dropIndexForY(-10, 35, 5), 0);
eq(M.dropIndexForY(75, 35, 5), 2);
eq(M.dropIndexForY(999, 35, 5), 4);

// Wave 1 helpers: formatSampleRate, formatTrackBadge, formatTotalDuration & extended search
eq(M.formatSampleRate(44100), '44.1k');
eq(M.formatSampleRate(96000), '96k');
eq(M.formatTrackBadge({ format: 'FLAC', lossless: true, bitDepth: 24, sampleRate: 96000 }), 'FLAC · 24b/96k');
eq(M.formatTrackBadge({ format: 'ALAC', lossless: true, bitDepth: 16, sampleRate: 44100 }), 'ALAC · 16b/44.1k');
eq(M.formatTrackBadge({ format: 'MP3', lossless: false, sampleRate: 44100, bitrateKbps: 320 }), 'MP3 · 320k');
eq(M.formatTrackBadge({ format: 'OPUS', lossless: false, sampleRate: 48000 }), 'OPUS · 48k');
eq(M.formatTotalDuration(3840), '1h 04m');
eq(M.formatTotalDuration(125), '2m 05s');
eq(M.filterTracks([{ title: 'A', artist: 'B', year: '2025', genre: 'Synthwave', codec: 'ALAC' }], 'synthwave 2025 alac').length, 1);

// Wave 2 helpers: reversible sortTracks, formatPlaylistMeta, favoritesMap, add feedback
eq(M.formatPlaylistMeta(18, 3840, 'M3U8'), '18 pistes · 1h 04m');
eq(M.formatPlaylistMeta(1, 0, 'DIR'), '1 piste · DIR');
eq(M.formatPlaylistMeta(0, 0, ''), '0 piste');

const favMap = M.buildFavoritesMap(['/m/a.flac', '/m/b.mp3']);
eq(M.isFavoriteTrack(favMap, { path: '/m/a.flac' }), true);
eq(M.isFavoriteTrack(favMap, { path: '/m/c.wav' }), false);
eq(M.formatAddFeedback('Chill', 1, 0), 'Ajoutée à « Chill »');
eq(M.formatAddFeedback('Chill', 0, 1), 'Déjà présente dans « Chill »');
eq(M.formatAddFeedback('Chill', 3, 2), '3 ajoutées · 2 doublons ignorés');

const sortInput = [
    { title: 'Zeta', artist: 'Beta', album: 'B-Alb', trackNumber: 2, duration: 240, lossless: false, bitrateKbps: 320 },
    { title: 'Écho', artist: 'Alpha', album: 'A-Alb', trackNumber: 1, duration: 180, lossless: true, bitDepth: 16, sampleRate: 44100 },
    { title: 'Alpha', artist: 'Alpha', album: 'A-Alb', trackNumber: 3, duration: 300, lossless: true, bitDepth: 24, sampleRate: 96000 },
    { title: 'Ambient', artist: '', album: '', trackNumber: 0, duration: 120, lossless: false, bitrateKbps: 192 }
];
const snapBefore = JSON.stringify(sortInput);
eq(M.sortTracks(sortInput, 'custom').map(t => t.title), ['Zeta', 'Écho', 'Alpha', 'Ambient']);
eq(M.sortTracks(sortInput, 'title').map(t => t.title), ['Alpha', 'Ambient', 'Écho', 'Zeta']);
eq(M.sortTracks(sortInput, 'title').map(t => t.originalIndex), [2, 3, 1, 0]);
eq(M.sortTracks(sortInput, 'artist').map(t => t.title), ['Écho', 'Alpha', 'Zeta', 'Ambient']);
eq(M.sortTracks(sortInput, 'album').map(t => t.title), ['Écho', 'Alpha', 'Zeta', 'Ambient']);
eq(M.sortTracks(sortInput, 'duration').map(t => t.title), ['Ambient', 'Écho', 'Zeta', 'Alpha']);
eq(M.sortTracks(sortInput, 'lossless').map(t => t.title), ['Alpha', 'Écho', 'Zeta', 'Ambient']);
eq(JSON.stringify(sortInput), snapBefore, 'sortTracks never mutates input order');

// Wave 3 helpers: play queue ("À suivre"), peekNextTrack, formatUpNext, smart views & session state
const qt1 = { path: '/m/1.flac', title: 'First', artist: 'A1' };
const qt2 = { path: '/m/2.flac', title: 'Second', artist: 'A2' };
const qt3 = { path: '/m/3.mp3', title: 'Third', artist: 'A3' };
let q = [];
let qRes = M.enqueueLast(q, qt1);
eq(qRes.added, true); q = qRes.queue;
qRes = M.enqueueLast(q, qt2);
eq(qRes.added, true); q = qRes.queue;
eq(M.enqueueLast(q, qt1).added, false);
q = M.enqueueNext(q, qt3);
eq(q.map(t => t.title), ['Third', 'First', 'Second']);
// enqueueNext deduplicates by moving existing track to front
q = M.enqueueNext(q, qt2);
eq(q.map(t => t.title), ['Second', 'Third', 'First']);
q = M.moveQueueItem(q, 2, 0);
eq(q.map(t => t.title), ['First', 'Second', 'Third']);
q = M.removeFromQueue(q, 1);
eq(q.map(t => t.title), ['First', 'Third']);
const shifted = M.shiftQueue(q);
eq(shifted.track.title, 'First');
eq(shifted.queue.map(t => t.title), ['Third']);

const peekQ = M.peekNextTrack(sampleTracks, 0, 'all', false, [], [qt2, qt3]);
eq(peekQ.source, 'queue');
eq(peekQ.queueCount, 2);
eq(M.formatUpNext(peekQ), 'À suivre (file · 2) : Second — A2');

const peekPl = M.peekNextTrack(sampleTracks, 0, 'all', false, [], []);
eq(peekPl.source, 'playlist');
eq(peekPl.index, 1);
eq(M.formatUpNext(peekPl), 'À suivre : Warm Tape Loop — Studio Sessions');

const peekOne = M.peekNextTrack(sampleTracks, 0, 'one', false, [], []);
eq(peekOne.source, 'repeat-one');
eq(M.formatUpNext(peekOne), 'En boucle : Midnight Pulse — EdgeDeck Audio');

eq(M.isSmartPlaylistId('smart:lossless'), true);
eq(M.isSmartPlaylistId('managed:Mix.m3u8'), false);
eq(M.smartPlaylistIcon('recent'), 'clock');
eq(M.smartPlaylistIcon('most_played'), 'spark');
eq(M.smartPlaylistIcon('lossless'), 'hd');

const normSession = M.normalizeSessionState({ playlistId: 'smart:recent', positionMs: 12345.6, viewMode: 'albums', selectedGroupKey: 'alb:neon city', sortMode: 'lossless', volume: 200, repeatMode: 'bad', queuePaths: ['/a.flac', ''] });
eq(normSession.playlistId, 'smart:recent');
eq(normSession.positionMs, 12346);
eq(normSession.viewMode, 'albums');
eq(normSession.selectedGroupKey, 'alb:neon city');
eq(normSession.sortMode, 'lossless');
eq(normSession.volume, 100);
eq(normSession.repeatMode, 'all');
eq(normSession.queuePaths, ['/a.flac']);

// Wave 4 helpers: viewMode, album/folder grouping, batch enqueue, technical summary
eq(M.contract.rules.viewMode('invalid'), undefined);
eq(M.contract.rules.viewMode('artists'), 'artists');
eq(M.contract.rules.viewMode('folders'), 'folders');
eq(M.cycleViewMode('tracks'), 'albums');
eq(M.cycleViewMode('albums'), 'artists');
eq(M.cycleViewMode('artists'), 'folders');
eq(M.cycleViewMode('folders'), 'tracks');
eq(M.viewModeShortLabel('albums'), 'Albums');
eq(M.viewModeShortLabel('artists'), 'Artistes');

const tech = M.trackTechnicalSummary({ format: 'FLAC', lossless: true, bitDepth: 24, sampleRate: 96000, channels: 2, year: '2025', genre: 'Ambient', duration: 245 });
ok(tech.includes('FLAC · 24b/96k') && tech.includes('Stéréo') && tech.includes('2025') && tech.includes('Ambient') && tech.includes('4:05'), 'trackTechnicalSummary formats all fields');

const groupTracks = [
    { path: '/music/Synth/02.flac', title: 'Track Two', artist: 'A1', album: 'Neon City', trackNumber: 2, duration: 200, lossless: true, coverUrl: 'file:///c1.jpg', year: '2024' },
    { path: '/music/Synth/01.flac', title: 'Track One', artist: 'A1', album: 'Neon City', trackNumber: 1, duration: 180, lossless: true, coverUrl: '', year: '2024' },
    { path: '/music/LoFi/chill.mp3', title: 'Rain', artist: 'B1', album: '', trackNumber: 0, duration: 150, lossless: false, coverUrl: 'file:///c2.png' }
];
const albums = M.groupTracksByAlbum(groupTracks, '');
eq(albums.length, 2);
const neon = albums.find(a => a.title === 'Neon City');
ok(neon, 'Neon City album grouped');
eq(neon.count, 2);
eq(neon.allLossless, true);
eq(neon.coverUrl, 'file:///c1.jpg');
eq(neon.tracks.map(t => t.title), ['Track One', 'Track Two'], 'Album tracks sorted by trackNumber');
eq(neon.subtitle, 'A1 · 2024');

const folders = M.groupTracksByFolder(groupTracks, '');
eq(folders.length, 2);
eq(folders.map(f => f.title), ['LoFi', 'Synth']);
eq(M.groupTracksByAlbum(groupTracks, 'rain').length, 1);
eq(M.findGroupKeyForTrack(groupTracks, groupTracks[0], 'albums'), neon.key);

const manyLast = M.enqueueManyLast([qt1], [qt1, qt2, qt3]);
eq(manyLast.added, 2);
eq(manyLast.queue.map(t => t.title), ['First', 'Second', 'Third']);

// Multi-folder sources & excluded subfolders (M04 scalar JSON roundtrip)
const preservedExtra = L.changePluginSetting(preserved1, 'mp1', 'music_player', M.contract, 'extraFoldersJson', JSON.stringify(['/x/one', '/y/two']));
eq(L.pluginSetting(preservedExtra, 'mp1', 'music_player', M.contract, 'extraFoldersJson'), '["/x/one","/y/two"]');
const preservedExcl = L.changePluginSetting(preservedExtra, 'mp1', 'music_player', M.contract, 'excludedFoldersJson', JSON.stringify(['/x/one/skip']));
eq(L.pluginSetting(preservedExcl, 'mp1', 'music_player', M.contract, 'excludedFoldersJson'), '["/x/one/skip"]');
const preservedDefOff = L.changePluginSetting(preservedExcl, 'mp1', 'music_player', M.contract, 'useDefaultMusicDir', false);
eq(L.pluginSetting(preservedDefOff, 'mp1', 'music_player', M.contract, 'useDefaultMusicDir'), false);

// 4. Canvas waveform drawing across all 3 modes x 7 styles (each style distinct even in live mode)
function mockCanvasContext() {
    const counts = { fillRect: 0, fill: 0, stroke: 0, quadraticCurveTo: 0, ops: 0 };
    const track = k => () => { counts[k] = (counts[k] || 0) + 1; counts.ops++; };
    const noop = () => { counts.ops++; };
    return {
        counts,
        get ops() { return counts.ops; },
        clearRect: noop, save: noop, restore: noop, beginPath: noop, closePath: noop,
        moveTo: noop, lineTo: noop, quadraticCurveTo: track('quadraticCurveTo'), arc: noop,
        rect: noop, clip: noop, stroke: track('stroke'), fill: track('fill'), fillRect: track('fillRect'),
        createLinearGradient: () => ({ addColorStop: noop })
    };
}
const demoBars = M.demoWaveform(96);
eq(demoBars.length, 96);
for (const mode of ['track', 'live', 'both']) {
    const signatures = new Map();
    for (const style of ['capsule', 'soundwave', 'aurora', 'spectrum', 'bars', 'mirror', 'line']) {
        const ctx = mockCanvasContext();
        M.drawWaveform(ctx, 320, 64, demoBars, 0.42, style, mode, L.themes[0], true, 0.65, 1.5);
        ok(ctx.ops > 10, `drawWaveform renders for ${mode}/${style}`);
        signatures.set(style, JSON.stringify(ctx.counts));
    }
    ok(signatures.get('capsule') !== signatures.get('bars'), `${mode}: capsule distinct from bars`);
    ok(signatures.get('soundwave') !== signatures.get('bars'), `${mode}: soundwave distinct from bars`);
    ok(signatures.get('spectrum') !== signatures.get('bars'), `${mode}: spectrum distinct from bars`);
    ok(signatures.get('mirror') !== signatures.get('bars'), `${mode}: mirror distinct from bars`);
    ok(signatures.get('aurora') !== signatures.get('line'), `${mode}: aurora distinct from line`);
}
eq(M.styleShortLabel('spectrum'), 'Spectre LED');

// Live envelope follows volume (0 volume -> 0 energy)
eq(M.liveEnvelopeAt(demoBars, 0.5, 0, true, 1.0), 0);
ok(M.liveEnvelopeAt(demoBars, 0.5, 1.0, true, 1.0) > M.liveEnvelopeAt(demoBars, 0.5, 0.3, true, 1.0));
eq(M.liveEnvelopeAt(demoBars, 0.5, 1.0, false, 1.0), 0);

// 5. Static wiring & Qt 6.12 int pixelSize guard
const widgetQml = fs.readFileSync(path.join(root, 'widgets/MusicPlayerWidget.qml'), 'utf8');
const musicModuleDir = path.join(root, 'modules/music');
const musicModuleFiles = fs.readdirSync(musicModuleDir).filter(f => f.endsWith('.qml')).sort();
const musicUiQml = widgetQml + '\n' + musicModuleFiles.map(f => fs.readFileSync(path.join(musicModuleDir, f), 'utf8')).join('\n');
const backendClientQml = fs.readFileSync(path.join(musicModuleDir, 'MusicBackendClient.qml'), 'utf8');
const jobsControllerQml = fs.readFileSync(path.join(musicModuleDir, 'MusicJobsController.qml'), 'utf8');
const serviceQml = fs.readFileSync(path.join(root, 'core/MusicService.qml'), 'utf8');
const engineQml = fs.readFileSync(path.join(root, 'widgets/MusicPlayerEngine.qml'), 'utf8');
const propsQml = fs.readFileSync(path.join(root, 'studio/StudioMusicPlayerProperties.qml'), 'utf8');
const hostQml = fs.readFileSync(path.join(root, 'widgets/WidgetHost.qml'), 'utf8');
const shellQml = fs.readFileSync(path.join(root, 'shell.qml'), 'utf8');
const catalogQml = fs.readFileSync(path.join(root, 'studio/StudioCanvasCatalog.qml'), 'utf8');
const wpQml = fs.readFileSync(path.join(root, 'studio/StudioWidgetProperties.qml'), 'utf8');

ok(!musicUiQml.includes('import QtMultimedia'), 'MusicPlayerWidget & modules/music isolate QtMultimedia into MusicPlayerEngine');
ok(!serviceQml.includes('import QtMultimedia'), 'MusicService isolates QtMultimedia behind Loader');
ok(!musicUiQml.includes('id: engineLoader'), 'MusicPlayerWidget never instantiates duplicate playback engines');
ok(serviceQml.includes('active: svc.enabled && !!svc.audioRouting'), 'Single MusicService engine stays inactive unless enabled');
ok(serviceQml.includes('setSource(Qt.resolvedUrl("../widgets/MusicPlayerEngine.qml")'), 'MusicService Loader passes initial properties via setSource');
ok(serviceQml.includes('if (status === Loader.Ready && item) return'), 'MusicService prevents duplicate MusicPlayerEngine instantiation');
ok(!engineQml.includes('required property'), 'MusicPlayerEngine avoids required properties incompatible with Loader.source');
ok(engineQml.includes('function loadAndPlay('), 'MusicPlayerEngine exposes synchronous loadAndPlay');
ok(engineQml.includes('function reopenOnRouteChange(') && engineQml.includes('Component.onDestruction:'), 'MusicPlayerEngine cleanly closes old stream on route switch and destruction');
ok(musicUiQml.includes('Audio.RoutedAudioOutput') === false, 'MusicPlayerWidget delegates RoutedAudioOutput to engine');
ok(widgetQml.includes('property var musicService: null') && widgetQml.includes('function scrollToActiveTrack(') && widgetQml.includes('positionViewAtIndex('), 'MusicPlayerWidget binds shared MusicService and auto-scrolls to active track');
ok(shellQml.includes('MusicService {') && shellQml.includes('musicPlayerService.reloadForProfile()') && hostQml.includes('musicService:host.service.musicService'), 'shell.qml mounts single profile MusicService and injects it into every MusicPlayerWidget');
ok(musicUiQml.includes('id: coverArtImage') && musicUiQml.includes('currentCoverUrl'), 'MusicNowPlayingView renders cover art with fallback');
ok(!widgetQml.includes('LECTEUR MUSIQUE'), 'Default LECTEUR MUSIQUE header label removed');
ok(widgetQml.includes('id: transportBar') && musicUiQml.includes('id: transportControlsRow') && widgetQml.includes('MusicMod.MusicBackdrop') && widgetQml.includes('MusicMod.MusicNowPlayingView'), 'Full-frame Now Playing + floating full-width transport dock + multi-mode backdrop wired');
ok(widgetQml.includes('component MediaCtrlBtn') && musicUiQml.includes('id: waveStyleChip'), 'Modern circular media controls and quick waveform style switcher present');
ok(widgetQml.includes('id: builtInPickerBar') && widgetQml.includes('openBuiltInTrackPickerFor'), 'Built-in Deck track picker present without requiring external OS dialog');
ok(widgetQml.includes('component IconGlyph') && !musicUiQml.includes('♪+') && !musicUiQml.includes('⤓') && fs.readFileSync(path.join(musicModuleDir, 'MusicIconGlyph.qml'), 'utf8').includes('data:image/svg+xml'), 'Unified minimalist SVG IconGlyph replaces Unicode characters and heavy Canvas FBOs');
ok(serviceQml.includes('function prefetchNextWaveform(') && serviceQml.includes('_waveformCache'), 'MusicService caches waveforms in memory and prefetches next track waveform');
ok(musicUiQml.includes('id: dragHandle') && musicUiQml.includes('id: dragGhost') && widgetQml.includes('commitTrackReorder'), 'Track drag-and-drop reorder wired with persistence');
ok(widgetQml.includes('id: playlistPane') && widgetQml.includes('radius: 0') && musicUiQml.includes('height: host.trackRowHeight'), 'Flush square playlist column and zoomable enlarged playlist track rows');
ok(widgetQml.includes('id: playlistDrawerItem') && musicUiQml.includes('id: playlistPull') && musicUiQml.includes('objectName: "musicPlaylistSheet"'), 'Top-down playlist management drawer present over track list');
ok(musicUiQml.includes('id: targetPlaylistPicker') && widgetQml.includes('id: batchAddFilteredBtn') && serviceQml.includes('function runBatchAdd('), 'Wave 2 explicit playlist picker and batch add present');
ok(musicUiQml.includes('id: nowPlayingFavBtn') && widgetQml.includes('function toggleFavoriteTrack('), 'Wave 2 1-tap favorites heart toggle present');
ok(widgetQml.includes('id: sortModePill') && widgetQml.includes('cycleSortModeAction') && propsQml.includes('id: sortModeCombo'), 'Wave 2 reversible track sort pill and Studio combo present');
ok(widgetQml.includes('function commitRenamePlaylist(') && widgetQml.includes('function duplicatePlaylistAction(') && !widgetQml.includes('openImportPlaylistPicker') && !widgetQml.includes('openExportPlaylistPicker') && !serviceQml.includes('id: pickerProc'), 'Drawer rename & duplicate present; dead OS file-picker buttons/process cleaned from Deck');
ok(musicUiQml.includes('id: queuePanel') && musicUiQml.includes('id: queueToggleBtn'), 'Wave 3 play queue overlay and toggle present');
ok(serviceQml.includes('"save-state"') && serviceQml.includes('"record-play"') && engineQml.includes('function loadAtPosition('), 'Wave 3 session persistence, play history recording and engine seek-resume present');
ok(propsQml.includes('id: resumeSessionSwitch'), 'Wave 3 Studio exposes resumeSession switch');
ok(musicUiQml.includes('id: trackContextMenu') && widgetQml.includes('function openTrackMenu(') && musicUiQml.includes('onPressAndHold:'), 'Wave 4 per-track context menu wired on button, right-click and long-press');
ok(widgetQml.includes('id: albumFolderGrid') && widgetQml.includes('id: groupDetailView') && widgetQml.includes('id: viewModePill'), 'Wave 4 Albums/Folders cover-art GridView and detail view present');
ok(propsQml.includes('id: viewModeCombo'), 'Wave 4 Studio exposes default viewMode combo');
ok(propsQml.includes('id: sourceFoldersList') && propsQml.includes('id: excludedFoldersSection') && propsQml.includes('removeDefaultMusicDir') && propsQml.includes('runLibraryConfigMutation'), 'Studio manages profile-shared multi-folder sources, 1-click remove and excluded subfolders');
ok(musicUiQml.includes('id: hideGroupFolderBtn') && widgetQml.includes('function excludeFolderAction(') && serviceQml.includes('"exclude-folder"') && musicUiQml.includes('iconName === "eyeOff"'), 'Deck exposes non-destructive profile-shared folder exclusion');
ok(musicUiQml.includes('horizontalAlignment: Text.AlignHCenter') && musicUiQml.includes('verticalAlignment: Text.AlignVCenter'), 'PlayerBtn text labels are centered horizontally and vertically');
ok(jobsControllerQml.includes('id: scanIndexProc') && serviceQml.includes('id: jobsController') && serviceQml.includes('id: backendClient') && !serviceQml.includes('Process {') && backendClientQml.includes('backend/music_worker.py') && serviceQml.includes('"query-tracks"') && serviceQml.includes('"query-groups"') && serviceQml.includes('"query-group-tracks"'), 'SQLite 50K+ background scan (MusicJobsController) and persistent RPC worker (MusicBackendClient) wired in MusicService with zero direct Process in MusicService');
ok(widgetQml.includes('function loadMoreTracks(') && widgetQml.includes('function loadMoreGroups(') && widgetQml.includes('function playGroupCard('), 'MusicPlayerWidget supports paginated loading and SQLite album card quick-play');
ok(serviceQml.includes('function cancelIndexScan(') && jobsControllerQml.includes('"--progress"') && serviceQml.includes('indexStatusText'), 'MusicJobsController streams --progress and MusicService exposes cancelIndexScan');
ok(widgetQml.includes('id: topIndexBar') && !widgetQml.includes('id: headerIndexBar') && widgetQml.includes('id: indexBadgePill') && widgetQml.includes('id: deckStopIndexBtn'), 'Deck implements single D3 top progress bar (no duplicate headerIndexBar), percentage badge and Stop');
ok(propsQml.includes('id: studioIndexProgressCard') && propsQml.includes('id: studioStopIndexBtn') && propsQml.includes('id: studioReindexBtn'), 'Studio inspector implements S1 indexing progress card with Re-index and Stop');
const studioWinQml = fs.readFileSync(path.join(root, 'studio/StudioWindow.qml'), 'utf8');
ok(studioWinQml.includes('objectName: "statusMusicIndex"') && studioWinQml.includes('cancelBackgroundWork()'), 'Studio global status bar exposes live indexing/enrichment indicator and Stop');
ok(jobsControllerQml.includes('id: enrichProc') && serviceQml.includes('"enrich-track"') && serviceQml.includes('function startBatchEnrich(') && serviceQml.includes('function cancelEnrich(') && serviceQml.includes('function enrichSingleTrack('), 'MusicService + MusicJobsController wire batch online enrichment, Stop and on-demand AcoustID single-track lookup');
ok(musicUiQml.includes('id: enrichFold') && musicUiQml.includes('id: studioEnrichCard') && musicUiQml.includes('id: enrichEnabledSwitch') && musicUiQml.includes('echoMode: TextInput.Password') && propsQml.includes('enrich-save-config') && propsQml.includes('MusicMod.StudioMusicEnrichSection'), 'Studio inspector exposes opt-in online enrichment via StudioMusicEnrichSection, sources, 0600 secret inputs and progress card');
ok(widgetQml.includes('readonly property bool liveServiceBound:') && widgetQml.includes('readonly property bool demoPreview:'), 'MusicPlayerWidget preview supports live read-only sync with MusicService and graceful demo fallback');
ok(widgetQml.includes('function enrichTrackAction(') && musicUiQml.includes('Identifier par empreinte audio (AcoustID)'), 'Deck track context menu exposes online lookup and AcoustID fingerprint identification');
ok(musicUiQml.includes('model: host.tracksListCount') && musicUiQml.includes('model: host.groupsGridCount') && widgetQml.includes('function onJumpGroupsToIndex('), 'MusicPlayerWidget uses virtual sparse models so A-Z jumps scroll in-place without filtering and paging never jumps to top');
ok(widgetQml.includes('id: loadingMorePill') && widgetQml.includes('id: viewLoadingVeil') && musicUiQml.includes('id: azIndexRail') && musicUiQml.includes('id: azLoupeBubble'), 'L3 hybrid loading feedback and P3 A-Z jump rail with loupe present');
ok(widgetQml.includes('id: trackFilterBar') && !widgetQml.includes('root.tracks.length > 3') && widgetQml.includes('id: searchEmptyState'), 'Search bar stays visible even when search returns 0 results, with clear-search empty state');
ok(serviceQml.includes('function _restoreGroupsCache(') && serviceQml.includes('function saveScrollPosition(') && serviceQml.includes('function ensureGroupPage(') && serviceQml.includes('function jumpToLetter('), 'M1 per-view cache/scroll memory, bidirectional sparse paging and P3 SQLite A-Z jump wired in MusicService');
ok(serviceQml.includes('"query-random"') && serviceQml.includes('_groupContextTracks') && serviceQml.includes('_groupShuffleOrder') && serviceQml.includes('property bool defaultShuffle'), 'Shuffle works across 50K+ SQLite via query-random, inside albums/folders via group context, and wires defaultShuffle');
ok(shellQml.includes('defaultShuffle: _activePrefs.shuffle') && shellQml.includes('defaultRepeatMode: _activePrefs.repeatMode'), 'shell.qml wires Studio defaultShuffle and defaultRepeatMode into MusicService');
ok(musicUiQml.includes('id: nowPlayingFormatPill') && !musicUiQml.includes('id: nowPlayingLocateBtn') && musicUiQml.includes('id: artistAlbumClickArea') && musicUiQml.includes('mipmap: true') && musicUiQml.includes('sourceSize: Qt.size(512, 512)') && widgetQml.includes('function isGroupCurrent(') && musicUiQml.includes('id: cardPlayBadge') && musicUiQml.includes('id: detailPlayPauseBtn') && widgetQml.includes('id: groupBackBtn') && widgetQml.includes('id: backToNowPlayingBtn') && !widgetQml.includes('inGroupBackMode'), 'Inline format pill, HD mipmapped covers, synchronized Play/Pause badges, single top-left groupBackBtn and explicit backToNowPlayingBtn present');
ok(widgetQml.includes('paneVisible: playlistPane.visible && !playlistPane.showSidebar') && widgetQml.includes('function closeAllOverlays(') && !musicUiQml.includes('id: miniNowPlayingPill') && fs.existsSync(path.join(musicModuleDir, 'MusicPlaylistListContent.qml')), 'Lot A: single responsive playlist selector (sidebar vs drawer), shared MusicPlaylistListContent, unified closeAllOverlays and dead miniNowPlayingPill purged');
ok(widgetQml.includes('id: albumFolderListView') && widgetQml.includes('id: groupsLayoutToggleBtn') && !widgetQml.includes('id: zoomControlPill') && widgetQml.includes('function zFont(') && propsQml.includes('id: groupsLayoutCombo') && propsQml.includes('id: contentZoomSlider'), 'Grid/List toggle for Albums/Folders on Deck and cover/text zoom controls kept in Studio (removed from permanent Deck header)');
ok(widgetQml.includes('id: mergedGroupHeader') && musicUiQml.includes('id: dockRecenterBtn') && musicUiQml.includes('id: elapsedTimePill') && musicUiQml.includes('id: durationTimePill') && propsQml.includes('id: coverFlip3dSwitch') && musicUiQml.includes('id: searchClearBtn'), 'Lot B: merged group header, 1-tap dock recenter button, Now Playing time pills, coverFlip3d Studio switch and touch-friendly search clear button present');
eq(JSON.parse(M.preferences('{}')).coverFlip3d, true);
eq(M.contract.rules.coverFlip3d(false), false);
eq(M.contract.rules.coverFlip3d('yes'), undefined);
ok(widgetQml.includes('MusicMod.MusicTransportBar') && widgetQml.includes('MusicMod.MusicTrackListView') && widgetQml.includes('MusicMod.MusicGroupsGridView') && widgetQml.includes('MusicMod.MusicGroupsListView') && widgetQml.includes('MusicMod.MusicGroupDetailView'), 'Transport bar and list/grid/detail views extracted under modules/music/');
ok(widgetQml.includes('MusicMod.MusicTrackContextMenu') && widgetQml.includes('MusicMod.MusicQueuePanel') && widgetQml.includes('MusicMod.MusicTargetPlaylistPicker') && widgetQml.includes('MusicMod.MusicGenrePicker') && widgetQml.includes('MusicMod.MusicBackdropQuickMenu') && widgetQml.includes('MusicMod.MusicPlaylistDrawer'), 'Modular overlays and playlist drawer extracted under modules/music/ and lazy-loaded via Loader');
ok(propsQml.includes('id: backdropFold') && propsQml.includes('id: backdropModeCombo') && propsQml.includes('pick_image.py'), 'Studio exposes full Appearance & Backdrop controls with personal image picker');
eq(M.contract.rules.backdropMode('cover_blur'), 'cover_blur');
eq(M.contract.rules.backdropMode('plasma'), 'plasma');
eq(M.contract.rules.backdropMode('invalid'), undefined);
eq(M.contract.rules.backdropFallback('gradient'), 'gradient');
eq(M.contract.rules.backdropBlur(120), 100);
eq(M.contract.rules.backdropDim(99), 85);
eq(M.contract.rules.backdropColor1('#1A2B3C'), '#1a2b3c');
eq(M.contract.rules.backdropColor1('bad'), undefined);
eq(M.resolveEffectiveBackdrop('cover_blur', 'plasma', true, false), 'cover_blur');
eq(M.resolveEffectiveBackdrop('cover_blur', 'plasma', false, false), 'plasma');
eq(M.resolveEffectiveBackdrop('cover_blur', 'image', false, false), 'gradient');
eq(M.resolveEffectiveBackdrop('image', 'solid', false, true), 'image');
eq(M.cycleBackdropMode('cover_blur'), 'solid');
eq(M.cycleBackdropMode('plasma'), 'cover_blur');
eq(M.contract.rules.dockPosX(-1), -1);
eq(M.contract.rules.dockPosX(0.35), 0.35);
eq(M.contract.rules.dockPosY(1.8), 1);
ok(musicUiQml.includes('id: dockDragGrip') && musicUiQml.includes('id: playheadHandle'), 'Draggable dock grip handle and localized vertical playhead scrub zone wired');
ok(widgetQml.includes('MusicMod.MusicPlaylistsSidebar') && widgetQml.includes('id: viewModeSegmentedBar'), 'Glassmorphic Playlists sidebar and segmented view-mode switcher wired in Library view');
eq(M.PLAYHEAD_STYLES.length, 3);
eq(M.contract.rules.playheadStyle('needle'), 'needle');
eq(M.contract.rules.playheadStyle('wave_fit'), 'wave_fit');
eq(M.contract.rules.playheadStyle('full'), 'full');
eq(M.contract.rules.playheadStyle('capsule'), undefined);
eq(M.contract.rules.playheadStyle('orb'), undefined);
eq(M.contract.rules.playheadStyle('invalid'), undefined);
ok(propsQml.includes('id: playheadStyleCombo'), 'Studio exposes playheadStyle selector');
eq(M.BACKDROP_ANIM_STYLES.length, 11);
eq(M.BACKDROP_PLASMA_PALETTES.length, 7);
eq(M.contract.rules.backdropAnimStyle('synthwave_grid'), 'synthwave_grid');
eq(M.contract.rules.backdropAnimStyle('ember_drift'), 'ember_drift');
eq(M.contract.rules.backdropPlasmaPalette('cyberpunk'), 'cyberpunk');
eq(M.contract.rules.backdropPlasmaPalette('amber_gold'), 'amber_gold');
eq(M.contract.rules.backdropAnimStyle('aurora_ribbons'), 'aurora_ribbons');
eq(M.contract.rules.backdropAnimStyle('pulse_rings'), 'pulse_rings');
eq(M.contract.rules.backdropAnimStyle('bad'), undefined);
ok(propsQml.includes('id: backdropAnimStyleCombo'), 'Studio exposes animated backdrop style selector');
eq(M.contract.rules.backdropReactivity(0), 0);
eq(M.contract.rules.backdropReactivity(150), 150);
eq(M.contract.rules.backdropReactivity(250), 200);
ok(propsQml.includes('id: backdropReactivitySlider'), 'Studio exposes backdropReactivity slider');
eq(M.contract.rules.backdropAnimSpeed(10), 20);
eq(M.contract.rules.backdropAnimSpeed(180), 180);
eq(M.contract.rules.backdropAnimSpeed(500), 300);
ok(propsQml.includes('id: backdropSpeedSlider'), 'Studio exposes backdropAnimSpeed slider');
ok(widgetQml.includes('id: hdFilterPill') && widgetQml.includes('id: genreFilterPill') && serviceQml.includes('"list-genres"') && musicUiQml.includes('music.ctxViewArtist'), 'HD lossless filter, Genre picker overlay and Artists view wired across UI and MusicService');
ok(M.VIEW_MODES.some(m => m.id === 'artists') && M.normalizeViewMode('artists') === 'artists', 'VIEW_MODES includes artists mode');
const artistGroups = M.groupTracksByArtist([
    { path: '/a/1.flac', title: 'T1', artist: 'Daft Punk', album: 'RAM', codec: 'FLAC', lossless: true, genre: 'Electronic' },
    { path: '/a/2.mp3', title: 'T2', artist: 'Daft Punk', album: 'Discovery', codec: 'MP3', lossless: false, genre: 'Electronic' },
    { path: '/b/1.flac', title: 'T3', artist: 'Miles Davis', album: 'Kind of Blue', codec: 'FLAC', lossless: true, genre: 'Jazz' }
]);
eq(artistGroups.length, 2);
ok(artistGroups[0].key.startsWith('art:'));
eq(M.filterTracks([
    { path: '/a/1.flac', title: 'T1', artist: 'Daft Punk', codec: 'FLAC', lossless: true, genre: 'Electronic' },
    { path: '/a/2.mp3', title: 'T2', artist: 'Daft Punk', codec: 'MP3', lossless: false, genre: 'Electronic' },
    { path: '/b/1.flac', title: 'T3', artist: 'Miles Davis', codec: 'FLAC', lossless: true, genre: 'Jazz' }
], '', true, '').length, 2);
eq(M.filterTracks([
    { path: '/a/1.flac', title: 'T1', artist: 'Daft Punk', codec: 'FLAC', lossless: true, genre: 'Electronic' },
    { path: '/b/1.flac', title: 'T3', artist: 'Miles Davis', codec: 'FLAC', lossless: true, genre: 'Jazz' }
], '', false, 'Jazz').length, 1);
ok(propsQml.includes('musicSvc.callBackend(') && propsQml.includes('musicSvc.callBackendLatest(') && !propsQml.includes('id: plListProc') && !propsQml.includes('id: enrichStatusProc'), 'StudioMusicPlayerProperties routes library & enrichment calls through MusicService persistent worker');
eq(M.contract.rules.groupsLayout('list'), 'list');
eq(M.contract.rules.groupsLayout('grid'), 'grid');
eq(M.contract.rules.groupsLayout('bad'), undefined);
eq(M.contract.rules.contentZoom(130), 130);
eq(M.contract.rules.contentZoom(250), 160);
eq(M.contract.rules.contentZoom(40), 85);
eq(M.stepContentZoom(100, 15), 115);
eq(M.stepContentZoom(160, 15), 160);
eq(M.stepContentZoom(85, -15), 85);
ok(serviceQml.includes('function deleteManagedPlaylist(') && serviceQml.includes('function callBackend(') && propsQml.includes('id: pickerProc') && propsQml.includes('property bool _rpcBusy:') && propsQml.includes('readonly property bool busy: _rpcBusy || pickerProc.running'), 'Playlist delete uses persistent RPC worker and Studio decouples _rpcBusy from pickerProc.running so pick-folder result is not dropped');
const storeQml = fs.readFileSync(path.join(root, 'core/DashboardStore.qml'), 'utf8');
ok(storeQml.includes('musicLibraryRevision') && storeQml.includes('notifyMusicLibraryChanged'), 'DashboardStore exposes reactive musicLibraryRevision sync signal');
const deckCanvasQml = fs.readFileSync(path.join(root, 'core/DeckCanvas.qml'), 'utf8');
ok(shellQml.includes('DeckCanvas {'), 'shell.qml mounts DeckCanvas');
ok(deckCanvasQml.includes('musicLibraryRevision: canvasRoot.deckStore.musicLibraryRevision') && deckCanvasQml.includes('onMusicLibraryChanged: canvasRoot.deckStore.notifyMusicLibraryChanged()'), 'DeckCanvas syncs Deck music library changes with active deck store');
ok(propsQml.includes('onMusicLibraryRevisionChanged') && propsQml.includes('notifyDeckLibraryChanged'), 'StudioMusicPlayerProperties syncs playlists in real time with Deck');
ok(hostQml.includes('playlistDrawer') && deckCanvasQml.includes('ownsPlaylistEdge'), 'DeckCanvas and WidgetHost arbitrate top-edge swipe for music playlist drawer');
ok(engineQml.includes('Audio.RoutedAudioOutput'), 'Engine uses RoutedAudioOutput');
ok(hostQml.includes('musicPlayerComp') && hostQml.includes('MusicPlayerWidget'), 'WidgetHost mounts MusicPlayerWidget');
ok(deckCanvasQml.includes('musicPlayerPrefs') && deckCanvasQml.includes('onMusicPlaylistRequested'), 'DeckCanvas wires musicPlayerPrefs and activePlaylist persistence');
ok(catalogQml.includes('musicPlayerPreview') && catalogQml.includes('preview:true'), 'StudioCanvasCatalog mounts passive musicPlayerPreview');
ok(wpQml.includes('StudioMusicPlayerProperties') && wpQml.includes('"music_player"'), 'StudioWidgetProperties exposes inspector & audio route');

const fontCheckFiles = [
    ['MusicPlayerWidget.qml', widgetQml],
    ['MusicPlayerEngine.qml', engineQml],
    ['StudioMusicPlayerProperties.qml', propsQml],
    ...musicModuleFiles.map(f => [`modules/music/${f}`, fs.readFileSync(path.join(musicModuleDir, f), 'utf8')])
];
for (const [name, content] of fontCheckFiles) {
    const decimalFont = content.match(/font\.pixelSize\s*:\s*\d+\.\d+/g);
    eq(decimalFont, null, `${name} must use integer font.pixelSize`);
}

// Volume normalization (ReplayGain / EBU R128 LUFS)
const normDefaults = JSON.parse(M.preferences('{}'));
eq(normDefaults.volumeNormEnabled, false, 'volumeNormEnabled defaults to false');
eq(normDefaults.volumeNormMode, 'track', 'volumeNormMode defaults to track');
eq(normDefaults.volumeNormTargetLufs, -14, 'volumeNormTargetLufs defaults to -14');

const normOff = M.computeNormalizationGain({ lufsIntegrated: -8 }, false, 'track', -14);
eq(normOff.factor, 1.0, 'disabled normalization returns unity factor');

const normLufs = M.computeNormalizationGain({ lufsIntegrated: -8, lufsTruePeak: -0.5 }, true, 'track', -14);
eq(normLufs.source, 'lufs', 'uses EBU R128 LUFS when available');
eq(normLufs.gainDb, -6, 'attenuates -8 LUFS track by -6 dB to reach -14 LUFS');
ok(normLufs.factor > 0.49 && normLufs.factor < 0.51, 'linear factor for -6 dB is ~0.501');

// Anti-clipping ceiling on loud peak
const normClip = M.computeNormalizationGain({ lufsIntegrated: -20, lufsTruePeak: -1.0 }, true, 'track', -14);
ok(normClip.gainDb < 6.0 && normClip.factor <= 1.06, 'anti-clipping caps positive gain to avoid saturation');

// Album mode prefers rgAlbumGain over rgTrackGain
const normAlbum = M.computeNormalizationGain({ rgTrackGain: -8.0, rgAlbumGain: -4.0, rgAlbumPeak: 0.9 }, true, 'album', -18);
eq(normAlbum.source, 'rg_album', 'album mode selects rgAlbumGain');
eq(normAlbum.gainDb, -4.0, 'rgAlbumGain at -18 LUFS target applies exact dB');

// Residual bug regression guards
ok(!serviceQml.includes('svc.currentTrack ='), 'MusicService never assigns to readonly currentTrack property');
const ctxMenuQml = fs.readFileSync(path.join(musicModuleDir, 'MusicTrackContextMenu.qml'), 'utf8');
ok(ctxMenuQml.includes('host.activeGroup && Array.isArray(host.activeGroup.tracks)') && ctxMenuQml.includes('host.playGroupTracks(host.activeGroup.tracks, gIdx)'), 'MusicTrackContextMenu plays track in activeGroup context instead of raw library index');
const trackListQml = fs.readFileSync(path.join(musicModuleDir, 'MusicTrackListView.qml'), 'utf8');
ok(trackListQml.includes('host.activeQueuedTrack || host.currentIndex < 0') && trackListQml.includes('modelData.path === host.currentTrack.path'), 'MusicTrackListView highlights currentTrack by path when activeQueuedTrack is playing');
ok(widgetQml.includes('!root.viewReloadFrozen && !searchEmptyState.visible'), 'MusicPlayerWidget prevents empty-folder text from overlapping searchEmptyState or viewReloadFrozen');
ok(widgetQml.includes('!root.coverPickerOpen && !root.scrubbing'), 'MusicPlayerWidget pauses chromeIdleTimer while coverPickerOpen is active');
ok(widgetQml.includes('!isIndexedPlaylist && !currentPlaylistIsSmart && searchQuery.length === 0 && !hdOnlyFilter && genreFilter.length === 0'), 'MusicPlayerWidget disables track drag-reorder on indexed library and active HD/Genre filters');
ok(serviceQml.includes('_pendingResumeGroupRestore') && serviceQml.includes('svc._lastExternalPlaylist = svc.externalActivePlaylist'), 'MusicService restores album/artist/folder playback context and prevents startup externalActivePlaylist override');
ok(serviceQml.includes('updatedAt: Math.floor(Date.now() / 1000)'), 'MusicService stamps updatedAt when flushing session state for native backends');
ok(serviceQml.includes('String(data.session.trackPath || "").trim().length > 0'), 'MusicService restores existing saved sessions even if updatedAt was omitted');

const projectRoot = path.resolve(__dirname, '..');
const nativeMusicCpp = fs.readFileSync(path.join(projectRoot, 'desktop', 'NativeMusicLibrary.cpp'), 'utf8');
ok(nativeMusicCpp.includes('activeProfileDir() + QStringLiteral("/music-state.json")'), 'NativeMusicLibrary reads music-state.json from activeProfileDir first');
ok(nativeMusicCpp.includes('QDateTime::currentSecsSinceEpoch()'), 'NativeMusicLibrary stamps updatedAt when saving music-state.json');

const tenorMusicMod = fs.readFileSync(path.join(projectRoot, 'core', 'edgedeck-core', 'src', 'MusicLibraryModule.tenor'), 'utf8');
ok(tenorMusicMod.includes('state.put("updatedAt", System.currentTimeMillis() / 1000)'), 'MusicLibraryModule.tenor stamps updatedAt when saving music-state.json');

const layerShellCpp = fs.readFileSync(path.join(projectRoot, 'desktop', 'NativeLayerShell.cpp'), 'utf8');
ok(layerShellCpp.includes('if (kbFocus == 1 && m_shellVersion >= 4)') && layerShellCpp.includes('ZWLR_LAYER_SURFACE_V1_KEYBOARD_INTERACTIVITY_ON_DEMAND'), 'NativeLayerShell maps WlrKeyboardFocus.OnDemand (1) to ON_DEMAND');
ok(layerShellCpp.includes('else if (kbFocus == 2)') && layerShellCpp.includes('ZWLR_LAYER_SURFACE_V1_KEYBOARD_INTERACTIVITY_EXCLUSIVE'), 'NativeLayerShell maps WlrKeyboardFocus.Exclusive (2) to EXCLUSIVE');

const deckShellQml = fs.readFileSync(path.join(projectRoot, 'shell.qml'), 'utf8');
ok(deckShellQml.includes('WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand'), 'shell.qml enables OnDemand keyboard focus on fullscreen Deck PanelWindow');

console.log(`music player ok (${checks} assertions)`);
