import QtQuick
import QtTest
import "../../widgets" as Widgets

Item {
    id: harness
    width: 520
    height: 280

    property var fakeTheme: ({
        bg: "#090e18", panel: "#121c2c", surface: "#192437",
        border: "#40516a", text: "#e2edf9", muted: "#9baec8",
        accent: "#63e6e2", secondary: "#b7a0ff", black: "#070a10"
    })

    property var fakeCamService: QtObject {
        property int configRevision: 0
        property int liveRevision: 0
        property string previewCameraId: ""
        property string previewOwnerId: ""
        property string previewMode: "none"
        property int previewRemainingSec: 0
        property string obsPreviewImageData: ""
        property int obsPreviewRevision: 0
        function cameraById(cid) {
            return {
                id: "cam1", label: "Insta360 Link", modelName: "Insta360 Link",
                devicePath: "/dev/video2", online: true, status: "free",
                obsSource: "", autoReleaseSec: 60,
                presets: [{ id: "p1", name: "Face", pan: 0, tilt: 0, zoom: 100, tracking: false }],
                controls: {
                    pan: { min: -522000, max: 522000, step: 3600, default: 0, value: 0 },
                    tilt: { min: -324000, max: 360000, step: 3600, default: 0, value: 0 },
                    zoom: { min: 100, max: 400, step: 1, default: 100, value: 100 },
                    focus_auto: { min: 0, max: 1, step: 1, default: 1, value: 1 },
                    focus: { min: 0, max: 100, step: 1, default: 50, value: 50 },
                    wb_auto: { min: 0, max: 1, step: 1, default: 1, value: 1 },
                    wb_temp: { min: 2000, max: 10000, step: 100, default: 4500, value: 4500 },
                    brightness: { min: 0, max: 100, step: 1, default: 50, value: 50 },
                    contrast: { min: 0, max: 100, step: 1, default: 50, value: 50 },
                    saturation: { min: 0, max: 100, step: 1, default: 50, value: 50 }
                },
                capabilities: { pan: true, tilt: true, zoom: true, xuAvailable: true },
                state: { pan: 0, tilt: 0, zoom: 100, focus_auto: true, focus: 50, wb_auto: true, wb_temp: 4500, brightness: 50, contrast: 50, saturation: 50, tracking: false, framing: "half_body", mode: "normal", privacy: false, busy: false }
            }
        }
    }

    Widgets.CameraControlWidget {
        id: widget
        anchors.fill: parent
        theme: harness.fakeTheme
        service: ({ cameraService: harness.fakeCamService, obs: ({ obs_connected: false }) })
        store: null
        widgetId: "w_cam_1"
        title: "Caméra Test"
        preview: false
        activePage: true
    }

    TestCase {
        name: "CameraControlWidget"
        when: windowShown
        function test_loads_and_toggles_image_panel() {
            verify(widget.isOnline)
            verify(widget.hasImageControls)
            compare(widget._showImageControls, false)
            widget._showImageControls = true
            wait(20)
            compare(widget._showImageControls, true)
        }
    }
}
