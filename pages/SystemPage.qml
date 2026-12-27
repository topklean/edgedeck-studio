import QtQuick
import QtQuick.Layouts
import "../components"
import "../design/Tokens.js" as Tokens
Item {
    id: page
    property var theme
    property var i18n: null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        return typeof fallbackText === "string" ? fallbackText : key
    }
    readonly property string gbUnit: (i18n && i18n.effectiveLocale === "en") ? " GiB" : " Gio"
    function shade(original,role) { return Tokens.shade(theme, original, role) }
    property var metrics: ({})
    property var history: []
    function val(key, suffix) { let v=metrics[key]; return v === null || v === undefined ? "—" : String(v)+suffix }
    function pct(key) { let v=metrics[key]; return v === null || v === undefined ? -1 : v/100 }
    GridLayout {
        anchors.fill: parent; columns: 5; columnSpacing: 10; rowSpacing: 10
        MetricCard { theme: page.theme; Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 1; label:"CPU"; value:page.val("cpu"," %"); detail:"Temp. " + page.val("temp"," °C"); fraction:page.pct("cpu"); history:page.history }
        MetricCard { theme: page.theme; Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 1; label:"RAM"; accent:"#a6a0ff"; value:page.val("ram"," %"); detail:page.val("ram_used",page.gbUnit) + " / " + page.val("ram_total",page.gbUnit); fraction:page.pct("ram") }
        MetricCard { theme: page.theme; Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 1; label:"GPU"; accent:"#ffbc74"; value:page.val("gpu"," %"); detail:(page.metrics.gpu_name || "GPU") + " • VRAM " + page.val("vram",page.gbUnit); fraction:page.pct("gpu") }
        MetricCard { theme: page.theme; Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 1; label:page.tr("widget.metric.diskLabel",null,"DISQUE /"); value:page.val("disk"," %"); detail:page.tr("widget.metric.diskFree",{value:page.val("disk_free",page.gbUnit)},page.val("disk_free",page.gbUnit)+" libres"); fraction:page.pct("disk"); accent:"#7de1a2" }
        MetricCard { theme: page.theme; Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 1; label:page.tr("page.system.networkLabel",null,"RÉSEAU • MO/s"); value:page.val("rx"," ↓"); detail:page.tr("page.system.networkDetail",{tx:page.val("tx"," ↑")},page.val("tx"," ↑")+"  • interfaces cumulées"); accent:"#70b7ff" }
    }
}
