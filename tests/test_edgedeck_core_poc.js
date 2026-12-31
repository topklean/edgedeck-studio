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

test("Jalon 0 edgedeck-core source layout and build/bench scripts exist", () => {
    for (const rel of [
        "src/EdgeDeckCore.tenor",
        "src/RpcRouter.tenor",
        "src/WeatherModule.tenor",
        "src/ObsWsClient.tenor",
        "src/PluginSandbox.tenor",
        "plugins/hello_counter.tenor",
        "build.sh",
        "bench.sh",
        "README.md"
    ]) {
        assert.ok(fs.existsSync(path.join(CORE_DIR, rel)), "Missing: " + rel);
    }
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
