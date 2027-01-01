import QtQuick
import QtQuick.Layouts
import "../widgets/CameraImage.js" as CamImg
import "StudioPalette.js" as StudioPalette

// Studio inspector for native Deck widget `camera_image`.
ColumnLayout {
    id: panel
    Layout.fillWidth: true
    spacing: 8

    required property var win
    readonly property var editorColors: StudioPalette.forItem(panel)
    readonly property var i18n: (win && win.i18n) ? win.i18n : ((win && win.service && win.service.i18n) ? win.service.i18n : null)
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    function tr(key, params, fallbackText) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params || null, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    readonly property bool editable: !!win && !!win.selected && win.selected.kind === "camera_image" && win.store && win.store.ready
    readonly property var camService: win && win.service ? win.service.cameraService : null
    readonly property var cameras: camService ? (camService.configRevision, camService.liveRevision, (typeof camService.activeCameras === "function" ? camService.activeCameras() : camService.allCameras())) : []
    readonly property var prefs: {
        if (win && win.store) win.store.revision
        return JSON.parse(editable ? CamImg.effective(win.store, win.selected.wid) : JSON.stringify(CamImg.defaults()))
    }

    function setPref(key, value) {
        if (!editable || prefs[key] === value) return
        win.store.setPluginSetting(win.selected.wid, CamImg.contract, key, value)
    }

    StudioFold {
        Layout.fillWidth: true
        expanded: true
        enabled: panel.editable
        title: panel.tr("studio.cameraImage.fold", null, "Image & Focus caméra")

        StudioFieldLabel {
            theme: panel.editorColors
            text: panel.tr("streamdeck.pluginParam.cameraId", null, "Caméra (auto si vide)")
        }

        StudioComboBox {
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            readonly property var opts: [{ id: "", label: panel.tr("camera.param.autoCamera", null, "Caméra active (auto)") }]
                .concat(panel.cameras.map(c => ({ id: c.id, label: c.label || c.modelName || c.id })))
            model: opts.map(o => o.label)
            currentIndex: {
                const idx = opts.findIndex(o => o.id === String(panel.prefs.cameraId || ""))
                return idx >= 0 ? idx : 0
            }
            onActivated: idx => {
                if (idx >= 0 && idx < opts.length) panel.setPref("cameraId", opts[idx].id)
            }
        }

        StudioSwitch {
            Layout.fillWidth: true
            text: panel.tr("studio.cameraImage.showTitle", null, "Afficher le titre du widget")
            checked: panel.prefs.showTitle !== false
            onToggled: panel.setPref("showTitle", checked)
        }
    }
}
