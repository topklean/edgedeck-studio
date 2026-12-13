import QtQuick
import QtQuick.Layouts
import "../core/Audio.js" as AudioLogic
import "../core/LayoutWaveform.js" as Waveform

StudioFold {
    id: panel
    required property var win
    title: "Waveform audio"
    readonly property bool editable: !!win.selected && win.selected.kind==="audio_waveform" && win.store.ready
    readonly property var prefs: {
        win.store.revision
        return JSON.parse(Waveform.preferences(editable ? win.selected.waveformPrefs : "{}"))
    }
    readonly property var sources: editable ? Waveform.sourceRows(win.service.audioNodes || [],AudioLogic.key,prefs.source) : []
    enabled: editable
    function setPreference(key,value) {
        if (!editable) return
        const wid=win.selected.wid
        const current=win.store.widget(wid)
        if (!current || current.kind!=="audio_waveform") return
        const next=JSON.parse(Waveform.preferences(current.waveformPrefs))
        next[key]=value
        win.store.setOption(wid,"waveformPrefs",Waveform.preferences(JSON.stringify(next)))
    }
    StudioFieldLabel { theme:panel.editorColors; text:"Forme" }
    GridLayout {
        Layout.fillWidth:true; columns:2
        Repeater {
            model: Waveform.modes
            StudioButton {
                required property var modelData
                Layout.fillWidth:true; Layout.minimumWidth:0
                text:modelData.label; highlighted:panel.prefs.mode===modelData.id
                Accessible.name:text+(highlighted?" — sélectionné":"")
                onClicked:panel.setPreference("mode",modelData.id)
            }
        }
    }
    StudioFieldLabel { theme:panel.editorColors; text:"Sensibilité : "+panel.prefs.gain+" %" }
    RowLayout {
        Layout.fillWidth:true
        StudioButton { Layout.fillWidth:true; text:"−"; enabled:panel.editable && panel.prefs.gain>25; onClicked:panel.setPreference("gain",panel.prefs.gain-25) }
        StudioButton { Layout.fillWidth:true; text:"100 %"; onClicked:panel.setPreference("gain",100) }
        StudioButton { Layout.fillWidth:true; text:"+"; enabled:panel.editable && panel.prefs.gain<300; onClicked:panel.setPreference("gain",panel.prefs.gain+25) }
    }
    StudioFold {
        title:"Source audio"
        StudioSmallText { theme:panel.editorColors; text:"Automatique : les flux applicatifs de lecture du mixeur, sans microphone. Une source explicite reste mémorisée si elle disparaît." }
        Repeater {
            model:panel.sources
            StudioButton {
                required property var modelData
                Layout.fillWidth:true; Layout.minimumWidth:0
                text:modelData.label
                highlighted:panel.prefs.source===modelData.key
                enabled:panel.editable && modelData.available
                Accessible.name:text+(highlighted?" — sélectionné":"")
                onClicked:panel.setPreference("source",modelData.key)
            }
        }
    }
    StudioSmallText { theme:panel.editorColors; text:"Enveloppe de crêtes réelles, pas un spectre FFT. L’aperçu est un exemple statique ; il n’active ni capture ni lecteur. La sensibilité ne change pas le volume." }
}
