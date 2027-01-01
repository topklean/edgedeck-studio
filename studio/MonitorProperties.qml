import QtQuick
import "StudioPalette.js" as StudioPalette
import "StudioCatalog.js" as CatalogLogic
import QtQuick.Controls
import QtQuick.Layouts
import "../core/PropertyEdit.js" as EditLogic
import "../widgets"

ColumnLayout {
    id: panel
    readonly property var editorColors: StudioPalette.forItem(panel)
    required property var store
    required property var service
    readonly property var i18n: (service && service.i18n) ? service.i18n : null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    property var selected: null
    property real popupZoom: 1
    spacing: 6
    readonly property var selectedSpec: selected && store ? store.spec(selected.kind) : null
    readonly property bool summary: !!(selectedSpec && selectedSpec.summary)
    readonly property bool isNetworkSummary: !!(selected && selected.kind === "monitor_network")
    readonly property string valueType: CatalogLogic.monitorValueType(selectedSpec)
    readonly property bool isNumericMetric: valueType === "numeric"
    readonly property bool isBarsMetric: valueType === "bars"
    readonly property bool isTableMetric: valueType === "table"
    readonly property bool canPickGraphicStyle: isNumericMetric || isBarsMetric
    readonly property bool canSimulateMetric: isNumericMetric || isBarsMetric
    readonly property bool hasColorZones: isNumericMetric || isBarsMetric
    readonly property var choices: {
        if (!selected || !service || !service.metrics || !service.metrics.monitor) return []
        const key = isNetworkSummary ? "rx" : selected.kind
        return service.metrics.monitor[key] || []
    }
    readonly property bool canSwitchMetric: !!(selectedSpec && selectedSpec.monitor === true && !summary)
    readonly property string currentMetricGroup: selectedSpec && selectedSpec.group ? selectedSpec.group : "CPU"
    readonly property var monitorCapabilities: service && service.monitorCapabilities ? service.monitorCapabilities : ({})
    readonly property bool isUnsupportedOnOs: !!(selected && CatalogLogic.isKindUnsupportedOnOs(selected.kind, monitorCapabilities))
    readonly property var monitorFamilyList: {
        void(i18n ? i18n.effectiveLocale : "")
        const osCat = CatalogLogic.filterCatalogByCapabilities(store ? store.catalog : [], monitorCapabilities)
        return CatalogLogic.monitorFamilies(osCat, i18n)
    }
    readonly property var currentFamilyMetrics: {
        void(i18n ? i18n.effectiveLocale : "")
        const osCat = CatalogLogic.filterCatalogByCapabilities(store ? store.catalog : [], monitorCapabilities)
        return CatalogLogic.monitorMetricsForGroup(osCat, currentMetricGroup, i18n)
    }
    property bool simulate: false
    property int testValue: 68
    readonly property var previewOptions: {store.revision;return selected?store.monitorOptionsFor(selected.wid):({})}
    readonly property bool targetMetric: !!(selected && store.spec(selected.kind).target)
    property var sourceIds: [""]
    property var sourceNames: [tr("studio.monitor.auto", null, "Auto")]
    function syncSources() {
        let ids=[""], names=[tr("studio.monitor.auto", null, "Auto")]
        for(let r of choices)if(!ids.includes(r.id)){ids.push(r.id);names.push(r.name)}
        if(selected && selected.monitorSource && !ids.includes(selected.monitorSource)){ids.push(selected.monitorSource);names.push(selected.monitorSource + tr("studio.monitor.absentSuffix", null, " (absent)"))}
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
                if(v===null){panel.store.status=panel.tr("studio.monitor.invalidNumber", null, "Valeur numérique invalide");reset();return}
                if(["monitorColor","monitorWarnColor","monitorCriticalColor","monitorBg","monitorBorder"].includes(field.keyName)&&v!==""&&!/^#[0-9a-fA-F]{6}$/.test(v)){panel.store.status=panel.tr("studio.monitor.invalidColor", null, "Couleur attendue : #RRGGBB");reset();return}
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
    Text { text:panel.tr("studio.monitor.heading", null, "MONITORING"); color:panel.editorColors.accent; font.pixelSize:15; font.bold:true; Layout.fillWidth:true }
    StudioFold {
        visible: panel.canSwitchMetric
        title: panel.tr("studio.monitor.metricFold", null, "Sonde & métrique"); expanded: true
        LabelText { text: panel.tr("studio.monitor.familyLabel", null, "Famille de capteurs") }
        StudioComboBox {
            id: monitorFamilyCombo
            objectName: "monitorFamilyCombo"
            Layout.fillWidth: true
            popupZoom: panel.popupZoom
            model: panel.monitorFamilyList.map(f => f.label + " (" + f.count + ")")
            currentIndex: Math.max(0, panel.monitorFamilyList.findIndex(f => f.group === panel.currentMetricGroup))
            onActivated: function(idx) {
                if (!panel.selected || idx < 0 || idx >= panel.monitorFamilyList.length) return
                const fam = panel.monitorFamilyList[idx]
                if (fam && fam.defaultKind && fam.group !== panel.currentMetricGroup)
                    panel.store.setWidgetKind(panel.selected.wid, fam.defaultKind)
            }
        }
        LabelText { text: panel.tr("studio.monitor.metricLabel", null, "Métrique affichée") }
        StudioComboBox {
            id: monitorMetricCombo
            objectName: "monitorMetricCombo"
            Layout.fillWidth: true
            popupZoom: panel.popupZoom
            model: panel.currentFamilyMetrics.map(m => m.label)
            currentIndex: Math.max(0, panel.currentFamilyMetrics.findIndex(m => m.kind === (panel.selected ? panel.selected.kind : "")))
            onActivated: function(idx) {
                if (!panel.selected || idx < 0 || idx >= panel.currentFamilyMetrics.length) return
                const m = panel.currentFamilyMetrics[idx]
                if (m && m.kind && m.kind !== panel.selected.kind)
                    panel.store.setWidgetKind(panel.selected.wid, m.kind)
            }
        }
    }
    StudioFold {
        title:panel.tr("studio.monitor.sourceFold", null, "Source et données"); expanded:true
        LabelText { visible:(!panel.summary || panel.isNetworkSummary)&&!panel.targetMetric; text:panel.tr("studio.monitor.sourceLabel", null, "Source / périphérique") }
        ChoiceField {
            visible:(!panel.summary || panel.isNetworkSummary)&&!panel.targetMetric; keyName:"monitorSource"; keys:panel.sourceIds
            model:panel.sourceNames
        }
        Field { visible:panel.targetMetric; title:panel.tr("studio.monitor.targetIp", null, "Cible IP / DNS"); keyName:"monitorSource"; numeric:false }
        LabelText { visible:panel.targetMetric; text:panel.tr("studio.monitor.targetNote", null, "Aucune sonde sans cible explicite. ICMP / DNS : tentative toutes les 5 s, au plus 8 cibles par protocole.") }
        LabelText {
            visible:(!panel.summary || panel.isNetworkSummary)&&!panel.targetMetric
            text: panel.isUnsupportedOnOs
                ? panel.tr("studio.monitor.unsupportedOs", { platform: String(panel.monitorCapabilities.platform || "OS") }, "Non supporté sur cette plateforme (" + String(panel.monitorCapabilities.platform || "OS") + ").")
                : panel.choices.length > 0
                    ? panel.tr("studio.monitor.sensorsDetectedCount", { count: panel.choices.length }, panel.choices.length + " source(s) détectée(s). Une source absente reste sélectionnée.")
                    : panel.tr("studio.monitor.noSourcesHardware", null, "Aucune source détectée sur ce matériel (capteur absent ou non exposé par l’OS).")
        }
    }
    StudioFold {
        title:panel.tr("studio.monitor.styleFold", null, "Style et aperçu"); expanded:true
        LabelText { visible:panel.canPickGraphicStyle; text:panel.tr("studio.monitor.graphicStyle", null, "Style graphique") }
        ChoiceField {
            visible:panel.isNumericMetric
            keyName:"monitorStyle"
            keys:["auto","number","ring","bar","line","area","gauge"]
            model:[panel.tr("studio.monitor.styleAuto", null, "Automatique"),panel.tr("studio.monitor.styleNumber", null, "Valeur numérique"),panel.tr("studio.monitor.styleRing", null, "Anneau"),panel.tr("studio.monitor.styleBar", null, "Barre horizontale"),panel.tr("studio.monitor.styleLine", null, "Courbe"),panel.tr("studio.monitor.styleArea", null, "Courbe remplie"),panel.tr("studio.monitor.styleGauge", null, "Jauge semi-circulaire")]
        }
        ChoiceField {
            visible:panel.isBarsMetric
            keyName:"monitorStyle"
            keys:["auto","bars","table"]
            model:[panel.tr("studio.monitor.styleAuto", null, "Automatique"),panel.tr("studio.monitor.styleBars", null, "Barres multiples"),panel.tr("studio.monitor.styleTable", null, "Tableau")]
        }
        LabelText { text:panel.simulate?panel.tr("studio.monitor.previewSimulated", null, "APERÇU · DONNÉES SIMULÉES"):panel.tr("studio.monitor.previewReal", null, "APERÇU · MESURES RÉELLES") }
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
        StudioSwitch { visible:panel.canSimulateMetric; text:panel.tr("studio.monitor.simulateSwitch", null, "Simuler une valeur (aperçu et Deck)"); checked:panel.simulate; onToggled:panel.simulate=checked }
        RowLayout {
            visible:panel.canSimulateMetric && panel.simulate; Layout.fillWidth:true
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
        StudioColorField {
            Layout.fillWidth: true
            popupZoom: panel.popupZoom
            i18n: panel.i18n
            value: zoneEditor.storedColor
            fallbackColor: zoneEditor.fallbackColor
            pickerTitle: zoneEditor.title
            placeholderText: panel.tr("studio.monitor.colorHex", null, "Couleur #RRGGBB")
            allowEmpty: true
            showResetButton: false
            resetLabel: zoneEditor.resetLabel
            quickSwatches: zoneEditor.swatches
            onColorCommitted: hex => panel.set(zoneEditor.keyName, hex)
        }
    }
    StudioFold {
        title: panel.hasColorZones ? panel.tr("studio.monitor.colorsZonesFold", null, "Couleurs de métrique et zones") : panel.tr("studio.monitor.colorsSummaryFold", null, "Couleur de métrique"); expanded: false
        ZoneColorEditor {
            title: panel.hasColorZones ? panel.tr("studio.monitor.zoneNormal", null, "Zone 0 – 70 % (normale)") : panel.tr("studio.monitor.mainColor", null, "Couleur principale")
            keyName: "monitorColor"
            fallbackColor: panel.store.theme.accent
            resetLabel: panel.tr("studio.monitor.themeReset", null, "Thème")
            swatches: ["#63e6e2","#7de1a2","#b7a0ff","#88c0d0","#ffbc74","#ef7777","#eceff4"]
        }
        ZoneColorEditor {
            visible: panel.hasColorZones
            title: panel.tr("studio.monitor.zoneWarn", null, "Zone 70 – 90 % (élevée)")
            keyName: "monitorWarnColor"
            fallbackColor: "#e5a34d"
            resetLabel: panel.tr("studio.monitor.defaultReset", null, "Défaut")
            swatches: ["#e5a34d","#ffbc74","#f0c674","#ebcb8b","#d08770","#b7a0ff","#eceff4"]
        }
        ZoneColorEditor {
            visible: panel.hasColorZones
            title: panel.tr("studio.monitor.zoneCritical", null, "Zone 90 – 100 % (critique)")
            keyName: "monitorCriticalColor"
            fallbackColor: "#ef7777"
            resetLabel: panel.tr("studio.monitor.defaultReset", null, "Défaut")
            swatches: ["#ef7777","#ff6b6b","#e06c75","#bf616a","#ff85a1","#e5a34d","#eceff4"]
        }
        LabelText {
            visible: panel.hasColorZones
            text: panel.tr("studio.monitor.zonesNote", null, "Transition progressive appliquée aux styles Anneau, Jauge semi-circulaire, Barre et Courbe (0–70 %, 70–90 %, 90–100 %).")
        }
    }
    StudioFold {
        visible: !panel.summary || panel.isNetworkSummary
        title: panel.isNumericMetric ? panel.tr("studio.monitor.historyFold", null, "Historique et seuils") : panel.tr("studio.monitor.refreshFold", null, "Actualisation et historique"); expanded:false
        LabelText { visible:!panel.summary; text:panel.tr("studio.monitor.refreshRate", null, "Actualisation de l'affichage") }
        ChoiceField { visible:!panel.summary; keyName:"monitorInterval"; keys:[1000,2000,5000,10000]; model:[panel.tr("studio.monitor.sec1", null, "1 seconde"),panel.tr("studio.monitor.sec2", null, "2 secondes"),panel.tr("studio.monitor.sec5", null, "5 secondes"),panel.tr("studio.monitor.sec10", null, "10 secondes")] }
        LabelText { visible:panel.isNumericMetric || panel.isNetworkSummary; text:panel.tr("studio.monitor.historyLabel", null, "Historique en mémoire") }
        ChoiceField { visible:panel.isNumericMetric || panel.isNetworkSummary; keyName:"monitorHistory"; keys:[30,60,300,900,3600]; model:[panel.tr("studio.monitor.hist30s", null, "30 secondes"),panel.tr("studio.monitor.hist1m", null, "1 minute"),panel.tr("studio.monitor.hist5m", null, "5 minutes"),panel.tr("studio.monitor.hist15m", null, "15 minutes"),panel.tr("studio.monitor.hist1h", null, "1 heure")] }
        Field { visible:panel.isNumericMetric; title:panel.tr("studio.monitor.scaleMin", null, "Échelle min"); keyName:"monitorMin" }
        Field { visible:panel.isNumericMetric; title:panel.tr("studio.monitor.scaleMax", null, "Échelle max (0 = auto)"); keyName:"monitorMax" }
        Field { visible:panel.isNumericMetric; title:panel.tr("studio.monitor.warnThreshold", null, "Avertissement (0 = off)"); keyName:"monitorWarn" }
        Field { visible:panel.isNumericMetric; title:panel.tr("studio.monitor.critThreshold", null, "Critique (0 = off)"); keyName:"monitorCritical" }
        Field { visible:panel.isNumericMetric; title:panel.tr("studio.monitor.unitLabel", null, "Unité (vide = auto)"); keyName:"monitorUnit"; numeric:false }
    }
    StudioFold {
        objectName: "monitorAppearanceInfoFold"
        title:panel.tr("studio.monitor.appearanceFold", null, "Apparence et informations"); expanded:false
        StudioSwitch { objectName: "monitorInheritGlobalSwitch"; text:panel.tr("studio.monitor.inheritGlobal", null, "Hériter du design global"); checked:panel.value("monitorUseGlobalDesign")===true; onToggled:panel.set("monitorUseGlobalDesign",checked) }
        LabelText { text: panel.tr("studio.monitor.inheritGlobalNote", null, "Le fond, la forme et la bordure globaux remplacent temporairement les réglages ci-dessous. Les couleurs de métrique et les seuils restent locaux."); visible:panel.value("monitorUseGlobalDesign")===true }
        LabelText { enabled:panel.value("monitorUseGlobalDesign")!==true; text:panel.tr("studio.monitor.bgHex", null, "Fond #RRGGBB") }
        StudioColorField {
            Layout.fillWidth: true
            enabled: panel.value("monitorUseGlobalDesign") !== true
            popupZoom: panel.popupZoom
            i18n: panel.i18n
            value: String(panel.value("monitorBg") || "")
            fallbackColor: panel.store ? panel.store.theme.panel : "#121c2c"
            pickerTitle: panel.tr("studio.monitor.bgHex", null, "Fond #RRGGBB")
            placeholderText: "#121c2c"
            allowEmpty: true
            showResetButton: true
            resetLabel: panel.tr("studio.monitor.themeReset", null, "Thème")
            onColorCommitted: hex => panel.set("monitorBg", hex)
        }
        LabelText { enabled:panel.value("monitorUseGlobalDesign")!==true; text:panel.tr("studio.monitor.borderHex", null, "Bordure #RRGGBB") }
        StudioColorField {
            Layout.fillWidth: true
            enabled: panel.value("monitorUseGlobalDesign") !== true
            popupZoom: panel.popupZoom
            i18n: panel.i18n
            value: String(panel.value("monitorBorder") || "")
            fallbackColor: panel.store ? panel.store.theme.border : "#40516a"
            pickerTitle: panel.tr("studio.monitor.borderHex", null, "Bordure #RRGGBB")
            placeholderText: "#40516a"
            allowEmpty: true
            showResetButton: true
            resetLabel: panel.tr("studio.monitor.themeReset", null, "Thème")
            onColorCommitted: hex => panel.set("monitorBorder", hex)
        }
        Field { enabled:panel.value("monitorUseGlobalDesign")!==true; title:panel.tr("studio.monitor.radius", null, "Arrondi"); keyName:"monitorRadius"; low:0;high:40 }
        Field { enabled:panel.value("monitorUseGlobalDesign")!==true; title:panel.tr("studio.monitor.borderWidth", null, "Épaisseur bordure"); keyName:"monitorBorderWidth"; low:0;high:8 }
        StudioSwitch { enabled:panel.value("monitorUseGlobalDesign")!==true; text:panel.tr("studio.monitor.transparentBg", null, "Fond transparent"); checked:panel.value("monitorTransparent")===true; onToggled:panel.set("monitorTransparent",checked) }
        StudioSwitch { visible:panel.isNumericMetric; text:panel.tr("studio.monitor.statsSwitch", null, "Min / moyenne / max"); checked:panel.value("monitorStats")===true; onToggled:panel.set("monitorStats",checked) }
        StudioSwitch { visible:!panel.summary; text:panel.tr("studio.monitor.legendSwitch", null, "Légende / source"); checked:panel.value("monitorLegend")!==false; onToggled:panel.set("monitorLegend",checked) }
        LabelText { visible:panel.isNumericMetric; text:panel.tr("studio.monitor.appearanceNote", null, "Les styles graphiques nécessitent des données numériques ; les jauges nécessitent une échelle. Historique collecté pendant l'exécution, sans écriture sur disque.") }
    }
}
