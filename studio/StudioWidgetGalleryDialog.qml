import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "../design" as Design
import "StudioPalette.js" as StudioPalette
import "StudioCatalog.js" as CatalogLogic

Dialog {
    id: dlg
    objectName: "studioWidgetGalleryDialog"
    parent: Overlay.overlay
    modal: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    onAboutToShow: recenter()

    property bool userMoved: false

    property var catalog: []
    property var monitorCapabilities: ({})
    property var pageKindCounts: ({})
    property var i18n: null
    property real popupZoom: 1.0
    property var themePalette: null

    readonly property var effectiveOsCatalog: CatalogLogic.filterCatalogByCapabilities(catalog, monitorCapabilities)

    readonly property var colors: themePalette ? themePalette : StudioPalette.forItem(dlg)
    readonly property real uiZoom: Math.max(0.75, Math.min(2.0, Number.isFinite(popupZoom) ? popupZoom : 1.0))
    readonly property string localeTag: i18n ? i18n.effectiveLocale : ""

    property string selectedCategoryId: "essentials"
    property string searchQuery: ""
    property bool showAllProbes: false
    property string toastText: ""

    signal widgetChosen(string kind, bool keepOpen)
    signal showAllProbesChangedByUser(bool showAll)

    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    function recenter() {
        userMoved = false
        x = Math.max(0, Math.round((availOverlayW - width) / 2))
        y = Math.max(0, Math.round((availOverlayH - height) / 2))
    }

    function openGallery(initialCategory) {
        if (typeof initialCategory === "string" && initialCategory.length > 0)
            selectedCategoryId = initialCategory
        else if (!selectedCategoryId)
            selectedCategoryId = "essentials"
        searchQuery = ""
        toastText = ""
        if (gallerySearchField) gallerySearchField.text = ""
        recenter()
        open()
        Qt.callLater(function() {
            if (gallerySearchField) {
                gallerySearchField.forceActiveFocus()
                gallerySearchField.selectAll()
            }
        })
    }

    function showAddedToast(label) {
        toastText = tr("studio.gallery.addedToast", { name: label }, "Ajouté : " + label)
        toastTimer.restart()
    }

    Timer {
        id: toastTimer
        interval: 2200
        onTriggered: dlg.toastText = ""
    }

    readonly property var categories: {
        void(localeTag)
        return CatalogLogic.buildGalleryCategories(effectiveOsCatalog, searchQuery, i18n)
    }

    readonly property var activeCategoryMeta: {
        const list = categories
        for (let i = 0; i < list.length; ++i) {
            if (list[i].id === selectedCategoryId) return list[i]
        }
        return list.length > 0 ? list[0] : null
    }

    readonly property var sections: {
        void(localeTag)
        return CatalogLogic.buildGallerySections(effectiveOsCatalog, selectedCategoryId, searchQuery, showAllProbes, i18n)
    }

    readonly property int visibleResultCount: {
        let total = 0
        for (let i = 0; i < sections.length; ++i)
            total += sections[i].items.length
        return total
    }

    readonly property real availOverlayW: Overlay.overlay ? Overlay.overlay.width : 1280
    readonly property real availOverlayH: Overlay.overlay ? Overlay.overlay.height : 800
    width: Math.min(Math.round(1240 * uiZoom), Math.max(580, Math.round(availOverlayW * 0.88)))
    height: Math.min(Math.round(800 * uiZoom), Math.max(440, Math.round(availOverlayH * 0.88)))
    onAvailOverlayWChanged: if (!userMoved) recenter()
    onAvailOverlayHChanged: if (!userMoved) recenter()
    onWidthChanged: if (!userMoved) recenter()
    onHeightChanged: if (!userMoved) recenter()
    padding: 0

    Overlay.modal: Rectangle {
        color: "#80000000"
    }

    background: Rectangle {
        radius: Math.round(14 * dlg.uiZoom)
        color: dlg.colors.panel
        border.width: 1
        border.color: dlg.colors.border
    }

    contentItem: Item {
        clip: true

        ColumnLayout {
            width: Math.max(420, Math.round(parent.width / dlg.uiZoom))
            height: Math.max(320, Math.round(parent.height / dlg.uiZoom))
            scale: dlg.uiZoom
            transformOrigin: Item.TopLeft
            spacing: 0

        // Top header: Title + Search bar + Shift-click hint + Close button
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 62
            color: dlg.colors.surface
            radius: 14

            // Square off bottom corners of header
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 14
                color: parent.color
            }
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 1
                color: dlg.colors.border
            }

            // Drag handle on the top header bar (works accurately at any uiZoom; double-click recenters).
            MouseArea {
                id: headerDragArea
                objectName: "galleryHeaderDragArea"
                anchors.fill: parent
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                property real startOverlayX: 0
                property real startOverlayY: 0
                property real startDlgX: 0
                property real startDlgY: 0
                onPressed: function(mouse) {
                    if (!dlg.Overlay.overlay) return
                    const pt = mapToItem(dlg.Overlay.overlay, mouse.x, mouse.y)
                    startOverlayX = pt.x
                    startOverlayY = pt.y
                    startDlgX = dlg.x
                    startDlgY = dlg.y
                }
                onPositionChanged: function(mouse) {
                    if (!pressed || !dlg.Overlay.overlay) return
                    const pt = mapToItem(dlg.Overlay.overlay, mouse.x, mouse.y)
                    const maxX = Math.max(0, dlg.availOverlayW - dlg.width)
                    const maxY = Math.max(0, dlg.availOverlayH - dlg.height)
                    dlg.x = Math.max(0, Math.min(maxX, Math.round(startDlgX + (pt.x - startOverlayX))))
                    dlg.y = Math.max(0, Math.min(maxY, Math.round(startDlgY + (pt.y - startOverlayY))))
                    dlg.userMoved = true
                }
                onDoubleClicked: dlg.recenter()
            }

            RowLayout {
                anchors { fill: parent; leftMargin: 18; rightMargin: 14 }
                spacing: 12

                Text {
                    text: dlg.tr("studio.gallery.title", null, "Galerie de widgets")
                    font.pixelSize: 16
                    font.bold: true
                    color: dlg.colors.text
                    textFormat: Text.PlainText
                }

                // Search field
                Item {
                    Layout.fillWidth: true
                    Layout.maximumWidth: 440
                    Layout.preferredHeight: 36

                    TextField {
                        id: gallerySearchField
                        objectName: "gallerySearchField"
                        anchors.fill: parent
                        leftPadding: 34
                        rightPadding: text.length > 0 ? 30 : 12
                        font.pixelSize: 13
                        color: dlg.colors.text
                        placeholderTextColor: dlg.colors.muted
                        placeholderText: dlg.tr("studio.gallery.searchPlaceholder", null, "Rechercher un widget ou une sonde (CPU, OBS, ping, ZRAM)…")
                        selectByMouse: true
                        onTextChanged: dlg.searchQuery = text
                        Keys.onEscapePressed: {
                            if (text.length > 0) {
                                text = ""
                            } else {
                                dlg.close()
                            }
                        }

                        background: Rectangle {
                            radius: 9
                            color: dlg.colors.bg
                            border.width: gallerySearchField.activeFocus ? 1.5 : 1
                            border.color: gallerySearchField.activeFocus ? dlg.colors.accent : dlg.colors.border
                        }
                    }

                    Image {
                        anchors { left: parent.left; leftMargin: 11; verticalCenter: parent.verticalCenter }
                        width: 14
                        height: 14
                        source: Qt.resolvedUrl("icons/actions/search.svg")
                        sourceSize: Qt.size(28, 28)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            colorization: 1
                            colorizationColor: gallerySearchField.activeFocus ? dlg.colors.accent : dlg.colors.muted
                            autoPaddingEnabled: false
                        }
                    }

                    Button {
                        id: clearSearchBtn
                        visible: gallerySearchField.text.length > 0
                        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                        width: 24
                        height: 24
                        padding: 0
                        hoverEnabled: true
                        focusPolicy: Qt.NoFocus
                        onClicked: {
                            gallerySearchField.text = ""
                            gallerySearchField.forceActiveFocus()
                        }
                        background: Rectangle {
                            radius: 6
                            color: clearSearchBtn.hovered ? dlg.colors.hover : "transparent"
                        }
                        contentItem: Text {
                            text: "×"
                            font.pixelSize: 15
                            font.bold: true
                            color: dlg.colors.muted
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    visible: dlg.width >= 740
                    text: dlg.tr("studio.gallery.shiftHint", null, "Shift+clic : en ajouter plusieurs")
                    font.pixelSize: 11
                    color: dlg.colors.muted
                    textFormat: Text.PlainText
                }

                Button {
                    id: closeGalleryBtn
                    objectName: "closeGalleryButton"
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    padding: 0
                    hoverEnabled: true
                    focusPolicy: Qt.NoFocus
                    Accessible.name: dlg.tr("studio.gallery.close", null, "Fermer")
                    onClicked: dlg.close()
                    background: Rectangle {
                        radius: 8
                        color: closeGalleryBtn.down ? dlg.colors.pressed
                            : closeGalleryBtn.hovered ? dlg.colors.hover : "transparent"
                    }
                    contentItem: Text {
                        text: "×"
                        font.pixelSize: 18
                        font.bold: true
                        color: closeGalleryBtn.hovered ? dlg.colors.text : dlg.colors.muted
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }

        // Body: Left category sidebar + Right card grid
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // Left sidebar
            Rectangle {
                Layout.preferredWidth: 214
                Layout.fillHeight: true
                color: dlg.colors.bg
                opacity: dlg.searchQuery.trim().length > 0 ? 0.55 : 1.0

                Rectangle {
                    anchors { top: parent.top; bottom: parent.bottom; right: parent.right }
                    width: 1
                    color: dlg.colors.border
                }

                ColumnLayout {
                    anchors { fill: parent; margins: 10 }
                    spacing: 4

                    Repeater {
                        model: dlg.categories
                        delegate: Button {
                            id: catBtn
                            required property var modelData
                            readonly property bool isSelected: dlg.searchQuery.trim().length === 0 && dlg.selectedCategoryId === modelData.id
                            readonly property int countNum: dlg.searchQuery.trim().length > 0 ? modelData.matchCount : modelData.count
                            objectName: "galleryCat_" + modelData.id
                            Layout.fillWidth: true
                            Layout.preferredHeight: 38
                            leftPadding: 10
                            rightPadding: 10
                            hoverEnabled: true
                            focusPolicy: Qt.NoFocus
                            onClicked: {
                                dlg.selectedCategoryId = modelData.id
                                if (dlg.searchQuery.trim().length > 0) {
                                    gallerySearchField.text = ""
                                }
                                galleryFlick.contentY = 0
                            }

                            background: Rectangle {
                                radius: 9
                                color: catBtn.isSelected ? dlg.colors.selected
                                    : catBtn.down ? dlg.colors.pressed
                                    : catBtn.hovered ? dlg.colors.hover : "transparent"
                                border.width: catBtn.isSelected ? 1 : 0
                                border.color: dlg.colors.accent
                                Behavior on color { ColorAnimation { duration: 100 } }
                            }

                            contentItem: RowLayout {
                                spacing: 9
                                Image {
                                    Layout.preferredWidth: 16
                                    Layout.preferredHeight: 16
                                    source: catBtn.modelData.icon ? Qt.resolvedUrl(catBtn.modelData.icon) : ""
                                    sourceSize: Qt.size(32, 32)
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    layer.enabled: !catBtn.modelData.brand
                                    layer.effect: MultiEffect {
                                        colorization: 1
                                        colorizationColor: catBtn.isSelected ? dlg.colors.accent
                                            : catBtn.hovered ? dlg.colors.text : dlg.colors.muted
                                        autoPaddingEnabled: false
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: catBtn.modelData.label
                                    font.pixelSize: 13
                                    font.bold: catBtn.isSelected
                                    color: catBtn.isSelected ? dlg.colors.accentText : dlg.colors.text
                                    elide: Text.ElideRight
                                    verticalAlignment: Text.AlignVCenter
                                    textFormat: Text.PlainText
                                }
                                Rectangle {
                                    implicitWidth: Math.max(22, catCountTxt.implicitWidth + 10)
                                    implicitHeight: 18
                                    radius: 9
                                    color: catBtn.isSelected ? dlg.colors.accent : dlg.colors.surface
                                    Text {
                                        id: catCountTxt
                                        anchors.centerIn: parent
                                        text: String(catBtn.countNum)
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: catBtn.isSelected ? dlg.colors.onAccent : dlg.colors.muted
                                        textFormat: Text.PlainText
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }

            // Right content area
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                ColumnLayout {
                    anchors { fill: parent; leftMargin: 18; rightMargin: 14; topMargin: 14; bottomMargin: 12 }
                    spacing: 12

                    // Category description bar + optional "Show all 94 probes" toggle on Monitoring
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: dlg.searchQuery.trim().length > 0
                                    ? dlg.tr("studio.gallery.searchResultsTitle", { count: dlg.visibleResultCount }, "Résultats de recherche (" + dlg.visibleResultCount + ")")
                                    : (dlg.activeCategoryMeta ? dlg.activeCategoryMeta.label : "")
                                font.pixelSize: 15
                                font.bold: true
                                color: dlg.colors.text
                                textFormat: Text.PlainText
                            }

                            Text {
                                Layout.fillWidth: true
                                text: dlg.searchQuery.trim().length > 0
                                    ? dlg.tr("studio.gallery.searchResultsDesc", null, "Inclut tous les widgets et les 94 sondes système détaillées.")
                                    : (dlg.activeCategoryMeta ? dlg.activeCategoryMeta.description : "")
                                font.pixelSize: 12
                                color: dlg.colors.muted
                                wrapMode: Text.WordWrap
                                textFormat: Text.PlainText
                            }
                        }

                        // Compact toggle on Monitoring category to reveal all 94 individual probes
                        Button {
                            id: allProbesToggle
                            objectName: "galleryAllProbesToggle"
                            visible: dlg.searchQuery.trim().length === 0 && dlg.selectedCategoryId === "monitoring"
                            Layout.preferredHeight: 30
                            leftPadding: 10
                            rightPadding: 10
                            hoverEnabled: true
                            focusPolicy: Qt.NoFocus
                            onClicked: {
                                dlg.showAllProbes = !dlg.showAllProbes
                                dlg.showAllProbesChangedByUser(dlg.showAllProbes)
                                galleryFlick.contentY = 0
                            }
                            background: Rectangle {
                                radius: 8
                                color: dlg.showAllProbes ? dlg.colors.selected
                                    : allProbesToggle.hovered ? dlg.colors.hover : dlg.colors.surface
                                border.width: 1
                                border.color: dlg.showAllProbes ? dlg.colors.accent : dlg.colors.border
                            }
                            contentItem: Text {
                                text: dlg.showAllProbes
                                    ? dlg.tr("studio.gallery.hideDetailedProbes", null, "Vue simplifiée (7 sondes)")
                                    : dlg.tr("studio.gallery.showDetailedProbes", null, "Toutes les sondes (94)")
                                font.pixelSize: 11
                                font.bold: dlg.showAllProbes
                                color: dlg.showAllProbes ? dlg.colors.accentText : dlg.colors.text
                                verticalAlignment: Text.AlignVCenter
                                textFormat: Text.PlainText
                            }
                        }
                    }

                    // Scrollable sections & cards grid
                    Flickable {
                        id: galleryFlick
                        objectName: "galleryWidgetsFlickable"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: width
                        contentHeight: sectionsCol.implicitHeight + 16
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ScrollBar.vertical: ScrollBar {
                            policy: ScrollBar.AsNeeded
                        }

                        ColumnLayout {
                            id: sectionsCol
                            width: Math.max(200, galleryFlick.width - 12)
                            spacing: 16

                            // Empty search state
                            ColumnLayout {
                                visible: dlg.visibleResultCount === 0
                                Layout.fillWidth: true
                                Layout.topMargin: 48
                                spacing: 8

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: dlg.tr("studio.gallery.noResults", null, "Aucun widget ne correspond à votre recherche.")
                                    font.pixelSize: 14
                                    font.bold: true
                                    color: dlg.colors.text
                                    textFormat: Text.PlainText
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: dlg.tr("studio.gallery.noResultsHint", null, "Essayez un autre mot-clé (ex. horloge, OBS, température, ping, musique).")
                                    font.pixelSize: 12
                                    color: dlg.colors.muted
                                    textFormat: Text.PlainText
                                }
                            }

                            Repeater {
                                model: dlg.sections
                                delegate: ColumnLayout {
                                    id: secBlock
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 8

                                    // Section title row (shown when multiple sections or searching)
                                    RowLayout {
                                        visible: dlg.sections.length > 1 || dlg.searchQuery.trim().length > 0
                                        Layout.fillWidth: true
                                        spacing: 6

                                        Text {
                                            text: secBlock.modelData.title.toUpperCase()
                                            font.pixelSize: 11
                                            font.bold: true
                                            font.letterSpacing: 0.6
                                            color: dlg.colors.muted
                                            textFormat: Text.PlainText
                                        }
                                        Text {
                                            text: "(" + secBlock.modelData.count + ")"
                                            font.pixelSize: 11
                                            color: dlg.colors.muted
                                            opacity: 0.75
                                            textFormat: Text.PlainText
                                        }
                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 1
                                            color: dlg.colors.border
                                            opacity: 0.5
                                        }
                                    }

                                    GridLayout {
                                        id: cardGrid
                                        readonly property real availW: Math.max(210, sectionsCol.width)
                                        readonly property int cols: Math.max(2, Math.floor((availW + 12) / 228))
                                        readonly property int cardW: Math.floor((availW - (cols - 1) * 12) / cols)
                                        Layout.fillWidth: true
                                        columns: cols
                                        columnSpacing: 12
                                        rowSpacing: 12

                                        Repeater {
                                            model: secBlock.modelData.items
                                            delegate: Item {
                                                id: cardRoot
                                                required property var modelData
                                                readonly property var meta: {
                                                    void(dlg.localeTag)
                                                    return CatalogLogic.describeWidget(modelData, false, dlg.i18n)
                                                }
                                                readonly property string previewPath: CatalogLogic.widgetPreviewImage(modelData)
                                                readonly property bool isSensorCard: !!(modelData && modelData.sensorMetricCount > 1)
                                                readonly property string cardTitle: (modelData && modelData.galleryTitle) ? modelData.galleryTitle : (meta.displayName || modelData.name || modelData.kind)
                                                readonly property string cardSub: isSensorCard
                                                    ? dlg.tr("studio.gallery.sensorMetricsCount", { count: modelData.sensorMetricCount }, modelData.sensorMetricCount + " métriques · configurable")
                                                    : meta.subtitle
                                                readonly property int onPageCount: (dlg.pageKindCounts && modelData && modelData.kind) ? (dlg.pageKindCounts[modelData.kind] || 0) : 0
                                                readonly property bool hovered: cardMouse.containsMouse
                                                readonly property bool pressed: cardMouse.pressed

                                                objectName: "galleryCard_" + modelData.kind
                                                Layout.preferredWidth: cardGrid.cardW
                                                Layout.preferredHeight: 174

                                                Rectangle {
                                                    anchors.fill: parent
                                                    radius: 11
                                                    color: cardRoot.pressed ? dlg.colors.pressed
                                                        : cardRoot.hovered ? dlg.colors.hover
                                                        : dlg.colors.surface
                                                    border.width: cardRoot.hovered ? 1.5 : 1
                                                    border.color: cardRoot.hovered ? dlg.colors.accent : dlg.colors.border
                                                    clip: true
                                                    Behavior on color { ColorAnimation { duration: 100 } }
                                                    Behavior on border.color { ColorAnimation { duration: 100 } }

                                                    ColumnLayout {
                                                        anchors.fill: parent
                                                        spacing: 0

                                                        // Visual PNG preview banner
                                                        Item {
                                                            Layout.fillWidth: true
                                                            Layout.preferredHeight: 106
                                                            clip: true

                                                            Rectangle {
                                                                anchors.fill: parent
                                                                color: "#090e18"
                                                            }

                                                            Image {
                                                                objectName: "galleryCardPreview_" + cardRoot.modelData.kind
                                                                anchors.fill: parent
                                                                source: cardRoot.previewPath ? Qt.resolvedUrl(cardRoot.previewPath) : ""
                                                                sourceSize: Qt.size(440, 200)
                                                                fillMode: Image.PreserveAspectCrop
                                                                smooth: true
                                                                asynchronous: true
                                                            }

                                                            // Subtle bottom divider
                                                            Rectangle {
                                                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                                                height: 1
                                                                color: dlg.colors.border
                                                                opacity: 0.6
                                                            }

                                                            // On-page count badge overlay
                                                            Rectangle {
                                                                visible: cardRoot.onPageCount > 0
                                                                anchors { top: parent.top; right: parent.right; margins: 7 }
                                                                implicitWidth: onPageTxt.implicitWidth + 12
                                                                implicitHeight: 18
                                                                radius: 9
                                                                color: dlg.colors.accent
                                                                Text {
                                                                    id: onPageTxt
                                                                    anchors.centerIn: parent
                                                                    text: "×" + cardRoot.onPageCount
                                                                    font.pixelSize: 10
                                                                    font.bold: true
                                                                    color: dlg.colors.onAccent
                                                                    textFormat: Text.PlainText
                                                                }
                                                            }
                                                        }

                                                        // Footer: icon + title + subtitle
                                                        RowLayout {
                                                            Layout.fillWidth: true
                                                            Layout.fillHeight: true
                                                            Layout.leftMargin: 10
                                                            Layout.rightMargin: 10
                                                            Layout.topMargin: 6
                                                            Layout.bottomMargin: 6
                                                            spacing: 8

                                                            Rectangle {
                                                                Layout.preferredWidth: 28
                                                                Layout.preferredHeight: 28
                                                                Layout.alignment: Qt.AlignVCenter
                                                                radius: 7
                                                                color: cardRoot.hovered ? dlg.colors.selected : dlg.colors.bg
                                                                border.width: 1
                                                                border.color: cardRoot.hovered ? dlg.colors.accent : dlg.colors.border

                                                                Image {
                                                                    anchors.centerIn: parent
                                                                    width: 15
                                                                    height: 15
                                                                    source: cardRoot.meta.iconPath ? Qt.resolvedUrl(cardRoot.meta.iconPath) : ""
                                                                    sourceSize: Qt.size(30, 30)
                                                                    fillMode: Image.PreserveAspectFit
                                                                    smooth: true
                                                                    layer.enabled: !cardRoot.meta.isBrand
                                                                    layer.effect: MultiEffect {
                                                                        colorization: 1
                                                                        colorizationColor: cardRoot.hovered ? dlg.colors.accent : dlg.colors.text
                                                                        autoPaddingEnabled: false
                                                                    }
                                                                }
                                                            }

                                                            ColumnLayout {
                                                                Layout.fillWidth: true
                                                                Layout.alignment: Qt.AlignVCenter
                                                                spacing: 2

                                                                Text {
                                                                    Layout.fillWidth: true
                                                                    text: cardRoot.cardTitle
                                                                    font.pixelSize: 12
                                                                    font.bold: true
                                                                    color: dlg.colors.text
                                                                    elide: Text.ElideRight
                                                                    textFormat: Text.PlainText
                                                                }

                                                                Text {
                                                                    Layout.fillWidth: true
                                                                    text: cardRoot.cardSub
                                                                    font.pixelSize: 11
                                                                    color: cardRoot.isSensorCard ? dlg.colors.accent : dlg.colors.muted
                                                                    elide: Text.ElideRight
                                                                    textFormat: Text.PlainText
                                                                }
                                                            }
                                                        }
                                                    }
                                                }

                                                MouseArea {
                                                    id: cardMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: function(mouse) {
                                                        const keepOpen = !!(mouse.modifiers & Qt.ShiftModifier)
                                                        dlg.widgetChosen(cardRoot.modelData.kind, keepOpen)
                                                        if (keepOpen) {
                                                            dlg.showAddedToast(cardRoot.cardTitle)
                                                        } else {
                                                            dlg.close()
                                                        }
                                                    }
                                                }

                                                Design.EdgeToolTip {
                                                    palette: dlg.colors
                                                    uiScale: dlg.uiZoom
                                                    visible: cardRoot.hovered && cardRoot.meta.tooltip.length > 0
                                                    delay: 550
                                                    text: cardRoot.meta.tooltip
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Inline Shift+click toast at bottom of gallery
                Rectangle {
                    visible: dlg.toastText.length > 0
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 12 }
                    implicitWidth: toastLabel.implicitWidth + 24
                    implicitHeight: 30
                    radius: 15
                    color: dlg.colors.accent
                    z: 20

                        Text {
                            id: toastLabel
                            anchors.centerIn: parent
                            text: dlg.toastText
                            font.pixelSize: 12
                            font.bold: true
                            color: dlg.colors.onAccent
                            textFormat: Text.PlainText
                        }
                    }
                }
            }
        }
    }
}
