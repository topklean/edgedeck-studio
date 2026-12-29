const assert = require("assert")
const fs = require("fs")
const path = require("path")
const vm = require("vm")

function loadQmlJs(relPath) {
    const src = fs.readFileSync(path.join(__dirname, "..", relPath), "utf8").replace(/^\.pragma\s+library\s*/m, "")
    const ctx = {}
    vm.runInNewContext(src, ctx, { filename: relPath })
    return ctx
}

const Cam = loadQmlJs("modules/camera/Camera.js")

let passed = 0
function test(name, fn) {
    fn()
    passed += 1
}

test("clampAutoRelease enforces bounds", () => {
    assert.strictEqual(Cam.clampAutoRelease(60), 60)
    assert.strictEqual(Cam.clampAutoRelease(2), 10)
    assert.strictEqual(Cam.clampAutoRelease(9999), 600)
    assert.strictEqual(Cam.clampAutoRelease("invalid"), 60)
})

test("mergeDevicesAndConfig merges physical and offline cameras", () => {
    const phys = [{
        id: "cam1",
        model: "link2",
        modelName: "Insta360 Link 2",
        devicePath: "/dev/video2",
        state: { pan: 3600, tilt: 0, zoom: 120, tracking: true, busy: false }
    }]
    const cfg = {
        version: 1,
        cameras: {
            cam1: { label: "Ma Link 2", obsSource: "Cam OBS", autoReleaseSec: 45, presets: [{ id: "p1", name: "Face", pan: 0, tilt: 0, zoom: 100 }] },
            cam_old: { label: "Ancienne Cam", model: "link", presets: [] }
        }
    }
    const merged = Cam.mergeDevicesAndConfig(phys, cfg, "")
    assert.strictEqual(merged.length, 2)
    assert.strictEqual(merged[0].label, "Ma Link 2")
    assert.strictEqual(merged[0].status, "free")
    assert.strictEqual(merged[0].obsSource, "Cam OBS")
    assert.strictEqual(merged[0].presets.length, 1)
    assert.strictEqual(merged[1].id, "cam_old")
    assert.strictEqual(merged[1].status, "offline")

    const withPreview = Cam.mergeDevicesAndConfig(phys, cfg, "cam1")
    assert.strictEqual(withPreview[0].status, "preview")
})

test("formatAxisPercent formats signed and unsigned ranges", () => {
    assert.strictEqual(Cam.formatAxisPercent({ min: -500, max: 500 }, 250), "+50%")
    assert.strictEqual(Cam.formatAxisPercent({ min: -500, max: 500 }, -250), "-50%")
    assert.strictEqual(Cam.formatAxisPercent({ min: 100, max: 400 }, 250), "50%")
})

test("uniquePresetId generates non-colliding IDs", () => {
    assert.strictEqual(Cam.uniquePresetId([]), "preset_1")
    assert.strictEqual(Cam.uniquePresetId([{ id: "preset_1" }, { id: "preset_2" }]), "preset_3")
})

test("directionSpec resolves PTZ directions", () => {
    assert.strictEqual(Cam.directionSpec("left").axis, "pan")
    assert.strictEqual(Cam.directionSpec("left").delta, -1)
    assert.strictEqual(Cam.directionSpec("center").axis, "center")
    assert.strictEqual(Cam.directionSpec("unknown"), null)
})

console.log(`test_camera.js: ${passed}/${passed} PASS`)
