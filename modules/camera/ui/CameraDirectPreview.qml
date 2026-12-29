import QtQuick
import QtMultimedia

// Lazy-loaded direct V4L2 camera preview component.
// Only instantiated when the user explicitly clicks "Preview" on the Deck
// and immediately destroyed on "Release", page change, Overview, or timeout.
Item {
    id: directRoot
    clip: true
    property string devicePath: ""
    property string productName: ""
    signal streamError(string message)

    function _findMatchingDevice() {
        const devs = MediaDevices.videoInputs
        if (!devs || devs.length === 0) return MediaDevices.defaultVideoInput
        const wantPath = String(devicePath || "").trim()
        const wantName = String(productName || "").trim().toLowerCase()
        if (wantPath) {
            for (let i = 0; i < devs.length; ++i) {
                if (String(devs[i].id || "") === wantPath) return devs[i]
            }
        }
        if (wantName) {
            for (let j = 0; j < devs.length; ++j) {
                if (String(devs[j].description || "").toLowerCase().indexOf(wantName) >= 0) return devs[j]
            }
        }
        for (let k = 0; k < devs.length; ++k) {
            if (String(devs[k].description || "").toLowerCase().indexOf("insta360") >= 0) return devs[k]
        }
        return MediaDevices.defaultVideoInput
    }

    CaptureSession {
        id: session
        camera: Camera {
            id: cam
            cameraDevice: directRoot._findMatchingDevice()
            active: true
            onErrorOccurred: (error, errorString) => {
                if (error !== Camera.NoError) directRoot.streamError(errorString || "camera_error")
            }
        }
        videoOutput: videoOut
    }

    VideoOutput {
        id: videoOut
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectFit
    }

    Component.onDestruction: {
        cam.active = false
    }
}
