import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "StudioPalette.js" as StudioPalette

// Modal dialog to search online, download by URL, pick a local file, or reset a device's artwork.
Dialog {
    id: dlg
    objectName: "studioDeviceArtworkDialog"
    modal: true
    anchors.centerIn: Overlay.overlay
    width: Math.min(620, parent ? parent.width - 40 : 620)
    height: Math.min(540, parent ? parent.height - 40 : 540)
    padding: 16
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    property var deviceEntry: null
    property var sdRuntime: null
    property var i18n: null
    property bool searching: false
    property bool busy: false
    property bool autoRemoveBg: true
    property string statusMessage: ""
    property var searchResults: []

    readonly property var colors: StudioPalette.forItem(dlg)
    readonly property string deviceKey: deviceEntry ? String(deviceEntry.name || "") : ""
    readonly property string deviceTitle: deviceEntry ? String(deviceEntry.label || deviceEntry.name || "") : ""
    readonly property string defaultQuery: {
        if (!deviceEntry) return ""
        if (deviceEntry.deviceKind === "streamdeck") {
            const m = String(deviceEntry.sdModel || "").toLowerCase()
            if (m === "xl") return "Elgato Stream Deck XL"
            if (m === "plus") return "Elgato Stream Deck Plus"
            if (m === "mini") return "Elgato Stream Deck Mini"
            if (m === "neo") return "Elgato Stream Deck Neo"
            return "Elgato Stream Deck MK.2"
        }
        return String(deviceEntry.model || deviceEntry.label || "Monitor")
    }

    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    function openForDevice(entry) {
        deviceEntry = entry
        searchResults = []
        statusMessage = ""
        searching = false
        busy = false
        searchField.text = defaultQuery
        urlField.text = ""
        open()
    }

    function runSearch() {
        const q = searchField.text.trim()
        if (!q || !sdRuntime || typeof sdRuntime.searchDeviceArtwork !== "function" || searching) return
        searching = true
        statusMessage = tr("studio.deviceArt.searching", null, "Recherche en ligne…")
        searchResults = []
        sdRuntime.searchDeviceArtwork(q, function(ok, results, err) {
            dlg.searching = false
            if (ok && Array.isArray(results) && results.length > 0) {
                dlg.searchResults = results
                dlg.statusMessage = dlg.tr("studio.deviceArt.resultsCount", { count: results.length }, results.length + " visuel(s) trouvé(s) — clique sur un visuel pour l'appliquer.")
            } else {
                dlg.searchResults = []
                dlg.statusMessage = err
                    ? dlg.tr("studio.deviceArt.searchError", { error: err }, "Recherche indisponible (" + err + "). Tu peux coller une URL ou choisir un fichier local.")
                    : dlg.tr("studio.deviceArt.noResults", null, "Aucun résultat trouvé. Essaie d'autres mots-clés, colle une URL ou choisis un fichier local.")
            }
        })
    }

    function applyUrl(url) {
        const clean = String(url || "").trim()
        if (!clean || !deviceKey || !sdRuntime || typeof sdRuntime.downloadDeviceArtwork !== "function" || busy) return
        busy = true
        statusMessage = tr("studio.deviceArt.downloading", null, "Téléchargement du visuel…")
        sdRuntime.downloadDeviceArtwork(deviceKey, clean, function(ok, err) {
            dlg.busy = false
            if (ok) dlg.close()
            else dlg.statusMessage = dlg.tr("studio.deviceArt.downloadError", { error: err || "" }, "Téléchargement impossible : " + (err || "erreur réseau"))
        }, dlg.autoRemoveBg)
    }

    function pickLocalFile() {
        if (!deviceKey || !sdRuntime || typeof sdRuntime.pickImageWithCallback !== "function" || busy) return
        sdRuntime.pickImageWithCallback("", function(chosenPath) {
            if (!chosenPath || !sdRuntime || typeof sdRuntime.setDeviceArtworkFile !== "function") return
            dlg.busy = true
            sdRuntime.setDeviceArtworkFile(dlg.deviceKey, chosenPath, function(ok, err) {
                dlg.busy = false
                if (ok) dlg.close()
                else dlg.statusMessage = err || "Erreur fichier"
            }, dlg.autoRemoveBg)
        })
    }

    function resetToDefault() {
        if (!deviceKey || !sdRuntime || typeof sdRuntime.clearDeviceArtwork !== "function" || busy) return
        busy = true
        sdRuntime.clearDeviceArtwork(deviceKey, function(_ok) {
            dlg.busy = false
            dlg.close()
        })
    }

    background: Rectangle {
        radius: 12
        color: dlg.colors.panel
        border.width: 1
        border.color: dlg.colors.border
    }

    contentItem: ColumnLayout {
        spacing: 10

        // Header
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            StudioHeading {
                Layout.fillWidth: true
                theme: dlg.colors
                text: dlg.tr("studio.deviceArt.title", { name: dlg.deviceTitle }, "Visuel · " + dlg.deviceTitle)
            }
            StudioButton {
                implicitWidth: 30; implicitHeight: 30; text: "×"; font.pixelSize: 14
                onClicked: dlg.close()
            }
        }

        // Online search bar
        RowLayout {
            Layout.fillWidth: true; spacing: 6
            TextField {
                id: searchField
                Layout.fillWidth: true; implicitHeight: 34; font.pixelSize: 13
                color: dlg.colors.text; placeholderTextColor: dlg.colors.muted
                placeholderText: dlg.tr("studio.deviceArt.searchPlaceholder", null, "Ex. Elgato Stream Deck XL, Corsair Xeneon Edge…")
                background: StudioControlBackground { owner: parent; ink: dlg.colors; down: false; focused: parent.activeFocus; radius: 8 }
                onAccepted: dlg.runSearch()
            }
            StudioButton {
                implicitHeight: 34; highlighted: true
                enabled: !dlg.searching && !dlg.busy && searchField.text.trim().length > 0
                text: dlg.searching
                    ? dlg.tr("studio.deviceArt.searchingBtn", null, "Recherche…")
                    : dlg.tr("studio.deviceArt.searchBtn", null, "Rechercher")
                onClicked: dlg.runSearch()
            }
        }

        Text {
            visible: dlg.statusMessage.length > 0
            Layout.fillWidth: true; wrapMode: Text.WordWrap
            font.pixelSize: 12; color: dlg.colors.muted; textFormat: Text.PlainText
            text: dlg.statusMessage
        }

        // Results grid
        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            GridLayout {
                width: Math.max(200, parent.width - 12)
                columns: 4
                columnSpacing: 8
                rowSpacing: 8

                Repeater {
                    model: dlg.searchResults
                    delegate: Rectangle {
                        id: resCard
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 112
                        radius: 8
                        color: resMa.containsMouse ? dlg.colors.hover : dlg.colors.surface
                        border.width: resMa.containsMouse ? 1.5 : 1
                        border.color: resMa.containsMouse ? dlg.colors.accent : dlg.colors.border
                        clip: true

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 6; spacing: 4
                            Rectangle {
                                Layout.fillWidth: true; Layout.fillHeight: true; radius: 5; color: "#0e121b"; clip: true
                                Image {
                                    anchors.fill: parent; anchors.margins: 3
                                    source: String(resCard.modelData.thumbUrl || resCard.modelData.imageUrl || "")
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    smooth: true
                                }
                            }
                            Text {
                                Layout.fillWidth: true
                                text: String(resCard.modelData.title || resCard.modelData.source || "")
                                font.pixelSize: 10; color: dlg.colors.muted
                                elide: Text.ElideRight; textFormat: Text.PlainText
                            }
                        }

                        MouseArea {
                            id: resMa
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            enabled: !dlg.busy
                            onClicked: dlg.applyUrl(resCard.modelData.imageUrl)
                        }
                    }
                }
            }
        }

        // Direct image URL fallback
        RowLayout {
            Layout.fillWidth: true; spacing: 6
            TextField {
                id: urlField
                Layout.fillWidth: true; implicitHeight: 32; font.pixelSize: 12
                color: dlg.colors.text; placeholderTextColor: dlg.colors.muted
                placeholderText: dlg.tr("studio.deviceArt.urlPlaceholder", null, "Ou coller l'URL directe d'une image (https://…)")
                background: StudioControlBackground { owner: parent; ink: dlg.colors; down: false; focused: parent.activeFocus; radius: 7 }
                onAccepted: dlg.applyUrl(text)
            }
            StudioButton {
                implicitHeight: 32; font.pixelSize: 12
                enabled: !dlg.busy && urlField.text.trim().indexOf("http") === 0
                text: dlg.tr("studio.deviceArt.downloadBtn", null, "Télécharger")
                onClicked: dlg.applyUrl(urlField.text)
            }
        }

        // Auto background removal toggle
        StudioSwitch {
            Layout.fillWidth: true
            text: dlg.tr("studio.deviceArt.removeBg", null, "Supprimer automatiquement le fond uni (détourage)")
            checked: dlg.autoRemoveBg
            onToggled: dlg.autoRemoveBg = checked
        }

        // Local file + Reset footer
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            StudioButton {
                implicitHeight: 32; font.pixelSize: 12
                enabled: !dlg.busy
                text: dlg.tr("studio.deviceArt.localFileBtn", null, "Fichier local…")
                onClicked: dlg.pickLocalFile()
            }
            Item { Layout.fillWidth: true }
            StudioButton {
                implicitHeight: 32; font.pixelSize: 12
                enabled: !dlg.busy
                text: dlg.tr("studio.deviceArt.resetBtn", null, "Visuel par défaut")
                onClicked: dlg.resetToDefault()
            }
        }
    }
}
