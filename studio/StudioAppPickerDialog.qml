import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "StudioPalette.js" as StudioPalette

Dialog {
    id: dlg
    objectName: "studioAppPickerDialog"
    parent: Overlay.overlay
    modal: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    property var coreDaemon: null
    property var i18n: null
    property real popupZoom: 1.0
    property bool allowApplyMeta: true
    property bool applyNameAndIcon: true
    property bool prefer64: false
    property int targetIconPx: 0

    readonly property var colors: StudioPalette.forItem(dlg)
    readonly property real uiZoom: Math.max(0.75, Math.min(2.0, Number.isFinite(popupZoom) ? popupZoom : 1.0))

    property var allApps: []
    property bool loading: false
    property string errorText: ""
    property string searchQuery: ""
    property string activeCategory: "all"
    property var selectedApp: null
    property var _onSelectedCallback: null

    signal appSelected(var app, bool applyMeta)

    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    readonly property var categoryDefs: [
        { id: "all",       label: tr("studio.appPicker.catAll", null, "Toutes") },
        { id: "internet",  label: tr("studio.appPicker.catInternet", null, "Internet") },
        { id: "media",     label: tr("studio.appPicker.catMedia", null, "Multimédia") },
        { id: "games",     label: tr("studio.appPicker.catGames", null, "Jeux") },
        { id: "dev",       label: tr("studio.appPicker.catDev", null, "Développement") },
        { id: "office",    label: tr("studio.appPicker.catOffice", null, "Bureautique") },
        { id: "system",    label: tr("studio.appPicker.catSystem", null, "Système") },
        { id: "utilities", label: tr("studio.appPicker.catUtilities", null, "Utilitaires") }
    ]

    readonly property var filteredApps: {
        const list = Array.isArray(allApps) ? allApps : []
        const q = String(searchQuery || "").trim().toLowerCase()
        const cat = activeCategory
        const out = []
        for (let i = 0; i < list.length; ++i) {
            const a = list[i]
            if (!a) continue
            if (cat !== "all" && String(a.category || "utilities") !== cat) continue
            if (q.length > 0) {
                const hay = (String(a.name || "") + " " + String(a.comment || "") + " " + String(a.exec || "") + " " + String(a.keywords || "") + " " + String(a.categories || "")).toLowerCase()
                if (hay.indexOf(q) < 0) continue
            }
            out.push(a)
        }
        return out
    }

    function pickBestIconPath(app, targetPx, use64) {
        if (!app) return ""
        const v = (app.iconVariants && typeof app.iconVariants === "object") ? app.iconVariants : ({})
        let order
        if (use64) {
            order = ["64", "128", "scalable", "48", "256"]
        } else if (targetPx > 0 && targetPx <= 56) {
            order = ["48", "64", "scalable", "128", "256"]
        } else if (targetPx > 0 && targetPx <= 84) {
            order = ["64", "128", "scalable", "48", "256"]
        } else if (targetPx > 0 && targetPx <= 156) {
            order = ["128", "scalable", "256", "64", "48"]
        } else {
            order = ["scalable", "256", "128", "64", "48"]
        }
        for (let i = 0; i < order.length; ++i) {
            const p = v[order[i]]
            if (typeof p === "string" && p.length > 0) return p
        }
        if (use64 && app.icon64Path) return String(app.icon64Path)
        return String(app.iconPath || app.icon64Path || "")
    }

    function openPicker(options, callback) {
        const opts = (options && typeof options === "object") ? options : {}
        allowApplyMeta = opts.allowApplyMeta !== false
        applyNameAndIcon = opts.applyNameAndIcon !== false
        prefer64 = opts.prefer64 === true
        targetIconPx = Number.isFinite(Number(opts.targetPx)) ? Math.max(0, Math.round(Number(opts.targetPx))) : 0
        _onSelectedCallback = typeof callback === "function" ? callback : null
        selectedApp = null
        searchQuery = ""
        activeCategory = "all"
        open()
        loadApps(false)
        Qt.callLater(function() { if (searchField) searchField.forceActiveFocus() })
    }

    function loadApps(forceRefresh) {
        if (!coreDaemon || typeof coreDaemon.rpcCall !== "function") {
            errorText = tr("studio.appPicker.coreUnavailable", null, "Service natif edgedeck-core indisponible.")
            loading = false
            return
        }
        loading = true
        errorText = ""
        const loc = (i18n && i18n.effectiveLocale) ? String(i18n.effectiveLocale) : ""
        coreDaemon.rpcCall("hal.apps.list", { locale: loc, forceRefresh: forceRefresh === true }, function(resp) {
            dlg.loading = false
            const res = resp && resp.result ? resp.result : resp
            if (res && res.ok && Array.isArray(res.apps)) {
                dlg.allApps = res.apps
                dlg.errorText = ""
            } else {
                dlg.errorText = tr("studio.appPicker.loadError", null, "Impossible de lister les applications installées.")
            }
        })
    }

    function confirmSelection(appObj) {
        const base = appObj || selectedApp
        if (!base) return
        const resolvedIcon = pickBestIconPath(base, targetIconPx, prefer64)
        const chosen = Object.assign({}, base, { resolvedIconPath: resolvedIcon })
        const applyMeta = allowApplyMeta && applyNameAndIcon
        const cb = _onSelectedCallback
        _onSelectedCallback = null
        close()
        appSelected(chosen, applyMeta)
        if (cb) cb(chosen, applyMeta)
    }

    width: Math.min(820, Overlay.overlay ? Math.max(520, Overlay.overlay.width - 48) : 820)
    height: Math.min(620, Overlay.overlay ? Math.max(420, Overlay.overlay.height - 48) : 620)
    padding: 0
    scale: uiZoom

    background: Rectangle {
        radius: 12
        color: dlg.colors.panel
        border.width: 1
        border.color: dlg.colors.border
    }

    contentItem: ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Header (draggable)
        Item {
            Layout.fillWidth: true
            Layout.margins: 14
            Layout.bottomMargin: 10
            implicitHeight: appPickerHeaderRow.implicitHeight
            StudioDialogDragHandle {
                anchors.fill: parent
                dialog: dlg
            }
            RowLayout {
                id: appPickerHeaderRow
                anchors.fill: parent
                spacing: 10

                Text {
                    Layout.fillWidth: true
                    text: dlg.tr("studio.appPicker.title", null, "Applications installées")
                    color: dlg.colors.text
                    font.pixelSize: 18
                    font.bold: true
                    textFormat: Text.PlainText
                }

                Rectangle {
                    implicitWidth: countTxt.implicitWidth + 14
                    implicitHeight: 22
                    radius: 11
                    color: dlg.colors.surface
                    border.width: 1
                    border.color: dlg.colors.border
                    Text {
                        id: countTxt
                        anchors.centerIn: parent
                        text: String(dlg.filteredApps.length)
                        color: dlg.colors.muted
                        font.pixelSize: 11
                        font.bold: true
                        textFormat: Text.PlainText
                    }
                }

                StudioButton {
                    text: dlg.tr("studio.appPicker.refresh", null, "Actualiser")
                    enabled: !dlg.loading
                    onClicked: dlg.loadApps(true)
                }

                StudioButton {
                    text: "×"
                    implicitWidth: 32
                    onClicked: dlg.close()
                }
            }
        }

        // Search + category filters
        ColumnLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 14
            Layout.rightMargin: 14
            Layout.bottomMargin: 10
            spacing: 8

            TextField {
                id: searchField
                objectName: "appPickerSearchField"
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                text: dlg.searchQuery
                onTextChanged: dlg.searchQuery = text
                placeholderText: dlg.tr("studio.appPicker.searchPlaceholder", null, "Rechercher une application (nom, commande, catégorie)…")
                selectByMouse: true
                color: dlg.colors.text
                placeholderTextColor: dlg.colors.muted
                selectionColor: dlg.colors.accent
                selectedTextColor: dlg.colors.onAccent
                font.pixelSize: 13
                background: StudioControlBackground { owner: searchField; ink: dlg.colors; down: false; focused: searchField.activeFocus; radius: 8 }
            }

            Flow {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: dlg.categoryDefs
                    delegate: Rectangle {
                        id: catPill
                        required property var modelData
                        readonly property bool active: dlg.activeCategory === modelData.id
                        implicitWidth: catLbl.implicitWidth + 18
                        implicitHeight: 26
                        radius: 13
                        color: active ? dlg.colors.selected : (catMouse.containsMouse ? dlg.colors.hover : dlg.colors.surface)
                        border.width: 1
                        border.color: active ? dlg.colors.accent : dlg.colors.border
                        Text {
                            id: catLbl
                            anchors.centerIn: parent
                            text: catPill.modelData.label
                            color: catPill.active ? dlg.colors.accentText : dlg.colors.text
                            font.pixelSize: 12
                            font.bold: catPill.active
                            textFormat: Text.PlainText
                        }
                        MouseArea {
                            id: catMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: dlg.activeCategory = catPill.modelData.id
                        }
                    }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: dlg.colors.border }

        // Applications grid
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            GridView {
                id: appsGrid
                objectName: "appPickerGrid"
                anchors.fill: parent
                anchors.margins: 12
                clip: true
                readonly property int cols: Math.max(2, Math.floor(width / 156))
                cellWidth: Math.floor(width / cols)
                cellHeight: 112
                model: dlg.filteredApps
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Item {
                    id: appCell
                    required property var modelData
                    width: appsGrid.cellWidth
                    height: appsGrid.cellHeight
                    readonly property bool isSelected: !!(dlg.selectedApp && dlg.selectedApp.id === modelData.id)

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 5
                        radius: 10
                        color: appCell.isSelected ? dlg.colors.selected
                            : (cellMouse.containsMouse ? dlg.colors.hover : dlg.colors.bg)
                        border.width: appCell.isSelected ? 1.5 : 1
                        border.color: appCell.isSelected ? dlg.colors.accent
                            : (cellMouse.containsMouse ? dlg.colors.accent : dlg.colors.border)

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 5

                            Item {
                                Layout.alignment: Qt.AlignHCenter
                                width: 40; height: 40
                                readonly property string previewIcon: dlg.pickBestIconPath(appCell.modelData, dlg.targetIconPx, dlg.prefer64)
                                readonly property bool hasRealIcon: previewIcon.length > 0

                                Image {
                                    anchors.fill: parent
                                    visible: parent.hasRealIcon
                                    source: parent.hasRealIcon ? ("file://" + parent.previewIcon) : ""
                                    sourceSize: Qt.size(80, 80)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    smooth: true
                                }

                                Image {
                                    id: fallbackAppIcon
                                    anchors.centerIn: parent
                                    width: 28; height: 28
                                    source: Qt.resolvedUrl("icons/pages/apps.svg")
                                    sourceSize: Qt.size(56, 56)
                                    fillMode: Image.PreserveAspectFit
                                    visible: false
                                }

                                MultiEffect {
                                    anchors.fill: fallbackAppIcon
                                    visible: !parent.hasRealIcon
                                    source: fallbackAppIcon
                                    colorization: 1.0
                                    colorizationColor: appCell.isSelected ? dlg.colors.accentText : dlg.colors.muted
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: String(appCell.modelData.name || "")
                                color: appCell.isSelected ? dlg.colors.accentText : dlg.colors.text
                                font.pixelSize: 12
                                font.bold: true
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }

                            Text {
                                Layout.fillWidth: true
                                text: String(appCell.modelData.exec || "")
                                color: dlg.colors.muted
                                font.pixelSize: 10
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }
                        }

                        MouseArea {
                            id: cellMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: dlg.selectedApp = appCell.modelData
                            onDoubleClicked: dlg.confirmSelection(appCell.modelData)
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: dlg.loading
                text: dlg.tr("studio.appPicker.loading", null, "Analyse des applications installées…")
                color: dlg.colors.muted
                font.pixelSize: 14
                textFormat: Text.PlainText
            }

            Text {
                anchors.centerIn: parent
                visible: !dlg.loading && dlg.errorText.length > 0
                text: dlg.errorText
                color: dlg.colors.muted
                font.pixelSize: 13
                textFormat: Text.PlainText
            }

            Text {
                anchors.centerIn: parent
                visible: !dlg.loading && dlg.errorText.length === 0 && dlg.filteredApps.length === 0
                text: dlg.tr("studio.appPicker.empty", null, "Aucune application trouvée.")
                color: dlg.colors.muted
                font.pixelSize: 13
                textFormat: Text.PlainText
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: dlg.colors.border }

        // Footer
        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 12
            spacing: 10

            StudioSwitch {
                visible: dlg.allowApplyMeta
                checked: dlg.applyNameAndIcon
                text: dlg.tr("studio.appPicker.applyMeta", null, "Appliquer aussi le nom et l’icône")
                onToggled: dlg.applyNameAndIcon = checked
            }

            Item { Layout.fillWidth: true }

            StudioButton {
                text: dlg.tr("studio.accounts.cancel", null, "Annuler")
                onClicked: dlg.close()
            }

            StudioButton {
                objectName: "appPickerConfirmButton"
                highlighted: true
                enabled: dlg.selectedApp !== null
                text: dlg.tr("studio.appPicker.choose", null, "Choisir")
                onClicked: dlg.confirmSelection(dlg.selectedApp)
            }
        }
    }
}
