import QtQuick
import QtQuick.Layouts
import "../core"
import "../core/MonitorZones.js" as MonitorZones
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
    readonly property string rawUnit: options.monitorUnit || (spec && spec.unit ? spec.unit : "")
    readonly property string unit: (rawUnit === "Gio" || rawUnit === "Mio" || rawUnit === "Mo/s") ? tr("catalog.unit." + rawUnit, null, rawUnit) : rawUnit
    property bool frameless: false
    property var options: ({})
    property string customTitle: ""
    property int valueSize: 24
    property var navigation: null
    // Optional ephemeral synthetic data driven by Studio simulation (never persisted).
    property var demoValue: null
    readonly property bool demo: typeof demoValue === "number" && Number.isFinite(demoValue)
    property var sample: null
    property var history: []
    property string lastIdentity: ""
    property real lastStamp: -1
    readonly property string chartStyle: options.monitorStyle && options.monitorStyle !== "auto" ? options.monitorStyle : spec.defaultStyle
    readonly property bool numeric: sample !== null && typeof sample.value === "number" && Number.isFinite(sample.value)
    readonly property bool availableValue: sample !== null && sample.value !== null && sample.value !== undefined
    readonly property real lower: options.monitorMin || 0
    readonly property real upper: options.monitorMax !== 0 && options.monitorMax > lower ? options.monitorMax : sample && Number.isFinite(sample.max) && sample.max > lower ? sample.max : -1
    readonly property real fraction: numeric && upper > lower ? Math.max(0, Math.min(1, (sample.value-lower)/(upper-lower))) : -1
    readonly property color zoneLowColor: options.monitorColor || theme.accent
    readonly property color zoneWarnColor: options.monitorWarnColor || MonitorZones.DEFAULT_WARN_COLOR
    readonly property color zoneCriticalColor: options.monitorCriticalColor || MonitorZones.DEFAULT_CRITICAL_COLOR
    readonly property bool zoneStyledChart: ["ring","gauge","bar","line","area"].includes(chartStyle)
    readonly property color accent: numeric && options.monitorCritical !== 0 && sample.value >= options.monitorCritical ? zoneCriticalColor : numeric && options.monitorWarn !== 0 && sample.value >= options.monitorWarn ? zoneWarnColor : (zoneStyledChart && fraction >= 0 ? MonitorZones.colorAt(fraction, zoneLowColor, zoneWarnColor, zoneCriticalColor) : zoneLowColor)
    readonly property var tableRows: sample && Array.isArray(sample.rows) ? sample.rows : []
    readonly property bool hasChart: numeric && (["line","area"].includes(chartStyle) || (["ring","bar","gauge"].includes(chartStyle) && fraction >= 0))
    readonly property bool hasTable: ["table","bars"].includes(chartStyle) && tableRows.length > 0
    radius: options.monitorUseGlobalDesign === true && !frameless ? Tokens.familyRadius(theme, "widgetShape", Tokens.widgetRadius, width, height) : (options.monitorRadius === undefined ? Tokens.widgetRadius : options.monitorRadius)
    color: options.monitorUseGlobalDesign === true && !frameless ? Tokens.widgetFill(theme, theme.panel, false) : (options.monitorTransparent ? "transparent" : options.monitorBg || theme.panel)
    border.color: options.monitorUseGlobalDesign === true && !frameless ? theme.border : options.monitorBorder || theme.border
    border.width: frameless ? 0 : (options.monitorUseGlobalDesign === true ? Tokens.widgetBorder(theme, Tokens.borderWidth, false) : (options.monitorBorderWidth === undefined ? Tokens.borderWidth : options.monitorBorderWidth))
    clip: true
    function format(v, suffix) {
        if (v === null || v === undefined) return "—"
        if (typeof v !== "number") return String(v)
        if (spec.kind === "uptime" && !options.monitorUnit) {
            let days=Math.floor(v/86400), h=Math.floor(v/3600)%24, m=Math.floor(v/60)%60
            return (days?days+tr("widget.monitor.dayShort", null, "j")+" ":"")+h+"h "+String(m).padStart(2,"0")+"m"
        }
        return String(Math.round(v*100)/100)+(suffix ? " "+suffix : "")
    }
    function refresh() {
        if (!service || !spec) return
        if (demo) {
            let now=Date.now()/1000, v=Math.max(0,Math.min(100,demoValue)), seconds=options.monitorHistory||60
            let rows=Array.from({length:5},(_,i)=>({name:tr("widget.monitor.demoExample", { index: i + 1 }, "Exemple " + (i + 1)),value:Math.min(100,Math.round(v*(.72+i*.14)))}))
            sample={id:"demo",name:tr("widget.monitor.demoName", null, "Simulation"),value:v,max:100,rows:rows,stamp:now,detail:tr("widget.monitor.demoActive", null, "Simulation active")}
            history=Array.from({length:25},(_,i)=>({t:now-seconds+i*seconds/24,v:i===24?v:Math.max(0,Math.min(100,v*(.55+(i%5)*.11)+Math.sin(i*1.9)*8))}))
            lastIdentity="demo";lastStamp=now
            return
        }
        let map=service.metrics.monitor || {}, choices=map[spec.kind] || [], src=options.monitorSource || ""
        let entry=src ? choices.find(r=>r.id===src) : spec.target ? null : choices[0]
        let identity=spec.kind+":"+(entry?entry.id:src)
        if (identity !== lastIdentity) { history=[]; lastStamp=-1; lastIdentity=identity }
        sample=entry || null
        if (!entry || !Number.isFinite(entry.stamp) || entry.stamp===lastStamp) return
        lastStamp=entry.stamp
        let t=entry.stamp, cutoff=t-(options.monitorHistory||60)
        let points=history.filter(p=>p.t>=cutoff)
        if (typeof entry.value === "number" && Number.isFinite(entry.value)) points.push({t:t,v:entry.value})
        history=points.slice(-3601)
    }
    function statsText() {
        if(!history.length)return ""
        let lo=Infinity,hi=-Infinity,sum=0
        for(let p of history){lo=Math.min(lo,p.v);hi=Math.max(hi,p.v);sum+=p.v}
        return "min "+format(lo,unit)+" · "+tr("widget.monitor.avg", null, "moy")+" "+format(sum/history.length,unit)+" · max "+format(hi,unit)
    }
    Component.onCompleted: refresh()
    onOptionsChanged: refresh()
    onDemoValueChanged: refresh()
    onSpecChanged: refresh()
    Timer { interval: tile.options.monitorInterval || 1000; repeat: true; running: !tile.demo; onTriggered: tile.refresh() }
    Design.EdgeRoundedClip {
        anchors.fill: parent
        anchors.margins: tile.border.width
        radius: Math.max(0, tile.radius - tile.border.width)
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Math.min(10, Math.max(3,tile.height/15))
            spacing: 3
        Text { Layout.fillWidth:true; visible:!tile.options.monitorHideTitle; text:tile.customTitle || tile.defaultTitle; color:tile.accent; font.pixelSize:Math.min(16,Math.max(10,tile.valueSize*.55)); font.bold:true; horizontalAlignment:tile.chartStyle==="ring"?Text.AlignHCenter:Text.AlignLeft; elide:Text.ElideRight; textFormat:Text.PlainText }
        Text {
            Layout.fillWidth:true
            Layout.fillHeight:!tile.hasChart && !tile.hasTable
            Layout.preferredHeight: tile.hasChart || tile.hasTable ? Math.min(tile.valueSize*1.35,tile.height*.28) : 0
            visible:(!tile.hasTable || tile.chartStyle==="table") && !(tile.hasChart && tile.chartStyle==="ring")
            text:tile.availableValue ? tile.format(tile.sample.value,tile.unit) : (tile.spec.target && !tile.options.monitorSource ? tile.tr("widget.monitor.configureTarget", null, "Cible à configurer") : tile.tr("widget.monitor.unavailable", null, "Indisponible"))
            color:tile.availableValue ? tile.chartStyle==="status" && ["active","up","connected","ok"].includes(String(tile.sample.value).toLowerCase()) ? "#7de1a2" : tile.chartStyle==="status" && ["failed","down","inactive"].includes(String(tile.sample.value).toLowerCase()) ? "#ef7777" : tile.theme.text : tile.theme.muted
            font.pixelSize:tile.valueSize; font.bold:true; fontSizeMode:Text.Fit; minimumPixelSize:9; textFormat:Text.PlainText; wrapMode:Text.Wrap; verticalAlignment:Text.AlignVCenter
        }
        Canvas {
            id: chart
            Layout.fillWidth:true; Layout.fillHeight:true
            visible:tile.hasChart
            property var points:tile.history
            property real valueFraction:tile.fraction
            property string mode:tile.chartStyle
            property color pen:tile.accent
            property color zoneLow:tile.zoneLowColor
            property color zoneWarn:tile.zoneWarnColor
            property color zoneCritical:tile.zoneCriticalColor
            property color track:tile.theme.surface
            property real maxValue:tile.upper
            property real minValue:tile.lower
            property int windowSeconds:tile.options.monitorHistory || 60
            onPointsChanged: if(visible) requestPaint()
            onValueFractionChanged: if(visible) requestPaint()
            onModeChanged: if(visible) requestPaint()
            onPenChanged: if(visible) requestPaint()
            onZoneLowChanged: if(visible) requestPaint()
            onZoneWarnChanged: if(visible) requestPaint()
            onZoneCriticalChanged: if(visible) requestPaint()
            onTrackChanged: if(visible) requestPaint()
            onMaxValueChanged: if(visible) requestPaint()
            onMinValueChanged: if(visible) requestPaint()
            onWindowSecondsChanged: if(visible) requestPaint()
            onWidthChanged: if(visible) requestPaint()
            onHeightChanged: if(visible) requestPaint()
            onVisibleChanged: if(visible) requestPaint()
            onAvailableChanged: if(available && visible) requestPaint()
            Text {
                anchors.centerIn: parent
                width: Math.max(1,Math.min(parent.width,parent.height)*.68)
                height: Math.max(1,parent.height*.40)
                visible:tile.chartStyle==="ring" && tile.hasChart
                text:tile.availableValue ? tile.format(tile.sample.value,tile.unit) : "—"
                color:tile.theme.text
                font.pixelSize:tile.valueSize; font.bold:true; fontSizeMode:Text.Fit; minimumPixelSize:8
                horizontalAlignment:Text.AlignHCenter; verticalAlignment:Text.AlignVCenter
                textFormat:Text.PlainText
            }
            onPaint: {
                let c=getContext("2d"), w=width,h=height
                if(!c||w<2||h<2)return
                c.clearRect(0,0,w,h)
                let f=Math.max(0,Math.min(1,valueFraction)), lw=Math.max(2,Math.min(w,h)*.08)
                let cLow=String(zoneLow), cWarn=String(zoneWarn), cCrit=String(zoneCritical)
                c.lineWidth=lw;c.lineCap="round"
                if(mode==="ring"||mode==="gauge"){
                    let ring=mode==="ring"
                    let pivotR=Math.max(2,lw*.4), pad=lw/2+1, bottomPad=Math.max(lw/2,pivotR)+1
                    let r=ring?Math.max(1,Math.min(w/2-lw,h/2-lw)):Math.max(1,Math.min(w/2-pad,h-pad-bottomPad))
                    let x=w/2,y=ring?h/2:Math.min(h-bottomPad,(h+r+pad-bottomPad)/2)
                    let a=ring?-Math.PI/2:Math.PI,b=ring?2*Math.PI:Math.PI
                    c.strokeStyle=track;c.beginPath();c.arc(x,y,r,a,a+b,false);c.stroke()
                    if(f>0){
                        let steps=Math.max(1,Math.ceil(f*72))
                        let overlap=Math.min(0.02,(b*f)/(steps*2))
                        c.lineCap="butt"
                        for(let i=0;i<steps;i++){
                            let t0=(i/steps)*f, t1=((i+1)/steps)*f
                            let a0=a+b*t0, a1=a+b*t1+(i<steps-1?overlap:0)
                            c.strokeStyle=MonitorZones.colorAt((t0+t1)/2,cLow,cWarn,cCrit)
                            c.beginPath();c.arc(x,y,r,a0,a1,false);c.stroke()
                        }
                        let drawCap=(ang,col)=>{c.fillStyle=col;c.beginPath();c.arc(x+Math.cos(ang)*r,y+Math.sin(ang)*r,lw/2,0,2*Math.PI);c.fill()}
                        drawCap(a,MonitorZones.colorAt(0,cLow,cWarn,cCrit))
                        drawCap(a+b*f,MonitorZones.colorAt(f,cLow,cWarn,cCrit))
                        c.lineCap="round"
                    }
                    if(!ring){let angle=a+b*f;c.strokeStyle=tile.theme.text;c.lineWidth=Math.max(2,lw*.35);c.beginPath();c.moveTo(x,y);c.lineTo(x+Math.cos(angle)*r*.78,y+Math.sin(angle)*r*.78);c.stroke();c.fillStyle=tile.theme.text;c.beginPath();c.arc(x,y,pivotR,0,2*Math.PI);c.fill()}
                }else if(mode==="bar"){
                    let barHeight=Math.min(18,h*.6), y=(h-barHeight)/2
                    c.fillStyle=track;c.fillRect(0,y,w,barHeight)
                    if(f>0){
                        let grad=c.createLinearGradient(0,0,w,0)
                        for(let stop of MonitorZones.gradientStops(cLow,cWarn,cCrit))grad.addColorStop(stop.offset,stop.color)
                        c.fillStyle=grad;c.fillRect(0,y,w*f,barHeight)
                    }
                }else if(points.length){
                    let hasFixedScale=maxValue>minValue
                    let min=minValue,max=hasFixedScale?maxValue:min+1
                    if(!hasFixedScale)for(let p of points){min=Math.min(min,p.v);max=Math.max(max,p.v)}
                    let end=points[points.length-1].t,start=end-windowSeconds
                    let xy=p=>[Math.max(0,Math.min(w,(p.t-start)/windowSeconds*w)),h-2-Math.max(0,Math.min(1,(p.v-min)/(max-min)))*(h-4)]
                    c.lineWidth=1;c.strokeStyle=track
                    for(let i=1;i<4;i++){c.beginPath();c.moveTo(0,h*i/4);c.lineTo(w,h*i/4);c.stroke()}
                    let strokeStyle=pen
                    if(hasFixedScale){
                        let grad=c.createLinearGradient(0,h-2,0,2)
                        for(let stop of MonitorZones.gradientStops(cLow,cWarn,cCrit))grad.addColorStop(stop.offset,stop.color)
                        strokeStyle=grad
                    }
                    c.beginPath();let first=xy(points[0]);c.moveTo(first[0],first[1]);let last=first
                    // At most about one point per horizontal pixel; still preserve the latest sample.
                    let step=Math.max(1,Math.floor(points.length/Math.max(1,w)))
                    for(let i=step;i<points.length;i+=step){last=xy(points[i]);c.lineTo(last[0],last[1])}
                    last=xy(points[points.length-1]);c.lineTo(last[0],last[1]);c.strokeStyle=strokeStyle;c.lineWidth=2;c.stroke()
                    if(mode==="area"){c.lineTo(last[0],h);c.lineTo(first[0],h);c.closePath();c.fillStyle=strokeStyle;c.globalAlpha=.18;c.fill();c.globalAlpha=1}
                    if(points.length===1){
                        let f0=hasFixedScale?Math.max(0,Math.min(1,(points[0].v-min)/(max-min))):0
                        c.fillStyle=hasFixedScale?MonitorZones.colorAt(f0,cLow,cWarn,cCrit):pen
                        c.fillRect(first[0]-2,first[1]-2,4,4)
                    }
                }
            }
        }
        Item {
            Layout.fillWidth:true; Layout.fillHeight:true; visible:tile.hasTable; clip:true
            Column {
                anchors.fill:parent; spacing:2
                Repeater {
                    model:tile.tableRows.slice(0,Math.max(1,Math.floor(parent.height/Math.max(12,tile.valueSize*.65+4))))
                    delegate: Item {
                        required property var modelData
                        width:parent.width; height:Math.max(12,tile.valueSize*.65+2)
                        Rectangle { visible:tile.chartStyle==="bars"&&typeof modelData.value==="number"; height:parent.height-1; width:parent.width*Math.max(0,Math.min(1,Number(modelData.value)/100)); radius:2;color:tile.accent;opacity:.22 }
                        Text { anchors.left:parent.left; anchors.right:result.left; anchors.verticalCenter:parent.verticalCenter; text:modelData.name||""; color:tile.theme.muted; font.pixelSize:Math.min(15,Math.max(9,tile.valueSize*.55)); elide:Text.ElideRight; textFormat:Text.PlainText }
                        Text { id:result; anchors.right:parent.right; anchors.verticalCenter:parent.verticalCenter; width:modelData.name?parent.width*.48:parent.width; text:tile.format(modelData.value,tile.unit); color:tile.theme.text; font.pixelSize:Math.min(15,Math.max(9,tile.valueSize*.55)); elide:Text.ElideRight; horizontalAlignment:modelData.name?Text.AlignRight:Text.AlignLeft; textFormat:Text.PlainText }
                    }
                }
            }
        }
        Text { Layout.fillWidth:true; visible:tile.options.monitorStats && tile.history.length>0; text:tile.statsText(); color:tile.theme.muted; font.pixelSize:10; elide:Text.ElideRight; textFormat:Text.PlainText }
        Text { Layout.fillWidth:true; visible:tile.options.monitorLegend!==false && tile.sample!==null && tile.height>75; text:tile.sample?(tile.sample.name==="Auto"?tile.sample.detail:[tile.sample.name,tile.sample.detail].filter(x=>x).join(" · ")):""; color:tile.theme.muted; font.pixelSize:10; elide:Text.ElideRight; textFormat:Text.PlainText }
        }
    }
    SwipeSurface { navigation:tile.navigation }
}
