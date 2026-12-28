import QtQuick
import QtQuick.Layouts
import "../../../core/Audio.js" as AudioLogic
import "Waveform.js" as Waveform

import "../../../studio"

StudioFold {
    id: panel
    required property var store
    property var selected: null
    property var audioNodes: []
    property var i18n: null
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
    title: panel.tr("studio.waveform.fold", null, "Waveform audio")
    readonly property bool editable: !!selected && selected.kind==="audio_waveform" && store.ready
    readonly property var prefs: {
        store.revision
        return JSON.parse(editable ? Waveform.effective(store,selected.wid,selected.waveformPrefs) : Waveform.preferences("{}"))
    }
    readonly property var sources: {
        void panel.activeLocale
        return editable ? Waveform.sourceRows(audioNodes || [],AudioLogic.key,prefs.source,panel.i18n) : []
    }
    enabled: editable
    function setPreference(key,value) {
        if (!editable || prefs[key]===value) return
        const wid=selected.wid
        store.setPluginSetting(wid,Waveform.contract,key,value)
    }
    StudioFieldLabel { theme:panel.editorColors; text:panel.tr("studio.waveform.shape", null, "Forme") }
    GridLayout {
        Layout.fillWidth:true; columns:2
        Repeater {
            model: Waveform.modes
            StudioButton {
                required property var modelData
                Layout.fillWidth:true; Layout.minimumWidth:0
                text:modelData.label; highlighted:panel.prefs.mode===modelData.id
                Accessible.name:text+(highlighted?panel.tr("studio.waveform.selectedSuffix", null, " — sélectionné"):"")
                onClicked:panel.setPreference("mode",modelData.id)
            }
        }
    }
    StudioFieldLabel { theme:panel.editorColors; text:panel.tr("studio.waveform.sensitivity", { gain: panel.prefs.gain }, "Sensibilité : "+panel.prefs.gain+" %") }
    RowLayout {
        Layout.fillWidth:true
        StudioButton { Layout.fillWidth:true; text:"−"; enabled:panel.editable && panel.prefs.gain>25; onClicked:panel.setPreference("gain",panel.prefs.gain-25) }
        StudioButton { Layout.fillWidth:true; text:"100 %"; onClicked:panel.setPreference("gain",100) }
        StudioButton { Layout.fillWidth:true; text:"+"; enabled:panel.editable && panel.prefs.gain<300; onClicked:panel.setPreference("gain",panel.prefs.gain+25) }
    }
    StudioFold {
        title:panel.tr("studio.waveform.animationFold", null, "Animation stationnaire")
        StudioFieldLabel { theme:panel.editorColors; text:panel.tr("studio.waveform.reactivity", null, "Réactivité") }
        RowLayout {
            Layout.fillWidth:true
            Repeater {
                model:[{key:"fast",label:panel.tr("studio.waveform.fast", null, "Rapide")},{key:"balanced",label:panel.tr("studio.waveform.balanced", null, "Normal")},{key:"soft",label:panel.tr("studio.waveform.soft", null, "Doux")}]
                StudioButton {
                    required property var modelData
                    Layout.fillWidth:true; Layout.minimumWidth:0
                    text:modelData.label; highlighted:panel.prefs.response===modelData.key
                    Accessible.name:text+(highlighted?panel.tr("studio.waveform.selectedSuffix", null, " — sélectionné"):"")
                    onClicked:panel.setPreference("response",modelData.key)
                }
            }
        }
        StudioFieldLabel { theme:panel.editorColors; text:panel.tr("studio.waveform.density", null, "Densité des points (barres : moitié)") }
        RowLayout {
            Layout.fillWidth:true
            Repeater {
                model:[32,64]
                StudioButton {
                    required property int modelData
                    Layout.fillWidth:true
                    text:String(modelData); highlighted:panel.prefs.density===modelData
                    Accessible.name:text+(highlighted?panel.tr("studio.waveform.selectedSuffix", null, " — sélectionné"):"")
                    onClicked:panel.setPreference("density",modelData)
                }
            }
        }
        StudioButton {
            Layout.fillWidth:true; enabled:panel.editable && panel.prefs.mode==="retro"
            text:panel.tr("studio.waveform.peakHold", { value: panel.prefs.hold ? panel.tr("studio.waveform.yes", null, "Oui") : panel.tr("studio.waveform.no", null, "Non") }, "Maintien des crêtes : "+(panel.prefs.hold?"Oui":"Non"))
            highlighted:panel.prefs.hold
            onClicked:panel.setPreference("hold",!panel.prefs.hold)
        }
        StudioButton {
            Layout.fillWidth:true; enabled:panel.editable && ["trace","neon"].includes(panel.prefs.mode)
            text:panel.tr("studio.waveform.glow", { value: panel.prefs.glow ? panel.tr("studio.waveform.yes", null, "Oui") : panel.tr("studio.waveform.no", null, "Non") }, "Halo lumineux : "+(panel.prefs.glow?"Oui":"Non"))
            highlighted:panel.prefs.glow
            onClicked:panel.setPreference("glow",!panel.prefs.glow)
        }
        StudioButton {
            Layout.fillWidth:true; enabled:panel.editable && ["mirror","ribbon","dots"].includes(panel.prefs.mode)
            text:panel.tr("studio.waveform.symmetric", { value: panel.prefs.symmetric ? panel.tr("studio.waveform.yes", null, "Oui") : panel.tr("studio.waveform.no", null, "Non") }, "Symétrie : "+(panel.prefs.symmetric?"Oui":"Non"))
            highlighted:panel.prefs.symmetric
            onClicked:panel.setPreference("symmetric",!panel.prefs.symmetric)
        }
        StudioSmallText { theme:panel.editorColors; text:panel.tr("studio.waveform.animationNote", null, "Positions fixes : seule l’amplitude locale évolue. Les crêtes stéréo pilotent des profils graphiques, pas des bandes de fréquence.") }
    }
    StudioFold {
        title:panel.tr("studio.waveform.sourceFold", null, "Source audio")
        StudioSmallText { theme:panel.editorColors; text:panel.tr("studio.waveform.sourceNote", null, "Automatique : les flux applicatifs de lecture du mixeur, sans microphone. Une source explicite reste mémorisée si elle disparaît.") }
        Repeater {
            model:panel.sources
            StudioButton {
                required property var modelData
                Layout.fillWidth:true; Layout.minimumWidth:0
                text:modelData.label
                highlighted:panel.prefs.source===modelData.key
                enabled:panel.editable && modelData.available
                Accessible.name:text+(highlighted?panel.tr("studio.waveform.selectedSuffix", null, " — sélectionné"):"")
                onClicked:panel.setPreference("source",modelData.key)
            }
        }
    }
    StudioSmallText { theme:panel.editorColors; text:panel.tr("studio.waveform.footerNote", null, "Formes stationnaires à partir de crêtes réelles, ni PCM ni spectre FFT. L’aperçu est un exemple statique ; il n’active ni capture ni lecteur. La sensibilité ne change pas le volume.") }
}
