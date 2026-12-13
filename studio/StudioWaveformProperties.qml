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
        title:"Animation stationnaire"
        StudioFieldLabel { theme:panel.editorColors; text:"Réactivité" }
        RowLayout {
            Layout.fillWidth:true
            Repeater {
                model:[{key:"fast",label:"Rapide"},{key:"balanced",label:"Normal"},{key:"soft",label:"Doux"}]
                StudioButton {
                    required property var modelData
                    Layout.fillWidth:true; Layout.minimumWidth:0
                    text:modelData.label; highlighted:panel.prefs.response===modelData.key
                    Accessible.name:text+(highlighted?" — sélectionné":"")
                    onClicked:panel.setPreference("response",modelData.key)
                }
            }
        }
        StudioFieldLabel { theme:panel.editorColors; text:"Densité des points (barres : moitié)" }
        RowLayout {
            Layout.fillWidth:true
            Repeater {
                model:[32,64]
                StudioButton {
                    required property int modelData
                    Layout.fillWidth:true
                    text:String(modelData); highlighted:panel.prefs.density===modelData
                    Accessible.name:text+(highlighted?" — sélectionné":"")
                    onClicked:panel.setPreference("density",modelData)
                }
            }
        }
        StudioButton {
            Layout.fillWidth:true; enabled:panel.editable && panel.prefs.mode==="retro"
            text:"Maintien des crêtes : "+(panel.prefs.hold?"Oui":"Non")
            highlighted:panel.prefs.hold
            onClicked:panel.setPreference("hold",!panel.prefs.hold)
        }
        StudioButton {
            Layout.fillWidth:true; enabled:panel.editable && ["trace","neon"].includes(panel.prefs.mode)
            text:"Halo lumineux : "+(panel.prefs.glow?"Oui":"Non")
            highlighted:panel.prefs.glow
            onClicked:panel.setPreference("glow",!panel.prefs.glow)
        }
        StudioButton {
            Layout.fillWidth:true; enabled:panel.editable && ["mirror","ribbon","dots"].includes(panel.prefs.mode)
            text:"Symétrie : "+(panel.prefs.symmetric?"Oui":"Non")
            highlighted:panel.prefs.symmetric
            onClicked:panel.setPreference("symmetric",!panel.prefs.symmetric)
        }
        StudioSmallText { theme:panel.editorColors; text:"Positions fixes : seule l’amplitude locale évolue. Les crêtes stéréo pilotent des profils graphiques, pas des bandes de fréquence." }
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
    StudioSmallText { theme:panel.editorColors; text:"Formes stationnaires à partir de crêtes réelles, ni PCM ni spectre FFT. L’aperçu est un exemple statique ; il n’active ni capture ni lecteur. La sensibilité ne change pas le volume." }
}
