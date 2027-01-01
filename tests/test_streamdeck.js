const assert = require("assert");
const fs = require("fs");
const path = require("path");
const vm = require("vm");

function loadQmlJs(relPath) {
    const abs = path.resolve(__dirname, "..", relPath);
    const src = fs.readFileSync(abs, "utf8").replace(/^\.pragma library\s*/m, "");
    const ctx = { console };
    vm.createContext(ctx);
    vm.runInContext(src, ctx, { filename: abs });
    return ctx;
}

const SD = loadQmlJs("modules/streamdeck/StreamDeck.js");
let passed = 0;
function check(cond, msg) {
    assert.ok(cond, msg);
    passed += 1;
}

// 1. Model catalog
check(SD.MODEL_ORDER.length === 6, "6 LCD models (Mini, MK.2, XL, Neo, Plus, Custom)");
check(SD.modelInfo("mini").cols === 3 && SD.modelInfo("mini").rows === 2 && SD.modelInfo("mini").keys === 6, "mini 3x2");
check(SD.modelInfo("mk2").cols === 5 && SD.modelInfo("mk2").rows === 3 && SD.modelInfo("mk2").keys === 15, "mk2 5x3");
check(SD.modelInfo("xl").cols === 8 && SD.modelInfo("xl").rows === 4 && SD.modelInfo("xl").keys === 32, "xl 8x4");
check(SD.modelInfo("neo").cols === 4 && SD.modelInfo("neo").rows === 2 && SD.modelInfo("neo").keys === 8, "neo 4x2");
check(SD.modelInfo("plus").cols === 4 && SD.modelInfo("plus").rows === 2 && SD.modelInfo("plus").keys === 8 && SD.modelInfo("plus").dials === 4 && SD.modelInfo("plus").touchWidth === 800, "plus 4x2 + 4 dials + 800x100 touch");
check(SD.modelInfo("unknown").id === "mk2", "unknown falls back to mk2");

// 2. Config CRUD & virtual devices
let cfg = SD.defaultConfig();
check(cfg.schemaVersion === 1, "schemaVersion 1");
const s1 = SD.nextVirtualSerial(cfg);
check(s1 === "virtual-1", "first virtual serial");
cfg = SD.ensureDeviceConfig(cfg, s1, "mk2", "Desk MK.2", true);
check(cfg.devices[s1].virtual === true && cfg.devices[s1].model === "mk2", "virtual device created");
check(SD.nextVirtualSerial(cfg) === "virtual-2", "second virtual serial increments");

// 3. Pages CRUD
cfg = SD.addDevicePage(cfg, s1, "Streaming");
check(cfg.devices[s1].pages.length === 2, "second page added");
const p2Id = cfg.devices[s1].activePageId;
cfg = SD.renameDevicePage(cfg, s1, p2Id, "OBS Live");
check(SD.getDevicePage(cfg.devices[s1], p2Id).name === "OBS Live", "page renamed");
check(SD.stepDevicePage(cfg.devices[s1], 1) === "page-1", "stepDevicePage wraps forward");
check(SD.stepDevicePage(cfg.devices[s1], -1) === "page-1", "stepDevicePage wraps backward");

// 4. Keys CRUD & needsObs / needsMusic
check(SD.configNeedsObs(cfg) === false, "empty config does not need OBS");
check(SD.configNeedsMusic(cfg) === false, "empty config does not need Music");
cfg = SD.setKeyConfig(cfg, s1, "page-1", 0, {
    actionType: "obs_scene",
    label: "Live",
    params: { sceneName: "Main" }
});
check(SD.configNeedsObs(cfg) === true, "obs_scene sets configNeedsObs");
cfg = SD.setKeyConfig(cfg, s1, "page-1", 1, { actionType: "music_play_pause" });
check(SD.configNeedsMusic(cfg) === true, "music_play_pause sets configNeedsMusic");
cfg = SD.setKeyConfig(cfg, s1, "page-1", 2, {
    actionType: "audio_mute",
    params: { nodeKey: "in:mic-usb", nodeLabel: "Micro" }
});
check(SD.getKeyConfig(cfg.devices[s1], "page-1", 2).actionType === "audio_mute", "audio_mute stored");

// Clearing a key removes slot cleanly
cfg = SD.setKeyConfig(cfg, s1, "page-1", 1, SD.defaultKey());
check(SD.configNeedsMusic(cfg) === false, "clearing music key clears configNeedsMusic");

// Removing a page works and never removes last page
cfg = SD.removeDevicePage(cfg, s1, p2Id);
check(cfg.devices[s1].pages.length === 1, "page removed");
cfg = SD.removeDevicePage(cfg, s1, "page-1");
check(cfg.devices[s1].pages.length === 1, "cannot remove last page");

// 5. Visual state resolution (OBS PGM/PRV/OFF, Audio MUTE/ON, Music PLAY, Deck page)
const obsKey = SD.getKeyConfig(cfg.devices[s1], "page-1", 0);
const visOff = SD.resolveKeyVisual(obsKey, { obs: { obs_connected: false } }, null, null);
check(visOff.badge === "OFF" && visOff.state === "disconnected", "OBS disconnected badge");
const visPgm = SD.resolveKeyVisual(obsKey, { obs: { obs_connected: true, current_scene: "Main" } }, null, null);
check(visPgm.badge === "PGM" && visPgm.active === true && visPgm.state === "program", "OBS program badge");
const visPrv = SD.resolveKeyVisual(obsKey, { obs: { obs_connected: true, studio_mode: true, preview_scene: "Main", current_scene: "Other" } }, null, null);
check(visPrv.badge === "PRV" && visPrv.active === true && visPrv.state === "preview", "OBS preview badge");

const micKey = SD.getKeyConfig(cfg.devices[s1], "page-1", 2);
const visMuted = SD.resolveKeyVisual(micKey, { audioMutedByKey: { "in:mic-usb": true } }, null, null);
check(visMuted.badge === "MUTE" && visMuted.state === "muted", "Audio muted badge");
const visLive = SD.resolveKeyVisual(micKey, { audioMutedByKey: { "in:mic-usb": false } }, null, null);
check(visLive.badge === "ON" && visLive.state === "active", "Audio active badge");

const musVis = SD.resolveKeyVisual({ actionType: "music_play_pause" }, { musicPlaying: true, musicTrackTitle: "Track 1" }, null, null);
check(musVis.badge === "PLAY" && musVis.active === true && musVis.sublabel === "Track 1", "Music playing visual");

const pageVis = SD.resolveKeyVisual({ actionType: "deck_page", params: { pageId: "p-main", pageName: "Main" } }, { deckCurrentPage: "p-main" }, null, null);
check(pageVis.active === true && pageVis.badge === "ACTIF", "Deck active page visual");

// 6. M07 plugin actions discovery, needsObs & visual resolution
check(SD.isPluginActionId("obs_actions.source_show") === true, "valid plugin action id");
check(SD.isPluginActionId("invalid") === false, "non-prefixed action id rejected");
const fakeReg = {
    apiVersion: 1,
    plugins: [{
        id: "obs_actions",
        name: "OBS Studio Actions",
        services: ["obs"],
        actions: [
            { id: "obs_actions.source_show", name: "OBS · Afficher source", category: "OBS Studio", icon: "studio/icons/pages/video.svg", targets: ["streamdeck"], serviceCommand: "obs.show_source", params: [{ key: "sceneName", type: "string", label: "Scène" }] },
            { id: "obs_actions.reconnect", name: "OBS · Reconnecter", category: "OBS Studio", icon: "studio/icons/pages/obs.svg", targets: ["streamdeck"], serviceCommand: "obs.reconnect", params: [] }
        ]
    }]
};
const merged = SD.mergePluginActions(fakeReg);
check(merged.length === 2 && merged[0].isPlugin === true, "mergePluginActions extracts 2 actions");
check(SD.allActions(merged).length === SD.ACTION_TYPES.length + 2, "allActions combines native + plugin");

let pluginCfg = SD.ensureDeviceConfig(SD.defaultConfig(), "virtual-9", "mk2", "Test", true);
pluginCfg = SD.setKeyConfig(pluginCfg, "virtual-9", "page-1", 0, {
    actionType: "obs_actions.source_show",
    params: { sceneName: "Main", sourceName: "Webcam" }
});
check(SD.configNeedsObs(pluginCfg, merged) === true, "plugin obs action sets configNeedsObs");
const plugVisOn = SD.resolveKeyVisual(
    SD.getKeyConfig(pluginCfg.devices["virtual-9"], "page-1", 0),
    { obs: { obs_connected: true, scene_items: { Main: [{ name: "Webcam", enabled: true }] } } },
    null, null, merged
);
check(plugVisOn.badge === "ON" && plugVisOn.active === true && plugVisOn.label === "Webcam", "plugin obs.show_source active visual");
const reconVis = SD.resolveKeyVisual(
    { actionType: "obs_actions.reconnect" },
    { obs: { obs_connected: true } },
    null, null, merged
);
check(reconVis.badge === "OK" && reconVis.active === true, "plugin obs.reconnect connected visual");

const extObsPlugin = JSON.parse(fs.readFileSync(path.resolve(__dirname, "..", "plugins/obs_actions/plugin.json"), "utf8"));
const extMerged = SD.mergePluginActions({ apiVersion: 1, plugins: [extObsPlugin] });
check(extMerged.length === 21, "obs_actions plugin exposes 21 OBS actions");
const liveVis = SD.resolveKeyVisual({ actionType: "obs_actions.stream_toggle" }, { obs: { obs_connected: true, streaming: true } }, null, null, extMerged);
check(liveVis.active === true && liveVis.badge === "LIVE", "obs_actions.stream_toggle LIVE badge");
const recVis = SD.resolveKeyVisual({ actionType: "obs_actions.record_toggle" }, { obs: { obs_connected: true, recording: true } }, null, null, extMerged);
check(recVis.active === true && recVis.badge === "REC", "obs_actions.record_toggle REC badge");
const prvVis = SD.resolveKeyVisual({ actionType: "obs_actions.preview_scene", params: { sceneName: "BRB" } }, { obs: { obs_connected: true, preview_scene: "BRB" } }, null, null, extMerged);
check(prvVis.active === true && prvVis.badge === "PRV", "obs_actions.preview_scene PRV badge");
const colVis = SD.resolveKeyVisual({ actionType: "obs_actions.scene_collection", params: { collectionName: "Stream" } }, { obs: { obs_connected: true, current_collection: "Stream" } }, null, null, extMerged);
check(colVis.active === true && colVis.badge === "ACTIF", "obs_actions.scene_collection ACTIF badge");

// OBS plugin actions must group under "obs" (never an empty/spurious "plugin" category)
check(SD.categoryIdForAction(extMerged[0]) === "obs", "obs_actions routes to obs category");
const obsPills = SD.buildCategoryPills(SD.allActions(extMerged), "", null);
check(!obsPills.some(p => p.id === "plugin"), "no plugin category pill when all plugin actions match native categories");
const obsPill = obsPills.find(p => p.id === "obs");
check(obsPill && obsPill.count === 24, "obs pill aggregates 3 native + 21 obs_actions (legacy obs_macro hidden)");

// 7. Lot B: PluginAction.js M04 contract & user plugin rootPath resolution
const PA = loadQmlJs("widgets/PluginAction.js");
const Persist = loadQmlJs("core/LayoutPersistence.js");
check(PA.contract.kind === "plugin_action" && PA.contract.version === 1 && typeof PA.contract.rules.actionId === "function", "PluginAction M04 contract uses rules");
const normPa = JSON.parse(PA.preferences({ actionId: "obs_actions.reconnect", paramsJson: '{"sceneName":"Live"}', bgColor: "#181b29", activeColor: "bad" }));
check(normPa.actionId === "obs_actions.reconnect" && normPa.bgColor === "#181b29" && normPa.activeColor === "", "PluginAction preferences sanitized");
check(PA.parseParams(normPa.paramsJson).sceneName === "Live", "PluginAction parseParams works");
// Real M04 LayoutPersistence round-trip (regression guard: rules must allow setPluginSetting + pluginSetting)
const initPreserved = JSON.stringify({ root: {}, widgets: {} });
const savedPreserved = Persist.setting(initPreserved, "w-obs-1", "plugin_action", PA.contract, "actionId", true, "obs_actions.stream_toggle");
check(typeof savedPreserved === "string" && savedPreserved !== initPreserved, "LayoutPersistence accepts PluginAction.contract actionId write");
const readActionId = Persist.setting(savedPreserved, "w-obs-1", "plugin_action", PA.contract, "actionId", false);
check(readActionId === "obs_actions.stream_toggle", "LayoutPersistence reads back PluginAction actionId");
// Deck runtime wiring: WidgetHost must receive deckStore so PluginActionWidget reads dashboard.json
const hostQml = fs.readFileSync(path.resolve(__dirname, "..", "widgets/WidgetHost.qml"), "utf8");
const canvasQml = fs.readFileSync(path.resolve(__dirname, "..", "core/DeckCanvas.qml"), "utf8");
check(hostQml.includes("property var store: null"), "WidgetHost declares store property");
check(canvasQml.includes("store:canvasRoot.deckStore"), "DeckCanvas passes deckStore to WidgetHost");

const userReg = {
    apiVersion: 1,
    plugins: [{
        id: "user_demo",
        name: "User Demo",
        source: "user",
        rootPath: "/tmp/user_demo",
        services: [],
        actions: [{ id: "user_demo.go", name: "Go", category: "User", icon: "ic.svg", handler: "run.py", targets: ["streamdeck", "deck"], params: [] }]
    }]
};
const userMerged = SD.mergePluginActions(userReg, "deck");
check(userMerged.length === 1 && userMerged[0].source === "user" && userMerged[0].defaultIcon === "file:///tmp/user_demo/ic.svg" && userMerged[0].handler === "/tmp/user_demo/run.py", "user plugin rootPath resolved for deck target");

// 8. swapOrMoveKeys (move to empty slot & swap occupied slots)
let mvCfg = SD.ensureDeviceConfig(SD.defaultConfig(), "v-mv", "mk2", "Move", true);
mvCfg = SD.setKeyConfig(mvCfg, "v-mv", "page-1", 0, { actionType: "music_play_pause", label: "Play" });
mvCfg = SD.swapOrMoveKeys(mvCfg, "v-mv", "page-1", 0, 4);
check(SD.getKeyConfig(mvCfg.devices["v-mv"], "page-1", 0).actionType === "none", "source slot cleared after move");
check(SD.getKeyConfig(mvCfg.devices["v-mv"], "page-1", 4).actionType === "music_play_pause", "target slot has moved key");
mvCfg = SD.setKeyConfig(mvCfg, "v-mv", "page-1", 2, { actionType: "deck_overview", label: "OV" });
mvCfg = SD.swapOrMoveKeys(mvCfg, "v-mv", "page-1", 4, 2);
check(SD.getKeyConfig(mvCfg.devices["v-mv"], "page-1", 2).actionType === "music_play_pause", "swap puts source in target");
check(SD.getKeyConfig(mvCfg.devices["v-mv"], "page-1", 4).actionType === "deck_overview", "swap puts target in source");

// 9. duplicateDevicePage, moveDevicePage, moveDevicePageTo
let pgCfg = SD.ensureDeviceConfig(SD.defaultConfig(), "v-pg", "mk2", "Pages", true);
pgCfg = SD.setKeyConfig(pgCfg, "v-pg", "page-1", 0, { actionType: "obs_scene", params: { sceneName: "Live" } });
pgCfg = SD.duplicateDevicePage(pgCfg, "v-pg", "page-1");
check(pgCfg.devices["v-pg"].pages.length === 2, "duplicateDevicePage creates 2nd page");
check(SD.getKeyConfig(pgCfg.devices["v-pg"], pgCfg.devices["v-pg"].pages[1].id, 0).actionType === "obs_scene", "duplicated page preserves keys");
pgCfg = SD.addDevicePage(pgCfg, "v-pg", "Page 3");
const p3Id = pgCfg.devices["v-pg"].pages[2].id;
pgCfg = SD.moveDevicePage(pgCfg, "v-pg", p3Id, -1);
check(pgCfg.devices["v-pg"].pages[1].id === p3Id, "moveDevicePage(-1) moves page up");
pgCfg = SD.moveDevicePageTo(pgCfg, "v-pg", p3Id, 0);
check(pgCfg.devices["v-pg"].pages[0].id === p3Id, "moveDevicePageTo(0) moves page to first");

// 10. buildCategoryPills & describeAction
const pills = SD.buildCategoryPills(SD.allActions([]), "", null);
check(pills.length >= 6 && pills[0].id === "all" && pills[0].count === 36, "buildCategoryPills computes counts excluding legacy macro duplicates");
const pillsSearch = SD.buildCategoryPills(SD.allActions([]), "obs", null);
check(pillsSearch[0].matchCount === 3, "buildCategoryPills computes search matchCount");
const desc = SD.describeAction(SD.actionInfo("obs_scene"), null);
check(desc.title.length > 0 && desc.subtitle.length > 0 && desc.tooltip.indexOf("—") >= 0, "describeAction provides title, subtitle, tooltip");

// 10b. Standard Stream Deck & System actions helpers and visuals
const parsedSteps = SD.parseMultiSteps(JSON.stringify([
    { actionType: "music_play_pause", params: {}, delayMs: 250 },
    { actionType: "sd_multi_action", params: {}, delayMs: 0 }, // recursion blocked
    { actionType: "obs_scene", params: { sceneName: "Main" }, delayMs: -5 }
]));
check(parsedSteps.length === 2 && parsedSteps[0].delayMs === 250 && parsedSteps[1].delayMs === 0, "parseMultiSteps filters recursion and clamps delay");
check(SD.nextBrightnessLevel(25, { presets: "25,75,100" }) === 75, "nextBrightnessLevel advances cycle");
check(SD.nextBrightnessLevel(100, { presets: "25,75,100" }) === 25, "nextBrightnessLevel wraps cycle");
check(SD.nextBrightnessLevel(40, { level: 90 }) === 90, "nextBrightnessLevel uses fixed level");
check(SD.formatDuration(65) === "01:05" && SD.formatDuration(3661) === "1:01:01", "formatDuration formats mm:ss and h:mm:ss");
const sampleDate = new Date(2026, 11, 28, 9, 5, 7).getTime();
check(SD.formatClock(sampleDate, false) === "09:05" && SD.formatClock(sampleDate, true) === "09:05:07", "formatClock formats HH:MM and HH:MM:SS");
check(SD.formatShortDate(sampleDate) === "28/12", "formatShortDate formats DD/MM");

const homeVis = SD.resolveKeyVisual({ actionType: "sd_home" }, { sdCurrentPageIndex: 0 }, null, null);
check(homeVis.active === true, "sd_home active on page 0");
const indVis = SD.resolveKeyVisual({ actionType: "sd_page_indicator" }, { sdCurrentPageIndex: 1, sdPageCount: 4, sdCurrentPageName: "Audio" }, null, null);
check(indVis.label === "2 / 4" && indVis.sublabel === "Audio" && indVis.badge === "P2", "sd_page_indicator shows index/total and page name");
const profVis = SD.resolveKeyVisual({ actionType: "sd_profile", params: { profileId: "p2", profileName: "Stream" } }, { activeProfileId: "p2" }, null, null);
check(profVis.active === true && profVis.badge === "ACTIF", "sd_profile shows active badge");
const sleepVis = SD.resolveKeyVisual({ actionType: "sd_sleep" }, { sdSleeping: true }, null, null);
check(sleepVis.active === true && sleepVis.badge === "ZZZ", "sd_sleep shows ZZZ when sleeping");
const sleepAllVis = SD.resolveKeyVisual({ actionType: "sd_sleep", params: { allDevices: true } }, { sdAllSleeping: true }, null, null);
check(sleepAllVis.active === true && sleepAllVis.badge === "ZZZ" && sleepAllVis.label === "Veille tous", "sd_sleep allDevices shows ZZZ and label");
const swVis = SD.resolveKeyVisual(
    { actionType: "sd_multi_switch", params: { labelA: "OFF", labelB: "ON" } },
    { switchStates: { "v1:p1:0": true } }, null, null, null, "v1:p1:0"
);
check(swVis.active === true && swVis.label === "ON" && swVis.badge === "ON", "sd_multi_switch reflects state B");
const timerVis = SD.resolveKeyVisual(
    { actionType: "sd_timer", params: { durationSec: 120 } },
    { timers: { "v1:p1:1": { remaining: 45, duration: 120, running: true, done: false } } }, null, null, null, "v1:p1:1"
);
check(timerVis.label === "00:45" && timerVis.badge === "RUN" && timerVis.active === true, "sd_timer displays live remaining time");
const clockVis = SD.resolveKeyVisual({ actionType: "sd_clock", params: { showSeconds: false, showDate: true } }, { nowMs: sampleDate }, null, null);
check(clockVis.label === "09:05" && clockVis.badge === "28/12", "sd_clock displays live time and date");
const weatherVis = SD.resolveKeyVisual(
    { actionType: "sd_weather", params: { cityName: "Paris", lat: 48.8566, lon: 2.3522, units: "metric", showCity: true, showMinMax: true } },
    { weatherForecasts: { "48.8566,2.3522|metric": { ok: true, current: { temp: 18.6, code: 0 }, daily: [{ min: 11, max: 19 }] } } },
    null,
    null
);
check(weatherVis.label === "19°C" && weatherVis.sublabel === "Paris" && weatherVis.badge === "11°/19°", "sd_weather displays live temp, city and min/max badge");
const urlVis = SD.resolveKeyVisual({ actionType: "sys_url", params: { url: "https://obsproject.com/docs" } }, {}, null, null);
check(urlVis.label === "obsproject.com", "sys_url derives domain label");
const hkSwVis = SD.resolveKeyVisual(
    { actionType: "sys_hotkey_switch", params: { keysA: "ctrl+1", keysB: "ctrl+2" } },
    { switchStates: { "v1:p1:2": true } }, null, null, null, "v1:p1:2"
);
check(hkSwVis.active === true && hkSwVis.badge === "B" && hkSwVis.label === "ctrl+2", "sys_hotkey_switch reflects state B");

// 11. setKeysBatch & clearKeysBatch (single atomic config mutation for batch undo)
let batchCfg = SD.ensureDeviceConfig(SD.defaultConfig(), "v-batch", "mk2", "Batch", true);
batchCfg = SD.setKeysBatch(batchCfg, "v-batch", "page-1", [
    { index: 0, key: { actionType: "music_play_pause", label: "P" } },
    { index: 1, key: { actionType: "music_next", label: "N" } },
    { index: 2, key: { actionType: "music_prev", label: "B" } }
]);
check(SD.getKeyConfig(batchCfg.devices["v-batch"], "page-1", 0).actionType === "music_play_pause", "setKeysBatch writes key 0");
check(SD.getKeyConfig(batchCfg.devices["v-batch"], "page-1", 2).actionType === "music_prev", "setKeysBatch writes key 2");
batchCfg = SD.clearKeysBatch(batchCfg, "v-batch", "page-1", [0, 1, 2]);
check(Object.keys(batchCfg.devices["v-batch"].pages[0].keys).length === 0, "clearKeysBatch clears all selected keys in one call");

// 12. Stream Deck+ dials CRUD, visual resolution and needsObs/needsMusic
let plusCfg = SD.ensureDeviceConfig(SD.defaultConfig(), "v-plus", "plus", "Desk Plus", true);
plusCfg = SD.setDialConfig(plusCfg, "v-plus", "page-1", 0, { actionType: "audio_volume", params: { nodeKey: "out:speakers", nodeLabel: "Sortie · HP", step: 5 } });
plusCfg = SD.setDialConfig(plusCfg, "v-plus", "page-1", 1, { actionType: "obs_input_volume", params: { inputName: "Micro", step: 2 } });
plusCfg = SD.setDialConfig(plusCfg, "v-plus", "page-1", 2, { actionType: "music_volume_track" });
check(SD.getDialConfig(plusCfg.devices["v-plus"], "page-1", 0).actionType === "audio_volume", "dial 0 stored");
check(SD.configNeedsObs(plusCfg) === true, "obs_input_volume dial sets configNeedsObs");
check(SD.configNeedsMusic(plusCfg) === true, "music_volume_track dial sets configNeedsMusic");
const dVisAudio = SD.resolveDialVisual(
    SD.getDialConfig(plusCfg.devices["v-plus"], "page-1", 0),
    { audioVolumeByKey: { "out:speakers": 0.65 }, audioMutedByKey: { "out:speakers": false } }, null, null
);
check(dVisAudio.title === "HP" && dVisAudio.valueText === "65%" && Math.abs(dVisAudio.fraction - 0.65) < 0.01, "audio_volume dial visual shows percentage and bar");
const dVisBright = SD.resolveDialVisual({ actionType: "sd_brightness" }, { sdBrightness: 80 }, null, null);
check(dVisBright.valueText === "80%" && Math.abs(dVisBright.fraction - 0.8) < 0.01, "sd_brightness dial visual shows brightness bar");

// 13. Key appearance: full active background color, auto contrast, bgImage idle/active, auto-hidden default icon, hideLabel
const activeColorVis = SD.resolveKeyVisual(
    { actionType: "music_play_pause", bgColor: "#112233", activeColor: "#ffaa00" },
    { musicPlaying: true }, null, null
);
check(activeColorVis.active === true && activeColorVis.bg === "#ffaa00", "activeColor fills full background when active");
check(activeColorVis.fg === "#0f121b", "bright background switches foreground to dark contrast");

const idleColorVis = SD.resolveKeyVisual(
    { actionType: "music_play_pause", bgColor: "#112233", activeColor: "#ffaa00" },
    { musicPlaying: false }, null, null
);
check(idleColorVis.active === false && idleColorVis.bg === "#112233" && idleColorVis.fg === "#f3f5ff", "idle bgColor fills full background with light foreground");

const bgImgIdle = SD.resolveKeyVisual(
    { actionType: "music_play_pause", bgImagePath: "/tmp/idle.png", activeBgImagePath: "/tmp/active.png" },
    { musicPlaying: false }, null, null
);
check(bgImgIdle.bgImagePath === "/tmp/idle.png", "bgImagePath used when idle");
check(bgImgIdle.iconPath === "", "default action icon is auto-hidden when bgImagePath is set");

const bgImgActive = SD.resolveKeyVisual(
    { actionType: "music_play_pause", bgImagePath: "/tmp/idle.png", activeBgImagePath: "/tmp/active.png" },
    { musicPlaying: true }, null, null
);
check(bgImgActive.bgImagePath === "/tmp/active.png", "activeBgImagePath used when active");

const bgImgFallback = SD.resolveKeyVisual(
    { actionType: "music_play_pause", bgImagePath: "/tmp/idle.png", iconPath: "studio/icons/pages/star.svg", activeIconPath: "studio/icons/pages/music.svg" },
    { musicPlaying: true }, null, null
);
check(bgImgFallback.bgImagePath === "/tmp/idle.png", "active state falls back to bgImagePath when activeBgImagePath is empty");
check(bgImgFallback.iconPath === "studio/icons/pages/music.svg", "explicit activeIconPath still renders over bgImage");

const hiddenLabelVis = SD.resolveKeyVisual(
    { actionType: "sd_page_indicator", hideLabel: true },
    { sdCurrentPageIndex: 1, sdPageCount: 3, sdCurrentPageName: "Audio" }, null, null
);
check(hiddenLabelVis.label === "" && hiddenLabelVis.sublabel === "" && hiddenLabelVis.hideLabel === true, "hideLabel hides label and sublabel");

const noIconVis = SD.resolveKeyVisual({ actionType: "sd_home", iconPath: "none" }, {}, null, null);
check(noIconVis.iconPath === "", "explicit iconPath='none' hides default icon");

// 14. Simplified action metadata: actionHasParams, categoryLabelForAction, plugin description
check(SD.actionHasParams(SD.actionInfo("obs_scene")) === true, "obs_scene has params");
check(SD.actionHasParams(SD.actionInfo("music_play_pause")) === false, "music_play_pause has no params");
check(SD.actionHasParams(SD.actionInfo("sd_home")) === false, "sd_home has no params");
check(SD.actionHasParams(SD.actionInfo("none")) === false, "none has no params");
const samplePluginActions = SD.mergePluginActions({
    apiVersion: 1,
    plugins: [{
        id: "demo",
        name: "Demo Plugin",
        services: ["obs"],
        actions: [
            { id: "demo.no_params", name: "OBS · Direct", description: "Action sans paramètre", category: "OBS Studio", targets: ["streamdeck"], params: [] },
            { id: "demo.with_params", name: "OBS · Param", category: "OBS Studio", targets: ["streamdeck"], params: [{ key: "x", type: "string" }] }
        ]
    }]
}, "streamdeck");
check(SD.actionHasParams(samplePluginActions[0]) === false, "plugin action without params reports actionHasParams=false");
check(SD.actionHasParams(samplePluginActions[1]) === true, "plugin action with params reports actionHasParams=true");
check(SD.describeAction(samplePluginActions[0], null).subtitle === "Action sans paramètre", "describeAction uses plugin action description");
check(SD.describeAction(samplePluginActions[1], null).subtitle === "OBS", "describeAction falls back to unified business category instead of 'Plugin'");
check(SD.categoryLabelForAction(samplePluginActions[0], null) === "OBS", "categoryLabelForAction returns unified business category label");

// 15. Deck parity: exposed native actions catalog & declarative params
const deckEntries = SD.deckCatalogEntries(null);
check(deckEntries.length === 17, "deckCatalogEntries exposes 17 native actions to Deck");
const audioMuteEntry = deckEntries.find(e => e.kind === "plugin_action::audio_mute");
check(audioMuteEntry && audioMuteEntry.group === "Audio", "audio_mute exposed under Audio group on Deck");
const sysHotkeyEntry = deckEntries.find(e => e.kind === "plugin_action::sys_hotkey");
check(sysHotkeyEntry && sysHotkeyEntry.group === "Utilitaires", "sys_hotkey exposed under Utilitaires group on Deck");
const sleepEntry = deckEntries.find(e => e.kind === "plugin_action::sd_sleep");
check(sleepEntry && sleepEntry.group === "Utilitaires", "sd_sleep exposed under Utilitaires group on Deck");
check(SD.deckActionParams(SD.actionInfo("sys_hotkey")).length === 1, "sys_hotkey exposes declarative params on Deck");
check(SD.deckActionParams(SD.actionInfo("audio_mute"))[0].source === "audio_nodes", "audio_mute uses audio_nodes source on Deck");
check(SD.deckActionParams(SD.actionInfo("sd_profile"))[0].source === "profiles", "sd_profile uses profiles source on Deck");
check(SD.deckActionParams(SD.actionInfo("sd_sleep")).length === 0, "sd_sleep requires no extra params on Deck");

// 16. i18n translation resolution for native actions, plugin actions, params and icons
const enDict = {
    "streamdeck.action.obsScene": "Scene",
    "streamdeck.actionDesc.obs_scene": "Switch active OBS scene (PGM/PRV)",
    "streamdeck.pluginAction.obs_actions.record_toggle": "Recording ON/OFF",
    "streamdeck.pluginActionDesc.obs_actions.record_toggle": "Start or stop recording",
    "streamdeck.param.hotkey": "Keyboard shortcut",
    "streamdeck.pluginParam.sceneName": "OBS scene",
    "streamdeck.icon.headphones": "Headphones"
};
const enI18n = { t: (k, _p, fb) => (Object.prototype.hasOwnProperty.call(enDict, k) ? enDict[k] : fb) };
const enScene = SD.describeAction(SD.actionInfo("obs_scene"), enI18n);
check(enScene.title === "Scene" && enScene.subtitle === "Switch active OBS scene (PGM/PRV)", "native action title and description use i18n");
const enPlugin = SD.mergePluginActions({
    apiVersion: 1,
    plugins: [{ id: "obs_actions", name: "OBS", services: ["obs"], actions: [{ id: "obs_actions.record_toggle", name: "Enregistrement ON/OFF", description: "FR", category: "OBS Studio", targets: ["streamdeck", "deck"], params: [{ key: "sceneName", type: "string", label: "Scène OBS" }] }] }]
}, "streamdeck")[0];
const enPluginDesc = SD.describeAction(enPlugin, enI18n);
check(enPluginDesc.title === "Recording ON/OFF" && enPluginDesc.subtitle === "Start or stop recording", "plugin action title and description use i18n");
check(SD.paramLabel(SD.deckActionParams(SD.actionInfo("sys_hotkey"))[0], enI18n) === "Keyboard shortcut", "native Deck param label uses i18n");
check(SD.paramLabel(enPlugin.params[0], enI18n) === "OBS scene", "plugin param label uses i18n");
check(SD.iconPresetLabel(SD.ICON_PRESETS.find(p => p.id === "headphones"), enI18n) === "Headphones", "iconPresetLabel uses i18n");

// 17. PluginAction.js contract parity (hideLabel, activeIconPath, bgImagePath, activeBgImagePath)
const paPrefs = JSON.parse(PA.preferences({
    actionId: "obs_actions.stream_toggle",
    hideLabel: true,
    iconPath: "/tmp/icon-idle.svg",
    activeIconPath: "/tmp/icon-active.png",
    bgColor: "#112233",
    activeColor: "#ffaa00",
    bgImagePath: "file:///tmp/bg-idle.webp",
    activeBgImagePath: "/tmp/bg-active.jpg"
}));
check(paPrefs.hideLabel === true, "PluginAction stores hideLabel");
check(paPrefs.iconPath === "/tmp/icon-idle.svg" && paPrefs.activeIconPath === "/tmp/icon-active.png", "PluginAction stores idle/active icon paths");
check(paPrefs.bgImagePath === "/tmp/bg-idle.webp" && paPrefs.activeBgImagePath === "/tmp/bg-active.jpg", "PluginAction normalizes idle/active bgImage paths");
check(PA.contract.rules.bgImagePath("relative/bad.png") === undefined, "PluginAction rejects relative bgImagePath");
check(PA.contract.rules.bgImagePath("/tmp/bad.exe") === undefined, "PluginAction rejects non-image bgImagePath");

// 18. Lot 3: MacroRegistry.js shared profile macros + anti-recursion + live visuals
const MR = {};
vm.runInNewContext(
    fs.readFileSync(path.join(__dirname, "..", "core", "MacroRegistry.js"), "utf8").replace(/^\.pragma.*\n/gm, ""),
    MR
);
let mStore = MR.defaultStore();
const createdSeq = MR.createMacro(mStore, "Intro Live", "sequence");
mStore = createdSeq.store;
check(createdSeq.macro.id === "macro-1" && createdSeq.macro.name === "Intro Live", "MacroRegistry creates sequence macro");
mStore = MR.upsertMacro(mStore, Object.assign({}, createdSeq.macro, {
    steps: [
        { actionType: "obs_scene", params: { sceneName: "Intro" }, delayMs: 0 },
        { actionType: "macro_delay", params: { ms: 1500 }, delayMs: 0 },
        { actionType: "macro_run", params: { macroId: "macro-1" }, delayMs: 0 }, // blocked recursion
        { actionType: "obs_source_pulse", params: { sceneName: "Main", sourceName: "Alert", ms: 2500 }, delayMs: 0 }
    ]
}));
const savedSeq = MR.findMacro(mStore, "macro-1");
check(savedSeq && savedSeq.steps.length === 3, "MacroRegistry filters recursive macro_run step");
check(savedSeq.steps[1].actionType === "macro_delay" && savedSeq.steps[1].params.ms === 1500, "MacroRegistry keeps macro_delay ms");
const createdSw = MR.createMacro(mStore, "Live Mode", "switch");
mStore = MR.upsertMacro(createdSw.store, Object.assign({}, createdSw.macro, { labelA: "OFF", labelB: "LIVE" }));
const macroRunVis = SD.resolveKeyVisual(
    { actionType: "macro_run", params: { macroId: "macro-1" } },
    { macrosById: MR.macrosMap(mStore) }, null, null
);
check(macroRunVis.label === "Intro Live" && macroRunVis.sublabel === "3 étapes", "macro_run visual shows shared macro name and step count");
const macroRunningVis = SD.resolveKeyVisual(
    { actionType: "macro_run", params: { macroId: "macro-1" } },
    { macrosById: MR.macrosMap(mStore), runningMacroId: "macro-1", runningMacroStep: 2, runningMacroTotal: 3, runningMacroRemainingMs: 1500 }, null, null
);
check(macroRunningVis.active === true && macroRunningVis.badge === "STOP" && macroRunningVis.sublabel === "1,5 s · 2/3", "macro_run shows live countdown and STOP badge while running");
check(MR.totalDelayMs(savedSeq.steps) === 4000, "MacroRegistry computes totalDelayMs across delay and source_pulse");
check(MR.stepSummary(savedSeq.steps[1], [], null).indexOf("1,5 s") >= 0, "MacroRegistry formats stepSummary for delay");
const macroSwVis = SD.resolveKeyVisual(
    { actionType: "macro_switch", params: { macroId: createdSw.macro.id } },
    { macrosById: MR.macrosMap(mStore), switchStates: { "widget:w1": true } }, null, null, null, "widget:w1"
);
check(macroSwVis.active === true && macroSwVis.label === "LIVE" && macroSwVis.badge === "ON", "macro_switch visual reflects active B state");
mStore = MR.removeMacro(mStore, "macro-1");
check(MR.findMacro(mStore, "macro-1") === null, "MacroRegistry removes macro");

// OBS visual subgroups on Stream Deck (5 subgroups when OBS category is active, 1 ordered section in All).
const repoRoot = path.join(__dirname, "..");
const obsPluginDefs = JSON.parse(fs.readFileSync(path.join(repoRoot, "plugins/obs_actions/plugin.json"), "utf8")).actions
    .map(a => Object.assign({}, a, { isPlugin: true }));
const sdCatalogWithObs = SD.allActions(obsPluginDefs).filter(a => a && a.id !== "none" && !a.legacy);
const sdObsOnly = sdCatalogWithObs.filter(a => SD.categoryIdForAction(a) === "obs");
const sdObsSubSections = SD.groupActionsByCategory(sdObsOnly, null, "obs");
check(
    JSON.stringify(sdObsSubSections.map(s => s.id)) === JSON.stringify(["obs_scenes", "obs_sources", "obs_broadcast", "obs_audio", "obs_tools"]),
    "Stream Deck OBS category splits into 5 visual subgroups"
);
check(
    JSON.stringify(sdObsSubSections.map(s => s.items.length)) === JSON.stringify([4, 6, 7, 3, 4]),
    "Stream Deck OBS subgroup counts match 4/6/7/3/4 (24 total)"
);
check(
    sdObsSubSections.every(s => s.isSubgroup === true && fs.existsSync(path.join(repoRoot, s.icon))),
    "Stream Deck OBS subgroup icons exist on disk"
);
const sdAllSections = SD.groupActionsByCategory(sdCatalogWithObs, null, "all");
const sdObsInAll = sdAllSections.find(s => s.id === "obs");
check(sdObsInAll && sdObsInAll.items.length === 24 && !sdObsInAll.isSubgroup, "In All view Stream Deck OBS stays 1 ordered section");

// Regression tests: Stream Deck serial reconciliation, richness-preserving migration & garbage cleanup.
check(SD.isValidHardwareSerial("CL26L3A02375") === true, "Valid XL hardware serial accepted");
check(SD.isValidHardwareSerial("AL18L1A01793") === true, "Valid Plus hardware serial accepted");
check(SD.isValidHardwareSerial("8-5.2:1.0") === false, "USB sysfs path rejected as hardware serial");
check(SD.isValidHardwareSerial("S") === false, "1-char HID artifact rejected as hardware serial");
check(SD.isValidHardwareSerial("\u0304") === false, "Combining-mark HID artifact rejected as hardware serial");

// Scenario 1: real-world migration from legacy truncated serial + garbage artifacts -> single clean Plus entry
let dirtyCfg = SD.defaultConfig();
dirtyCfg = SD.ensureDeviceConfig(dirtyCfg, "CL26L3A02375", "xl", "Stream Deck XL", false);
dirtyCfg.devices["CL26L3A02375"].brightness = 35;
dirtyCfg = SD.ensureDeviceConfig(dirtyCfg, "8L1A01793", "plus", "Mon SD+", false);
dirtyCfg = SD.setKeyConfig(dirtyCfg, "8L1A01793", "page-1", 0, { actionType: "obs_scene", label: "Live", params: { sceneName: "Main" } });
dirtyCfg = SD.setDialConfig(dirtyCfg, "8L1A01793", "page-1", 0, { actionType: "audio_volume", label: "Mic", params: { nodeKey: "mic-1" } });
dirtyCfg.devices["8L1A01793"].brightness = 65;
dirtyCfg = SD.ensureDeviceConfig(dirtyCfg, "8-5.2:1.0", "plus", "Stream Deck +", false);
dirtyCfg = SD.ensureDeviceConfig(dirtyCfg, "\u0304", "plus", "Stream Deck +", false);
dirtyCfg = SD.ensureDeviceConfig(dirtyCfg, "S", "plus", "Stream Deck +", false);
dirtyCfg = SD.ensureDeviceConfig(dirtyCfg, "virtual-1", "plus", "Virtuel +", true);

const rec1 = SD.reconcilePhysicalDevices(dirtyCfg, [
    { serial: "CL26L3A02375", model: "xl", name: "Stream Deck XL", supported: true },
    { serial: "AL18L1A01793", model: "plus", name: "Stream Deck +", supported: true }
]);
check(rec1.changed === true, "reconcilePhysicalDevices marks config changed when migrating and purging");
const rec1Keys = Object.keys(rec1.config.devices).sort();
check(
    JSON.stringify(rec1Keys) === JSON.stringify(["AL18L1A01793", "CL26L3A02375", "virtual-1"]),
    "reconcilePhysicalDevices migrates 8L1A01793 -> AL18L1A01793, purges garbage, keeps virtual & XL"
);
check(
    rec1.config.devices["AL18L1A01793"].label === "Mon SD+"
    && rec1.config.devices["AL18L1A01793"].brightness === 65
    && rec1.config.devices["AL18L1A01793"].pages[0].keys["0"].actionType === "obs_scene"
    && rec1.config.devices["AL18L1A01793"].pages[0].dials["0"].actionType === "audio_volume",
    "reconcilePhysicalDevices preserves label, brightness, keys and dials on migration"
);

// Scenario 2: full serial already existed empty while truncated serial held user config -> promote richer config
let splitCfg = SD.defaultConfig();
splitCfg = SD.ensureDeviceConfig(splitCfg, "AL18L1A01793", "plus", "Stream Deck +", false);
splitCfg = SD.ensureDeviceConfig(splitCfg, "8L1A01793", "plus", "Studio Plus", false);
splitCfg = SD.setKeyConfig(splitCfg, "8L1A01793", "page-1", 2, { actionType: "music_play_pause", label: "Play" });
splitCfg = SD.ensureDeviceConfig(splitCfg, "DL9988776655", "plus", "Second Plus", false);
const rec2 = SD.reconcilePhysicalDevices(splitCfg, [
    { serial: "AL18L1A01793", model: "plus", name: "Stream Deck +", supported: true }
]);
check(rec2.changed === true, "reconcilePhysicalDevices promotes richer truncated config when full serial is empty");
check(
    !rec2.config.devices["8L1A01793"]
    && rec2.config.devices["AL18L1A01793"].pages[0].keys["2"].actionType === "music_play_pause"
    && rec2.config.devices["AL18L1A01793"].label === "Studio Plus",
    "reconcilePhysicalDevices copies keys & label before deleting truncated duplicate"
);
check(
    !!rec2.config.devices["DL9988776655"],
    "reconcilePhysicalDevices keeps unrelated valid offline physical device intact"
);

// Static protocol & rescan regressions
const nativeHidSrc = fs.readFileSync(path.join(repoRoot, "desktop/NativeStreamDeckHid.cpp"), "utf8");
check(nativeHidSrc.indexOf("buf[0] = 0x06;") >= 0 && nativeHidSrc.indexOf("buf[1] = 0x06;") < 0, "NativeStreamDeckHid uses Gen2 GET Feature Report ID 0x06 (not 0x03 0x06)");
const runtimeQmlSrc = fs.readFileSync(path.join(repoRoot, "modules/streamdeck/runtime/StreamDeckRuntime.qml"), "utf8");
check(runtimeQmlSrc.indexOf("Quickshell.rescanStreamDecks") >= 0, "StreamDeckRuntime rescan() uses native rescanStreamDecks when useNativeHid is active");

// Custom 1:1 virtual Stream Deck grid helpers
check(SD.calcMaxSquareCols(2560, 720, 2) === 7, "calcMaxSquareCols(2560, 720, 2) === 7");
check(SD.calcMaxSquareCols(2560, 720, 3) === 10, "calcMaxSquareCols(2560, 720, 3) === 10");
check(SD.calcMaxSquareCols(2560, 720, 4) === 14, "calcMaxSquareCols(2560, 720, 4) === 14");
let custCfg = SD.ensureDeviceConfig(SD.defaultConfig(), "v-cust", "custom", "Deck Pad", true);
custCfg = SD.setDeviceGrid(custCfg, "v-cust", 14, 4);
const custMeta = SD.deviceModelInfo(custCfg.devices["v-cust"]);
check(custMeta.cols === 14 && custMeta.rows === 4 && custMeta.keys === 56, "setDeviceGrid updates custom virtual Stream Deck dimensions and key count");
custCfg = SD.setDeviceGrid(custCfg, "v-cust", 99, 0);
const clampedMeta = SD.deviceModelInfo(custCfg.devices["v-cust"]);
check(clampedMeta.cols === 20 && clampedMeta.rows === 1 && clampedMeta.keys === 20, "setDeviceGrid clamps cols (1..20) and rows (1..8)");

console.log(`PASS test_streamdeck.js (${passed} assertions)`);
