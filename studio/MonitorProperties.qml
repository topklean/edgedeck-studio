import QtQuick
import "StudioPalette.js" as StudioPalette
import QtQuick.Controls
import QtQuick.Layouts
import "../core/PropertyEdit.js" as EditLogic
import "../widgets"

ColumnLayout {
    id: panel
    readonly property var editorColors: StudioPalette.forItem(panel)
    required property var store
    required property var service
    property var selected: null
    property real popupZoom: 1
    spacing: 6
    readonly property var choices: selected ? (service.metrics.monitor || {})[selected.kind] || [] : []
    readonly property bool summary: !!(selected && store.spec(selected.kind).summary)
    property bool simulate: false
    property int testValue: 68
    readonly property var previewOptions: {store.revision;return selected?store.monitorOptionsFor(selected.wid):({})}
    readonly property bool targetMetric: !!(selected && store.spec(selected.kind).target)
    property var sourceIds: [""]
    property var sourceNames: ["Auto"]
    function syncSources() {
        let ids=[""], names=["Auto"]
        for(let r of choices)if(!ids.includes(r.id)){ids.push(r.id);names.push(r.name)}
        if(selected && selected.monitorSource && !ids.includes(selected.monitorSource)){ids.push(selected.monitorSource);names.push(selected.monitorSource+" (absent)")}
        if(JSON.stringify(ids)!==JSON.stringify(sourceIds))sourceIds=ids
        if(JSON.stringify(names)!==JSON.stringify(sourceNames))sourceNames=names
    }
    function syncDeckSimulation() {
        if (!store || !store.previewMonitorSimulation || !store.clearMonitorSimulationPreview) return
        if (panel.visible && !panel.summary && panel.simulate && panel.selected)
            store.previewMonitorSimulation(panel.selected.wid, panel.testValue)
        else
            store.clearMonitorSimulationPreview()
    }
    onChoicesChanged: syncSources()
    onSelectedChanged: { syncSources(); syncDeckSimulation() }
    onSimulateChanged: syncDeckSimulation()
    onTestValueChanged: syncDeckSimulation()
    onVisibleChanged: { if (!visible) panel.simulate = false; syncDeckSimulation() }
    Connections { target:panel.store; function onSelectedWidgetChanged(){panel.simulate=false; panel.syncDeckSimulation()} }
    Component.onCompleted: syncSources()
    Component.onDestruction: if (store && store.clearMonitorSimulationPreview) store.clearMonitorSimulationPreview()
    function value(key) { store.revision; return selected ? selected[key] : undefined }
    function set(key,v) { if(selected)store.setOption(selected.wid,key,v) }
    component LabelText: Text { Layout.fillWidth:true; color:panel.editorColors.muted; font.pixelSize:12; wrapMode:Text.Wrap; textFormat:Text.PlainText }
    component ChoiceField: StudioComboBox {
        id: chooser
        property string keyName
        property var keys: []
        popupZoom: panel.popupZoom
        Layout.fillWidth:true
        Binding { target:chooser; property:"currentIndex"; value:Math.max(0,chooser.keys.indexOf(panel.value(chooser.keyName))) }
        onActivated: if(panel.selected && currentIndex>=0 && currentIndex<keys.length)panel.set(keyName,keys[currentIndex])
    }
    component Field: RowLayout {
        id: field
        property string title
        property string keyName
        property bool numeric: true
        property int low: -1000000000
        property int high: 1000000000
        Layout.fillWidth:true
        LabelText { text:field.title; Layout.preferredWidth:100 }
        TextField {
            id: editor
            Layout.fillWidth:true; Layout.minimumWidth:70
            property bool dirty:false
            property string editingId:""
            readonly property var currentValue:panel.value(field.keyName)
            color:panel.editorColors.text; selectByMouse:true
            function reset(){text=currentValue===undefined||currentValue===null?"":String(currentValue)}
            function commit(){
                if(!dirty)return
                dirty=false
                if(!panel.selected||editingId!==panel.selected.wid){reset();return}
                let v=field.numeric?EditLogic.integer(text,field.low,field.high):text.trim()
                if(v===null){panel.store.status="Valeur numérique invalide";reset();return}
                if(["monitorColor","monitorWarnColor","monitorCriticalColor","monitorBg","monitorBorder"].includes(field.keyName)&&v!==""&&!/^#[0-9a-fA-F]{6}$/.test(v)){panel.store.status="Couleur attendue : #RRGGBB";reset();return}
                panel.set(field.keyName,v);reset()
            }
            Component.onCompleted:reset()
            onCurrentValueChanged:if(!dirty)reset()
            onActiveFocusChanged:if(activeFocus){dirty=false;editingId=panel.selected?panel.selected.wid:"";reset();selectAll()}else commit()
            onTextEdited:{dirty=true;editingId=panel.selected?panel.selected.wid:""}
            onEditingFinished:commit()
            Keys.onEscapePressed:{dirty=false;reset();selectAll()}
            Connections { target:panel.store; function onSelectedWidgetChanged(){editor.dirty=false;editor.reset()} }
        }
    }
    Text { text:"MONITORING"; color:panel.editorColors.accent; font.pixelSize:15; font.bold:true; Layout.fillWidth:true }
    StudioFold {
        title:"Source et données"; expanded:true
        LabelText { visible:!panel.summary&&!panel.targetMetric; text:"Source / périphérique" }
        ChoiceField {
            visible:!panel.summary&&!panel.targetMetric; keyName:"monitorSource"; keys:panel.sourceIds
            model:panel.sourceNames
        }
        Field { visible:panel.targetMetric; title:"Cible IP / DNS"; keyName:"monitorSource"; numeric:false }
        LabelText { visible:panel.targetMetric; text:"Aucune sonde sans cible explicite. ICMP / DNS : tentative toutes les 5 s, au plus 8 cibles par protocole." }
        LabelText { visible:!panel.summary&&!panel.targetMetric; text:panel.choices.length?"Capteurs détectés automatiquement. Une source absente reste sélectionnée.":"Aucune source disponible pour cette métrique." }
    }
    StudioFold {
        title:"Style et aperçu"; expanded:true
        LabelText { visible:!panel.summary; text:"Style graphique" }
        ChoiceField { visible:!panel.summary; keyName:"monitorStyle"; keys:["auto","number","ring","bar","line","area","bars","gauge","table","status"]; model:["Automatique","Valeur numérique","Anneau","Barre horizontale","Courbe","Courbe remplie","Barres multiples","Jauge semi-circulaire","Tableau","État"] }
        LabelText { text:panel.simulate?"APERÇU · DONNÉES SIMULÉES":"APERÇU · MESURES RÉELLES" }
        Item {
            Layout.fillWidth:true; Layout.preferredHeight:155; clip:true
            Loader {
                anchors.fill:parent; active:!!panel.selected && panel.visible
                sourceComponent:panel.summary?summarySample:metricSample
            }
            Component {
                id:metricSample
                MonitorWidget {
                    theme:panel.store.theme; service:panel.service
                    spec:panel.selected?panel.store.spec(panel.selected.kind):({kind:"cpu",name:"CPU",unit:"%",defaultStyle:"ring"})
                    options:panel.previewOptions; customTitle:panel.selected?panel.selected.label:""
                    valueSize:panel.selected?panel.selected.fontSize:24
                    demoValue:panel.simulate?panel.testValue:null
                }
            }
            Component {
                id:summarySample
                MonitorSummary {
                    theme:panel.store.theme; service:panel.service
                    spec:panel.selected?panel.store.spec(panel.selected.kind):({kind:"monitor_temperatures",name:"Températures"})
                    options:panel.previewOptions; customTitle:panel.selected?panel.selected.label:""
                    valueSize:panel.selected?panel.selected.fontSize:24
                }
            }
        }
        StudioSwitch { visible:!panel.summary; text:"Simuler une valeur (aperçu et Deck)"; checked:panel.simulate; onToggled:panel.simulate=checked }
        RowLayout {
            visible:!panel.summary && panel.simulate; Layout.fillWidth:true
            StudioSlider { Layout.fillWidth:true; from:0; to:100; stepSize:1; value:panel.testValue; onMoved:panel.testValue=Math.round(value) }
            LabelText { Layout.fillWidth:false; text:String(panel.testValue) }
        }
    }
    component ZoneColorEditor: ColumnLayout {
        id: zoneEditor
        property string title
        property string keyName
        property color fallbackColor
        property string resetLabel
        property var swatches: []
        readonly property string storedColor: String(panel.value(zoneEditor.keyName) || "")
        readonly property color effectiveColor: storedColor || fallbackColor
        Layout.fillWidth: true
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Rectangle {
                width: 14; height: 14; radius: 3
                color: zoneEditor.effectiveColor
                border.width: 1; border.color: panel.editorColors.border
            }
            LabelText { text: zoneEditor.title; Layout.fillWidth: true }
            StudioButton {
                Layout.fillWidth: false
                implicitHeight: 24
                leftPadding: 8; rightPadding: 8
                text: zoneEditor.resetLabel
                enabled: zoneEditor.storedColor.length > 0
                onClicked: panel.set(zoneEditor.keyName, "")
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 4
            Repeater {
                model: zoneEditor.swatches
                delegate: Rectangle {
                    id: swatch
                    required property string modelData
                    Layout.fillWidth: true; Layout.preferredHeight: 24; Layout.minimumWidth: 16
                    color: modelData; radius: 4
                    border.width: zoneEditor.storedColor.toLowerCase() === modelData.toLowerCase() ? 3 : 1
                    border.color: panel.editorColors.text
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: panel.set(zoneEditor.keyName, swatch.modelData) }
                }
            }
        }
        Field { title: "Couleur #RRGGBB"; keyName: zoneEditor.keyName; numeric: false }
    }
    StudioFold {
        title: panel.summary ? "Couleur de métrique" : "Couleurs de métrique et zones"; expanded: false
        ZoneColorEditor {
            title: panel.summary ? "Couleur principale" : "Zone 0 – 70 % (normale)"
            keyName: "monitorColor"
            fallbackColor: panel.store.theme.accent
            resetLabel: "Thème"
            swatches: ["#63e6e2","#7de1a2","#b7a0ff","#88c0d0","#ffbc74","#ef7777","#eceff4"]
        }
        ZoneColorEditor {
            visible: !panel.summary
            title: "Zone 70 – 90 % (élevée)"
            keyName: "monitorWarnColor"
            fallbackColor: "#e5a34d"
            resetLabel: "Défaut"
            swatches: ["#e5a34d","#ffbc74","#f0c674","#ebcb8b","#d08770","#b7a0ff","#eceff4"]
        }
        ZoneColorEditor {
            visible: !panel.summary
            title: "Zone 90 – 100 % (critique)"
            keyName: "monitorCriticalColor"
            fallbackColor: "#ef7777"
            resetLabel: "Défaut"
            swatches: ["#ef7777","#ff6b6b","#e06c75","#bf616a","#ff85a1","#e5a34d","#eceff4"]
        }
        LabelText {
            visible: !panel.summary
            text: "Transition progressive appliquée aux styles Anneau, Jauge semi-circulaire, Barre et Courbe (0–70 %, 70–90 %, 90–100 %)."
        }
    }
    StudioFold {
        title:"Historique et seuils"; expanded:false
        LabelText { visible:!panel.summary; text:"Actualisation de l'affichage" }
        ChoiceField { visible:!panel.summary; keyName:"monitorInterval"; keys:[1000,2000,5000,10000]; model:["1 seconde","2 secondes","5 secondes","10 secondes"] }
        LabelText { visible:!panel.summary || (!!panel.selected && panel.selected.kind==="monitor_network"); text:"Historique en mémoire" }
        ChoiceField { visible:!panel.summary || (!!panel.selected && panel.selected.kind==="monitor_network"); keyName:"monitorHistory"; keys:[30,60,300,900,3600]; model:["30 secondes","1 minute","5 minutes","15 minutes","1 heure"] }
        Field { visible:!panel.summary; title:"Échelle min"; keyName:"monitorMin" }
        Field { visible:!panel.summary; title:"Échelle max (0 = auto)"; keyName:"monitorMax" }
        Field { visible:!panel.summary; title:"Avertissement (0 = off)"; keyName:"monitorWarn" }
        Field { visible:!panel.summary; title:"Critique (0 = off)"; keyName:"monitorCritical" }
        Field { visible:!panel.summary; title:"Unité (vide = auto)"; keyName:"monitorUnit"; numeric:false }
    }
    StudioFold {
        title:"Apparence et informations"; expanded:false
        Field { title:"Couleur #RRGGBB"; keyName:"monitorColor"; numeric:false }
        StudioSwitch { text:"Hériter du design global"; checked:panel.value("monitorUseGlobalDesign")===true; onToggled:panel.set("monitorUseGlobalDesign",checked) }
        LabelText { text: "Le fond, la forme et la bordure globaux remplacent temporairement les réglages ci-dessous. Les couleurs de métrique et les seuils restent locaux."; visible:panel.value("monitorUseGlobalDesign")===true }
        Field { enabled:panel.value("monitorUseGlobalDesign")!==true; title:"Fond #RRGGBB"; keyName:"monitorBg"; numeric:false }
        Field { enabled:panel.value("monitorUseGlobalDesign")!==true; title:"Bordure #RRGGBB"; keyName:"monitorBorder"; numeric:false }
        Field { enabled:panel.value("monitorUseGlobalDesign")!==true; title:"Arrondi"; keyName:"monitorRadius"; low:0;high:40 }
        Field { enabled:panel.value("monitorUseGlobalDesign")!==true; title:"Épaisseur bordure"; keyName:"monitorBorderWidth"; low:0;high:8 }
        StudioSwitch { enabled:panel.value("monitorUseGlobalDesign")!==true; text:"Fond transparent"; checked:panel.value("monitorTransparent")===true; onToggled:panel.set("monitorTransparent",checked) }
        StudioSwitch { text:"Masquer le titre"; checked:panel.value("monitorHideTitle")===true; onToggled:panel.set("monitorHideTitle",checked) }
        StudioSwitch { visible:!panel.summary; text:"Min / moyenne / max"; checked:panel.value("monitorStats")===true; onToggled:panel.set("monitorStats",checked) }
        StudioSwitch { visible:!panel.summary; text:"Légende / source"; checked:panel.value("monitorLegend")!==false; onToggled:panel.set("monitorLegend",checked) }
        LabelText { visible:!panel.summary; text:"Les styles graphiques nécessitent des données numériques ; les jauges nécessitent une échelle. Historique collecté pendant l'exécution, sans écriture sur disque." }
    }
}
