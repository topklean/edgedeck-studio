'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.resolve(__dirname, '..');
const read = rel => fs.readFileSync(path.join(root, rel), 'utf8');

const I = vm.createContext({});
vm.runInContext(read('core/I18n.js').replace(/^\.pragma library\s*/m, ''), I);

const loadJsData = rel => {
  const ctx = vm.createContext({});
  vm.runInContext(read(rel).replace(/^\.pragma library\s*/m, ''), ctx);
  return ctx.data;
};
const manifest = loadJsData('i18n/languages.js');
const codes = manifest.languages.map(l => l.code);
const dicts = {};
for (const code of codes) dicts[code] = loadJsData(`i18n/${code}.js`);

// Normalization & system detection
assert.equal(I.normalizeLocaleCode('en_US.UTF-8', codes, 'en'), 'en');
assert.equal(I.normalizeLocaleCode('fr_FR.UTF-8', codes, 'en'), 'fr');
assert.equal(I.normalizeLocaleCode('fr-CA', codes, 'en'), 'fr');
assert.equal(I.normalizeLocaleCode('de_DE.UTF-8', codes, 'en'), '');
assert.equal(I.normalizeLocaleCode('POSIX', codes, 'en'), '');

assert.equal(I.detectSystemLocale(['', 'en_US.UTF-8', 'fr_FR.UTF-8'], codes, 'en'), 'en');
assert.equal(I.detectSystemLocale(['C', 'fr_FR.UTF-8'], codes, 'en'), 'fr');
assert.equal(I.detectSystemLocale(['ja_JP.UTF-8', 'C'], codes, 'en'), 'en');

// Preference resolution (defaults to system)
assert.equal(I.resolveLocale('system', 'en', codes, 'en'), 'en');
assert.equal(I.resolveLocale('system', 'fr', codes, 'en'), 'fr');
assert.equal(I.resolveLocale('fr', 'en', codes, 'en'), 'fr');
assert.equal(I.resolveLocale('invalid', 'en', codes, 'en'), 'en');

// Qt locale & translation + interpolation + plural + fallback
assert.equal(I.qtLocaleFor('en', manifest.languages, 'en_US'), 'en_US');
assert.equal(I.qtLocaleFor('fr', manifest.languages, 'en_US'), 'fr_FR');
assert.equal(I.translate(dicts, 'en', 'en', 'studio.tabs.pages'), 'Pages & widgets');
assert.equal(I.translate(dicts, 'fr', 'en', 'studio.tabs.pages'), 'Pages et widgets');
assert.equal(I.translate(dicts, 'en', 'en', 'studio.header.activeProfileAccessible', { name: 'Stream' }), 'Active profile: Stream');
assert.equal(I.translate(dicts, 'fr', 'en', 'studio.header.activeProfileAccessible', { name: 'Stream' }), 'Profil actif : Stream');
assert.equal(I.translate(dicts, 'fr', 'en', 'non.existent', null, 'Repli'), 'Repli');

const pluralDicts = { en: { 'items.one': '{count} item', 'items.other': '{count} items' } };
assert.equal(I.translatePlural(pluralDicts, 'en', 'en', 'items', 1), '1 item');
assert.equal(I.translatePlural(pluralDicts, 'en', 'en', 'items', 4), '4 items');

const choicesEn = I.languageChoices(manifest.languages, 'en', (k, p, fb) => I.translate(dicts, 'en', 'en', k, p, fb));
assert.equal(choicesEn.length, 3);
assert.equal(choicesEn[0].value, 'system');
assert.equal(choicesEn[0].label, 'System (English (US))');
assert.equal(choicesEn[1].value, 'en');
assert.equal(choicesEn[2].value, 'fr');

// Static wiring checks (app-wide scope, tray live switch, Studio pilot)
const shell = read('shell.qml');
assert.ok(shell.includes('property alias i18n: i18nService'));
assert.ok(shell.includes('I18n {'));
assert.ok(shell.includes('tray.write("lang:" + effectiveLocale'));
assert.ok(read('core/I18n.qml').includes('"/app.ini"'));
assert.ok(read('studio/StudioWindow.qml').includes('i18n: win.i18n'));
assert.ok(read('studio/GlobalSettings.qml').includes('objectName: "globalLanguageCombo"'));
assert.ok(read('studio/StudioHeader.qml').includes('studioHeader.i18n.tabTitle'));
assert.ok(read('studio/StudioHeader.qml').includes('studioHeader.tr("studio.header.profilesHeading"'));
assert.ok(read('studio/StudioHeader.qml').includes('studioHeader.tr("studio.header.pagesShort"'));
assert.equal(I.translate(dicts, 'en', 'en', 'studio.header.profilesHeading'), 'CONFIGURATION PROFILES');
assert.equal(I.translate(dicts, 'fr', 'en', 'studio.header.profilesHeading'), 'PROFILS DE CONFIGURATION');
// Lot 2 Deck runtime & core widgets wiring
assert.ok(read('core/DeckCanvas.qml').includes('canvasRoot.tr("deck.overview.title"'));
assert.ok(read('core/DeletionDialog.qml').includes('box.localizedTitle(box.pending)'));
assert.ok(read('widgets/WidgetHost.qml').includes('i18n.qtLocale'));
assert.ok(read('widgets/AudioMixer.qml').includes('mixer.tr("widget.audio.title"'));
assert.ok(read('pages/VideoPage.qml').includes('page.tr("page.video.libraryTitle"'));
assert.ok(read('pages/SystemPage.qml').includes('page.tr("page.system.networkLabel"'));
assert.ok(read('pages/TwitchPage.qml').includes('page.tr("page.twitch.chatTitle"'));
// Lot 3a Studio core wiring
assert.ok(read('studio/StudioWindow.qml').includes('win.tr("studio.status.saved"'));
assert.ok(read('studio/StudioWindow.qml').includes('win.tr("studio.resetInvalidTitle"'));
assert.ok(read('studio/StudioPageList.qml').includes('listPanel.tr("studio.pages.deckDisplaysTitle"'));
assert.ok(read('studio/StudioPageList.qml').includes('listPanel.trn("studio.pages.widgetCount"'));
assert.ok(read('studio/DrawerSettings.qml').includes('panel.tr("studio.drawer.title"'));
assert.ok(read('studio/StudioThemeSettings.qml').includes('screenSettings.tr("studio.themes.dashboardHeading"'));
// Lot 3b Studio appearance, accounts, profiles & page icons wiring
assert.ok(read('studio/AppearanceSettings.qml').includes('settings.tr("studio.appearance.livePreview"'));
assert.ok(read('studio/AccountSettings.qml').includes('panel.tr("studio.accounts.twitchNone"'));
assert.ok(read('studio/StudioProfileDialog.qml').includes('dlg.tr("studio.profiles.titleManage"'));
assert.ok(read('studio/StudioProfileTransferDialog.qml').includes('dlg.tr("studio.transfer.title"'));
assert.ok(read('studio/StudioPageIconDialog.qml').includes('dlg.tr("studio.pageIcons.pickerTitle"'));
assert.ok(read('studio/StudioIconThemeSettings.qml').includes('root.tr("studio.pageIcons.availableThemes"'));
// Lot 3c Studio canvas catalog, inspector & core sub-inspectors wiring
assert.ok(read('studio/StudioCanvasCatalog.qml').includes('canvasPanel.tr("studio.gallery.addWidgetButton"'));
assert.ok(read('studio/StudioWidgetGalleryDialog.qml').includes('dlg.tr("studio.gallery.title"'));
assert.ok(read('studio/StudioWidgetProperties.qml').includes('propertiesPanel.tr("studio.inspector.heading"'));
assert.ok(read('studio/StudioAudioRoute.qml').includes('panel.tr("studio.audioRoute.fold"'));
assert.ok(read('studio/StudioFavoriteProperties.qml').includes('panel.tr("studio.favoriteProps.fold"'));
assert.ok(read('studio/StudioTwitchAccountProperties.qml').includes('panel.tr("studio.twitchAccountProps.fold"'));
assert.ok(read('studio/StudioGroupFrameProperties.qml').includes('panel.tr("studio.groupFrameProps.fold"'));
// Lot 4a Devices plugin, OBS & Monitor sub-inspectors wiring
assert.ok(read('studio/StudioTabHost.qml').includes('i18n: host.i18n'));
assert.ok(read('plugins/devices/DevicesView.qml').includes('page.tr("devices.sectionDeckTitle"'));
assert.ok(read('studio/StudioObsAppearance.qml').includes('appearance.tr("studio.obs.customImageLabel"'));
assert.ok(read('studio/StudioObsSceneProperties.qml').includes('panel.tr("studio.obs.sceneFold"'));
assert.ok(read('studio/StudioObsSceneGridProperties.qml').includes('panel.tr("studio.obs.sceneGridFold"'));
assert.ok(read('studio/StudioObsSourceProperties.qml').includes('panel.tr("studio.obs.sourceToggleFold"'));
assert.ok(read('studio/StudioObsFilterProperties.qml').includes('panel.tr("studio.obs.filterToggleFold"'));
assert.ok(read('studio/StudioObsMacroProperties.qml').includes('panel.tr("studio.obs.macroFold"'));
assert.ok(read('studio/MonitorProperties.qml').includes('panel.tr("studio.monitor.sourceFold"'));
// Lot 4b Waveform, OBS widgets & Twitch deck modules wiring
assert.ok(read('modules/audio/waveform/StudioWaveformProperties.qml').includes('panel.tr("studio.waveform.fold"'));
assert.ok(read('widgets/ObsDisconnectedBadge.qml').includes('i18n.t("widget.obs.disconnected"'));
assert.ok(read('widgets/StreamStatusWidget.qml').includes('tile.tr("widget.obs.streamTitle"'));
assert.ok(read('widgets/ObsSceneWidget.qml').includes('tile.tr("widget.obs.sceneDefault"'));
assert.ok(read('widgets/ObsSceneGridWidget.qml').includes('root.tr("widget.obs.sceneGridTitle"'));
assert.ok(read('widgets/ObsSourceWidget.qml').includes('tile.tr("widget.obs.sourceDefault"'));
assert.ok(read('widgets/ObsFilterWidget.qml').includes('tile.tr("widget.obs.filterDefault"'));
assert.ok(read('widgets/ObsMacroWidget.qml').includes('tile.tr("widget.obs.macroDefault"'));
assert.ok(read('pages/FavoritesPage.qml').includes('function tr(key, params, fallbackText)'));
assert.ok(read('modules/twitch/ChatComposerBar.qml').includes('footer.tr("twitch.composer.inputPlaceholder"'));
assert.ok(read('modules/twitch/TwitchToolbar.qml').includes('toolbar.tr("twitch.toolbar.play"'));
assert.ok(read('modules/twitch/TwitchSettings.qml').includes('toolbarDetails.tr("twitch.settings.importFollows"'));
// Lot 4c Twitch Favorites widget & Music Player (Deck + Studio inspector) wiring
assert.ok(read('widgets/WidgetHost.qml').includes('i18n:host.i18n'));
assert.ok(read('widgets/TwitchFavoritesWidget.qml').includes('root.tr("twitch.favorites.title"'));
assert.ok(read('studio/StudioMusicPlayerProperties.qml').includes('panel.tr("studio.music.libraryFold"'));
assert.ok(read('modules/music/MusicQueuePanel.qml').includes('host.tr("music.queueHeading"'));
assert.ok(read('widgets/MusicPlayerWidget.qml').includes('root.trn("music.filteredTracksLabel"'));

// Lot 4d Catalog categories, 131 widget names, descriptions, OBS/page icons & Monitor widgets
const LayoutCatalog = loadPlain('core/LayoutCatalog.js');
const StudioCatalog = loadPlain('studio/StudioCatalog.js');
const ObsScene = loadPlain('widgets/ObsScene.js');
const ObsSource = loadPlain('widgets/ObsSource.js');
const ObsFilter = loadPlain('widgets/ObsFilter.js');
const ObsMacro = loadPlain('widgets/ObsMacro.js');
const pageIconsCatalog = JSON.parse(read('backend/icon_theme_catalog.json'));

function loadPlain(relPath) {
    const ctx = vm.createContext({});
    vm.runInContext(read(relPath).replace(/^\.pragma library\s*/m, ''), ctx);
    return ctx;
}
const enDict = dicts.en;
const frDict = dicts.fr;
const tEn = (key, params, fallback) => I.translate(dicts, 'en', 'en', key, params, fallback);
const tFr = (key, params, fallback) => I.translate(dicts, 'fr', 'en', key, params, fallback);

// 100% of the 131 catalog widgets have EN & FR keys, and FR matches spec.name
assert.equal(LayoutCatalog.catalog.length, 136);
for (const spec of LayoutCatalog.catalog) {
    const k = 'catalog.widget.' + spec.kind;
    assert.ok(typeof enDict[k] === 'string' && enDict[k].length > 0, 'Missing EN widget name: ' + k);
    assert.ok(typeof frDict[k] === 'string' && frDict[k].length > 0, 'Missing FR widget name: ' + k);
    assert.equal(frDict[k], spec.name, 'FR widget name drift for ' + spec.kind);
}

// StudioCatalog localized rail, sections, descriptions and bilingual search
const enRail = StudioCatalog.buildRailEntries(LayoutCatalog.catalog, '', tEn);
assert.equal(enRail.all.label, 'All');
assert.equal(enRail.creation.find(r => r.id === 'Multimédia').label, 'Multimedia');
assert.equal(enRail.creation.find(r => r.id === 'Utilitaires').label, 'Utilities');
assert.equal(enRail.monitoring.find(r => r.id === 'summary').label, 'Overview');
assert.equal(enRail.monitoring.find(r => r.id === 'Stockage').label, 'Storage');
assert.equal(enRail.monitoring.find(r => r.id === 'Réseau').label, 'Network');
assert.equal(enRail.monitoring.find(r => r.id === 'Matériel').label, 'Hardware');

const frRail = StudioCatalog.buildRailEntries(LayoutCatalog.catalog, '', tFr);
assert.equal(frRail.all.label, 'Tout');

const gpuTempSpec = LayoutCatalog.catalog.find(c => c.kind === 'gpu_temp');
const gpuTempEn = StudioCatalog.describeWidget(gpuTempSpec, true, tEn);
assert.equal(gpuTempEn.displayName, 'GPU temperature');
assert.equal(gpuTempEn.subtitle, 'Gauge · °C');
assert.ok(gpuTempEn.tooltip.includes('GPU temperature') && gpuTempEn.tooltip.includes('Size 14×8 (min 7×4)'));

const vramPctSpec = LayoutCatalog.catalog.find(c => c.kind === 'vram_pct');
assert.equal(StudioCatalog.describeWidget(vramPctSpec, false, tEn).displayName, 'VRAM used (%)');
assert.equal(StudioCatalog.describeWidget(LayoutCatalog.catalog.find(c => c.kind === 'ram_used'), true, tEn).subtitle, 'Bar · GiB');
assert.equal(StudioCatalog.describeWidget(LayoutCatalog.catalog.find(c => c.kind === 'group_frame'), true, tEn).tagText, 'Back');
assert.equal(StudioCatalog.describeWidget(LayoutCatalog.catalog.find(c => c.kind === 'favorites'), true, tEn).tagText, 'Full');

// Bilingual search works in EN and FR
const enGpuSearch = StudioCatalog.buildSections(LayoutCatalog.catalog, '', 'gpu temperature', tEn);
assert.equal(enGpuSearch.length, 1);
assert.ok(enGpuSearch[0].items.some(i => i.kind === 'gpu_temp'));
const enStorageSearch = StudioCatalog.buildSections(LayoutCatalog.catalog, '', 'disk write', tEn);
assert.equal(enStorageSearch.length, 1);
assert.ok(enStorageSearch[0].items.some(i => i.kind === 'disk_write'));

// 100% of OBS icons & macro steps have EN & FR keys
for (const icon of ObsScene.icons) {
    const k = icon.id === 'alert' ? 'studio.obs.icon.alertSpecial' : ('studio.obs.icon.' + icon.id);
    assert.ok(enDict[k] && frDict[k], 'Missing ObsScene icon key: ' + k);
}
for (const icon of ObsSource.icons.concat(ObsFilter.icons)) {
    const k = icon.id === 'intermission' ? 'studio.obs.icon.intermissionOverlay' : ('studio.obs.icon.' + icon.id);
    assert.ok(enDict[k] && frDict[k], 'Missing ObsSource/Filter icon key: ' + k);
}
for (const icon of ObsMacro.icons) {
    const k = 'studio.obs.icon.' + icon.id;
    assert.ok(enDict[k] && frDict[k], 'Missing ObsMacro icon key: ' + k);
}
for (const step of ObsMacro.stepTypes) {
    const k = 'studio.obs.macroStep.' + step.id;
    assert.ok(enDict[k] && frDict[k], 'Missing ObsMacro step key: ' + k);
}
// 100% of page icon categories & icons have EN & FR keys
for (const cat of pageIconsCatalog.categories) {
    const k = 'pageIcons.cat.' + cat.id;
    assert.ok(enDict[k] && frDict[k], 'Missing page icon category key: ' + k);
}
for (const ic of pageIconsCatalog.icons) {
    const k = 'pageIcons.icon.' + ic.key;
    assert.ok(enDict[k] && frDict[k], 'Missing page icon key: ' + k);
}

// Static QML wiring checks for Lot 4d
assert.ok(read('studio/StudioWidgetGalleryDialog.qml').includes('CatalogLogic.describeWidget(modelData, false, dlg.i18n)'));
assert.ok(read('studio/StudioWidgetProperties.qml').includes('propertiesPanel.tr("catalog.widget." + s.kind'));
assert.ok(read('studio/StudioObsSceneProperties.qml').includes('studio.obs.icon.'));
assert.ok(read('studio/StudioObsSourceProperties.qml').includes('studio.obs.icon.'));
assert.ok(read('studio/StudioObsFilterProperties.qml').includes('studio.obs.icon.'));
assert.ok(read('studio/StudioObsMacroProperties.qml').includes('studio.obs.macroStep.'));
assert.ok(read('studio/StudioPageIconDialog.qml').includes('pageIcons.icon.'));
assert.ok(read('widgets/MonitorWidget.qml').includes('catalog.widget.'));
assert.ok(read('widgets/MonitorSummary.qml').includes('catalog.widget.'));

// Lot 1 UI + pure JS helpers localization checks (Audio, AudioRouting, Waveform, MusicPlayer, ObsMacro, ObsSceneGrid, PlaybackStats)
const AudioJS = loadPlain('core/Audio.js');
const AudioRoutingJS = loadPlain('modules/audio/AudioRouting.js');
const WaveformJS = loadPlain('modules/audio/waveform/Waveform.js');
const MusicPlayerJS = loadPlain('widgets/MusicPlayer.js');
const ObsSceneGridJS = loadPlain('widgets/ObsSceneGrid.js');
const PlaybackStatsJS = loadPlain('modules/twitch/PlaybackStats.js');

const audioEn = AudioJS.selectionRows([{ id: 1, name: 'mic', description: 'Mic', isStream: false, isSink: false }, { id: 2, name: 'spk', description: 'Speakers', isStream: false, isSink: true }], '["out:gone"]', tEn);
assert.equal(audioEn[0].label, 'Input · Mic');
assert.equal(audioEn[1].label, 'Output · Speakers');
assert.equal(audioEn[2].label, 'Unavailable · out:gone');

const routeEn = AudioRoutingJS.outputChoices([{ id: 'hw1', description: 'Headset', isDefault: true }], 'text:missing', tEn);
assert.equal(routeEn[0].label, 'System default');
assert.equal(routeEn[1].label, 'Headset (current default)');
assert.equal(routeEn[2].label, 'Unavailable · text:missing');

const waveEn = WaveformJS.sourceRows([{ name: 'spk', description: 'Speakers', isStream: false, isSink: true, audio: {} }], AudioJS.key, 'out:gone', tEn);
assert.equal(waveEn[0].label, 'Automatic — playback stream');
assert.equal(waveEn[1].label, 'Output · Speakers');
assert.equal(waveEn[2].label, 'Unavailable · out:gone');

assert.equal(MusicPlayerJS.waveformModeLabel('live', tEn), 'Real-time (playback)');
assert.equal(MusicPlayerJS.waveformStyleLabel('aurora', tEn), 'Aurora wave (smooth)');
assert.equal(MusicPlayerJS.styleShortLabel('bars', tEn), 'Bars');
assert.equal(MusicPlayerJS.repeatModeLabel('none', tEn), 'Off');
assert.equal(MusicPlayerJS.sortModeLabel('duration', tEn), 'Duration');
assert.equal(MusicPlayerJS.sortModeShortLabel('title', tEn), 'Title');
assert.equal(MusicPlayerJS.viewModeLabel('folders', tEn), 'Folders (covers)');
assert.equal(MusicPlayerJS.viewModeShortLabel('tracks', tEn), 'Tracks');
assert.equal(MusicPlayerJS.groupsLayoutLabel('grid', tEn), 'Cover grid');
assert.equal(MusicPlayerJS.formatAddFeedback('Chill', 1, 0, tEn), 'Added to “Chill”');
assert.equal(MusicPlayerJS.formatAddFeedback('Chill', 2, 1, tEn), '2 added · 1 duplicate skipped');
assert.equal(MusicPlayerJS.formatUpNext({ source: 'queue', queueCount: 2, track: { title: 'Song', artist: 'Band' } }, tEn), 'Up next (queue · 2): Song — Band');

assert.equal(ObsMacro.stepSummary({ type: 'scene', scene: 'Game' }, tEn), 'Scene: Game');
assert.equal(ObsMacro.stepSummary({ type: 'source_toggle', source: 'Cam' }, tEn), 'Toggle: Cam');
assert.equal(ObsMacro.stepSummary({ type: 'delay', ms: 2000 }, tEn), 'Delay 2 s');

const gridDemoEn = ObsSceneGridJS.demoSnapshot(tEn);
assert.equal(gridDemoEn.current_scene, 'Game');
assert.equal(gridDemoEn.preview_scene, 'Chatting');

const statsEn = PlaybackStatsJS.read(
    { mediaController: { metaData: null, bufferProgress: 0.5 }, wantPlayback: true, sourceStarted: 100, frameStarted: 200, attemptStarted: 50, loggedLoaded: true, appliedLatencyProfile: 'low', relayActive: false, directFallback: true, retryCount: 0, widgetId: 'w1', quality: 'best' },
    { videoSink: { videoSize: { width: 1280, height: 720 } }, contentRect: { width: 640, height: 360 } },
    { width: 640, height: 360 }, 300, 60, { width: 1280, height: 360 }, tEn
);
assert.equal(statsEn[0][0], 'Latency mode');
assert.equal(statsEn[1][1], 'Direct HLS · fallback');
assert.equal(statsEn.find(r => r[0] === 'HLS')[1], 'Yes');
assert.equal(statsEn.find(r => r[0] === 'Requested quality')[1], 'Auto');

assert.ok(read('studio/StudioBehaviorPreview.qml').includes('studio.behaviorPreview.heading'));
assert.ok(read('studio/StudioAudioPreview.qml').includes('studio.audioPreview.empty'));
assert.ok(read('core/ChatGesture.qml').includes('chat.gesture.resumeLive'));
assert.ok(read('modules/twitch/VirtualKeyboardOverlay.qml').includes('twitch.keyboard.space'));
assert.ok(read('widgets/AudioMuteButton.qml').includes('widget.audio.mute'));
assert.ok(read('widgets/MediaButton.qml').includes('widget.media.play'));
assert.ok(read('design/EdgeStereoMeter.qml').includes('meter.stereo'));
assert.ok(read('modules/audio/waveform/AudioWaveformWidget.qml').includes('widget.waveform.defaultTitle'));

// Lot 2 QML services/controllers + Python backend key wiring & zero missing tr() keys check
assert.ok(read('shell.qml').includes('shell.accountSwitching'));
assert.ok(read('core/DashboardStore.qml').includes('store.savedLocally'));
assert.ok(read('core/DashboardCollectors.qml').includes('collectors.obsConnecting'));
assert.ok(read('core/ObsAccount.qml').includes('obsAccount.saved'));
assert.ok(read('core/ObsMacroRunner.qml').includes('obsMacroRunner.sceneFailed'));
assert.ok(read('core/ProfileManager.qml').includes('profiles.managerError'));
assert.ok(read('core/TwitchAccount.qml').includes('twitchAccount.authCancelled'));
assert.ok(read('modules/music/MusicJobsController.qml').includes('musicService.libraryIndexed'));
assert.ok(read('studio/StudioIconThemes.qml').includes('iconThemes.activeTheme'));
assert.ok(read('studio/StudioWindow.qml').includes('studio.export.done'));
assert.ok(read('studio/StudioMusicPlayerProperties.qml').includes('studio.music.playlistCreated'));
assert.ok(read('modules/twitch/ChatComposer.qml').includes('twitch.composer.sending'));
assert.ok(read('modules/twitch/TwitchChatController.qml').includes('twitch.chatCtrl.selectChannel'));
assert.ok(read('modules/twitch/TwitchFavoritesState.qml').includes('twitch.favState.importDone'));
assert.ok(read('modules/twitch/TwitchPlaybackController.qml').includes('twitch.playback.resolving'));
assert.ok(read('widgets/TwitchFavoritesWidget.qml').includes('twitch.favorites.playerUnavailable'));

assert.equal(tEn('store.savedLocally'), 'Configuration saved locally');
assert.equal(tFr('store.savedLocally'), 'Configuration enregistrée localement');
assert.equal(tEn('musicService.libraryIndexed', { total: 42 }), 'Library indexed: 42 tracks');
assert.equal(tFr('musicService.libraryIndexed', { total: 42 }), 'Bibliothèque indexée : 42 pistes');
assert.equal(tEn('twitch.playback.retryIn', { message: 'Timeout', seconds: 5 }), 'Timeout • Retrying in 5 s');
assert.equal(tFr('twitch.playback.retryIn', { message: 'Timeout', seconds: 5 }), 'Timeout • Nouvel essai dans 5 s');

// Verify every static tr() / _tr() / i18n.t() key in QML and JS exists in EN & FR catalogs
const scanRoots = ['shell.qml', 'core', 'studio', 'modules', 'widgets', 'pages', 'design', 'plugins'];
const scanFiles = [];
function collectFiles(rel) {
    const full = path.join(root, rel);
    const st = fs.statSync(full);
    if (st.isFile()) { scanFiles.push(full); return; }
    for (const entry of fs.readdirSync(full)) collectFiles(path.join(rel, entry));
}
for (const r of scanRoots) collectFiles(r);
const trCallRe = /(?:^|[^A-Za-z0-9_])(?:_?tr|i18n\.t|t\.t)\s*\(\s*(?:(?:t|i18n)\s*,\s*)?(["'])([a-zA-Z][a-zA-Z0-9_.-]+)\1/g;
const missingKeys = [];
for (const file of scanFiles) {
    if (!/\.(qml|js)$/.test(file) || /test/i.test(path.basename(file))) continue;
    const src = fs.readFileSync(file, 'utf8');
    let m;
    while ((m = trCallRe.exec(src)) !== null) {
        const key = m[2];
        if (!key.includes('.') || key.endsWith('.')) continue;
        if (!(key in enDict) || !(key in frDict)) missingKeys.push(`${key} (${path.relative(root, file)})`);
    }
}
assert.deepEqual(missingKeys, [], 'Missing i18n keys in QML/JS: ' + missingKeys.join(', '));

console.log('i18n: locale detection, fallback, interpolation, plurals, choices, 131 catalog widgets, icons and Lots 1+2+3+4 wiring PASS');
