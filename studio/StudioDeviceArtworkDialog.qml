import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "StudioPalette.js" as StudioPalette

// Modal dialog to search online, download by URL, pick a local file, or reset a device's artwork.
// Respects Studio global zoom (popupZoom / uiScale) identically to StudioProfileDialog.
Popup {
    id: dlg
    objectName: "studioDeviceArtworkDialog"
    parent: Overlay.overlay
    modal: true
    focus: true
    property real popupZoom: 1
    readonly property real uiScale: Math.max(0.75, Math.min(2.0, Number.isFinite(popupZoom) ? popupZoom : 1))
    width: Math.min(Math.round(860 * uiScale), Math.max(420, (Overlay.overlay ? Overlay.overlay.width : 960) - 32))
    height: Math.min(Math.round(640 * uiScale), Math.max(360, (Overlay.overlay ? Overlay.overlay.height : 720) - 32))
    padding: 0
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
        Qt.callLater(function() { searchField.forceActiveFocus() })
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

    Overlay.modal: Rectangle {
        color: "#88000000"
    }

    background: Rectangle {
        radius: Math.max(10, Math.round(12 * dlg.uiScale))
        color: dlg.colors.panel
        border.width: 1
        border.color: dlg.colors.border
    }

    contentItem: Item {
        id: dlgContentHost
        clip: true

        ColumnLayout {
            x: 0; y: 0
            transformOrigin: Item.TopLeft
            width: Math.max(1, dlgContentHost.width / dlg.uiScale)
            height: Math.max(1, dlgContentHost.height / dlg.uiScale)
            scale: dlg.uiScale
            spacing: 0

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 18
                spacing: 12

                // Header (draggable)
                Item {
                    Layout.fillWidth: true
                    implicitHeight: deviceArtHeaderRow.implicitHeight
                    StudioDialogDragHandle {
                        anchors.fill: parent
                        dialog: dlg
                    }
                    RowLayout {
                        id: deviceArtHeaderRow
                        anchors.fill: parent; spacing: 10
                        Text {
                            Layout.fillWidth: true
                            text: dlg.tr("studio.deviceArt.title", { name: dlg.deviceTitle }, "Visuel · " + dlg.deviceTitle)
                            font.pixelSize: 17; font.bold: true
                            color: dlg.colors.text
                            elide: Text.ElideRight; textFormat: Text.PlainText
                        }
                        StudioButton {
                            implicitWidth: 34; implicitHeight: 34; text: "×"; font.pixelSize: 16
                            onClicked: dlg.close()
                        }
                    }
                }

                // Online search bar
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    TextField {
                        id: searchField
                        Layout.fillWidth: true; implicitHeight: 38; font.pixelSize: 14
                        color: dlg.colors.text; placeholderTextColor: dlg.colors.muted
                        placeholderText: dlg.tr("studio.deviceArt.searchPlaceholder", null, "Ex. Elgato Stream Deck XL, Corsair Xeneon Edge…")
                        background: StudioControlBackground { owner: parent; ink: dlg.colors; down: false; focused: parent.activeFocus; radius: 8 }
                        onAccepted: dlg.runSearch()
                    }
                    StudioButton {
                        implicitHeight: 38; font.pixelSize: 13; highlighted: true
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
                    font.pixelSize: 13; color: dlg.colors.muted; textFormat: Text.PlainText
                    text: dlg.statusMessage
                }

                // Results grid (3 larger cards per row for clear visibility)
                ScrollView {
                    id: resultsScroll
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    GridLayout {
                        width: Math.max(240, resultsScroll.availableWidth - 10)
                        columns: 3
                        columnSpacing: 10
                        rowSpacing: 10

                        Repeater {
                            model: dlg.searchResults
                            delegate: Rectangle {
                                id: resCard
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: 168
                                radius: 10
                                color: resMa.containsMouse ? dlg.colors.hover : dlg.colors.surface
                                border.width: resMa.containsMouse ? 1.5 : 1
                                border.color: resMa.containsMouse ? dlg.colors.accent : dlg.colors.border
                                clip: true

                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 8; spacing: 6
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.fillHeight: true; radius: 7; color: "#0e121b"; clip: true
                                        Image {
                                            anchors.fill: parent; anchors.margins: 8
                                            source: String(resCard.modelData.thumbUrl || resCard.modelData.imageUrl || "")
                                            sourceSize: Qt.size(320, 240)
                                            fillMode: Image.PreserveAspectFit
                                            asynchronous: true
                                            smooth: true
                                        }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true; spacing: 6
                                        Text {
                                            Layout.fillWidth: true
                                            text: String(resCard.modelData.title || resCard.modelData.source || "")
                                            font.pixelSize: 12; font.weight: Font.Medium
                                            color: dlg.colors.text
                                            elide: Text.ElideRight; textFormat: Text.PlainText
                                        }
                                        Text {
                                            visible: !!resCard.modelData.source
                                            text: String(resCard.modelData.source || "")
                                            font.pixelSize: 10; font.bold: true
                                            color: dlg.colors.muted
                                            textFormat: Text.PlainText
                                        }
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
                    Layout.fillWidth: true; spacing: 8
                    TextField {
                        id: urlField
                        Layout.fillWidth: true; implicitHeight: 36; font.pixelSize: 13
                        color: dlg.colors.text; placeholderTextColor: dlg.colors.muted
                        placeholderText: dlg.tr("studio.deviceArt.urlPlaceholder", null, "Ou coller l'URL directe d'une image (https://…)")
                        background: StudioControlBackground { owner: parent; ink: dlg.colors; down: false; focused: parent.activeFocus; radius: 8 }
                        onAccepted: dlg.applyUrl(text)
                    }
                    StudioButton {
                        implicitHeight: 36; font.pixelSize: 13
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
                        implicitHeight: 36; font.pixelSize: 13
                        enabled: !dlg.busy
                        text: dlg.tr("studio.deviceArt.localFileBtn", null, "Fichier local…")
                        onClicked: dlg.pickLocalFile()
                    }
                    Item { Layout.fillWidth: true }
                    StudioButton {
                        implicitHeight: 36; font.pixelSize: 13
                        enabled: !dlg.busy
                        text: dlg.tr("studio.deviceArt.resetBtn", null, "Visuel par défaut")
                        onClicked: dlg.resetToDefault()
                    }
                }
            }
        }
    }
}
