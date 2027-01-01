import QtQuick
import QtQuick.Layouts
import "../core"
import "../core/MonitorSummary.js" as S
import "../design/Tokens.js" as Tokens
import "../design" as Design

Rectangle {
    id: tile
    required property var theme
    required property var service
    required property var spec
    property var i18n: null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    readonly property string defaultTitle: spec ? tr("catalog.widget." + spec.kind, null, spec.name) : ""
    readonly property string speedUnit: tr("catalog.unit.Mo/s", null, "Mo/s")
    property bool frameless: false
    property var options: ({})
    property string customTitle: ""
    property int valueSize: 24
    property var navigation: null
    readonly property var metrics: service.metrics.monitor || ({})
    readonly property bool network: spec.kind === "monitor_network"
    readonly property bool temperatures: spec.kind === "monitor_temperatures"
    readonly property var rows: temperatures ? S.temperatureRows(metrics) : S.storageRows(metrics)
    readonly property var current: S.networkSample(metrics, options ? options.monitorSource : "")
    property var history: []
    readonly property color accent: options.monitorColor || theme.accent
    readonly property color secondary: theme.secondary
    readonly property int titleSize: Math.min(16,Math.max(10,valueSize*.55))
    readonly property int windowSeconds: options.monitorHistory || 60
    radius: options.monitorUseGlobalDesign === true && !frameless ? Tokens.familyRadius(theme, "widgetShape", Tokens.widgetRadius, width, height) : (options.monitorRadius === undefined ? Tokens.widgetRadius : options.monitorRadius)
    color: options.monitorUseGlobalDesign === true && !frameless ? Tokens.widgetFill(theme, theme.panel, false) : (options.monitorTransparent ? "transparent" : options.monitorBg || theme.panel)
    border.color: options.monitorUseGlobalDesign === true && !frameless ? theme.border : options.monitorBorder || theme.border
    border.width: frameless ? 0 : (options.monitorUseGlobalDesign === true ? Tokens.widgetBorder(theme, Tokens.borderWidth, false) : (options.monitorBorderWidth === undefined ? Tokens.borderWidth : options.monitorBorderWidth))
    clip: true
    function updateNetwork() { if(network && current && history) history=S.pushNetwork(history,current,windowSeconds) }
    onCurrentChanged: updateNetwork()
    onSpecChanged: {history=[];updateNetwork()}
    Component.onCompleted: updateNetwork()
    function numberText(v,unit) {return v===null||v===undefined ? "—" : String(Math.round(v*10)/10)+unit}
    Design.EdgeRoundedClip {
        anchors.fill: parent
        anchors.margins: tile.border.width
        radius: Math.max(0, tile.radius - tile.border.width)
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Math.min(10,Math.max(4,tile.height/15))
            spacing: 4
        Text { Layout.fillWidth:true; visible:!tile.options.monitorHideTitle; text:tile.customTitle || tile.defaultTitle; color:tile.accent; font.bold:true; font.pixelSize:tile.titleSize; elide:Text.ElideRight; textFormat:Text.PlainText }
        Item {
            Layout.fillWidth:true; Layout.fillHeight:true; visible:!tile.network; clip:true
            Text { anchors.centerIn:parent; visible:tile.rows.length===0; text:tile.tr("widget.monitor.unavailable", null, "Indisponible"); color:tile.theme.muted; font.pixelSize:tile.titleSize }
            Column {
                id: rowList; anchors.fill:parent; spacing:2
                readonly property int capacity: Math.max(1,Math.floor(height/Math.max(22,tile.titleSize*1.6)))
                readonly property var visibleRows: tile.rows.slice(0,capacity)
                Repeater {
                    model:rowList.visibleRows
                    delegate: Item {
                        id: dataRow
                        required property var modelData
                        width:rowList.width
                        height:Math.max(1,(rowList.height-(rowList.visibleRows.length-1)*rowList.spacing)/Math.max(1,rowList.visibleRows.length))
                        readonly property color rowColor: modelData.value===null ? tile.theme.muted : modelData.value >= (tile.temperatures?80:85) ? "#ef7777" : modelData.value >= (tile.temperatures?70:75) ? "#ffbc74" : "#7de1a2"
                        Text { anchors.left:parent.left; anchors.right:reading.left; anchors.top:parent.top; text:dataRow.modelData.name; color:tile.theme.text; font.pixelSize:Math.min(tile.titleSize,Math.max(9,parent.height*.46)); elide:Text.ElideRight; textFormat:Text.PlainText }
                        Text { id:reading; anchors.right:parent.right; anchors.top:parent.top; width:parent.width*.39; horizontalAlignment:Text.AlignRight; text:tile.numberText(dataRow.modelData.value,tile.temperatures?"°C":"%"); color:dataRow.rowColor; font.pixelSize:Math.min(tile.titleSize,Math.max(9,parent.height*.46)); font.bold:true; elide:Text.ElideRight }
                        Rectangle { anchors.left:parent.left; anchors.right:parent.right; anchors.bottom:parent.bottom; anchors.bottomMargin:Math.min(4,parent.height*.1); height:Math.min(7,Math.max(2,parent.height*.18)); radius:height/2; color:tile.theme.surface
                            Rectangle { height:parent.height; width:parent.width*(dataRow.modelData.value===null?0:Math.min(1,Math.max(0,dataRow.modelData.value/dataRow.modelData.max))); radius:height/2; color:dataRow.rowColor }
                        }
                    }
                }
            }
        }
        RowLayout {
            visible:tile.network
            Layout.fillWidth:true; spacing:5
            Text { Layout.fillWidth:true; text:"↓ "+tile.numberText(tile.current.rx," "+tile.speedUnit); color:tile.accent; font.pixelSize:tile.titleSize; font.bold:true; elide:Text.ElideRight }
            Text { Layout.fillWidth:true; text:"↑ "+tile.numberText(tile.current.tx," "+tile.speedUnit); color:tile.secondary; font.pixelSize:tile.titleSize; font.bold:true; horizontalAlignment:Text.AlignRight; elide:Text.ElideRight }
        }
        Canvas {
            id:graph; visible:tile.network; Layout.fillWidth:true; Layout.fillHeight:true
            property var points:tile.history
            property color rxColor:tile.accent
            property color txColor:tile.secondary
            property color gridColor:tile.theme.surface
            property int seconds:tile.windowSeconds
            onPointsChanged:if(visible)requestPaint()
            onRxColorChanged:if(visible)requestPaint()
            onTxColorChanged:if(visible)requestPaint()
            onGridColorChanged:if(visible)requestPaint()
            onSecondsChanged:if(visible)requestPaint()
            onWidthChanged:if(visible)requestPaint()
            onHeightChanged:if(visible)requestPaint()
            onVisibleChanged:if(visible)requestPaint()
            onAvailableChanged:if(available&&visible)requestPaint()
            onPaint:{
                const c=getContext("2d"),w=width,h=height
                if(!c||w<2||h<2)return
                c.clearRect(0,0,w,h);c.lineWidth=1;c.strokeStyle=gridColor
                for(let i=1;i<4;i++){c.beginPath();c.moveTo(0,h*i/4);c.lineTo(w,h*i/4);c.stroke()}
                if(!points.length)return
                let max=0.1
                for(let p of points)for(let k of ["rx","tx"])if(p[k]!==null)max=Math.max(max,p[k])
                const start=points[points.length-1].t-seconds
                for(let key of ["rx","tx"]){
                    const color=key==="rx"?rxColor:txColor
                    c.strokeStyle=color;c.fillStyle=color;c.lineWidth=1.6;c.lineCap="round";c.beginPath();let drawing=false
                    for(let p of points){
                        if(p.t<start||p[key]===null){drawing=false;continue}
                        let x=Math.max(0,Math.min(w-2,(p.t-start)/seconds*(w-2))),y=h-2-Math.min(1,p[key]/max)*(h-4)
                        if(!drawing){c.moveTo(x,y);c.fillRect(x-1,y-1,2,2);drawing=true}else c.lineTo(x,y)
                    }
                    c.stroke()
                }
            }
        }
        }
    }
    SwipeSurface { navigation:tile.navigation }
}
