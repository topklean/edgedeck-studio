import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "StudioPalette.js" as StudioPalette
import "../modules/weather/Weather.js" as WeatherLogic

// Studio inspector for the Tenor-backed `weather` widget.
ColumnLayout {
    id: panel
    required property var win
    readonly property var i18n: (win && win.i18n) ? win.i18n : ((win && win.service && win.service.i18n) ? win.service.i18n : null)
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

    readonly property var editorColors: StudioPalette.forItem(panel)
    readonly property var selected: win ? win.selected : null
    readonly property var weatherSvc: (win && win.service && win.service.weatherService) ? win.service.weatherService : null
    readonly property bool editable: !!selected && selected.kind === "weather" && !!win.store && win.store.ready
    readonly property var prefs: {
        if (win && win.store) win.store.revision
        return selected && selected.kind === "weather"
            ? JSON.parse(WeatherLogic.effective(win.store, selected.wid))
            : JSON.parse(WeatherLogic.preferences("{}"))
    }

    property var searchResults: []
    property bool searching: false
    property bool searchedOnce: false

    Layout.fillWidth: true
    spacing: 8

    function setSetting(key, value) {
        if (!editable) return
        win.store.setPluginSetting(selected.wid, WeatherLogic.contract, key, value)
    }

    function applyCity(city) {
        if (!editable || !city) return
        const label = city.name + (city.countryCode ? (", " + city.countryCode) : "")
        setSetting("cityName", label)
        setSetting("lat", Number(city.lat))
        setSetting("lon", Number(city.lon))
        searchResults = []
        citySearchInput.text = label
    }

    StudioFold {
        title: panel.tr("studio.weather.locationFold", null, "Localisation (Open-Meteo · Tenor)")
        expanded: true
        Layout.fillWidth: true

        StudioFieldLabel {
            theme: panel.editorColors
            text: panel.tr("studio.weather.citySearchLabel", null, "Rechercher une ville")
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            StudioPropertyInput {
                id: citySearchInput
                Layout.fillWidth: true
                enabled: panel.editable
                placeholderText: panel.tr("studio.weather.citySearchPlaceholder", null, "Ex. Paris, Lyon, Montréal…")
                text: panel.prefs.cityName
                Keys.onReturnPressed: searchCityBtn.clicked()
            }
            StudioButton {
                id: searchCityBtn
                enabled: panel.editable && !!panel.weatherSvc && !panel.searching && citySearchInput.text.trim().length >= 2
                text: panel.searching
                    ? panel.tr("studio.weather.searching", null, "…")
                    : panel.tr("studio.weather.searchBtn", null, "Chercher")
                onClicked: {
                    if (!panel.weatherSvc) return
                    panel.searching = true
                    panel.searchedOnce = false
                    const lang = panel.activeLocale.startsWith("fr") ? "fr" : "en"
                    panel.weatherSvc.searchCity(citySearchInput.text.trim(), lang, function(list) {
                        panel.searching = false
                        panel.searchedOnce = true
                        panel.searchResults = Array.isArray(list) ? list : []
                    })
                }
            }
        }

        StudioSmallText {
            visible: panel.searchedOnce && !panel.searching && panel.searchResults.length === 0
            theme: panel.editorColors
            text: panel.tr("studio.weather.noCityResults", null, "Aucune ville trouvée.")
        }

        // Search results list
        ColumnLayout {
            visible: panel.searchResults.length > 0
            Layout.fillWidth: true
            spacing: 4
            Repeater {
                model: panel.searchResults
                delegate: StudioButton {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData.name
                        + (modelData.admin1 ? (" · " + modelData.admin1) : "")
                        + (modelData.country ? (" (" + modelData.country + ")") : "")
                    onClicked: panel.applyCity(modelData)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.weather.latitude", null, "Latitude") }
                StudioPropertyInput {
                    Layout.fillWidth: true
                    enabled: panel.editable
                    text: String(panel.prefs.lat)
                    onEditingFinished: {
                        const v = WeatherLogic.normalizeLat(text)
                        if (v !== undefined) panel.setSetting("lat", v)
                        else text = String(panel.prefs.lat)
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.weather.longitude", null, "Longitude") }
                StudioPropertyInput {
                    Layout.fillWidth: true
                    enabled: panel.editable
                    text: String(panel.prefs.lon)
                    onEditingFinished: {
                        const v = WeatherLogic.normalizeLon(text)
                        if (v !== undefined) panel.setSetting("lon", v)
                        else text = String(panel.prefs.lon)
                    }
                }
            }
        }

        StudioSmallText {
            visible: !!(panel.weatherSvc && panel.weatherSvc.workerMissing)
            theme: panel.editorColors
            text: panel.tr("studio.weather.workerHint", null, "Compile le worker Tenor une fois avec : ./modules/weather/build-tenor.sh")
        }
    }

    StudioFold {
        title: panel.tr("studio.weather.displayFold", null, "Affichage & rafraîchissement")
        expanded: true
        Layout.fillWidth: true

        StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.weather.units", null, "Unités") }
        StudioComboBox {
            id: unitsCombo
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            readonly property var ids: ["metric", "imperial"]
            model: [
                panel.tr("studio.weather.unitsMetric", null, "Métrique (°C, km/h)"),
                panel.tr("studio.weather.unitsImperial", null, "Impérial (°F, mph)")
            ]
            Binding {
                target: unitsCombo
                property: "currentIndex"
                value: Math.max(0, unitsCombo.ids.indexOf(panel.prefs.units))
            }
            onActivated: panel.setSetting("units", ids[currentIndex])
        }

        StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.weather.displayMode", null, "Disposition") }
        StudioComboBox {
            id: displayModeCombo
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            readonly property var ids: ["auto", "current", "hourly", "daily"]
            model: [
                panel.tr("studio.weather.modeAuto", null, "Automatique (adaptatif)"),
                panel.tr("studio.weather.modeCurrent", null, "Actuel uniquement"),
                panel.tr("studio.weather.modeHourly", null, "Actuel + Heures"),
                panel.tr("studio.weather.modeDaily", null, "Actuel + Jours")
            ]
            Binding {
                target: displayModeCombo
                property: "currentIndex"
                value: Math.max(0, displayModeCombo.ids.indexOf(panel.prefs.displayMode))
            }
            onActivated: panel.setSetting("displayMode", ids[currentIndex])
        }

        StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.weather.hourlyStyle", null, "Style des prévisions horaires") }
        StudioComboBox {
            id: hourlyStyleCombo
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            readonly property var ids: ["bars", "gradient"]
            model: [
                panel.tr("studio.weather.hourlyBars", null, "Barres graduées"),
                panel.tr("studio.weather.hourlyGradient", null, "Barre dégradée")
            ]
            Binding {
                target: hourlyStyleCombo
                property: "currentIndex"
                value: Math.max(0, hourlyStyleCombo.ids.indexOf(panel.prefs.hourlyStyle))
            }
            onActivated: panel.setSetting("hourlyStyle", ids[currentIndex])
        }

        StudioFieldLabel { theme: panel.editorColors; text: panel.tr("studio.weather.refreshInterval", null, "Intervalle de mise à jour") }
        StudioComboBox {
            id: refreshCombo
            Layout.fillWidth: true
            popupZoom: panel.win ? panel.win.uiScale : 1
            enabled: panel.editable
            readonly property var vals: WeatherLogic.REFRESH_INTERVALS
            model: vals.map(m => panel.tr("studio.weather.everyMinutes", { minutes: m }, "Toutes les " + m + " min"))
            Binding {
                target: refreshCombo
                property: "currentIndex"
                value: Math.max(0, refreshCombo.vals.indexOf(panel.prefs.refreshMinutes))
            }
            onActivated: panel.setSetting("refreshMinutes", vals[currentIndex])
        }

        StudioSwitch {
            text: panel.tr("studio.weather.showDetails", null, "Afficher vent et humidité")
            enabled: panel.editable
            checked: panel.prefs.showDetails
            onToggled: panel.setSetting("showDetails", checked)
        }
        StudioSwitch {
            text: panel.tr("studio.weather.showApparent", null, "Afficher la température ressentie")
            enabled: panel.editable
            checked: panel.prefs.showApparent
            onToggled: panel.setSetting("showApparent", checked)
        }
        StudioSwitch {
            text: panel.tr("studio.weather.showAmbientTint", null, "Teinte d’ambiance selon la météo")
            enabled: panel.editable
            checked: panel.prefs.showAmbientTint
            onToggled: panel.setSetting("showAmbientTint", checked)
        }
    }
}
