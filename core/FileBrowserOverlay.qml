import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design" as Design

// Reusable Core File/Folder Browser Overlay (Design System).
// Mounted once in DeckCanvas (touch fullscreen PanelWindow) and once in StudioWindow.
Item {
    id: overlay
    required property var browserService
    required property var theme
    property var i18n: null
    property string targetName: "deck"   // "deck" | "studio"
    property real uiScale: 1.0

    readonly property bool isOpen: !!browserService && browserService.opened && browserService.target === targetName
    visible: isOpen
    enabled: isOpen
    anchors.fill: parent
    z: 95

    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    function tr(key, params, fallbackText) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    function shortcutLabel(item) {
        if (!item) return ""
        const k = item.key || ""
        if (k === "home") return tr("fileBrowser.shortcutHome", null, "Accueil")
        if (k === "pictures") return tr("fileBrowser.shortcutPictures", null, "Images")
        if (k === "music") return tr("fileBrowser.shortcutMusic", null, "Musique")
        if (k === "downloads") return tr("fileBrowser.shortcutDownloads", null, "Téléchargements")
        if (k === "documents") return tr("fileBrowser.shortcutDocuments", null, "Documents")
        return item.label || item.path || ""
    }

    function formatSize(bytes) {
        const b = Number(bytes) || 0
        if (b < 1024) return b + " o"
        if (b < 1024 * 1024) return Math.round(b / 1024) + " Ko"
        return (b / (1024 * 1024)).toFixed(1) + " Mo"
    }

    function formatModified(ms) {
        const n = Number(ms) || 0
        if (n <= 0) return "—"
        const d = new Date(n)
        if (isNaN(d.getTime())) return "—"
        const pad = v => (v < 10 ? ("0" + v) : String(v))
        return pad(d.getDate()) + "/" + pad(d.getMonth() + 1) + "/" + d.getFullYear() + " " + pad(d.getHours()) + ":" + pad(d.getMinutes())
    }

    function entryTypeLabel(entry) {
        if (!entry) return ""
        if (entry.isDir) return tr("fileBrowser.typeFolder", null, "Dossier")
        const ext = String(entry.ext || "").replace(".", "").toUpperCase()
        return ext.length > 0 ? ext : tr("fileBrowser.typeFile", null, "Fichier")
    }

    function fontPx(base) {
        return Math.max(10, Math.round(base * uiScale))
    }

    readonly property color panelCol: theme && theme.panel ? theme.panel : "#131926"
    readonly property color surfaceCol: theme && theme.surface ? theme.surface : "#1b2333"
    readonly property color accentCol: theme && theme.accent ? theme.accent : "#7c6bff"
    readonly property color borderCol: theme && theme.border ? theme.border : "#2a3448"
    readonly property color textCol: theme && theme.text ? theme.text : "#e8edf5"
    readonly property color mutedCol: theme && theme.muted ? theme.muted : "#8c96aa"
    readonly property bool showSidebar: card.width >= 520
    readonly property bool compactDeck: height < 440

    property bool editingPath: false
    property bool filterMenuOpen: false

    function filterOptionLabel(opt) {
        if (!opt) return ""
        if (opt.label && opt.label.length > 0) return opt.label
        const k = opt.key || ""
        const exts = Array.isArray(opt.extensions) ? opt.extensions : []
        const extTxt = exts.length > 0
            ? (" (" + exts.slice(0, 4).map(e => "*" + e).join(", ") + (exts.length > 4 ? "…" : "") + ")")
            : ""
        if (k === "all") return tr("fileBrowser.filterAllFiles", null, "Tous les fichiers (*)")
        if (k === "images") return tr("fileBrowser.filterImages", null, "Images") + extTxt
        if (k === "images_svg") return tr("fileBrowser.filterImagesSvg", null, "Images & SVG") + extTxt
        if (k === "images_jpg_png") return tr("fileBrowser.filterImagesJpgPng", null, "Images JPG / PNG") + extTxt
        if (k === "playlists") return tr("fileBrowser.filterPlaylists", null, "Playlists") + extTxt
        if (k === "audio") return tr("fileBrowser.filterAudio", null, "Fichiers audio") + extTxt
        return tr("fileBrowser.filterMatching", null, "Fichiers compatibles") + extTxt
    }

    function openPathEditor() {
        if (!browserService) return
        editingPath = true
        pathEditInput.text = browserService.currentDir || ""
        Qt.callLater(() => {
            pathEditInput.forceActiveFocus()
            pathEditInput.selectAll()
        })
    }

    function closePathEditor() {
        editingPath = false
        overlay.forceActiveFocus()
    }

    function sortIndicator(col) {
        if (!browserService || browserService.sortBy !== col) return ""
        return browserService.sortAsc ? " ▲" : " ▼"
    }

    function extensionsSummary() {
        if (!browserService || browserService.mode === "folder") return ""
        const exts = browserService.extensions
        if (!Array.isArray(exts) || exts.length === 0) return ""
        return exts.slice(0, 6).map(e => "*" + e).join(", ") + (exts.length > 6 ? "…" : "")
    }

    onIsOpenChanged: {
        if (isOpen) {
            card._hasCustomPos = false
            editingPath = false
            filterMenuOpen = false
            Qt.callLater(() => overlay.forceActiveFocus())
        } else {
            filterMenuOpen = false
        }
    }

    focus: isOpen
    Keys.onEscapePressed: event => {
        event.accepted = true
        if (filterMenuOpen) {
            filterMenuOpen = false
            return
        }
        if (editingPath) {
            closePathEditor()
            return
        }
        if (filterInput.activeFocus && filterInput.text.length > 0) {
            filterInput.text = ""
            if (browserService) browserService.setSearch("")
            overlay.forceActiveFocus()
            return
        }
        if (browserService) browserService.cancel()
    }
    Keys.onReturnPressed: event => {
        if (editingPath || filterInput.activeFocus) return
        if (browserService && confirmBtn.canConfirm) {
            event.accepted = true
            browserService.confirmSelection()
        }
    }
    Keys.onEnterPressed: event => {
        if (editingPath || filterInput.activeFocus) return
        if (browserService && confirmBtn.canConfirm) {
            event.accepted = true
            browserService.confirmSelection()
        }
    }
    Keys.onPressed: event => {
        if (!browserService || !isOpen) return
        if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_L) {
            event.accepted = true
            openPathEditor()
            return
        }
        if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_F) {
            event.accepted = true
            filterInput.forceActiveFocus()
            filterInput.selectAll()
            return
        }
        if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_H) {
            event.accepted = true
            browserService.toggleShowHidden()
            return
        }
        if (event.key === Qt.Key_F5) {
            event.accepted = true
            browserService.refresh()
            return
        }
        if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_Left) {
            event.accepted = true
            browserService.goBack()
            return
        }
        if ((event.modifiers & Qt.AltModifier) && event.key === Qt.Key_Right) {
            event.accepted = true
            browserService.goForward()
            return
        }
        if (event.key === Qt.Key_Backspace && !editingPath && !filterInput.activeFocus) {
            event.accepted = true
            browserService.goParent()
        }
    }

    // Dimmed click-outside backdrop
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.58)
        MouseArea {
            anchors.fill: parent
            onClicked: if (overlay.browserService) overlay.browserService.cancel()
        }
    }

    Rectangle {
        id: card
        property bool _hasCustomPos: false
        property real _dragX: 0
        property real _dragY: 0
        width: Math.min(parent.width - 16, Math.round(880 * overlay.uiScale))
        height: Math.min(parent.height - 16, Math.round(560 * overlay.uiScale))
        x: _hasCustomPos
            ? Math.max(8, Math.min(Math.max(8, parent.width - width - 8), Math.round(_dragX)))
            : Math.round((parent.width - width) / 2)
        y: _hasCustomPos
            ? Math.max(8, Math.min(Math.max(8, parent.height - height - 8), Math.round(_dragY)))
            : Math.round((parent.height - height) / 2)
        radius: 14
        color: Qt.rgba(overlay.panelCol.r, overlay.panelCol.g, overlay.panelCol.b, 0.98)
        border.width: 1
        border.color: overlay.accentCol
        clip: true

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: overlay.compactDeck ? 8 : 12
            spacing: overlay.compactDeck ? 6 : 8

            // TOP HEADER: Draggable title bar + 3-mode view switcher + Hidden files toggle + Close
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Item {
                    id: headerDragHandle
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32

                    RowLayout {
                        anchors.fill: parent
                        spacing: 6
                        Text {
                            text: "⋮⋮"
                            color: headerDragArea.pressed ? overlay.accentCol : overlay.mutedCol
                            opacity: headerDragArea.containsMouse || headerDragArea.pressed ? 0.95 : 0.55
                            font.pixelSize: overlay.fontPx(12)
                            font.bold: true
                            textFormat: Text.PlainText
                        }
                        Text {
                            Layout.fillWidth: true
                            text: (overlay.browserService && overlay.browserService.title)
                                ? overlay.browserService.title
                                : (overlay.browserService && overlay.browserService.mode === "folder"
                                    ? overlay.tr("fileBrowser.titleFolder", null, "Choisir un dossier")
                                    : overlay.tr("fileBrowser.titleFile", null, "Choisir un fichier"))
                            color: overlay.accentCol
                            font.pixelSize: overlay.fontPx(14)
                            font.bold: true
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                    }

                    MouseArea {
                        id: headerDragArea
                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        property real grabOffsetX: 0
                        property real grabOffsetY: 0
                        onPressed: mouse => {
                            const pt = mapToItem(overlay, mouse.x, mouse.y)
                            grabOffsetX = pt.x - card.x
                            grabOffsetY = pt.y - card.y
                            card._dragX = card.x
                            card._dragY = card.y
                            card._hasCustomPos = true
                        }
                        onPositionChanged: mouse => {
                            if (!pressed) return
                            const pt = mapToItem(overlay, mouse.x, mouse.y)
                            card._dragX = pt.x - grabOffsetX
                            card._dragY = pt.y - grabOffsetY
                        }
                        onDoubleClicked: card._hasCustomPos = false
                    }
                }

                // Segmented 3-mode view switcher (Grille | Liste | Détails)
                Rectangle {
                    Layout.preferredHeight: 32
                    implicitWidth: viewModeSegRow.implicitWidth + 6
                    radius: 8
                    color: overlay.surfaceCol
                    border.width: 1
                    border.color: overlay.borderCol

                    Row {
                        id: viewModeSegRow
                        anchors.centerIn: parent
                        spacing: 2

                        Repeater {
                            model: [
                                { id: "grid", key: "fileBrowser.viewGrid", fb: "Grille" },
                                { id: "list", key: "fileBrowser.viewList", fb: "Liste" },
                                { id: "details", key: "fileBrowser.viewDetails", fb: "Détails" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isCur: !!overlay.browserService && overlay.browserService.viewLayout === modelData.id
                                height: 26
                                width: segTxt.implicitWidth + 14
                                radius: 6
                                color: isCur
                                    ? Qt.rgba(overlay.accentCol.r, overlay.accentCol.g, overlay.accentCol.b, 0.24)
                                    : (segBtnArea.containsMouse ? Qt.rgba(overlay.textCol.r, overlay.textCol.g, overlay.textCol.b, 0.08) : "transparent")
                                Text {
                                    id: segTxt
                                    anchors.centerIn: parent
                                    text: overlay.tr(modelData.key, null, modelData.fb)
                                    color: parent.isCur ? overlay.accentCol : overlay.mutedCol
                                    font.pixelSize: overlay.fontPx(11)
                                    font.bold: parent.isCur
                                    textFormat: Text.PlainText
                                }
                                MouseArea {
                                    id: segBtnArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: if (overlay.browserService) overlay.browserService.setViewLayout(modelData.id)
                                }
                            }
                        }
                    }
                }

                // Hidden files toggle
                Rectangle {
                    Layout.preferredHeight: 32
                    implicitWidth: hiddenToggleTxt.implicitWidth + 16
                    radius: 8
                    readonly property bool active: !!overlay.browserService && overlay.browserService.showHidden
                    color: active
                        ? Qt.rgba(overlay.accentCol.r, overlay.accentCol.g, overlay.accentCol.b, 0.22)
                        : (hiddenToggleArea.containsMouse ? Qt.rgba(overlay.textCol.r, overlay.textCol.g, overlay.textCol.b, 0.08) : overlay.surfaceCol)
                    border.width: 1
                    border.color: active ? overlay.accentCol : overlay.borderCol
                    Text {
                        id: hiddenToggleTxt
                        anchors.centerIn: parent
                        text: overlay.tr("fileBrowser.hiddenFiles", null, "Cachés")
                        color: parent.active ? overlay.accentCol : overlay.mutedCol
                        font.pixelSize: overlay.fontPx(11)
                        font.bold: parent.active
                        textFormat: Text.PlainText
                    }
                    MouseArea {
                        id: hiddenToggleArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: overlay.browserService.toggleShowHidden()
                    }
                }

                // Close button
                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    radius: 16
                    color: closeBtnArea.containsMouse ? Qt.rgba(0.94, 0.47, 0.47, 0.22) : overlay.surfaceCol
                    border.width: 1
                    border.color: closeBtnArea.containsMouse ? "#ef7777" : overlay.borderCol
                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        color: closeBtnArea.containsMouse ? "#ef7777" : overlay.textCol
                        font.pixelSize: overlay.fontPx(13)
                        font.bold: true
                        textFormat: Text.PlainText
                    }
                    MouseArea {
                        id: closeBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: overlay.browserService.cancel()
                    }
                }
            }

            // NAVIGATION BAR: Back / Forward / Parent / Refresh + breadcrumbs (or direct path edit) + filter
            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                // Back button
                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 34
                    radius: 8
                    readonly property bool canAct: !!overlay.browserService && overlay.browserService.canGoBack
                    opacity: canAct ? 1.0 : 0.38
                    color: (canAct && backBtnArea.containsMouse)
                        ? Qt.rgba(overlay.accentCol.r, overlay.accentCol.g, overlay.accentCol.b, 0.22)
                        : overlay.surfaceCol
                    border.width: 1
                    border.color: (canAct && backBtnArea.containsMouse) ? overlay.accentCol : overlay.borderCol
                    Text {
                        anchors.centerIn: parent
                        text: "←"
                        color: overlay.textCol
                        font.pixelSize: overlay.fontPx(14)
                        font.bold: true
                        textFormat: Text.PlainText
                    }
                    MouseArea {
                        id: backBtnArea
                        anchors.fill: parent
                        enabled: parent.canAct
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: overlay.browserService.goBack()
                    }
                }

                // Forward button
                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 34
                    radius: 8
                    readonly property bool canAct: !!overlay.browserService && overlay.browserService.canGoForward
                    opacity: canAct ? 1.0 : 0.38
                    color: (canAct && fwdBtnArea.containsMouse)
                        ? Qt.rgba(overlay.accentCol.r, overlay.accentCol.g, overlay.accentCol.b, 0.22)
                        : overlay.surfaceCol
                    border.width: 1
                    border.color: (canAct && fwdBtnArea.containsMouse) ? overlay.accentCol : overlay.borderCol
                    Text {
                        anchors.centerIn: parent
                        text: "→"
                        color: overlay.textCol
                        font.pixelSize: overlay.fontPx(14)
                        font.bold: true
                        textFormat: Text.PlainText
                    }
                    MouseArea {
                        id: fwdBtnArea
                        anchors.fill: parent
                        enabled: parent.canAct
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: overlay.browserService.goForward()
                    }
                }

                // Parent folder button
                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 34
                    radius: 8
                    readonly property bool canUp: !!overlay.browserService && overlay.browserService.parentDir.length > 0
                    opacity: canUp ? 1.0 : 0.38
                    color: (canUp && upBtnArea.containsMouse)
                        ? Qt.rgba(overlay.accentCol.r, overlay.accentCol.g, overlay.accentCol.b, 0.22)
                        : overlay.surfaceCol
                    border.width: 1
                    border.color: (canUp && upBtnArea.containsMouse) ? overlay.accentCol : overlay.borderCol
                    Text {
                        anchors.centerIn: parent
                        text: "↑"
                        color: overlay.textCol
                        font.pixelSize: overlay.fontPx(14)
                        font.bold: true
                        textFormat: Text.PlainText
                    }
                    MouseArea {
                        id: upBtnArea
                        anchors.fill: parent
                        enabled: parent.canUp
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: overlay.browserService.goParent()
                    }
                }

                // Refresh button
                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 34
                    radius: 8
                    color: refreshBtnArea.containsMouse
                        ? Qt.rgba(overlay.accentCol.r, overlay.accentCol.g, overlay.accentCol.b, 0.22)
                        : overlay.surfaceCol
                    border.width: 1
                    border.color: refreshBtnArea.containsMouse ? overlay.accentCol : overlay.borderCol
                    Text {
                        anchors.centerIn: parent
                        text: "↻"
                        color: overlay.textCol
                        font.pixelSize: overlay.fontPx(15)
                        font.bold: true
                        textFormat: Text.PlainText
                    }
                    MouseArea {
                        id: refreshBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (overlay.browserService) overlay.browserService.refresh()
                    }
                }

                // Breadcrumbs strip + direct path editor toggle (Ctrl+L)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    radius: 8
                    color: overlay.surfaceCol
                    border.width: 1
                    border.color: overlay.editingPath ? overlay.accentCol : overlay.borderCol
                    clip: true

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 4
                        spacing: 4

                        TextInput {
                            id: pathEditInput
                            visible: overlay.editingPath
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            verticalAlignment: TextInput.AlignVCenter
                            color: overlay.textCol
                            font.pixelSize: overlay.fontPx(12)
                            clip: true
                            maximumLength: 1024
                            Keys.onReturnPressed: {
                                const target = text.trim()
                                overlay.closePathEditor()
                                if (target.length > 0 && overlay.browserService)
                                    overlay.browserService.navigate(target)
                            }
                            Keys.onEscapePressed: overlay.closePathEditor()
                        }

                        Flickable {
                            id: crumbFlick
                            visible: !overlay.editingPath
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            contentWidth: crumbRow.implicitWidth
                            contentHeight: height
                            boundsBehavior: Flickable.StopAtBounds
                            onContentWidthChanged: {
                                if (contentWidth > width) contentX = contentWidth - width
                                else contentX = 0
                            }

                            Row {
                                id: crumbRow
                                height: parent.height
                                spacing: 2
                                Repeater {
                                    model: overlay.browserService ? overlay.browserService.breadcrumbs : []
                                    delegate: Row {
                                        required property int index
                                        required property var modelData
                                        height: crumbRow.height
                                        spacing: 2

                                        Text {
                                            visible: index > 1
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "/"
                                            color: overlay.mutedCol
                                            font.pixelSize: overlay.fontPx(11)
                                            textFormat: Text.PlainText
                                        }
                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            height: 24
                                            width: crumbLbl.implicitWidth + 12
                                            radius: 6
                                            color: crumbArea.containsMouse
                                                ? Qt.rgba(overlay.accentCol.r, overlay.accentCol.g, overlay.accentCol.b, 0.22)
                                                : "transparent"
                                            Text {
                                                id: crumbLbl
                                                anchors.centerIn: parent
                                                text: modelData.label || "/"
                                                color: (index === (overlay.browserService.breadcrumbs.length - 1)) ? overlay.accentCol : overlay.textCol
                                                font.pixelSize: overlay.fontPx(11)
                                                font.bold: index === (overlay.browserService.breadcrumbs.length - 1)
                                                textFormat: Text.PlainText
                                            }
                                            MouseArea {
                                                id: crumbArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: overlay.browserService.navigate(modelData.path)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Toggle direct path editing (Ctrl+L)
                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            radius: 6
                            color: editPathArea.containsMouse
                                ? Qt.rgba(overlay.accentCol.r, overlay.accentCol.g, overlay.accentCol.b, 0.20)
                                : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: overlay.editingPath ? "✓" : "✎"
                                color: overlay.editingPath || editPathArea.containsMouse ? overlay.accentCol : overlay.mutedCol
                                font.pixelSize: overlay.fontPx(12)
                                textFormat: Text.PlainText
                            }
                            MouseArea {
                                id: editPathArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (overlay.editingPath) {
                                        const target = pathEditInput.text.trim()
                                        overlay.closePathEditor()
                                        if (target.length > 0 && overlay.browserService)
                                            overlay.browserService.navigate(target)
                                    } else {
                                        overlay.openPathEditor()
                                    }
                                }
                            }
                        }
                    }
                }

                // Quick filter input
                Rectangle {
                    Layout.preferredWidth: overlay.compactDeck ? 150 : 190
                    Layout.preferredHeight: 34
                    radius: 8
                    color: overlay.surfaceCol
                    border.width: 1
                    border.color: filterInput.activeFocus ? overlay.accentCol : overlay.borderCol

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 4
                        spacing: 4
                        TextInput {
                            id: filterInput
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            verticalAlignment: TextInput.AlignVCenter
                            color: overlay.textCol
                            font.pixelSize: overlay.fontPx(12)
                            clip: true
                            maximumLength: 80
                            onTextChanged: if (overlay.browserService) overlay.browserService.setSearch(text)
                            Connections {
                                target: overlay.browserService
                                function onOpenedChanged() {
                                    if (overlay.browserService.opened && filterInput.text !== "") filterInput.text = ""
                                }
                            }
                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: overlay.tr("fileBrowser.filterPlaceholder", null, "Filtrer…")
                                color: overlay.mutedCol
                                font.pixelSize: overlay.fontPx(11)
                                visible: !filterInput.text
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }
                        }
                        Rectangle {
                            visible: filterInput.text.length > 0
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            radius: 12
                            color: clearFilterArea.containsMouse ? Qt.rgba(overlay.textCol.r, overlay.textCol.g, overlay.textCol.b, 0.14) : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                color: overlay.mutedCol
                                font.pixelSize: overlay.fontPx(10)
                                textFormat: Text.PlainText
                            }
                            MouseArea {
                                id: clearFilterArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { filterInput.text = ""; overlay.browserService.setSearch("") }
                            }
                        }
                    }
                }
            }

            // MAIN BODY: Shortcuts sidebar + entries grid/list
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8

                // Left shortcuts sidebar
                Rectangle {
                    visible: overlay.showSidebar
                    Layout.preferredWidth: Math.round(156 * overlay.uiScale)
                    Layout.fillHeight: true
                    radius: 10
                    color: Qt.rgba(overlay.surfaceCol.r, overlay.surfaceCol.g, overlay.surfaceCol.b, 0.62)
                    border.width: 1
                    border.color: overlay.borderCol
                    clip: true

                    ListView {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 4
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: overlay.browserService ? overlay.browserService.shortcuts : []
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isCur: !!overlay.browserService && overlay.browserService.currentDir === modelData.path
                            width: ListView.view.width
                            height: 36
                            radius: 8
                            color: isCur
                                ? Qt.rgba(overlay.accentCol.r, overlay.accentCol.g, overlay.accentCol.b, 0.22)
                                : (scArea.containsMouse ? Qt.rgba(overlay.textCol.r, overlay.textCol.g, overlay.textCol.b, 0.08) : "transparent")
                            border.width: isCur ? 1 : 0
                            border.color: overlay.accentCol

                            Text {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 8
                                verticalAlignment: Text.AlignVCenter
                                text: overlay.shortcutLabel(modelData)
                                color: parent.isCur ? overlay.accentCol : overlay.textCol
                                font.pixelSize: overlay.fontPx(12)
                                font.bold: parent.isCur
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }
                            MouseArea {
                                id: scArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: overlay.browserService.navigate(modelData.path)
                            }
                        }
                    }
                }

                // Entries pane
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 10
                    color: Qt.rgba(overlay.surfaceCol.r, overlay.surfaceCol.g, overlay.surfaceCol.b, 0.42)
                    border.width: 1
                    border.color: overlay.borderCol
                    clip: true

                    // GRID VIEW (thumbnails)
                    GridView {
                        id: entriesGrid
                        visible: !!overlay.browserService && overlay.browserService.viewLayout === "grid" && !overlay.browserService.loading && overlay.browserService.entries.length > 0
                        anchors.fill: parent
                        anchors.margins: 6
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        readonly property int targetW: Math.round(108 * overlay.uiScale)
                        readonly property int cols: Math.max(2, Math.floor(width / targetW))
                        cellWidth: Math.floor(width / cols)
                        cellHeight: Math.round(cellWidth * 1.12)
                        model: overlay.browserService ? overlay.browserService.entries : []
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Item {
                            id: gCell
                            required property var modelData
                            readonly property bool isSel: !!overlay.browserService && overlay.browserService.isSelected(modelData.path)
                            width: entriesGrid.cellWidth
                            height: entriesGrid.cellHeight

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 4
                                radius: 9
                                color: gCell.isSel
                                    ? Qt.rgba(overlay.accentCol.r, overlay.accentCol.g, overlay.accentCol.b, 0.24)
                                    : (gArea.containsMouse ? Qt.rgba(overlay.textCol.r, overlay.textCol.g, overlay.textCol.b, 0.08) : overlay.surfaceCol)
                                border.width: gCell.isSel ? 2 : 1
                                border.color: (gCell.isSel || gArea.containsMouse) ? overlay.accentCol : overlay.borderCol

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    spacing: 4

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 6
                                        color: overlay.panelCol
                                        clip: true

                                        Design.EdgeRoundedClip {
                                            anchors.fill: parent
                                            radius: 6
                                            visible: !gCell.modelData.isDir && !!gCell.modelData.isImage && !!gCell.modelData.fileUrl
                                            Image {
                                                id: gridImg
                                                anchors.fill: parent
                                                source: (!gCell.modelData.isDir && gCell.modelData.isImage && gCell.modelData.fileUrl) ? gCell.modelData.fileUrl : ""
                                                fillMode: Image.PreserveAspectCrop
                                                sourceSize: Qt.size(160, 160)
                                                asynchronous: true
                                                smooth: true
                                                mipmap: true
                                                cache: true
                                            }
                                        }

                                        Text {
                                            visible: gCell.modelData.isDir || !gCell.modelData.isImage || gridImg.status !== Image.Ready
                                            anchors.centerIn: parent
                                            text: gCell.modelData.isDir
                                                ? "📁"
                                                : ((gCell.modelData.ext || "").replace(".", "").toUpperCase() || "FILE")
                                            color: gCell.modelData.isDir ? overlay.accentCol : overlay.mutedCol
                                            font.pixelSize: gCell.modelData.isDir ? overlay.fontPx(26) : overlay.fontPx(11)
                                            font.bold: true
                                            textFormat: Text.PlainText
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: gCell.modelData.name || ""
                                        color: gCell.isSel ? overlay.accentCol : overlay.textCol
                                        font.pixelSize: overlay.fontPx(10)
                                        font.bold: gCell.modelData.isDir || gCell.isSel
                                        elide: Text.ElideMiddle
                                        horizontalAlignment: Text.AlignHCenter
                                        textFormat: Text.PlainText
                                    }
                                }

                                MouseArea {
                                    id: gArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (gCell.modelData.isDir) {
                                            overlay.browserService.navigate(gCell.modelData.path)
                                        } else if (overlay.browserService.mode === "files") {
                                            overlay.browserService.toggleSelect(gCell.modelData.path)
                                        } else {
                                            overlay.browserService.toggleSelect(gCell.modelData.path)
                                        }
                                    }
                                    onDoubleClicked: overlay.browserService.activateEntry(gCell.modelData)
                                }
                            }
                        }
                    }

                    // LIST VIEW
                    ListView {
                        id: entriesList
                        visible: !!overlay.browserService && overlay.browserService.viewLayout === "list" && !overlay.browserService.loading && overlay.browserService.entries.length > 0
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 3
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: overlay.browserService ? overlay.browserService.entries : []
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            id: lRow
                            required property var modelData
                            readonly property bool isSel: !!overlay.browserService && overlay.browserService.isSelected(modelData.path)
                            width: Math.max(0, entriesList.width - 6)
                            height: 40
                            radius: 8
                            color: isSel
                                ? Qt.rgba(overlay.accentCol.r, overlay.accentCol.g, overlay.accentCol.b, 0.22)
                                : (lArea.containsMouse ? Qt.rgba(overlay.textCol.r, overlay.textCol.g, overlay.textCol.b, 0.08) : overlay.surfaceCol)
                            border.width: isSel ? 1.5 : 1
                            border.color: (isSel || lArea.containsMouse) ? overlay.accentCol : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 10
                                spacing: 8

                                Rectangle {
                                    Layout.preferredWidth: 28
                                    Layout.preferredHeight: 28
                                    radius: 5
                                    color: overlay.panelCol
                                    clip: true
                                    Image {
                                        id: listImg
                                        anchors.fill: parent
                                        visible: !lRow.modelData.isDir && !!lRow.modelData.isImage && status === Image.Ready
                                        source: (!lRow.modelData.isDir && lRow.modelData.isImage && lRow.modelData.fileUrl) ? lRow.modelData.fileUrl : ""
                                        fillMode: Image.PreserveAspectCrop
                                        sourceSize: Qt.size(64, 64)
                                        asynchronous: true
                                        cache: true
                                    }
                                    Text {
                                        visible: lRow.modelData.isDir || !lRow.modelData.isImage || listImg.status !== Image.Ready
                                        anchors.centerIn: parent
                                        text: lRow.modelData.isDir ? "📁" : "•"
                                        color: lRow.modelData.isDir ? overlay.accentCol : overlay.mutedCol
                                        font.pixelSize: overlay.fontPx(13)
                                        textFormat: Text.PlainText
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: lRow.modelData.name || ""
                                    color: lRow.isSel ? overlay.accentCol : overlay.textCol
                                    font.pixelSize: overlay.fontPx(12)
                                    font.bold: lRow.modelData.isDir || lRow.isSel
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }

                                Text {
                                    visible: !lRow.modelData.isDir
                                    text: overlay.formatSize(lRow.modelData.size)
                                    color: overlay.mutedCol
                                    font.pixelSize: overlay.fontPx(11)
                                    textFormat: Text.PlainText
                                }
                            }

                            MouseArea {
                                id: lArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (lRow.modelData.isDir) {
                                        overlay.browserService.navigate(lRow.modelData.path)
                                    } else {
                                        overlay.browserService.toggleSelect(lRow.modelData.path)
                                    }
                                }
                                onDoubleClicked: overlay.browserService.activateEntry(lRow.modelData)
                            }
                        }
                    }

                    // DETAILS VIEW (tabular: Name | Type | Size | Modified)
                    ColumnLayout {
                        id: entriesDetails
                        visible: !!overlay.browserService && overlay.browserService.viewLayout === "details" && !overlay.browserService.loading && overlay.browserService.entries.length > 0
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 4

                        // Column headers
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: 6
                            color: Qt.rgba(overlay.panelCol.r, overlay.panelCol.g, overlay.panelCol.b, 0.72)
                            border.width: 1
                            border.color: overlay.borderCol

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: overlay.tr("fileBrowser.colName", null, "Nom") + overlay.sortIndicator("name")
                                        color: (overlay.browserService && overlay.browserService.sortBy === "name") ? overlay.accentCol : overlay.mutedCol
                                        font.pixelSize: overlay.fontPx(11)
                                        font.bold: true
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (overlay.browserService) overlay.browserService.setSort("name")
                                    }
                                }
                                Item {
                                    Layout.preferredWidth: Math.round(74 * overlay.uiScale)
                                    Layout.fillHeight: true
                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: overlay.tr("fileBrowser.colType", null, "Type") + overlay.sortIndicator("type")
                                        color: (overlay.browserService && overlay.browserService.sortBy === "type") ? overlay.accentCol : overlay.mutedCol
                                        font.pixelSize: overlay.fontPx(11)
                                        font.bold: true
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (overlay.browserService) overlay.browserService.setSort("type")
                                    }
                                }
                                Item {
                                    Layout.preferredWidth: Math.round(78 * overlay.uiScale)
                                    Layout.fillHeight: true
                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        horizontalAlignment: Text.AlignRight
                                        text: overlay.tr("fileBrowser.colSize", null, "Taille") + overlay.sortIndicator("size")
                                        color: (overlay.browserService && overlay.browserService.sortBy === "size") ? overlay.accentCol : overlay.mutedCol
                                        font.pixelSize: overlay.fontPx(11)
                                        font.bold: true
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (overlay.browserService) overlay.browserService.setSort("size")
                                    }
                                }
                                Item {
                                    visible: overlay.width >= 560
                                    Layout.preferredWidth: Math.round(128 * overlay.uiScale)
                                    Layout.fillHeight: true
                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        horizontalAlignment: Text.AlignRight
                                        text: overlay.tr("fileBrowser.colModified", null, "Modifié") + overlay.sortIndicator("modified")
                                        color: (overlay.browserService && overlay.browserService.sortBy === "modified") ? overlay.accentCol : overlay.mutedCol
                                        font.pixelSize: overlay.fontPx(11)
                                        font.bold: true
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (overlay.browserService) overlay.browserService.setSort("modified")
                                    }
                                }
                            }
                        }

                        ListView {
                            id: detailsList
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 2
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: overlay.browserService ? overlay.browserService.entries : []
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                            delegate: Rectangle {
                                id: dRow
                                required property var modelData
                                readonly property bool isSel: !!overlay.browserService && overlay.browserService.isSelected(modelData.path)
                                width: Math.max(0, detailsList.width - 6)
                                height: 36
                                radius: 6
                                color: isSel
                                    ? Qt.rgba(overlay.accentCol.r, overlay.accentCol.g, overlay.accentCol.b, 0.22)
                                    : (dArea.containsMouse ? Qt.rgba(overlay.textCol.r, overlay.textCol.g, overlay.textCol.b, 0.08) : overlay.surfaceCol)
                                border.width: isSel ? 1.5 : 1
                                border.color: (isSel || dArea.containsMouse) ? overlay.accentCol : "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 10
                                    spacing: 8

                                    Rectangle {
                                        Layout.preferredWidth: 24
                                        Layout.preferredHeight: 24
                                        radius: 4
                                        color: overlay.panelCol
                                        clip: true
                                        Image {
                                            id: detImg
                                            anchors.fill: parent
                                            visible: !dRow.modelData.isDir && !!dRow.modelData.isImage && status === Image.Ready
                                            source: (!dRow.modelData.isDir && dRow.modelData.isImage && dRow.modelData.fileUrl) ? dRow.modelData.fileUrl : ""
                                            fillMode: Image.PreserveAspectCrop
                                            sourceSize: Qt.size(48, 48)
                                            asynchronous: true
                                            cache: true
                                        }
                                        Text {
                                            visible: dRow.modelData.isDir || !dRow.modelData.isImage || detImg.status !== Image.Ready
                                            anchors.centerIn: parent
                                            text: dRow.modelData.isDir ? "📁" : "•"
                                            color: dRow.modelData.isDir ? overlay.accentCol : overlay.mutedCol
                                            font.pixelSize: overlay.fontPx(12)
                                            textFormat: Text.PlainText
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: dRow.modelData.name || ""
                                        color: dRow.isSel ? overlay.accentCol : overlay.textCol
                                        font.pixelSize: overlay.fontPx(12)
                                        font.bold: dRow.modelData.isDir || dRow.isSel
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }

                                    Text {
                                        Layout.preferredWidth: Math.round(68 * overlay.uiScale)
                                        text: overlay.entryTypeLabel(dRow.modelData)
                                        color: overlay.mutedCol
                                        font.pixelSize: overlay.fontPx(11)
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }

                                    Text {
                                        Layout.preferredWidth: Math.round(72 * overlay.uiScale)
                                        horizontalAlignment: Text.AlignRight
                                        text: dRow.modelData.isDir ? "—" : overlay.formatSize(dRow.modelData.size)
                                        color: overlay.mutedCol
                                        font.pixelSize: overlay.fontPx(11)
                                        textFormat: Text.PlainText
                                    }

                                    Text {
                                        visible: overlay.width >= 560
                                        Layout.preferredWidth: Math.round(122 * overlay.uiScale)
                                        horizontalAlignment: Text.AlignRight
                                        text: overlay.formatModified(dRow.modelData.modifiedMs)
                                        color: overlay.mutedCol
                                        font.pixelSize: overlay.fontPx(11)
                                        textFormat: Text.PlainText
                                    }
                                }

                                MouseArea {
                                    id: dArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (dRow.modelData.isDir) {
                                            overlay.browserService.navigate(dRow.modelData.path)
                                        } else {
                                            overlay.browserService.toggleSelect(dRow.modelData.path)
                                        }
                                    }
                                    onDoubleClicked: overlay.browserService.activateEntry(dRow.modelData)
                                }
                            }
                        }
                    }

                    // Loading / Building / Empty / Error status
                    Text {
                        visible: !!overlay.browserService && (overlay.browserService.loading || overlay.browserService.errorMessage.length > 0 || overlay.browserService.entries.length === 0)
                        anchors.centerIn: parent
                        width: parent.width - 24
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        color: (overlay.browserService && overlay.browserService.errorMessage.length > 0) ? "#ef7777" : overlay.mutedCol
                        font.pixelSize: overlay.fontPx(12)
                        text: {
                            if (!overlay.browserService) return ""
                            if (overlay.browserService.buildingWorker)
                                return overlay.tr("fileBrowser.buildingWorker", null, "Compilation du worker Tenor en cours…")
                            if (overlay.browserService.loading)
                                return overlay.tr("fileBrowser.loading", null, "Chargement du dossier…")
                            if (overlay.browserService.errorMessage.length > 0)
                                return overlay.tr("fileBrowser.errorPrefix", { error: overlay.browserService.errorMessage }, "Erreur : " + overlay.browserService.errorMessage)
                            return overlay.tr("fileBrowser.emptyDir", null, "Aucun élément correspondant dans ce dossier.")
                        }
                        textFormat: Text.PlainText
                    }
                }
            }

            // FOOTER: Selection summary + File type filter dropdown + Cancel + Confirm
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: {
                        if (!overlay.browserService) return ""
                        if (overlay.browserService.mode === "folder")
                            return overlay.browserService.currentDir || ""
                        const n = overlay.browserService.selectedPaths.length
                        if (n === 0) return overlay.tr("fileBrowser.selectHint", null, "Sélectionne un fichier (double-clic pour valider)")
                        if (n === 1) return overlay.browserService.selectedPaths[0].split("/").pop()
                        return overlay.tr("fileBrowser.selectedCount", { count: n }, n + " fichiers sélectionnés")
                    }
                    color: overlay.mutedCol
                    font.pixelSize: overlay.fontPx(11)
                    elide: Text.ElideMiddle
                    textFormat: Text.PlainText
                }

                // Context-aware file-type filter selector
                Rectangle {
                    id: typeFilterBtn
                    visible: !!overlay.browserService && overlay.browserService.mode !== "folder" && overlay.browserService.filters.length > 0
                    Layout.preferredHeight: 34
                    Layout.maximumWidth: Math.round(240 * overlay.uiScale)
                    implicitWidth: Math.min(Layout.maximumWidth, typeFilterRow.implicitWidth + 20)
                    radius: 8
                    color: overlay.filterMenuOpen || typeFilterArea.containsMouse
                        ? Qt.rgba(overlay.accentCol.r, overlay.accentCol.g, overlay.accentCol.b, 0.16)
                        : overlay.surfaceCol
                    border.width: 1
                    border.color: overlay.filterMenuOpen || typeFilterArea.containsMouse ? overlay.accentCol : overlay.borderCol

                    RowLayout {
                        id: typeFilterRow
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 8
                        spacing: 6
                        Text {
                            Layout.fillWidth: true
                            text: {
                                if (!overlay.browserService || overlay.browserService.filters.length === 0) return ""
                                const idx = Math.max(0, Math.min(overlay.browserService.filters.length - 1, overlay.browserService.activeFilterIndex))
                                return overlay.filterOptionLabel(overlay.browserService.filters[idx])
                            }
                            color: overlay.textCol
                            font.pixelSize: overlay.fontPx(11)
                            font.bold: true
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                        Text {
                            text: overlay.filterMenuOpen ? "▴" : "▾"
                            color: overlay.accentCol
                            font.pixelSize: overlay.fontPx(11)
                            textFormat: Text.PlainText
                        }
                    }

                    MouseArea {
                        id: typeFilterArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: overlay.filterMenuOpen = !overlay.filterMenuOpen
                    }
                }

                Rectangle {
                    Layout.preferredHeight: 34
                    implicitWidth: cancelTxt.implicitWidth + 24
                    radius: 8
                    color: cancelBtnArea.containsMouse ? Qt.rgba(overlay.textCol.r, overlay.textCol.g, overlay.textCol.b, 0.12) : overlay.surfaceCol
                    border.width: 1
                    border.color: overlay.borderCol
                    Text {
                        id: cancelTxt
                        anchors.centerIn: parent
                        text: overlay.tr("fileBrowser.cancel", null, "Annuler")
                        color: overlay.textCol
                        font.pixelSize: overlay.fontPx(12)
                        textFormat: Text.PlainText
                    }
                    MouseArea {
                        id: cancelBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: overlay.browserService.cancel()
                    }
                }

                Rectangle {
                    id: confirmBtn
                    readonly property bool canConfirm: !!overlay.browserService && (
                        overlay.browserService.mode === "folder"
                            ? overlay.browserService.currentDir.length > 0
                            : overlay.browserService.selectedPaths.length > 0
                    )
                    Layout.preferredHeight: 34
                    implicitWidth: confirmTxt.implicitWidth + 26
                    radius: 8
                    opacity: canConfirm ? 1.0 : 0.45
                    color: confirmBtnArea.containsMouse && canConfirm ? Qt.lighter(overlay.accentCol, 1.08) : overlay.accentCol
                    Text {
                        id: confirmTxt
                        anchors.centerIn: parent
                        text: (overlay.browserService && overlay.browserService.mode === "folder")
                            ? overlay.tr("fileBrowser.chooseFolder", null, "Choisir ce dossier")
                            : overlay.tr("fileBrowser.chooseFile", null, "Choisir")
                        color: (overlay.theme && overlay.theme.black) ? overlay.theme.black : "#070a10"
                        font.pixelSize: overlay.fontPx(12)
                        font.bold: true
                        textFormat: Text.PlainText
                    }
                    MouseArea {
                        id: confirmBtnArea
                        anchors.fill: parent
                        enabled: confirmBtn.canConfirm
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: overlay.browserService.confirmSelection()
                    }
                }
            }
        }

        // Floating file-type filter dropdown menu (opens upward above footer button)
        Item {
            visible: overlay.filterMenuOpen && !!overlay.browserService && overlay.browserService.filters.length > 0
            anchors.fill: parent
            z: 20

            MouseArea {
                anchors.fill: parent
                onClicked: overlay.filterMenuOpen = false
            }

            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: overlay.compactDeck ? 160 : 185
                anchors.bottom: parent.bottom
                anchors.bottomMargin: overlay.compactDeck ? 48 : 54
                width: Math.min(parent.width - 24, Math.round(280 * overlay.uiScale))
                height: filterMenuCol.implicitHeight + 12
                radius: 10
                color: Qt.rgba(overlay.panelCol.r, overlay.panelCol.g, overlay.panelCol.b, 0.99)
                border.width: 1
                border.color: overlay.accentCol

                ColumnLayout {
                    id: filterMenuCol
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 3

                    Repeater {
                        model: overlay.browserService ? overlay.browserService.filters : []
                        delegate: Rectangle {
                            required property int index
                            required property var modelData
                            readonly property bool isCur: !!overlay.browserService && overlay.browserService.activeFilterIndex === index
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            radius: 7
                            color: isCur
                                ? Qt.rgba(overlay.accentCol.r, overlay.accentCol.g, overlay.accentCol.b, 0.24)
                                : (fOptArea.containsMouse ? Qt.rgba(overlay.textCol.r, overlay.textCol.g, overlay.textCol.b, 0.08) : "transparent")
                            Text {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: Text.AlignVCenter
                                text: overlay.filterOptionLabel(modelData)
                                color: parent.isCur ? overlay.accentCol : overlay.textCol
                                font.pixelSize: overlay.fontPx(11)
                                font.bold: parent.isCur
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }
                            MouseArea {
                                id: fOptArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    overlay.filterMenuOpen = false
                                    if (overlay.browserService) overlay.browserService.setActiveFilter(index)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
