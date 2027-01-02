'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.join(__dirname, '..');
const read = f => fs.readFileSync(path.join(root, f), 'utf8');

const parser = vm.createContext({});
vm.runInContext(read('modules/music/LyricsParser.js').replace(/^\.pragma library/, ''), parser);

const plain = x => x === undefined ? undefined : JSON.parse(JSON.stringify(x));
let count = 0;
const eq = (a, b, msg) => { assert.deepEqual(plain(a), plain(b), msg); count++; };
const ok = (v, msg) => { assert.ok(v, msg); count++; };

// 1. Timestamp parsing
eq(parser.parseTimestampMs('00', '12', '34'), 12340);
eq(parser.parseTimestampMs('01', '05', '5'), 65500);
eq(parser.parseTimestampMs('02', '00', '005'), 120005);
eq(parser.parseTimestampMs('00', '00', ''), 0);

// 2. Standard LRC with multi-timestamps and offset
const sampleLrc = [
    '[ti:Test Song]',
    '[ar:Artist]',
    '[offset:+250]',
    '[00:10.00][00:30.00]Chorus line',
    '[00:05.50]First verse',
    '[00:20.00]Second verse'
].join('\n');

const res = parser.parseLyrics(sampleLrc, '');
ok(res.hasLyrics && res.synced && !res.hasWordTiming);
eq(res.fileOffsetMs, 250);
eq(res.lines.length, 4);
eq(res.lines.map(l => l.timeMs), [5500, 10000, 20000, 30000]);
eq(res.lines.map(l => l.text), ['First verse', 'Chorus line', 'Second verse', 'Chorus line']);

// 3. Binary search activeLineIndex & lineProgress
eq(parser.activeLineIndex(res.lines, 4000, 0), -1, 'before first line');
eq(parser.activeLineIndex(res.lines, 5500, 0), 0, 'exact start');
eq(parser.activeLineIndex(res.lines, 15000, 0), 1, 'middle line');
eq(parser.activeLineIndex(res.lines, 9800, 250), 1, 'offset shifts line earlier');
eq(parser.activeLineIndex(res.lines, 99000, 0), 3, 'last line');

const progMid = parser.lineProgress(res.lines, 1, 15000, 0, 60000);
ok(Math.abs(progMid - 0.5) < 0.01, '50% progress on 10s..20s line');
eq(parser.lineProgress(res.lines, 1, 10000, 0, 60000), 0);
eq(parser.lineProgress(res.lines, 1, 25000, 0, 60000), 1);

// 4. Enhanced LRC (word-by-word karaoke)
const enhanced = '[00:12.00]<00:12.00>Hello <00:12.50>karaoke <00:13.20>world';
const enhRes = parser.parseLyrics(enhanced, '');
ok(enhRes.synced && enhRes.hasWordTiming, 'enhanced LRC detected');
eq(enhRes.lines.length, 1);
eq(enhRes.lines[0].words.length, 3);
eq(enhRes.lines[0].text, 'Hello karaoke world');
const ws = parser.wordStateAt(enhRes.lines[0], 12850, 0);
eq(ws.activeWordIndex, 1, 'second word active');
ok(ws.wordProgress > 0.45 && ws.wordProgress < 0.55, 'mid-word progress');

// 5. Plain text fallback
const plainRes = parser.parseLyrics('', 'Line one\nLine two\n\nLine three');
ok(plainRes.hasLyrics && !plainRes.synced);
eq(plainRes.lines.length, 0);
eq(plainRes.plainLines.length, 4);

// 6. Empty input
const emptyRes = parser.parseLyrics('', '   ');
eq(emptyRes.hasLyrics, false);

// 7. Offset formatting & word-by-word RichText karaoke rendering
eq(parser.formatOffset(0), '0.0 s');
eq(parser.formatOffset(300), '+0.3 s');
eq(parser.formatOffset(-1200), '−1.2 s');

// Standard LRC line gets estimated word timings and HTML-escaped RichText highlight
ok(res.lines[1].words.length >= 3, 'standard LRC line auto-generates estimated word timings');
const html = parser.renderKaraokeLineHtml({ timeMs: 10000, endMs: 14000, text: 'Rock & <Roll> tonight' }, 11000, 0, '#63e6e2', '#ffffff', '#888888');
ok(html.includes('&amp;') && html.includes('&lt;Roll&gt;'), 'HTML special characters safely escaped');
ok(html.includes('text-decoration:underline'), 'active word underlined & highlighted');
ok(html.includes('#63e6e2') && html.includes('#888888'), 'sung and upcoming words distinctly styled');

// 8. M04 contract rules & defaults for Lyrics + Karaoke
const musicJs = vm.createContext({});
vm.runInContext(read('widgets/MusicPlayer.js'), musicJs);
const defPrefs = JSON.parse(musicJs.preferences('{}'));
eq(defPrefs.lyricsOnlineEnabled, false, 'LRCLIB opt-in defaults to false');
eq(defPrefs.lyricsDefaultMode, 'off', 'default lyrics mode is off');
eq(defPrefs.karaokeAudioEngine, 'dsp', 'default karaoke audio engine is dsp');
eq(musicJs.contract.rules.lyricsOnlineEnabled(true), true);
eq(musicJs.contract.rules.lyricsDefaultMode('karaoke'), 'karaoke');
eq(musicJs.contract.rules.lyricsDefaultMode('bad'), undefined);
eq(musicJs.contract.rules.karaokeAudioEngine('demucs'), 'demucs');
eq(musicJs.contract.rules.karaokeAudioEngine('invalid'), undefined);

// 9. Static wiring checks (C++ native backend, MusicService, UI, Studio)
const cpp = read('desktop/NativeLyricsKaraoke.cpp');
for (const tok of ['readSidecarLrc', 'extractFlacLyrics', 'extractId3v2Lyrics', 'extractMp4Lyrics', 'extractOggLyrics', 'fetchLrclib', 'prepareVocalCut', 'track_lyrics', 'stereotools']) {
    ok(cpp.includes(tok), 'NativeLyricsKaraoke.cpp implements ' + tok);
}
const svc = read('core/MusicService.qml');
for (const tok of ['function cycleLyricsMode()', 'function loadLyricsForCurrentTrack(', 'function toggleVocalCut()', 'function adjustLyricsOffset(', 'function importLyricsFile(']) {
    ok(svc.includes(tok), 'MusicService.qml exposes ' + tok);
}
ok(read('modules/music/MusicNowPlayingView.qml').includes('MusicLyricsView {'), 'MusicNowPlayingView lazy-loads MusicLyricsView');
ok(read('modules/music/MusicTransportBar.qml').includes('objectName: "musicLyricsToggleBtn"'), 'MusicTransportBar has lyrics toggle button');
ok(read('studio/StudioMusicPlayerProperties.qml').includes('studio.music.lyricsFold'), 'StudioMusicPlayerProperties has Lyrics & Karaoke fold');
const nativeLibCpp = read('desktop/NativeMusicLibrary.cpp');
ok(nativeLibCpp.includes('qMetaTypeId<QJSValue>()') && nativeLibCpp.includes('safePayload'), 'NativeMusicLibrary::dispatchAsync detaches QJSValue on QML thread before QThread::create');

console.log('LyricsParser, M04 prefs & Lots 1+2+3 wiring: ' + count + ' assertions PASS');
