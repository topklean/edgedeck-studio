import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../modules/streamdeck/StreamDeck.js" as SD
import "../widgets/StreamDeckPad.js" as StreamDeckPad
import "StudioPalette.js" as StudioPalette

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
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    readonly property bool editable: !!win.selected && win.selected.kind === "streamdeck_pad" && win.store.ready
    readonly property var sdRuntime: win && win.service ? win.service.streamDeckRuntime : null
    readonly property var prefs: {
        if (win && win.store) win.store.revision
        return JSON.parse(editable ? StreamDeckPad.effective(win.store, win.selected.wid) : StreamDeckPad.preferences("{}"))
    }

    readonly property var deviceOptions: {
        const opts = [{
            serial: "",
            label: panel.tr("studio.streamDeckPad.autoDevice", null, "Automatique (premier virtuel)")
        }]
        if (!sdRuntime) return opts
        sdRuntime.configRevision
        const cfg = sdRuntime.config
        if (!cfg || !cfg.devices) return opts
        const serials = Object.keys(cfg.devices)
        for (let i = 0; i < serials.length; ++i) {
            const ser = serials[i]
            const d = cfg.devices[ser]
            if (!d || d.enabled === false) continue
            const m = SD.deviceModelInfo(d)
            const tag = d.virtual === true
                ? panel.tr("studio.streamDeckPad.virtualTag", null, "Virtuel")
                : panel.tr("studio.streamDeckPad.physicalTag", null, "Physique")
            opts.push({
                serial: ser,
                label: (d.name || m.name) + " · " + m.cols + "×" + m.rows + " (" + tag + ")"
            })
        }
        return opts
    }

    readonly property string resolvedTargetSerial: {
        if (!sdRuntime) return ""
        sdRuntime.configRevision
        const cfg = sdRuntime.config
        if (!cfg || !cfg.devices) return ""
        const wanted = String(prefs.deviceSerial || "")
        if (wanted && cfg.devices[wanted]) return wanted
        const serials = Object.keys(cfg.devices)
        for (let i = 0; i < serials.length; ++i) {
            const d = cfg.devices[serials[i]]
            if (d && d.enabled !== false && d.virtual === true) return serials[i]
        }
        for (let i = 0; i < serials.length; ++i) {
            const d = cfg.devices[serials[i]]
            if (d && d.enabled !== false) return serials[i]
        }
        return serials.length > 0 ? serials[0] : ""
    }

    readonly property bool targetHasDials: {
        if (!sdRuntime || !resolvedTargetSerial) return false
        sdRuntime.configRevision
        const cfg = sdRuntime.config
        const dev = cfg && cfg.devices ? cfg.devices[resolvedTargetSerial] : null
        return !!(dev && SD.deviceModelInfo(dev).dials > 0)
    }

    function setPref(key, value) {
        if (!editable || prefs[key] === value) return
        win.store.setPluginSetting(win.selected.wid, StreamDeckPad.contract, key, value)
    }

    StudioFold {
        Layout.fillWidth: true
        title: panel.tr("studio.streamDeckPad.foldTitle", null, "Stream Deck virtuel")
        expanded: true

        StudioFieldLabel {
            theme: panel.editorColors
            text: panel.tr("studio.streamDeckPad.deviceLabel", null, "Appareil Stream Deck")
        }

        StudioComboBox {
            objectName: "streamDeckPadDeviceCombo"
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            model: panel.deviceOptions.map(o => o.label)
            currentIndex: Math.max(0, panel.deviceOptions.findIndex(o => o.serial === String(panel.prefs.deviceSerial || "")))
            onActivated: idx => {
                if (idx >= 0 && idx < panel.deviceOptions.length)
                    panel.setPref("deviceSerial", panel.deviceOptions[idx].serial)
            }
        }

        StudioSwitch {
            text: panel.tr("studio.streamDeckPad.showHeader", null, "Afficher l’en-tête et les pages")
            checked: panel.prefs.showHeader !== false
            onToggled: panel.setPref("showHeader", checked)
        }

        StudioSwitch {
            text: panel.tr("studio.streamDeckPad.frameless", null, "Sans cadre (bord à bord)")
            checked: panel.prefs.frameless === true
            onToggled: panel.setPref("frameless", checked)
        }

        StudioSwitch {
            visible: panel.targetHasDials
            text: panel.tr("studio.streamDeckPad.showDials", null, "Afficher la bande tactile et molettes (SD+)")
            checked: panel.prefs.showDials !== false
            onToggled: panel.setPref("showDials", checked)
        }

        StudioButton {
            objectName: "streamDeckPadConfigureKeysButton"
            Layout.fillWidth: true
            highlighted: true
            text: panel.tr("studio.streamDeckPad.configureKeys", null, "Configurer les touches ↗")
            enabled: panel.editable && panel.resolvedTargetSerial.length > 0
            onClicked: {
                if (panel.resolvedTargetSerial && panel.win && typeof panel.win.openStreamDeckEditorFromDeck === "function")
                    panel.win.openStreamDeckEditorFromDeck(panel.resolvedTargetSerial)
            }
        }

        StudioButton {
            objectName: "streamDeckPadFillPageButton"
            Layout.fillWidth: true
            text: panel.tr("studio.streamDeckPad.fillPage", null, "Remplir toute la page (plein écran)")
            enabled: panel.editable
            onClicked: {
                if (!panel.editable || !panel.win || !panel.win.store || !panel.win.selected) return
                const cols = panel.win.store.canvasCols > 0 ? panel.win.store.canvasCols : 64
                const rows = panel.win.store.canvasRows > 0 ? panel.win.store.canvasRows : 18
                panel.win.store.setGeometry(panel.win.selected.wid, 0, 0, cols, rows, true)
                panel.setPref("frameless", true)
            }
        }
    }
}
