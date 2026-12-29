import QtQuick
import QtTest
import "../../widgets" as Widgets

Item {
    id: harness
    width: 360
    height: 300

    property var fakeTheme: ({
        bg: "#090e18", panel: "#121c2c", surface: "#192437",
        border: "#40516a", text: "#e2edf9", muted: "#9baec8",
        accent: "#63e6e2", secondary: "#b7a0ff", black: "#070a10"
    })

    property var lastCalls: []

    property var fakeCamService: QtObject {
        property int configRevision: 0
        property int liveRevision: 0
        function cameraById(cid) {
            return {
                id: "cam1", label: "Insta360 Link", online: true, status: "free",
                controls: {
                    focus_auto: { min: 0, max: 1, step: 1, default: 1, value: 1 },
                    focus: { min: 0, max: 100, step: 1, default: 50, value: 50 },
                    wb_auto: { min: 0, max: 1, step: 1, default: 1, value: 1 },
                    wb_temp: { min: 2000, max: 10000, step: 100, default: 4500, value: 4500 },
                    exposure_auto: { min: 1, max: 3, step: 1, default: 3, value: 3 },
                    exposure: { min: 3, max: 2047, step: 1, default: 166, value: 166 },
                    brightness: { min: 0, max: 100, step: 1, default: 50, value: 50 },
                    contrast: { min: 0, max: 100, step: 1, default: 50, value: 50 },
                    saturation: { min: 0, max: 100, step: 1, default: 50, value: 50 },
                    power_line_frequency: { min: 0, max: 2, step: 1, default: 1, value: 1 }
                },
                state: {
                    focus_auto: true, focus: 50, wb_auto: true, wb_temp: 4500,
                    exposure_auto: true, exposure: 166, brightness: 50, contrast: 50,
                    saturation: 50, power_line_frequency: 1
                }
            }
        }
        function setControl(cid, ctrl, val) {
            harness.lastCalls.push([cid, ctrl, val])
            return true
        }
        function resetImageControls(cid) {
            harness.lastCalls.push([cid, "reset", true])
            return true
        }
    }

    Widgets.CameraImageWidget {
        id: widget
        anchors.fill: parent
        theme: harness.fakeTheme
        service: ({ cameraService: harness.fakeCamService })
        store: null
        widgetId: "w_cam_img_1"
        title: ""
        preview: false
    }

    TestCase {
        name: "CameraImageWidget"
        when: windowShown
        function test_loads_and_resets_controls() {
            verify(widget.isOnline)
            const resetBtn = findChild(widget, "cameraImageResetBtn")
            verify(resetBtn !== null)
            mouseClick(resetBtn)
            compare(harness.lastCalls.length, 1)
            compare(harness.lastCalls[0][1], "reset")
        }
    }
}
