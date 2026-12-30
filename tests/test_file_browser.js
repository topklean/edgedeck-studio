#!/usr/bin/env node
'use strict';

const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..');
let checks = 0;

function ok(cond, msg) {
    checks++;
    if (!cond) {
        console.error('FAIL:', msg);
        process.exit(1);
    }
}

const workerTenor = fs.readFileSync(path.join(root, 'core/tenor/FileBrowserWorker.tenor'), 'utf8');
const buildSh = fs.readFileSync(path.join(root, 'core/build-tenor.sh'), 'utf8');
const serviceQml = fs.readFileSync(path.join(root, 'core/FileBrowserService.qml'), 'utf8');
const overlayQml = fs.readFileSync(path.join(root, 'core/FileBrowserOverlay.qml'), 'utf8');
const shellQml = fs.readFileSync(path.join(root, 'shell.qml'), 'utf8');
const deckCanvasQml = fs.readFileSync(path.join(root, 'core/DeckCanvas.qml'), 'utf8');
const studioWindowQml = fs.readFileSync(path.join(root, 'studio/StudioWindow.qml'), 'utf8');
const musicServiceQml = fs.readFileSync(path.join(root, 'core/MusicService.qml'), 'utf8');
const gitignore = fs.readFileSync(path.join(root, '.gitignore'), 'utf8');

ok(workerTenor.includes('public class FileBrowserWorker'), 'Tenor FileBrowserWorker class exists');
ok(workerTenor.includes('Files.list(target)') && workerTenor.includes('handleList') && workerTenor.includes('handleSaveState'), 'FileBrowserWorker implements list and save-state via Tenor stdlib Files.list');
ok(workerTenor.includes('tryExistingDirStrict') && workerTenor.includes('isQtNativeImageExt'), 'FileBrowserWorker uses strict dir check for shortcuts and Qt6-native image detection');
ok(buildSh.includes('core/bin/file_browser_worker') && buildSh.includes('core/tenor'), 'core/build-tenor.sh builds core/bin/file_browser_worker');
ok(gitignore.includes('core/bin/'), '.gitignore excludes compiled core/bin/ binaries');

ok(serviceQml.includes('core/bin/file_browser_worker') && serviceQml.includes('function open(') && serviceQml.includes('_triggerAutoBuild'), 'FileBrowserService exposes open() backed by native Tenor worker with auto-build fallback');
ok(overlayQml.includes('required property var browserService') && overlayQml.includes('targetName') && overlayQml.includes('entriesGrid') && overlayQml.includes('entriesList') && overlayQml.includes('entriesDetails'), 'FileBrowserOverlay supports grid/list/details views and Deck/Studio targets');
ok(workerTenor.includes('getLastModifiedMillis') && workerTenor.includes('"modifiedMs"'), 'FileBrowserWorker exposes modifiedMs for Details view');
ok(shellQml.includes('property alias fileBrowser: fileBrowserService') && shellQml.includes('fileBrowserService.profileDir = profileDir'), 'shell.qml instantiates singleton FileBrowserService and syncs profileDir');
ok(deckCanvasQml.includes('FileBrowserOverlay {') && deckCanvasQml.includes('targetName: "deck"'), 'DeckCanvas mounts FileBrowserOverlay for fullscreen Deck');
ok(studioWindowQml.includes('Dashboard.FileBrowserOverlay {') && studioWindowQml.includes('targetName: "studio"'), 'StudioWindow mounts FileBrowserOverlay for Studio');
ok(musicServiceQml.includes('svc.fileBrowser.open(') && musicServiceQml.includes('contextKey: "music_cover"'), 'MusicService pickLocalCoverFile uses core FileBrowserService');

// Lot 2: Studio & Stream Deck pickers migrated to core FileBrowserService
const musicPropsQml = fs.readFileSync(path.join(root, 'studio/StudioMusicPlayerProperties.qml'), 'utf8');
const obsAppQml = fs.readFileSync(path.join(root, 'studio/StudioObsAppearance.qml'), 'utf8');
const sdRuntimeQml = fs.readFileSync(path.join(root, 'modules/streamdeck/runtime/StreamDeckRuntime.qml'), 'utf8');
const profileMgrQml = fs.readFileSync(path.join(root, 'core/ProfileManager.qml'), 'utf8');

ok(studioWindowQml.includes('id: studioFileBrowserPopup') && studioWindowQml.includes('parent: Overlay.overlay'), 'StudioWindow mounts FileBrowserOverlay inside a high-z Popup on Overlay.overlay above modal dialogs');
ok(overlayQml.includes('id: headerDragHandle') && overlayQml.includes('card._hasCustomPos'), 'FileBrowserOverlay dialog card supports drag-and-drop repositioning');
ok(overlayQml.includes('Keys.onEscapePressed') && overlayQml.includes('Keys.onReturnPressed') && overlayQml.includes('openPathEditor'), 'FileBrowserOverlay supports Esc, Enter, Backspace, Ctrl+L path edit, and keyboard shortcuts');
ok(serviceQml.includes('function goBack()') && serviceQml.includes('function goForward()') && serviceQml.includes('function setSort('), 'FileBrowserService supports Back/Forward history and column sorting');
ok(serviceQml.includes('_buildFiltersForContext') && serviceQml.includes('function setActiveFilter(') && overlayQml.includes('id: typeFilterBtn'), 'FileBrowser provides context-aware file-type filter selector with All files switch');
ok(musicPropsQml.includes('contextKey = "music_folder"') && musicPropsQml.includes('contextKey: "music_backdrop"'), 'StudioMusicPlayerProperties uses FileBrowserService for folders, playlists, audio files and backdrop');
ok(obsAppQml.includes('contextKey: "obs_appearance"'), 'StudioObsAppearance uses FileBrowserService for widget images');
ok(sdRuntimeQml.includes('contextKey: "streamdeck_image"') && sdRuntimeQml.includes('_applyPickedImagePath') && !sdRuntimeQml.includes('runtime.tr('), 'StreamDeckRuntime uses FileBrowserService for key/device images without undefined runtime.tr()');
ok(profileMgrQml.includes('contextKey: "profile_avatar"') && shellQml.includes('fileBrowser: fileBrowserService'), 'ProfileManager uses FileBrowserService for profile avatars');

const decimalFont = overlayQml.match(/font\.pixelSize\s*:\s*\d+\.\d+/g);
ok(decimalFont === null, 'FileBrowserOverlay uses integer font.pixelSize');

console.log(`file browser ok (${checks} assertions)`);
