import QtQuick
import QtQuick.Layouts
import "../design" as Design
import "../design/Tokens.js" as Tokens
import "../modules/weather" as WeatherMod
import "../modules/weather/Weather.js" as WeatherLogic

// Native Deck widget `weather` backed by the Tenor worker (`WeatherService`):
// - Adaptive layouts: Compact (icon + temp), Panoramic (Xeneon Edge 1280x360), Large/Vertical
// - Strictly passive in Studio preview (cached data or demo forecast, zero network requests)
Design.EdgeSurface {
    id: root
    required property var theme
    property var service: null
    property var store: null
    property string widgetId: ""
    property string title: ""
    property bool preview: false
    property bool activePage: true
    property var i18n: null

    readonly property var weatherService: service && service.weatherService ? service.weatherService : null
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

    readonly property var prefs: {
        if (store) store.revision
        return JSON.parse(WeatherLogic.effective(store, widgetId))
    }

    // Active forecast: live cache when available, demo fallback in Studio preview
    readonly property var forecast: {
        if (weatherService) weatherService.revision
        const live = weatherService ? weatherService.forecastFor(prefs.lat, prefs.lon, prefs.units) : null
        if (live && live.ok) return live
        return preview ? WeatherLogic.demoForecast(prefs.units) : null
    }
    readonly property var cur: forecast && forecast.current ? forecast.current : null
    readonly property var hourlyList: forecast && Array.isArray(forecast.hourly) ? forecast.hourly : []
    readonly property var dailyList: forecast && Array.isArray(forecast.daily) ? forecast.daily : []

    property string _activeTab: "hourly"
    readonly property string effectiveTab: prefs.displayMode === "hourly" ? "hourly"
        : (prefs.displayMode === "daily" ? "daily" : _activeTab)
    readonly property bool isCompact: width < 260 || height < 130 || prefs.displayMode === "current"
    readonly property bool isTallLayout: !isCompact && height >= 360 && width <= height * 1.1 && prefs.displayMode === "auto"
    readonly property bool isPanoramic: !isCompact && !isTallLayout
    readonly property string iconName: cur ? WeatherLogic.wmoIcon(cur.code, cur.isDay) : "partlyCloudyDay"
    readonly property color tintCol: cur ? Qt.color(WeatherLogic.wmoTintHex(cur.code, cur.isDay)) : theme.accent
    readonly property color accentCol: theme.accent
    readonly property color surfaceCol: theme.surface
    readonly property color textCol: theme.text

    radius: Tokens.familyRadius(theme, "widgetShape", Tokens.widgetRadius, width, height)
    color: Tokens.widgetFill(theme, theme.panel, false)
    border.color: theme.border
    clip: true

    function triggerRefresh(force) {
        if (preview || !weatherService) return
        weatherService.fetchWeather(prefs.lat, prefs.lon, prefs.units, prefs.refreshMinutes, !!force)
    }

    Component.onCompleted: if (!preview) Qt.callLater(() => triggerRefresh(false))
    onActivePageChanged: if (activePage && !preview) triggerRefresh(false)
    onPrefsChanged: if (!preview) triggerRefresh(false)

    Timer {
        interval: Math.max(5, root.prefs.refreshMinutes) * 60 * 1000
        repeat: true
        running: !root.preview && root.activePage && !!root.weatherService
        onTriggered: root.triggerRefresh(true)
    }

    // Optional subtle weather ambient gradient tint
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        visible: root.prefs.showAmbientTint && !!root.cur
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(root.tintCol.r, root.tintCol.g, root.tintCol.b, 0.22) }
            GradientStop { position: 0.65; color: Qt.rgba(root.tintCol.r, root.tintCol.g, root.tintCol.b, 0.05) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // COMPACT LAYOUT (small square / narrow tile)
    ColumnLayout {
        visible: root.isCompact
        anchors.fill: parent
        anchors.margins: 10
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Text {
                Layout.fillWidth: true
                text: root.title || root.prefs.cityName
                color: root.theme.muted
                font.pixelSize: 12
                font.bold: true
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            Rectangle {
                visible: !root.preview
                Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 14
                color: compactRefArea.containsMouse ? Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.12) : "transparent"
                WeatherMod.WeatherIconGlyph {
                    anchors.centerIn: parent; width: 15; height: 15
                    name: "refresh"; ink: root.theme.muted
                }
                MouseArea {
                    id: compactRefArea
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.triggerRefresh(true)
                }
            }
        }

        Item { Layout.fillHeight: true }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 10
            WeatherMod.WeatherIconGlyph {
                Layout.preferredWidth: Math.max(28, Math.min(44, Math.round(root.height * 0.34)))
                Layout.preferredHeight: Layout.preferredWidth
                name: root.iconName
                ink: root.prefs.showAmbientTint ? root.tintCol : root.theme.accent
            }
            Text {
                text: root.cur ? WeatherLogic.formatTemp(root.cur.temp, root.prefs.units) : "--°"
                color: root.theme.text
                font.pixelSize: Math.max(20, Math.min(34, Math.round(root.height * 0.28)))
                font.bold: true
                textFormat: Text.PlainText
            }
        }

        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: root.cur
                ? WeatherLogic.wmoLabel(root.cur.code, root.i18n)
                : (root.weatherService && root.weatherService.workerMissing
                    ? root.tr("weather.workerNotBuilt", null, "Compiler weather_worker")
                    : root.tr("weather.loading", null, "Chargement…"))
            color: root.theme.muted
            font.pixelSize: 11
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        Item { Layout.fillHeight: true }
    }

    // PANORAMIC LAYOUT (Xeneon Edge 1280x360)
    RowLayout {
        visible: root.isPanoramic
        anchors.fill: parent
        anchors.margins: 12
        spacing: 14

        // Left: Current weather summary (fixed share, never steals right pane width)
        ColumnLayout {
            Layout.fillWidth: false
            Layout.preferredWidth: Math.max(150, Math.min(220, Math.round(root.width * 0.32)))
            Layout.minimumWidth: Layout.preferredWidth
            Layout.maximumWidth: Layout.preferredWidth
            Layout.fillHeight: true
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    Layout.fillWidth: true
                    text: root.title || root.prefs.cityName
                    color: root.theme.text
                    font.pixelSize: 14
                    font.bold: true
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
                Rectangle {
                    visible: !!(root.forecast && root.forecast.offline)
                    implicitWidth: offLbl.implicitWidth + 10; implicitHeight: 18; radius: 9
                    color: Qt.rgba(0.95, 0.62, 0.04, 0.22)
                    border.width: 1; border.color: "#f59e0b"
                    Text {
                        id: offLbl; anchors.centerIn: parent
                        text: root.tr("weather.offlineBadge", null, "Cache")
                        color: "#fbbf24"; font.pixelSize: 10; font.bold: true; textFormat: Text.PlainText
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                WeatherMod.WeatherIconGlyph {
                    Layout.preferredWidth: 42; Layout.preferredHeight: 42
                    name: root.iconName
                    ink: root.prefs.showAmbientTint ? root.tintCol : root.theme.accent
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        text: root.cur ? WeatherLogic.formatTemp(root.cur.temp, root.prefs.units) : "--°"
                        color: root.theme.text
                        font.pixelSize: 28
                        font.bold: true
                        textFormat: Text.PlainText
                    }
                    Text {
                        visible: root.prefs.showApparent && !!root.cur
                        text: root.cur
                            ? root.tr("weather.feelsLike", { temp: WeatherLogic.formatTempShort(root.cur.apparent) }, "Ressenti " + WeatherLogic.formatTempShort(root.cur.apparent))
                            : ""
                        color: root.theme.muted
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: root.cur
                    ? WeatherLogic.wmoLabel(root.cur.code, root.i18n)
                    : (root.weatherService && root.weatherService.workerMissing
                        ? root.tr("weather.workerNotBuilt", null, "Lancer modules/weather/build-tenor.sh")
                        : root.tr("weather.loading", null, "Chargement météo…"))
                color: root.theme.text
                opacity: 0.88
                font.pixelSize: 12
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }

            Item { Layout.fillHeight: true }

            // Wind + Humidity pills
            RowLayout {
                visible: root.prefs.showDetails && !!root.cur
                Layout.fillWidth: true
                spacing: 10
                RowLayout {
                    Layout.fillWidth: false
                    spacing: 4
                    WeatherMod.WeatherIconGlyph { width: 14; height: 14; name: "wind"; ink: root.theme.muted }
                    Text {
                        text: root.cur ? WeatherLogic.formatWind(root.cur.wind, root.prefs.units) : "--"
                        color: root.theme.muted; font.pixelSize: 11; textFormat: Text.PlainText
                    }
                }
                RowLayout {
                    Layout.fillWidth: false
                    spacing: 4
                    WeatherMod.WeatherIconGlyph { width: 14; height: 14; name: "droplet"; ink: root.theme.muted }
                    Text {
                        text: root.cur ? (String(root.cur.humidity) + " %") : "--"
                        color: root.theme.muted; font.pixelSize: 11; textFormat: Text.PlainText
                    }
                }
                Item { Layout.fillWidth: true }
            }
        }

        // Vertical divider
        Rectangle {
            Layout.fillWidth: false
            Layout.preferredWidth: 1
            Layout.fillHeight: true
            color: root.theme.border
            opacity: 0.45
        }

        // Right: Hourly / Daily forecast strip + controls
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 0
            Layout.minimumWidth: 100
            Layout.fillHeight: true
            spacing: 8

            RowLayout {
                visible: root.prefs.displayMode === "auto" || !root.preview
                Layout.fillWidth: true
                spacing: 6

                // Segmented Hours / Days switcher (when displayMode === "auto")
                Rectangle {
                    visible: root.prefs.displayMode === "auto"
                    Layout.preferredHeight: 34
                    implicitWidth: modeSwitchRow.implicitWidth + 6
                    radius: 17
                    color: Qt.rgba(root.surfaceCol.r, root.surfaceCol.g, root.surfaceCol.b, 0.55)
                    border.width: 1
                    border.color: root.theme.border
                    RowLayout {
                        id: modeSwitchRow
                        anchors.centerIn: parent
                        spacing: 2
                        Repeater {
                            model: [
                                { id: "hourly", label: root.tr("weather.tabHourly", null, "Heures") },
                                { id: "daily",  label: root.tr("weather.tabDaily",  null, "Jours") }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool sel: root.effectiveTab === modelData.id
                                height: 28
                                width: tabTxt.implicitWidth + 18
                                radius: 14
                                color: sel ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.24) : "transparent"
                                Text {
                                    id: tabTxt; anchors.centerIn: parent
                                    text: modelData.label
                                    color: sel ? root.theme.accent : root.theme.muted
                                    font.pixelSize: 12; font.bold: sel; textFormat: Text.PlainText
                                }
                                MouseArea {
                                    anchors.fill: parent; enabled: !root.preview; cursorShape: Qt.PointingHandCursor
                                    onClicked: root._activeTab = modelData.id
                                }
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    visible: !root.preview
                    Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 17
                    color: panoRefArea.containsMouse ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18) : "transparent"
                    border.width: 1; border.color: panoRefArea.containsMouse ? root.theme.accent : root.theme.border
                    WeatherMod.WeatherIconGlyph {
                        anchors.centerIn: parent; width: 16; height: 16
                        name: "refresh"; ink: panoRefArea.containsMouse ? root.theme.accent : root.theme.muted
                    }
                    MouseArea {
                        id: panoRefArea
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.triggerRefresh(true)
                    }
                }
            }

            // Hybrid adaptive forecast area (Hourly cards, Daily horizontal thermal-range rows, or flat Daily columns)
            Item {
                id: forecastArea
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                readonly property bool dailyUseList: height >= 148
                readonly property int hourlyCount: Math.max(3, Math.min(6, Math.floor((width + 6) / 56)))
                readonly property int dailyListCount: Math.max(3, Math.min(5, Math.floor((height + 4) / 30)))
                readonly property int dailyColCount: Math.max(3, Math.min(5, Math.floor((width + 6) / 60)))
                readonly property var visibleDailyList: root.dailyList.slice(0, dailyListCount)
                readonly property var weekBounds: WeatherLogic.dailyTempBounds(visibleDailyList)

                // 1) Hourly cards (capped height, uniform width, aligned precipitation row)
                RowLayout {
                    visible: root.effectiveTab === "hourly"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: Math.min(parent.height, 138)
                    spacing: 6

                    Repeater {
                        model: root.hourlyList.slice(0, forecastArea.hourlyCount)
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 0
                            Layout.fillHeight: true
                            radius: 10
                            clip: true
                            color: Qt.rgba(root.surfaceCol.r, root.surfaceCol.g, root.surfaceCol.b, 0.52)
                            border.width: 1
                            border.color: Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.08)

                            ColumnLayout {
                                anchors.centerIn: parent
                                width: Math.max(20, parent.width - 8)
                                spacing: 5

                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: String(modelData.time || "")
                                    color: root.theme.muted
                                    font.pixelSize: 11
                                    font.bold: true
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                                WeatherMod.WeatherIconGlyph {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: 22
                                    Layout.preferredHeight: 22
                                    name: WeatherLogic.wmoIcon(modelData.code, modelData.isDay)
                                    ink: root.prefs.showAmbientTint
                                        ? Qt.color(WeatherLogic.wmoTintHex(modelData.code, modelData.isDay))
                                        : root.theme.accent
                                }
                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: WeatherLogic.formatTempShort(modelData.temp)
                                    color: root.theme.text
                                    font.pixelSize: 13
                                    font.bold: true
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                                Text {
                                    visible: forecastArea.height >= 104
                                    opacity: (modelData.precipProb || 0) > 0 ? 1.0 : 0.0
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: String(modelData.precipProb || 0) + "%"
                                    color: "#38bdf8"
                                    font.pixelSize: 11
                                    textFormat: Text.PlainText
                                }
                            }
                        }
                    }
                }

                // 2) Daily horizontal rows with min->max thermal range bar (standard Edge height >= 148 px)
                ColumnLayout {
                    visible: root.effectiveTab === "daily" && forecastArea.dailyUseList
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: Math.min(parent.height, forecastArea.dailyListCount * 38 + Math.max(0, forecastArea.dailyListCount - 1) * 4)
                    spacing: 4

                    Repeater {
                        model: forecastArea.visibleDailyList
                        delegate: Rectangle {
                            required property var modelData
                            readonly property var barMetrics: WeatherLogic.dailyBarMetrics(modelData, forecastArea.weekBounds)
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumHeight: 24
                            Layout.maximumHeight: 38
                            radius: 8
                            clip: true
                            color: Qt.rgba(root.surfaceCol.r, root.surfaceCol.g, root.surfaceCol.b, 0.48)
                            border.width: 1
                            border.color: Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.07)

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 6

                                Text {
                                    Layout.preferredWidth: 32
                                    text: WeatherLogic.formatDayShort(modelData.date, root.i18n)
                                    color: root.theme.text
                                    font.pixelSize: 12
                                    font.bold: true
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                                WeatherMod.WeatherIconGlyph {
                                    Layout.preferredWidth: 18
                                    Layout.preferredHeight: 18
                                    name: WeatherLogic.wmoIcon(modelData.code, true)
                                    ink: root.prefs.showAmbientTint
                                        ? Qt.color(WeatherLogic.wmoTintHex(modelData.code, true))
                                        : root.theme.accent
                                }
                                Text {
                                    visible: forecastArea.width >= 210
                                    opacity: (modelData.precipProb || 0) > 0 ? 1.0 : 0.0
                                    Layout.preferredWidth: 28
                                    horizontalAlignment: Text.AlignRight
                                    text: String(modelData.precipProb || 0) + "%"
                                    color: "#38bdf8"
                                    font.pixelSize: 11
                                    textFormat: Text.PlainText
                                }
                                Text {
                                    Layout.preferredWidth: 28
                                    horizontalAlignment: Text.AlignRight
                                    text: WeatherLogic.formatTempShort(modelData.min)
                                    color: root.theme.muted
                                    font.pixelSize: 11
                                    textFormat: Text.PlainText
                                }
                                Item {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 24
                                    Layout.preferredHeight: 6
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 3
                                        color: Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.14)
                                    }
                                    Rectangle {
                                        x: Math.round(parent.width * barMetrics.startRatio)
                                        width: Math.max(8, Math.round(parent.width * barMetrics.widthRatio))
                                        height: parent.height
                                        radius: 3
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: "#38bdf8" }
                                            GradientStop { position: 1.0; color: "#f59e0b" }
                                        }
                                    }
                                }
                                Text {
                                    Layout.preferredWidth: 28
                                    horizontalAlignment: Text.AlignRight
                                    text: WeatherLogic.formatTempShort(modelData.max)
                                    color: root.theme.text
                                    font.pixelSize: 12
                                    font.bold: true
                                    textFormat: Text.PlainText
                                }
                            }
                        }
                    }
                }

                // 3) Daily compact columns with stacked max/min (flat banner height < 148 px)
                RowLayout {
                    visible: root.effectiveTab === "daily" && !forecastArea.dailyUseList
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: Math.min(parent.height, 132)
                    spacing: 6

                    Repeater {
                        model: root.dailyList.slice(0, forecastArea.dailyColCount)
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 0
                            Layout.fillHeight: true
                            radius: 10
                            clip: true
                            color: Qt.rgba(root.surfaceCol.r, root.surfaceCol.g, root.surfaceCol.b, 0.52)
                            border.width: 1
                            border.color: Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.08)

                            ColumnLayout {
                                anchors.centerIn: parent
                                width: Math.max(20, parent.width - 6)
                                spacing: 2

                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: WeatherLogic.formatDayShort(modelData.date, root.i18n)
                                    color: root.theme.muted
                                    font.pixelSize: 11
                                    font.bold: true
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                                WeatherMod.WeatherIconGlyph {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: 20
                                    Layout.preferredHeight: 20
                                    name: WeatherLogic.wmoIcon(modelData.code, true)
                                    ink: root.prefs.showAmbientTint
                                        ? Qt.color(WeatherLogic.wmoTintHex(modelData.code, true))
                                        : root.theme.accent
                                }
                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: WeatherLogic.formatTempShort(modelData.max)
                                    color: root.theme.text
                                    font.pixelSize: 12
                                    font.bold: true
                                    textFormat: Text.PlainText
                                }
                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: WeatherLogic.formatTempShort(modelData.min)
                                    color: root.theme.muted
                                    font.pixelSize: 11
                                    textFormat: Text.PlainText
                                }
                                Text {
                                    visible: forecastArea.height >= 112
                                    opacity: (modelData.precipProb || 0) > 0 ? 1.0 : 0.0
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: String(modelData.precipProb || 0) + "%"
                                    color: "#38bdf8"
                                    font.pixelSize: 10
                                    textFormat: Text.PlainText
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // TALL / VERTICAL LAYOUT (Secondary desktop monitors / floating windows)
    ColumnLayout {
        visible: root.isTallLayout
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            WeatherMod.WeatherIconGlyph {
                Layout.preferredWidth: 46; Layout.preferredHeight: 46
                name: root.iconName
                ink: root.prefs.showAmbientTint ? root.tintCol : root.theme.accent
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                    Layout.fillWidth: true
                    text: root.title || root.prefs.cityName
                    color: root.theme.text; font.pixelSize: 15; font.bold: true; elide: Text.ElideRight; textFormat: Text.PlainText
                }
                Text {
                    Layout.fillWidth: true
                    text: root.cur ? WeatherLogic.wmoLabel(root.cur.code, root.i18n) : root.tr("weather.loading", null, "Chargement…")
                    color: root.theme.muted; font.pixelSize: 12; elide: Text.ElideRight; textFormat: Text.PlainText
                }
            }
            Text {
                text: root.cur ? WeatherLogic.formatTemp(root.cur.temp, root.prefs.units) : "--°"
                color: root.theme.text; font.pixelSize: 28; font.bold: true; textFormat: Text.PlainText
            }
            Rectangle {
                visible: !root.preview
                Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 17
                color: tallRefArea.containsMouse ? Qt.rgba(root.accentCol.r, root.accentCol.g, root.accentCol.b, 0.18) : "transparent"
                border.width: 1; border.color: root.theme.border
                WeatherMod.WeatherIconGlyph { anchors.centerIn: parent; width: 16; height: 16; name: "refresh"; ink: root.theme.muted }
                MouseArea {
                    id: tallRefArea
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: root.triggerRefresh(true)
                }
            }
        }

        // Hourly horizontal strip
        RowLayout {
            id: tallHourlyRow
            Layout.fillWidth: true
            Layout.preferredHeight: 86
            spacing: 6
            readonly property int slotCount: Math.max(4, Math.min(6, Math.floor((width + 6) / 56)))
            Repeater {
                model: root.hourlyList.slice(0, tallHourlyRow.slotCount)
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true; Layout.preferredWidth: 0; Layout.fillHeight: true; radius: 8; clip: true
                    color: Qt.rgba(root.surfaceCol.r, root.surfaceCol.g, root.surfaceCol.b, 0.50)
                    ColumnLayout {
                        anchors.centerIn: parent; width: Math.max(20, parent.width - 6); spacing: 3
                        Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: String(modelData.time || ""); color: root.theme.muted; font.pixelSize: 11; elide: Text.ElideRight; textFormat: Text.PlainText }
                        WeatherMod.WeatherIconGlyph {
                            Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 20; Layout.preferredHeight: 20
                            name: WeatherLogic.wmoIcon(modelData.code, modelData.isDay)
                            ink: root.prefs.showAmbientTint ? Qt.color(WeatherLogic.wmoTintHex(modelData.code, modelData.isDay)) : root.theme.accent
                        }
                        Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: WeatherLogic.formatTempShort(modelData.temp); color: root.theme.text; font.pixelSize: 12; font.bold: true; textFormat: Text.PlainText }
                    }
                }
            }
        }

        // 5-day vertical forecast list with min->max thermal range bar
        ColumnLayout {
            id: tallDailyCol
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 4
            readonly property var visibleDays: root.dailyList.slice(0, 5)
            readonly property var bounds: WeatherLogic.dailyTempBounds(visibleDays)
            Repeater {
                model: tallDailyCol.visibleDays
                delegate: Rectangle {
                    required property var modelData
                    readonly property var barMetrics: WeatherLogic.dailyBarMetrics(modelData, tallDailyCol.bounds)
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 28
                    Layout.maximumHeight: 42
                    radius: 8
                    clip: true
                    color: Qt.rgba(root.surfaceCol.r, root.surfaceCol.g, root.surfaceCol.b, 0.42)
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 8
                        Text {
                            Layout.preferredWidth: 36
                            text: WeatherLogic.formatDayShort(modelData.date, root.i18n)
                            color: root.theme.text; font.pixelSize: 12; font.bold: true; textFormat: Text.PlainText
                        }
                        WeatherMod.WeatherIconGlyph {
                            Layout.preferredWidth: 18; Layout.preferredHeight: 18
                            name: WeatherLogic.wmoIcon(modelData.code, true)
                            ink: root.prefs.showAmbientTint ? Qt.color(WeatherLogic.wmoTintHex(modelData.code, true)) : root.theme.accent
                        }
                        Text {
                            opacity: (modelData.precipProb || 0) > 0 ? 1.0 : 0.0
                            Layout.preferredWidth: 30
                            horizontalAlignment: Text.AlignRight
                            text: String(modelData.precipProb || 0) + "%"
                            color: "#38bdf8"; font.pixelSize: 11; textFormat: Text.PlainText
                        }
                        Text {
                            Layout.preferredWidth: 28
                            horizontalAlignment: Text.AlignRight
                            text: WeatherLogic.formatTempShort(modelData.min)
                            color: root.theme.muted; font.pixelSize: 11; textFormat: Text.PlainText
                        }
                        Item {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 32
                            Layout.preferredHeight: 6
                            Rectangle {
                                anchors.fill: parent
                                radius: 3
                                color: Qt.rgba(root.textCol.r, root.textCol.g, root.textCol.b, 0.14)
                            }
                            Rectangle {
                                x: Math.round(parent.width * barMetrics.startRatio)
                                width: Math.max(8, Math.round(parent.width * barMetrics.widthRatio))
                                height: parent.height
                                radius: 3
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "#38bdf8" }
                                    GradientStop { position: 1.0; color: "#f59e0b" }
                                }
                            }
                        }
                        Text {
                            Layout.preferredWidth: 28
                            horizontalAlignment: Text.AlignRight
                            text: WeatherLogic.formatTempShort(modelData.max)
                            color: root.theme.text; font.pixelSize: 12; font.bold: true; textFormat: Text.PlainText
                        }
                    }
                }
            }
        }
    }
}
