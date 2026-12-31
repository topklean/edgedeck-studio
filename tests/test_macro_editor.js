"use strict";

const assert = require("assert");
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const ROOT = path.resolve(__dirname, "..");

function loadQmlJs(relPath) {
    const raw = fs.readFileSync(path.join(ROOT, relPath), "utf8");
    const cleaned = raw.replace(/^\s*\.pragma\s+library\s*\n/, "");
    const sandbox = { console };
    vm.createContext(sandbox);
    vm.runInContext(cleaned, sandbox, { filename: relPath });
    return sandbox;
}

let passed = 0;
function test(name, fn) {
    fn();
    passed += 1;
}

const MacroReg = loadQmlJs("core/MacroRegistry.js");
const SD = loadQmlJs("modules/streamdeck/StreamDeck.js");

test("normalizeMacro preserves optional metadata & step enabled/note", () => {
    const store = MacroReg.normalizeStore({
        schemaVersion: 1,
        macros: [{
            id: "m1",
            name: "Intro Live",
            mode: "sequence",
            color: "#6366f1",
            category: "obs",
            description: "Lancement stream",
            steps: [
                { actionType: "obs_scene", params: { sceneName: "Intro" }, delayMs: 500, enabled: true, note: "Scène départ" },
                { actionType: "macro_delay", params: { ms: 2000 }, enabled: false },
                { actionType: "audio_mute", params: { nodeKey: "mic" }, delayMs: 0 }
            ]
        }]
    });
    assert.strictEqual(store.macros.length, 1);
    const m = store.macros[0];
    assert.strictEqual(m.color, "#6366f1");
    assert.strictEqual(m.category, "obs");
    assert.strictEqual(m.description, "Lancement stream");
    assert.strictEqual(m.steps.length, 3);
    assert.strictEqual(m.steps[0].enabled, true);
    assert.strictEqual(m.steps[0].note, "Scène départ");
    assert.strictEqual(m.steps[1].enabled, false);
    assert.strictEqual(m.steps[2].enabled, true);
    assert.strictEqual(MacroReg.activeStepsCount(m.steps), 2);
    // Disabled delay step must not be counted in totalDelayMs
    assert.strictEqual(MacroReg.totalDelayMs(m.steps), 500);
});

test("duplicateMacro clones steps and assigns unique id", () => {
    let st = MacroReg.defaultStore();
    const c1 = MacroReg.createMacro(st, "Pause café", "switch");
    st = MacroReg.upsertMacro(c1.store, Object.assign({}, c1.macro, {
        color: "#f59e0b",
        steps: [{ actionType: "macro_delay", params: { ms: 1000 } }],
        stepsB: [{ actionType: "obs_scene", params: { sceneName: "Live" } }]
    }));
    const dup = MacroReg.duplicateMacro(st, c1.macro.id, "(copie)");
    assert.ok(dup.macro);
    assert.notStrictEqual(dup.macro.id, c1.macro.id);
    assert.strictEqual(dup.macro.mode, "switch");
    assert.strictEqual(dup.macro.color, "#f59e0b");
    assert.strictEqual(dup.macro.steps.length, 1);
    assert.strictEqual(dup.macro.stepsB.length, 1);
    assert.strictEqual(dup.store.macros.length, 2);
});

test("convertObsMacroSteps converts all legacy obs_macro step types", () => {
    const converted = MacroReg.convertObsMacroSteps([
        { type: "scene", scene: "Intro" },
        { type: "source_show", scene: "Intro", source: "Webcam" },
        { type: "delay", ms: 1500 },
        { type: "source_hide", scene: "Intro", source: "Banner" },
        { type: "source_toggle", scene: "Intro", source: "Overlay" },
        { type: "source_pulse", scene: "Intro", source: "Alert", ms: 3000 }
    ]);
    assert.strictEqual(converted.length, 6);
    assert.strictEqual(converted[0].actionType, "obs_scene");
    assert.strictEqual(converted[0].params.sceneName, "Intro");
    assert.strictEqual(converted[1].actionType, "obs_actions.source_show");
    assert.strictEqual(converted[1].params.sourceName, "Webcam");
    assert.strictEqual(converted[2].actionType, "macro_delay");
    assert.strictEqual(converted[2].params.ms, 1500);
    assert.strictEqual(converted[3].actionType, "obs_actions.source_hide");
    assert.strictEqual(converted[4].actionType, "obs_source_toggle");
    assert.strictEqual(converted[5].actionType, "obs_source_pulse");
    assert.strictEqual(converted[5].params.ms, 3000);
});

test("stepCandidates attaches categories to all actions", () => {
    const cands = MacroReg.stepCandidates(SD.allActions([]), null);
    assert.ok(cands.length > 10);
    const delay = cands.find(c => c.id === "macro_delay");
    assert.ok(delay && delay.category === "timing");
    const obsScene = cands.find(c => c.id === "obs_scene");
    assert.ok(obsScene && obsScene.category === "obs");
    const sysOpen = cands.find(c => c.id === "sys_open");
    assert.ok(sysOpen && sysOpen.category === "system");
});

test("Tenor MacroWorker exposes required commands and live events", () => {
    const src = fs.readFileSync(path.join(ROOT, "core/tenor-macro/MacroWorker.tenor"), "utf8");
    for (const token of ['"ping"', '"load"', '"save"', '"run"', '"cancel"', '"macro_started"', '"macro_step"', '"macro_wait"', '"macro_done"']) {
        assert.ok(src.includes(token), "Missing token in MacroWorker.tenor: " + token);
    }
    const buildSh = fs.readFileSync(path.join(ROOT, "core/build-tenor.sh"), "utf8");
    assert.ok(buildSh.includes("core/tenor-macro"));
    assert.ok(buildSh.includes("core/bin/macro_worker"));
});

test("StreamDeckRuntime integrates Tenor macro worker and live test API", () => {
    const rt = fs.readFileSync(path.join(ROOT, "modules/streamdeck/runtime/StreamDeckRuntime.qml"), "utf8");
    for (const sym of ["macroWorker", "macroEngine", "duplicateMacro", "convertObsMacroToShared", "testMacro", "stopRunningMacro", "macroUsageSummary", "_handleMacroWorkerLine"]) {
        assert.ok(rt.includes(sym), "Missing symbol in StreamDeckRuntime.qml: " + sym);
    }
});

test("Studio Macros tab, contextual links and OBS conversion are wired", () => {
    const header = fs.readFileSync(path.join(ROOT, "studio/StudioHeader.qml"), "utf8");
    assert.ok(header.includes('tabId: "macros"'));
    const tabsJs = fs.readFileSync(path.join(ROOT, "studio/StudioTabs.js"), "utf8");
    assert.ok(tabsJs.includes('"macros"'));
    const win = fs.readFileSync(path.join(ROOT, "studio/StudioWindow.qml"), "utf8");
    assert.ok(win.includes("function openMacroEditor("));
    assert.ok(win.includes("StudioMacrosTab"));
    const inlineEd = fs.readFileSync(path.join(ROOT, "studio/StudioMacroEditor.qml"), "utf8");
    assert.ok(inlineEd.includes("openFullEditorRequested"));
    const obsProp = fs.readFileSync(path.join(ROOT, "studio/StudioObsMacroProperties.qml"), "utf8");
    assert.ok(obsProp.includes("obsMacroConvertToSharedBtn"));
    assert.ok(obsProp.includes("convertObsMacroToShared"));
    const tab = fs.readFileSync(path.join(ROOT, "studio/StudioMacrosTab.qml"), "utf8");
    assert.ok(tab.includes("macroLibraryPane"));
    assert.ok(tab.includes("StudioMacroNodeCanvas"));
    assert.ok(tab.includes("macroRightPane"));
    assert.ok(tab.includes("browseFileForStepParam"));
    const canvas = fs.readFileSync(path.join(ROOT, "studio/StudioMacroNodeCanvas.qml"), "utf8");
    assert.ok(canvas.includes("macroNodeCanvas"));
    assert.ok(canvas.includes("cablesViewportCanvas"));
    assert.ok(canvas.includes("drawBezierCable"));
    assert.ok(canvas.includes("disconnectEdgeRequested"));
    assert.ok(canvas.includes("connectSelectedNodesRequested"));
    assert.ok(canvas.includes("moveNodesRequested"));
    assert.ok(canvas.includes("boxSelecting"));
});

test("normalizeStep preserves node canvas ui coordinates", () => {
    const step = MacroReg.normalizeStep({
        actionType: "obs_scene",
        params: { sceneName: "Live" },
        ui: { x: 320.4, y: 144.8 }
    });
    assert.ok(step.ui);
    assert.strictEqual(step.ui.x, 320);
    assert.strictEqual(step.ui.y, 145);
});

test("graph model compiles connected path, preserves unlinked nodes and prevents cycles", () => {
    const g0 = MacroReg.graphFromSteps([
        { actionType: "obs_scene", params: { sceneName: "A" } },
        { actionType: "macro_delay", params: { ms: 1000 } },
        { actionType: "audio_mute", params: { nodeKey: "mic" } }
    ]);
    assert.strictEqual(g0.nodes.length, 3);
    assert.strictEqual(g0.edges.length, 3);
    assert.strictEqual(MacroReg.compileGraphToSteps(g0).length, 3);

    // Cut link n1 -> n2: n2 and n3 remain on canvas, only n1 executes
    const cutEdge = g0.edges.find(e => e.from === "n1" && e.to === "n2");
    assert.ok(cutEdge);
    const g1 = MacroReg.disconnectEdge(g0, cutEdge.id);
    assert.strictEqual(g1.nodes.length, 3);
    assert.strictEqual(MacroReg.compileGraphToSteps(g1).length, 1);

    // Reconnect n1 -> n3 directly (skipping n2)
    const g2 = MacroReg.connectEdge(g1, "n1", "n3");
    const compiled2 = MacroReg.compileGraphToSteps(g2);
    assert.strictEqual(compiled2.length, 2);
    assert.strictEqual(compiled2[0].nid, "n1");
    assert.strictEqual(compiled2[1].nid, "n3");

    // Cycle check: n3 -> n1 must be refused
    assert.strictEqual(MacroReg.wouldCreateCycle(g2.edges, "n3", "n1"), true);
    const gCycle = MacroReg.connectEdge(g2, "n3", "n1");
    assert.strictEqual(gCycle.edges.length, g2.edges.length);

    // Duplicate selection preserves internal links
    const dup = MacroReg.duplicateNodesInGraph(g2, ["n1", "n3"], 48, 48);
    assert.strictEqual(dup.createdIds.length, 2);
    assert.strictEqual(dup.graph.nodes.length, 5);
    assert.ok(dup.graph.edges.some(e => e.from === dup.createdIds[0] && e.to === dup.createdIds[1]));

    // Remove nodes removes attached edges
    const gRemoved = MacroReg.removeNodesFromGraph(g2, ["n3"]);
    assert.strictEqual(gRemoved.nodes.length, 2);
    assert.strictEqual(gRemoved.edges.some(e => e.to === "n3" || e.from === "n3"), false);
});

test("Lot B: clipboard copy/paste preserves internal edges & frames CRUD works", () => {
    const g0 = MacroReg.graphFromSteps([
        { actionType: "obs_scene", params: { sceneName: "Intro" }, ui: { x: 200, y: 80 } },
        { actionType: "macro_delay", params: { ms: 1000 }, ui: { x: 500, y: 80 } }
    ]);
    const clip = MacroReg.extractClipboardFromGraph(g0, ["n1", "n2"]);
    assert.ok(clip && clip.nodes.length === 2 && clip.edges.length === 1);

    const pasted = MacroReg.pasteClipboardIntoGraph(g0, clip, 640, 240);
    assert.strictEqual(pasted.createdIds.length, 2);
    assert.strictEqual(pasted.graph.nodes.length, 4);
    assert.ok(pasted.graph.edges.some(e => e.from === pasted.createdIds[0] && e.to === pasted.createdIds[1]));

    const framed = MacroReg.createFrameAroundNodes(pasted.graph, ["n1", "n2"], "Intro", "#10b981", 100, 100);
    assert.ok(framed.frame && framed.graph.frames.length === 1);
    assert.strictEqual(framed.frame.title, "Intro");
    const updated = MacroReg.updateFrameInGraph(framed.graph, framed.frame.id, { title: "Début Live", width: 640 });
    assert.strictEqual(updated.frames[0].title, "Début Live");
    assert.strictEqual(updated.frames[0].width, 640);
    const removed = MacroReg.removeFrameFromGraph(updated, framed.frame.id);
    assert.strictEqual(removed.frames.length, 0);
    assert.strictEqual(removed.nodes.length, 4);

    const canvas = fs.readFileSync(path.join(ROOT, "studio/StudioMacroNodeCanvas.qml"), "utf8");
    assert.ok(canvas.includes("macroNodeMinimap"));
    assert.ok(canvas.includes("macroNodeContextMenu"));
    assert.ok(canvas.includes("framesLayer"));
    assert.ok(canvas.includes("copyNodesRequested"));
    assert.ok(canvas.includes("pasteNodesRequested"));
});

console.log(`PASS test_macro_editor (${passed} tests)`);
