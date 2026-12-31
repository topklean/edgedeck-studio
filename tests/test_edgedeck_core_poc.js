"use strict";

const assert = require("assert");
const fs = require("fs");
const path = require("path");

const ROOT = path.resolve(__dirname, "..");
const CORE_DIR = path.join(ROOT, "core/edgedeck-core");

let passed = 0;
function test(name, fn) {
    fn();
    passed += 1;
}

test("Jalon 0/1 edgedeck-core source layout and build/bench scripts exist", () => {
    for (const rel of [
        "src/EdgeDeckCore.tenor",
        "src/RpcRouter.tenor",
        "src/WeatherModule.tenor",
        "src/ObsWsClient.tenor",
        "src/PluginSandbox.tenor",
        "src/ProfileModule.tenor",
        "src/TwitchModule.tenor",
        "src/TwitchChatModule.tenor",
        "src/PluginRegistryModule.tenor",
        "src/FileBrowserModule.tenor",
        "src/MacroModule.tenor",
        "src/MusicDspModule.tenor",
        "src/MusicLibraryModule.tenor",
        "src/StreamDeckModule.tenor",
        "src/SystemHalModule.tenor",
        "src/WebDeckModule.tenor",
        "plugins/hello_counter.tenor",
        "build.sh",
        "bench.sh",
        "README.md"
    ]) {
        assert.ok(fs.existsSync(path.join(CORE_DIR, rel)), "Missing: " + rel);
    }
});

test("Jalon 1 ProfileModule, TwitchModule, stdio-bridge & QML CoreDaemonClient are wired", () => {
    const rpcSrc = fs.readFileSync(path.join(CORE_DIR, "src/RpcRouter.tenor"), "utf8");
    for (const m of [
        '"profiles.list"', '"profiles.active"', '"profiles.switch"',
        '"profiles.dashboard.load"', '"profiles.dashboard.save"',
        '"twitch.validate"', '"twitch.streams"', '"twitch.search"'
    ]) {
        assert.ok(rpcSrc.includes(m), "Missing Jalon 1 RPC method: " + m);
    }
    const mainSrc = fs.readFileSync(path.join(CORE_DIR, "src/EdgeDeckCore.tenor"), "utf8");
    assert.ok(mainSrc.includes("--stdio-bridge"));
    assert.ok(mainSrc.includes("--config-dir"));

    const qmlClient = fs.readFileSync(path.join(ROOT, "core/CoreDaemonClient.qml"), "utf8");
    assert.ok(qmlClient.includes("--stdio-bridge"));
    assert.ok(qmlClient.includes("function rpcCall("));
    assert.ok(qmlClient.includes("function callPlugin("));

    const shellQml = fs.readFileSync(path.join(ROOT, "shell.qml"), "utf8");
    assert.ok(shellQml.includes("CoreDaemonClient"));
    assert.ok(shellQml.includes("property alias coreDaemon"));
    assert.ok(shellQml.includes("coreDaemon: coreDaemonClient"));

    for (const m of ['"fs.list"', '"fs.saveState"', '"macros.load"', '"macros.save"', '"macros.run"', '"macros.cancel"', '"twitch.favorites.load"', '"twitch.favorites.save"']) {
        assert.ok(rpcSrc.includes(m), "Missing unified Jalon 1 RPC method: " + m);
    }

    const weatherQml = fs.readFileSync(path.join(ROOT, "modules/weather/WeatherService.qml"), "utf8");
    assert.ok(weatherQml.includes("property var coreDaemon"));
    assert.ok(weatherQml.includes('"weather.fetch"'));

    const fbQml = fs.readFileSync(path.join(ROOT, "core/FileBrowserService.qml"), "utf8");
    assert.ok(fbQml.includes("property var coreDaemon"));
    assert.ok(fbQml.includes('"fs.list"'));

    const sdRt = fs.readFileSync(path.join(ROOT, "modules/streamdeck/runtime/StreamDeckRuntime.qml"), "utf8");
    assert.ok(sdRt.includes("coreDaemonReady"));
    assert.ok(sdRt.includes('"macros.run"'));

    // Jalons 2-5 verification
    for (const m of ['"music.dsp.bench"', '"music.dsp.analyze"', '"music.library.stats"', '"music.library.scan"', '"music.library.search"', '"core.webdeckInfo"', '"deck.command"', '"obs.config.load"', '"obs.config.save"', '"obs.action"', '"obs.setSceneItem"', '"obs.setSourceFilter"', '"obs.screenshot"', '"twitch.chat.status"', '"twitch.chat.connect"', '"twitch.chat.send"', '"plugins.discover"', '"sd.renderKeySvg"', '"sd.renderTouchstripSvg"', '"sd.config.load"', '"sd.config.save"', '"sd.sys.exec"', '"hal.info"', '"hal.metrics"', '"hal.monitor.sample"', '"hal.camera.list"', '"hal.camera.config.load"', '"hal.camera.config.save"', '"hal.camera.setControl"', '"hal.display.list"', '"hal.audio.list"', '"hal.audio.setVolume"', '"hal.audio.setMute"', '"hal.media.list"', '"hal.media.action"']) {
        assert.ok(rpcSrc.includes(m), "Missing Jalon 2-4 RPC method: " + m);
    }
    for (const ep of ['"/api/audio"', '"/api/audio/volume"', '"/api/audio/mute"', '"/api/media"', '"/api/media/action"']) {
        assert.ok(mainSrc.includes(ep), "Missing HAL REST endpoint: " + ep);
    }
    const pwShim = fs.readFileSync(path.join(ROOT, "desktop/qml/Quickshell/Services/Pipewire/Pipewire.qml"), "utf8");
    assert.ok(pwShim.includes("/api/audio") && pwShim.includes("/api/audio/volume"));
    const mprisShim = fs.readFileSync(path.join(ROOT, "desktop/qml/Quickshell/Services/Mpris/Mpris.qml"), "utf8");
    assert.ok(mprisShim.includes("/api/media") && mprisShim.includes("/api/media/action"));
    assert.ok(fs.existsSync(path.join(ROOT, "desktop/qml/Quickshell/DesktopEntries.qml")));
    const dspSrc = fs.readFileSync(path.join(CORE_DIR, "src/MusicDspModule.tenor"), "utf8");
    assert.ok(dspSrc.includes("vector<8, fp32>"));
    const webSrc = fs.readFileSync(path.join(CORE_DIR, "src/WebDeckModule.tenor"), "utf8");
    assert.ok(webSrc.includes("tab-audio") && webSrc.includes("tab-media") && webSrc.includes("hal.audio.setVolume") && webSrc.includes("hal.media.action"));
    assert.ok(mainSrc.includes('"/deck"'));
    assert.ok(mainSrc.includes('"/deck/manifest.json"'));
    assert.ok(fs.existsSync(path.join(ROOT, "desktop/CMakeLists.txt")));
    assert.ok(fs.existsSync(path.join(ROOT, "desktop/main.cpp")));
    assert.ok(fs.existsSync(path.join(ROOT, "desktop/DesktopHost.qml")));
});

test("EdgeDeckCore wires HTTP /health, WS /ws, Weather, OBS v5 and PluginSandbox", () => {
    const mainSrc = fs.readFileSync(path.join(CORE_DIR, "src/EdgeDeckCore.tenor"), "utf8");
    assert.ok(mainSrc.includes('"/health"'));
    assert.ok(mainSrc.includes('"/ws"'));
    assert.ok(mainSrc.includes("WebSocket.upgrade"));
    assert.ok(mainSrc.includes("new PluginSandbox"));
    assert.ok(mainSrc.includes("new WeatherModule"));
});

test("RpcRouter exposes core, weather, obs and plugin JSON-RPC methods", () => {
    const rpcSrc = fs.readFileSync(path.join(CORE_DIR, "src/RpcRouter.tenor"), "utf8");
    for (const m of [
        '"core.ping"', '"core.stats"',
        '"weather.search"', '"weather.fetch"',
        '"obs.connect"', '"obs.disconnect"', '"obs.status"', '"obs.request"', '"obs.switchScene"',
        '"plugin.list"', '"plugin.call"', '"plugin.reload"'
    ]) {
        assert.ok(rpcSrc.includes(m), "Missing RPC method: " + m);
    }
});

test("ObsWsClient implements OBS WebSocket v5 SHA-256 Base64 handshake & events", () => {
    const obsSrc = fs.readFileSync(path.join(CORE_DIR, "src/ObsWsClient.tenor"), "utf8");
    assert.ok(obsSrc.includes('MessageDigest.getInstance("SHA-256")'));
    assert.ok(obsSrc.includes("Base64.getEncoder()"));
    assert.ok(obsSrc.includes("CurrentProgramSceneChanged"));
    assert.ok(obsSrc.includes("GetSceneList"));
});

test("PluginSandbox enforces bytecode disk cache and execution budgets", () => {
    const plgSrc = fs.readFileSync(path.join(CORE_DIR, "src/PluginSandbox.tenor"), "utf8");
    assert.ok(plgSrc.includes("CompiledScript.loadSource"));
    assert.ok(plgSrc.includes("setTimeoutMs"));
    assert.ok(plgSrc.includes("setMemoryLimit"));
    assert.ok(plgSrc.includes("setOperationLimit"));
});

test("build.sh links tenor-web.folio and tenor-compiler.folio", () => {
    const buildSh = fs.readFileSync(path.join(CORE_DIR, "build.sh"), "utf8");
    assert.ok(buildSh.includes("tenor-web.folio"));
    assert.ok(buildSh.includes("tenor-compiler.folio"));
    assert.ok(buildSh.includes("--opt-level 3 --compress"));
});

console.log(`PASS test_edgedeck_core_poc (${passed} tests)`);
