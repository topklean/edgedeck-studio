import QtQuick
import QtQuick.Effects
import "StudioPalette.js" as StudioPalette
import "StudioCatalog.js" as CatalogLogic
import QtQuick.Controls
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens
import "../design" as Design
import "../core/Layout.js" as LayoutLogic
import "../modules/audio/waveform" as Wave
import "../widgets/ObsScene.js" as ObsScene
import "../widgets/ObsSource.js" as ObsSource
import "../widgets/ObsFilter.js" as ObsFilter
import "../widgets/ObsMacro.js" as ObsMacro
import "../widgets/GroupFrame.js" as GroupFrame
import "../widgets/PluginAction.js" as PluginAction
import "../modules/streamdeck/StreamDeck.js" as SD

StudioSection {
    id: propertiesPanel
    readonly property var editorColors: StudioPalette.forItem(propertiesPanel)
    required property var win
    readonly property var i18n: (win && win.i18n) ? win.i18n : ((win && win.service && win.service.i18n) ? win.service.i18n : null)
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    property bool inspectorOnLeft: false
    property bool collapsed: false
    property bool localAutoCollapse: false
    property string activeModalCategory: ""
    property var _detachedSection: null
    property var _detachedSlot: null
    signal toggleSideRequested()
    signal collapseToggled()

    readonly property bool singleHasSpecificConfig: {
        if (!singleSelected || !win.selected) return false
        if (singleIsMonitorOrSummary) return true
        const k = win.selected.kind
        if (["audio_waveform", "obs_scene", "obs_scene_grid", "obs_macro", "plugin_action",
             "streamdeck_pad", "camera_control", "camera_image", "weather", "group_frame",
             "music_player", "twitch_favorites", "favorites", "image", "video", "audio"].indexOf(k) >= 0)
            return true
        if (ObsSource.isSourceKind(k) || ObsFilter.isFilterKind(k) || LayoutLogic.isTwitchWidget(k))
            return true
        const sp = win.store ? win.store.spec(k) : null
        return !!(sp && sp.media)
    }

    function restoreModalSection() {
        if (_detachedSection && _detachedSlot) {
            _detachedSection.parent = _detachedSlot
            _detachedSection.anchors.left = _detachedSlot.left
            _detachedSection.anchors.right = _detachedSlot.right
        }
        _detachedSection = null
        _detachedSlot = null
        activeModalCategory = ""
    }

    function openCategoryModal(categoryId) {
        if (!singleSelected || !win.selected) return
        restoreModalSection()
        let content = null
        let slot = null
        if (categoryId === "general") {
            content = generalSectionContent
            slot = generalSlot
            generalFold.expanded = true
        } else if (categoryId === "geometry") {
            content = geometrySectionContent
            slot = geometrySlot
            geometryFold.expanded = true
        } else if (categoryId === "specific" && singleHasSpecificConfig) {
            content = specificSectionContent
            slot = specificSlot
        } else if (categoryId === "appearance" && !singleIsMonitorOrSummary) {
            content = appearanceSectionContent
            slot = appearanceSlot
            appearanceFold.expanded = true
        }
        if (!content || !slot) return
        _detachedSection = content
        _detachedSlot = slot
        activeModalCategory = categoryId
        content.parent = modalSectionHost
        content.anchors.left = modalSectionHost.left
        content.anchors.right = modalSectionHost.right
        sectionModal.recenter()
        sectionModal.open()
    }

    onCollapsedChanged: {
        if (!collapsed && sectionModal.visible) sectionModal.close()
    }
    onSingleSelectedChanged: {
        if (!singleSelected && sectionModal.visible) sectionModal.close()
    }
    readonly property QtObject inspectorFoldController: QtObject {
        id: foldController
        readonly property bool autoCollapse: (win && typeof win.inspectorAutoCollapse === "boolean") ? win.inspectorAutoCollapse : propertiesPanel.localAutoCollapse
        signal expandAllRequested()
        signal collapseAllRequested()
        signal sectionOpened(var source)
        signal singleOpenEnforced(var token)
        function setAutoCollapse(enabled) {
            if (win && typeof win.inspectorAutoCollapse === "boolean") win.inspectorAutoCollapse = enabled
            else propertiesPanel.localAutoCollapse = enabled
        }
        function notifyOpened(fold) {
            if (autoCollapse && fold) sectionOpened(fold)
        }
        function expandAll() {
            if (autoCollapse) setAutoCollapse(false)
            expandAllRequested()
        }
        function collapseAll() {
            collapseAllRequested()
        }
        function toggleAutoCollapse() {
            const next = !autoCollapse
            setAutoCollapse(next)
            if (next) singleOpenEnforced({ kept: false })
        }
    }
    Connections {
        target: win ? win.store : null
        function onSelectedWidgetChanged() {
            if (foldController.autoCollapse)
                Qt.callLater(function() { foldController.singleOpenEnforced({ kept: false }) })
        }
    }
    Component.onCompleted: {
        if (foldController.autoCollapse)
            Qt.callLater(function() { foldController.singleOpenEnforced({ kept: false }) })
    }
    readonly property bool hasMultipleProfiles: {
        if (!win || !win.service || !win.service.profiles) return false
        win.service.profiles.revision
        return Array.isArray(win.service.profiles.profiles) && win.service.profiles.profiles.length > 1
    }
    readonly property bool multiSelected: win.selectedCount > 1
    readonly property bool singleSelected: win.selectedCount === 1 && !!win.selected
    readonly property var selectedRows: {
        win.store.revision
        const ids = win.selectedIds || []
        const out = []
        for (const id of ids) {
            const w = win.store.widget(id)
            if (w) out.push(w)
        }
        return out
    }
    readonly property bool allSelectedObs: multiSelected && selectedRows.length > 1 && selectedRows.every(w => w.kind === "obs_scene" || ObsSource.isSourceKind(w.kind) || ObsFilter.isFilterKind(w.kind) || w.kind === "obs_macro")
    readonly property var monitorSelectedIds: selectedRows.filter(w => win.store.isMonitor(w.kind) || win.store.isSummary(w.kind)).map(w => w.wid)
    readonly property bool hasMonitorSelected: monitorSelectedIds.length > 0
    readonly property bool allSelectedMonitor: multiSelected && selectedRows.length > 1 && monitorSelectedIds.length === selectedRows.length
    readonly property bool singleIsMonitorOrSummary: singleSelected && (win.store.isMonitor(win.selected.kind) || win.store.isSummary(win.selected.kind))
    readonly property bool singleIsFullPage: singleSelected && ["system", "favorites", "twitch", "video"].includes(win.selected.kind)
    readonly property var fontEditableIds: {
        const excluded = ["audio","audio_waveform","favorites","twitch_favorites","twitch","system","video","music_player","chat","image"]
        return selectedRows.filter(w => excluded.indexOf(w.kind) < 0).map(w => w.wid)
    }
    function obsContractFor(kind) {
        if (kind === "obs_scene") return ObsScene.contract
        if (ObsSource.isSourceKind(kind)) return ObsSource.contractFor(kind)
        if (ObsFilter.isFilterKind(kind)) return ObsFilter.contractFor(kind)
        if (kind === "obs_macro") return ObsMacro.contract
        return null
    }
    function isAlignableKind(kind) {
        if (!kind) return false
        if (kind === "group_frame" || !!obsContractFor(kind)) return true
        return ["text", "clock", "date", "viewers", "peak", "average", "duration", "streamtitle"].includes(kind)
    }
    function isTitleToggleKind(kind) {
        if (!kind) return false
        if (kind === "group_frame" || !!obsContractFor(kind)) return true
        if (win.store.isMonitor(kind) || win.store.isSummary(kind)) return true
        return ["clock", "date", "viewers", "peak", "average", "duration", "streamtitle"].includes(kind)
    }
    readonly property bool singleCanAlignText: singleSelected && isAlignableKind(win.selected.kind)
    readonly property bool singleCanToggleTitle: singleSelected && isTitleToggleKind(win.selected.kind)
    readonly property bool singleShowTitle: {
        win.store.revision
        if (!singleSelected) return true
        const w = win.selected
        const obsC = obsContractFor(w.kind)
        if (obsC) return win.store.pluginSetting(w.wid, obsC, "showTitle") !== false
        if (w.kind === "group_frame") return win.store.pluginSetting(w.wid, GroupFrame.contract, "showTitle") !== false
        return w.monitorHideTitle !== true
    }
    readonly property string singleEffectiveVAlign: {
        win.store.revision
        if (!singleSelected) return "center"
        const w = win.selected
        if (w.titleVAlign === "top" || w.titleVAlign === "center" || w.titleVAlign === "bottom") return w.titleVAlign
        if (w.kind === "group_frame") return "top"
        const obsC = obsContractFor(w.kind)
        if (obsC) {
            const img = win.store.pluginSetting(w.wid, obsC, "imagePath")
            if (typeof img === "string" && img.length > 0) return "bottom"
        }
        return "center"
    }
    function setSingleShowTitle(checked) {
        if (!singleSelected || !win.store.ready) return
        const w = win.selected
        const obsC = obsContractFor(w.kind)
        if (obsC) win.store.setPluginSetting(w.wid, obsC, "showTitle", checked)
        else if (w.kind === "group_frame") win.store.setPluginSetting(w.wid, GroupFrame.contract, "showTitle", checked)
        else win.store.setOption(w.wid, "monitorHideTitle", !checked)
    }
    function applyObsSettingToSelection(key, value) {
        if (!win.store.ready) return
        for (const w of selectedRows) {
            const c = obsContractFor(w.kind)
            if (c) win.store.setPluginSetting(w.wid, c, key, value)
        }
    }
    component InspectorActionButton: Button {
        id: actionBtn
        required property string iconFile
        required property string tip
        property bool active: false
        property bool destructive: false
        property string badgeText: ""
        readonly property color glyphColor: !enabled
            ? propertiesPanel.editorColors.disabled
            : (destructive && (hovered || down))
                ? propertiesPanel.editorColors.danger
                : active ? propertiesPanel.editorColors.accentText
                : hovered ? propertiesPanel.editorColors.accent : propertiesPanel.editorColors.text

        Layout.fillWidth: true
        implicitWidth: 30
        implicitHeight: 30
        padding: 0
        hoverEnabled: true
        Accessible.name: tip
        background: StudioControlBackground {
            owner: actionBtn
            ink: propertiesPanel.editorColors
            selected: actionBtn.active
        }
        contentItem: Item {
            Row {
                anchors.centerIn: parent
                spacing: 3
                Image {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 15
                    height: 15
                    source: Qt.resolvedUrl("icons/actions/" + actionBtn.iconFile)
                    sourceSize: Qt.size(30, 30)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    layer.enabled: actionBtn.visible
                    layer.effect: MultiEffect {
                        colorization: 1
                        colorizationColor: actionBtn.glyphColor
                        autoPaddingEnabled: false
                    }
                }
                Text {
                    visible: actionBtn.badgeText.length > 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: actionBtn.badgeText
                    color: actionBtn.glyphColor
                    font.pixelSize: 11
                    font.bold: true
                    textFormat: Text.PlainText
                }
            }
        }
        Design.EdgeToolTip {
            palette: propertiesPanel.editorColors
            uiScale: propertiesPanel.win && propertiesPanel.win.uiScale ? propertiesPanel.win.uiScale : 1
            id: actionTip
            visible: actionBtn.hovered && actionBtn.tip.length > 0
            delay: 300
            text: actionBtn.tip
        }
    }
    component TextAlignButton: Button {
        id: alignBtn
        required property string alignValue
        required property string iconFile
        required property string tip
        property bool active: false
        readonly property color glyphColor: !enabled
            ? propertiesPanel.editorColors.disabled
            : active ? propertiesPanel.editorColors.accentText
            : hovered ? propertiesPanel.editorColors.accent : propertiesPanel.editorColors.text
        width: 26
        height: 26
        implicitWidth: 26
        implicitHeight: 26
        padding: 0
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        Accessible.name: tip
        background: StudioControlBackground {
            owner: alignBtn
            ink: propertiesPanel.editorColors
            selected: alignBtn.active
        }
        contentItem: Item {
            Image {
                anchors.centerIn: parent
                width: 14
                height: 14
                source: Qt.resolvedUrl("icons/actions/" + alignBtn.iconFile)
                sourceSize: Qt.size(28, 28)
                fillMode: Image.PreserveAspectFit
                smooth: true
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1
                    colorizationColor: alignBtn.glyphColor
                    autoPaddingEnabled: false
                }
            }
        }
        Design.EdgeToolTip {
            palette: propertiesPanel.editorColors
            uiScale: propertiesPanel.win && propertiesPanel.win.uiScale ? propertiesPanel.win.uiScale : 1
            id: alignTip
            visible: alignBtn.hovered
            delay: 300
            text: alignBtn.tip
        }
    }
    component InspectorRailButton: Button {
        id: railBtn
        required property string iconFile
        required property string tip
        property bool active: false
        property bool destructive: false
        readonly property color glyphColor: !enabled
            ? propertiesPanel.editorColors.disabled
            : (destructive && (hovered || down))
                ? propertiesPanel.editorColors.danger
                : active ? propertiesPanel.editorColors.accentText
                : hovered ? propertiesPanel.editorColors.accent : propertiesPanel.editorColors.text

        Layout.alignment: Qt.AlignHCenter
        implicitWidth: 34
        implicitHeight: 34
        padding: 0
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        Accessible.name: tip
        background: StudioControlBackground {
            owner: railBtn
            ink: propertiesPanel.editorColors
            selected: railBtn.active
            flat: !railBtn.active
        }
        contentItem: Item {
            Image {
                anchors.centerIn: parent
                width: 16
                height: 16
                source: Qt.resolvedUrl("icons/actions/" + railBtn.iconFile)
                sourceSize: Qt.size(32, 32)
                fillMode: Image.PreserveAspectFit
                smooth: true
                layer.enabled: railBtn.visible
                layer.effect: MultiEffect {
                    colorization: 1
                    colorizationColor: railBtn.glyphColor
                    autoPaddingEnabled: false
                }
            }
        }
        Design.EdgeToolTip {
            palette: propertiesPanel.editorColors
            uiScale: propertiesPanel.win && propertiesPanel.win.uiScale ? propertiesPanel.win.uiScale : 1
            visible: railBtn.hovered && railBtn.tip.length > 0
            delay: 140
            x: propertiesPanel.inspectorOnLeft ? (railBtn.width + 6) : (-width - 6)
            y: Math.round((railBtn.height - height) / 2)
            text: railBtn.tip
        }
    }

    theme: propertiesPanel.editorColors
    readonly property int scrollBarWidth: 5
    readonly property int scrollGutter: 10
    Layout.preferredWidth:332; Layout.fillHeight:true

    // Compact icon rail when Inspector is retracted: category buttons open a focused config modal.
    ColumnLayout {
        id: collapsedInspectorRail
        objectName: "collapsedInspectorRail"
        anchors.fill: parent
        anchors.topMargin: 10
        anchors.bottomMargin: 10
        anchors.leftMargin: 4
        anchors.rightMargin: 4
        spacing: 6
        visible: propertiesPanel.collapsed

        InspectorRailButton {
            objectName: "expandInspectorButton"
            iconFile: propertiesPanel.inspectorOnLeft ? "arrow-right.svg" : "arrow-left.svg"
            tip: propertiesPanel.tr("studio.inspector.expandColumn", null, "Afficher l’inspecteur complet")
            onClicked: propertiesPanel.collapseToggled()
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            Layout.preferredHeight: 1
            color: propertiesPanel.editorColors.border
            opacity: 0.55
        }

        InspectorRailButton {
            objectName: "inspectorRailGeneralButton"
            iconFile: "edit.svg"
            active: propertiesPanel.activeModalCategory === "general"
            enabled: propertiesPanel.singleSelected && win.store.ready
            tip: propertiesPanel.tr("studio.inspector.generalFold", null, "Général")
            onClicked: propertiesPanel.openCategoryModal("general")
        }

        InspectorRailButton {
            objectName: "inspectorRailGeometryButton"
            iconFile: "grid.svg"
            active: propertiesPanel.activeModalCategory === "geometry"
            enabled: propertiesPanel.singleSelected && win.store.ready
            tip: propertiesPanel.tr("studio.inspector.geometryFold", null, "Position et dimensions")
            onClicked: propertiesPanel.openCategoryModal("geometry")
        }

        InspectorRailButton {
            objectName: "inspectorRailSpecificButton"
            visible: propertiesPanel.singleHasSpecificConfig
            iconFile: "sliders.svg"
            active: propertiesPanel.activeModalCategory === "specific"
            enabled: propertiesPanel.singleSelected && win.store.ready
            tip: propertiesPanel.tr("studio.inspector.categoryConfig", null, "Configuration du widget")
            onClicked: propertiesPanel.openCategoryModal("specific")
        }

        InspectorRailButton {
            objectName: "inspectorRailAppearanceButton"
            visible: propertiesPanel.singleSelected && !propertiesPanel.singleIsMonitorOrSummary
            iconFile: "eye.svg"
            active: propertiesPanel.activeModalCategory === "appearance"
            enabled: propertiesPanel.singleSelected && win.store.ready
            tip: propertiesPanel.tr("studio.monitor.appearanceFold", null, "Apparence et informations")
            onClicked: propertiesPanel.openCategoryModal("appearance")
        }

        Item { Layout.fillHeight: true }

        InspectorRailButton {
            objectName: "inspectorRailDeleteButton"
            iconFile: "trash.svg"
            destructive: true
            enabled: win.selectedCount > 0 && win.store.ready
            tip: propertiesPanel.multiSelected
                ? propertiesPanel.tr("studio.catalog.deleteSelectedMany", { count: win.selectedCount }, "Supprimer les " + win.selectedCount + " widgets sélectionnés (Suppr)")
                : propertiesPanel.tr("studio.catalog.deleteSelectedOne", null, "Supprimer le widget sélectionné (Suppr)")
            onClicked: win.requestSelectionDeletion()
        }
    }

    ColumnLayout {
        anchors.fill:parent; anchors.margins:10; spacing:7
        visible: !propertiesPanel.collapsed
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Button {
                id: collapseInspectorBtn
                objectName: "collapseInspectorButton"
                width: 26
                height: 26
                implicitWidth: 26
                implicitHeight: 26
                padding: 0
                hoverEnabled: true
                focusPolicy: Qt.NoFocus
                Accessible.name: propertiesPanel.tr("studio.inspector.collapseColumn", null, "Réduire l’inspecteur")
                onClicked: propertiesPanel.collapseToggled()
                background: Rectangle {
                    radius: 5
                    color: collapseInspectorBtn.down ? propertiesPanel.editorColors.pressed
                        : collapseInspectorBtn.hovered ? propertiesPanel.editorColors.hover : "transparent"
                }
                contentItem: Item {
                    Image {
                        anchors.centerIn: parent
                        width: 15
                        height: 15
                        source: Qt.resolvedUrl(propertiesPanel.inspectorOnLeft ? "icons/actions/arrow-left.svg" : "icons/actions/arrow-right.svg")
                        sourceSize: Qt.size(30, 30)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        layer.enabled: collapseInspectorBtn.visible
                        layer.effect: MultiEffect {
                            colorization: 1
                            colorizationColor: collapseInspectorBtn.hovered ? propertiesPanel.editorColors.accent : propertiesPanel.editorColors.accentText
                            autoPaddingEnabled: false
                        }
                    }
                }
                Design.EdgeToolTip {
                    palette: propertiesPanel.editorColors
                    uiScale: propertiesPanel.win && propertiesPanel.win.uiScale ? propertiesPanel.win.uiScale : 1
                    visible: collapseInspectorBtn.hovered
                    delay: 250
                    text: propertiesPanel.tr("studio.inspector.collapseColumn", null, "Réduire l’inspecteur")
                }
            }
            StudioHeading { Layout.fillWidth: true; theme: propertiesPanel.editorColors; text: propertiesPanel.tr("studio.inspector.heading", null, "Propriétés du widget") }
            Button {
                id: toggleSideBtn
                objectName: "toggleInspectorSideButton"
                width: 26
                height: 26
                implicitWidth: 26
                implicitHeight: 26
                padding: 0
                hoverEnabled: true
                Accessible.name: propertiesPanel.inspectorOnLeft
                    ? propertiesPanel.tr("studio.inspector.dockRight", null, "Déplacer l’inspecteur à droite")
                    : propertiesPanel.tr("studio.inspector.dockLeft", null, "Déplacer l’inspecteur à gauche")
                onClicked: propertiesPanel.toggleSideRequested()
                background: Rectangle {
                    radius: 5
                    color: toggleSideBtn.down ? propertiesPanel.editorColors.pressed
                        : toggleSideBtn.hovered ? propertiesPanel.editorColors.hover : "transparent"
                }
                contentItem: Item {
                    Image {
                        anchors.centerIn: parent
                        width: 15
                        height: 15
                        source: Qt.resolvedUrl(propertiesPanel.inspectorOnLeft ? "icons/actions/dock-right.svg" : "icons/actions/dock-left.svg")
                        sourceSize: Qt.size(30, 30)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            colorization: 1
                            colorizationColor: toggleSideBtn.hovered ? propertiesPanel.editorColors.accent : propertiesPanel.editorColors.muted
                            autoPaddingEnabled: false
                        }
                    }
                }
                Design.EdgeToolTip {
                    palette: propertiesPanel.editorColors
                    uiScale: propertiesPanel.win && propertiesPanel.win.uiScale ? propertiesPanel.win.uiScale : 1
                    id: sideTip
                    visible: toggleSideBtn.hovered
                    delay: 300
                    text: propertiesPanel.inspectorOnLeft
                        ? propertiesPanel.tr("studio.inspector.dockRight", null, "Déplacer l’inspecteur à droite")
                        : propertiesPanel.tr("studio.inspector.dockLeft", null, "Déplacer l’inspecteur à gauche")
                }
            }
        }
        RowLayout {
            id: inspectorActionBar
            objectName: "inspectorActionBar"
            Layout.fillWidth: true
            spacing: 4
            InspectorActionButton {
                objectName: "expandAllFoldsButton"
                iconFile: "expand-all.svg"
                tip: propertiesPanel.tr("studio.inspector.expandAll", null, "Tout déplier")
                enabled: win.selectedCount > 0
                onClicked: foldController.expandAll()
            }
            InspectorActionButton {
                objectName: "collapseAllFoldsButton"
                iconFile: "collapse-all.svg"
                tip: propertiesPanel.tr("studio.inspector.collapseAll", null, "Tout replier")
                enabled: win.selectedCount > 0
                onClicked: foldController.collapseAll()
            }
            InspectorActionButton {
                objectName: "autoCollapseFoldsButton"
                iconFile: "accordion.svg"
                active: foldController.autoCollapse
                tip: foldController.autoCollapse
                    ? propertiesPanel.tr("studio.inspector.autoCollapseOn", null, "Repli automatique activé (une section à la fois)")
                    : propertiesPanel.tr("studio.inspector.autoCollapseOff", null, "Repli automatique (une section à la fois)")
                enabled: win.selectedCount > 0
                onClicked: foldController.toggleAutoCollapse()
            }
            Rectangle {
                Layout.preferredWidth: 1
                Layout.preferredHeight: 18
                Layout.leftMargin: 2
                Layout.rightMargin: 2
                color: propertiesPanel.editorColors.border
            }
            InspectorActionButton {
                objectName: "deleteWidgetButton"
                iconFile: "trash.svg"
                destructive: true
                badgeText: propertiesPanel.multiSelected ? String(win.selectedCount) : ""
                tip: propertiesPanel.multiSelected
                    ? propertiesPanel.tr("studio.catalog.deleteSelectedMany", { count: win.selectedCount }, "Supprimer les " + win.selectedCount + " widgets sélectionnés (Suppr)")
                    : propertiesPanel.tr("studio.catalog.deleteSelectedOne", null, "Supprimer le widget sélectionné (Suppr)")
                enabled: win.selectedCount > 0 && win.store.ready
                onClicked: win.requestSelectionDeletion()
                Keys.onPressed: event => win.deleteKey(event, propertiesPanel.multiSelected ? "widgets" : "widget", win.store.selectedWidget)
            }
        }
        StudioSmallText {
            visible: win.store.hasClipboardWidget
            theme: propertiesPanel.editorColors
            text: propertiesPanel.tr("studio.inspector.clipboardNote", { label: win.store.clipboardLabel }, "Presse-papiers : " + win.store.clipboardLabel + " · Ctrl+V pour coller")
        }
        StudioSmallText { theme: propertiesPanel.editorColors; visible:win.selectedCount === 0; text:propertiesPanel.tr("studio.inspector.emptySelection", null, "Sélectionne un widget (Ctrl+clic pour ajouter/retirer, Shift+clic pour une plage, ou glisse un rectangle).") }
        Item { Layout.fillHeight: true; visible: win.selectedCount === 0 }
        ScrollView {
            id: multiProps
            objectName: "multiSelectionInspector"
            Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 0; Layout.preferredHeight: 200
            visible: propertiesPanel.multiSelected
            clip: true; contentWidth: availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            ScrollBar.vertical: ScrollBar {
                id: multiPropsScrollBar
                objectName: "multiInspectorScrollBar"
                readonly property bool canScroll: size > 0 && size < 0.999
                property bool scrollingRecent: false
                readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed)
                parent: multiProps
                x: multiProps.width - width
                y: multiProps.topPadding
                height: multiProps.availableHeight
                z: 5
                width: propertiesPanel.scrollBarWidth
                implicitWidth: propertiesPanel.scrollBarWidth
                padding: 0
                topPadding: 2
                bottomPadding: 2
                policy: ScrollBar.AsNeeded
                visible: canScroll
                hoverEnabled: true
                minimumSize: 0.14
                onCanScrollChanged: if (!canScroll) { multiScrollHideTimer.stop(); scrollingRecent = false }
                onPositionChanged: if (canScroll) { scrollingRecent = true; multiScrollHideTimer.restart() }
                onActiveChanged: if (active && canScroll) { scrollingRecent = true; multiScrollHideTimer.restart() }
                Timer {
                    id: multiScrollHideTimer
                    interval: 450
                    repeat: false
                    onTriggered: multiPropsScrollBar.scrollingRecent = false
                }
                contentItem: Rectangle {
                    implicitWidth: propertiesPanel.scrollBarWidth
                    implicitHeight: 24
                    radius: 2.5
                    color: multiPropsScrollBar.pressed ? propertiesPanel.editorColors.accent : propertiesPanel.editorColors.muted
                    opacity: !multiPropsScrollBar.shown ? 0.0 : multiPropsScrollBar.pressed ? 0.68 : multiPropsScrollBar.hovered ? 0.50 : 0.30
                    Behavior on opacity {
                        NumberAnimation {
                            duration: multiPropsScrollBar.shown ? 110 : 240
                            easing.type: multiPropsScrollBar.shown ? Easing.OutCubic : Easing.InOutQuad
                        }
                    }
                }
                background: Rectangle { implicitWidth: propertiesPanel.scrollBarWidth; radius: 2.5; color: "transparent" }
            }
            ColumnLayout {
                width: Math.max(0, multiProps.availableWidth - propertiesPanel.scrollGutter)
                spacing: 8
                StudioHeading { theme: propertiesPanel.editorColors; text: propertiesPanel.tr("studio.inspector.multiSelectedHeading", { count: win.selectedCount }, win.selectedCount + " widgets sélectionnés") }
                StudioSmallText {
                    theme: propertiesPanel.editorColors
                    text: propertiesPanel.tr("studio.inspector.multiSelectedHint", null, "Glisse n’importe quel widget sélectionné pour déplacer tout le groupe, ou utilise les actions ci-dessous.")
                }
                StudioButton {
                    Layout.fillWidth: true
                    text: propertiesPanel.tr("studio.inspector.clearSelection", null, "Tout désélectionner")
                    onClicked: win.store.clearSelection()
                }
                StudioFold {
                    id: multiMoveFold
                    property int nudgeStep: 2
                    title: propertiesPanel.tr("studio.inspector.multiPositionFold", null, "Position et alignement"); expanded: true
                    RowLayout {
                        Layout.fillWidth: true; spacing: 4
                        StudioFieldLabel { Layout.fillWidth: true; theme: propertiesPanel.editorColors; text: propertiesPanel.tr("studio.inspector.nudgeStep", null, "Pas de déplacement") }
                        Repeater {
                            model: [1, 2, 4]
                            StudioButton {
                                required property int modelData
                                text: modelData + "c"
                                highlighted: multiMoveFold.nudgeStep === modelData
                                leftPadding: 8; rightPadding: 8
                                onClicked: multiMoveFold.nudgeStep = modelData
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        StudioButton { Layout.fillWidth: true; text: "←"; Accessible.name: propertiesPanel.tr("studio.inspector.nudgeLeft", null, "Déplacer à gauche"); onClicked: win.store.nudgeWidgets(win.selectedIds, -multiMoveFold.nudgeStep, 0) }
                        StudioButton { Layout.fillWidth: true; text: "↑"; Accessible.name: propertiesPanel.tr("studio.inspector.nudgeUp", null, "Déplacer en haut"); onClicked: win.store.nudgeWidgets(win.selectedIds, 0, -multiMoveFold.nudgeStep) }
                        StudioButton { Layout.fillWidth: true; text: "↓"; Accessible.name: propertiesPanel.tr("studio.inspector.nudgeDown", null, "Déplacer en bas"); onClicked: win.store.nudgeWidgets(win.selectedIds, 0, multiMoveFold.nudgeStep) }
                        StudioButton { Layout.fillWidth: true; text: "→"; Accessible.name: propertiesPanel.tr("studio.inspector.nudgeRight", null, "Déplacer à droite"); onClicked: win.store.nudgeWidgets(win.selectedIds, multiMoveFold.nudgeStep, 0) }
                    }
                    StudioFieldLabel { theme: propertiesPanel.editorColors; text: propertiesPanel.tr("studio.inspector.alignSelection", null, "Aligner la sélection") }
                    GridLayout {
                        Layout.fillWidth: true; columns: 2; columnSpacing: 6; rowSpacing: 6
                        StudioButton { Layout.fillWidth: true; text: propertiesPanel.tr("studio.inspector.alignLeft", null, "Aligner à gauche"); onClicked: win.store.alignWidgets(win.selectedIds, "left") }
                        StudioButton { Layout.fillWidth: true; text: propertiesPanel.tr("studio.inspector.alignRight", null, "Aligner à droite"); onClicked: win.store.alignWidgets(win.selectedIds, "right") }
                        StudioButton { Layout.fillWidth: true; text: propertiesPanel.tr("studio.inspector.alignTop", null, "Aligner en haut"); onClicked: win.store.alignWidgets(win.selectedIds, "top") }
                        StudioButton { Layout.fillWidth: true; text: propertiesPanel.tr("studio.inspector.alignBottom", null, "Aligner en bas"); onClicked: win.store.alignWidgets(win.selectedIds, "bottom") }
                    }
                }
                StudioFold {
                    visible: propertiesPanel.fontEditableIds.length > 0
                    title: propertiesPanel.tr("studio.inspector.sharedFontFold", null, "Police commune"); expanded: true
                    RowLayout {
                        id: fontBatchRow
                        Layout.fillWidth: true; spacing: 6
                        readonly property int baseSize: propertiesPanel.selectedRows.length > 0 ? propertiesPanel.selectedRows[0].fontSize : 24
                        StudioButton {
                            text: "−"
                            onClicked: win.store.setOptionMany(propertiesPanel.fontEditableIds, "fontSize", Math.max(10, fontBatchRow.baseSize - 2))
                        }
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: fontBatchRow.baseSize + " px"
                            color: propertiesPanel.editorColors.text
                            font.pixelSize: 14
                            font.bold: true
                        }
                        StudioButton {
                            text: "+"
                            onClicked: win.store.setOptionMany(propertiesPanel.fontEditableIds, "fontSize", Math.min(80, fontBatchRow.baseSize + 2))
                        }
                    }
                }
                StudioFold {
                    visible: propertiesPanel.allSelectedObs
                    title: propertiesPanel.tr("studio.inspector.batchObsFold", null, "Apparence OBS (lot)"); expanded: true
                    StudioSwitch {
                        text: propertiesPanel.tr("studio.inspector.showTitle", null, "Afficher le titre")
                        checked: {
                            win.store.revision
                            if (!propertiesPanel.allSelectedObs || propertiesPanel.selectedRows.length === 0) return true
                            const w = propertiesPanel.selectedRows[0]
                            const c = propertiesPanel.obsContractFor(w.kind)
                            const v = c ? win.store.pluginSetting(w.wid, c, "showTitle") : undefined
                            return v !== false
                        }
                        onToggled: propertiesPanel.applyObsSettingToSelection("showTitle", checked)
                    }
                    StudioSmallText {
                        theme: propertiesPanel.editorColors
                        text: propertiesPanel.tr("studio.inspector.batchObsNote", null, "S’applique immédiatement à tous les widgets OBS sélectionnés.")
                    }
                }
                StudioFold {
                    objectName: "multiAppearanceFold"
                    visible: propertiesPanel.multiSelected
                    title: propertiesPanel.tr("studio.inspector.batchGlobalFold", null, "Apparence globale (lot)"); expanded: true
                    StudioSwitch {
                        objectName: "multiInheritGlobalSwitch"
                        text: propertiesPanel.tr("studio.inspector.inheritGlobal", null, "Hériter de l’apparence globale")
                        enabled: propertiesPanel.hasMonitorSelected && win.store.ready
                        checked: propertiesPanel.hasMonitorSelected && propertiesPanel.selectedRows
                            .filter(w => win.store.isMonitor(w.kind) || win.store.isSummary(w.kind))
                            .every(w => w.monitorUseGlobalDesign === true)
                        onToggled: if (propertiesPanel.hasMonitorSelected) win.store.setOptionMany(propertiesPanel.monitorSelectedIds, "monitorUseGlobalDesign", checked)
                    }
                    StudioSmallText {
                        visible: !propertiesPanel.hasMonitorSelected
                        theme: propertiesPanel.editorColors
                        text: propertiesPanel.tr("studio.inspector.inheritGlobalBatchNoneNote", null, "Aucun widget sélectionné ne dispose de style de carte local configurable.")
                    }
                    StudioSmallText {
                        visible: propertiesPanel.hasMonitorSelected && !propertiesPanel.allSelectedMonitor
                        theme: propertiesPanel.editorColors
                        text: propertiesPanel.tr("studio.inspector.inheritGlobalBatchPartialNote", { count: propertiesPanel.monitorSelectedIds.length }, "S’applique uniquement aux " + propertiesPanel.monitorSelectedIds.length + " widgets de monitoring sélectionnés.")
                    }
                }
            }
        }
        ScrollView {
            id:props; Layout.fillWidth:true; Layout.fillHeight:true; Layout.minimumHeight:0; Layout.preferredHeight:200; visible:propertiesPanel.singleSelected; clip:true; contentWidth:availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            ScrollBar.vertical: ScrollBar {
                id: propsScrollBar
                objectName: "inspectorScrollBar"
                readonly property bool canScroll: size > 0 && size < 0.999
                property bool scrollingRecent: false
                readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed)
                parent: props
                x: props.width - width
                y: props.topPadding
                height: props.availableHeight
                z: 5
                width: propertiesPanel.scrollBarWidth
                implicitWidth: propertiesPanel.scrollBarWidth
                padding: 0
                topPadding: 2
                bottomPadding: 2
                policy: ScrollBar.AsNeeded
                visible: canScroll
                hoverEnabled: true
                minimumSize: 0.14
                onCanScrollChanged: if (!canScroll) { propsScrollHideTimer.stop(); scrollingRecent = false }
                onPositionChanged: if (canScroll) { scrollingRecent = true; propsScrollHideTimer.restart() }
                onActiveChanged: if (active && canScroll) { scrollingRecent = true; propsScrollHideTimer.restart() }
                Timer {
                    id: propsScrollHideTimer
                    interval: 450
                    repeat: false
                    onTriggered: propsScrollBar.scrollingRecent = false
                }
                contentItem: Rectangle {
                    implicitWidth: propertiesPanel.scrollBarWidth
                    implicitHeight: 24
                    radius: 2.5
                    color: propsScrollBar.pressed ? propertiesPanel.editorColors.accent : propertiesPanel.editorColors.muted
                    opacity: !propsScrollBar.shown ? 0.0 : propsScrollBar.pressed ? 0.68 : propsScrollBar.hovered ? 0.50 : 0.30
                    Behavior on opacity {
                        NumberAnimation {
                            duration: propsScrollBar.shown ? 110 : 240
                            easing.type: propsScrollBar.shown ? Easing.OutCubic : Easing.InOutQuad
                        }
                    }
                }
                background: Rectangle { implicitWidth: propertiesPanel.scrollBarWidth; radius: 2.5; color: "transparent" }
            }
            ColumnLayout {
                width: Math.max(0, props.availableWidth - propertiesPanel.scrollGutter); spacing:8
                // Selected widget identity card (matches ui.png: icon badge + name/category + live W×H pill).
                Rectangle {
                    id: selectedWidgetCard
                    objectName: "inspectorWidgetSummaryCard"
                    readonly property var selectedSpec: {
                        if (win && win.store) win.store.revision
                        const base = win.selected ? win.store.spec(win.selected.kind) : null
                        if (!base || base.kind !== "plugin_action" || !win.selected || !win.selected.wid) return base
                        const eff = JSON.parse(PluginAction.effective(win.store, win.selected.wid))
                        if (!eff || !eff.actionId) return base
                        const rt = win.service ? win.service.streamDeckRuntime : null
                        const def = SD.findActionDef(eff.actionId, rt ? rt.pluginActions : [])
                        if (!def || def.id === "none") return base
                        const catLow = String(def.category || def.group || "").toLowerCase()
                        const svcs = Array.isArray(def.services) ? def.services : []
                        const grp = (catLow.indexOf("obs") >= 0 || svcs.indexOf("obs") >= 0) ? "OBS"
                            : (catLow.indexOf("audio") >= 0 ? "Audio" : base.group)
                        const displayName = SD.describeAction(def, propertiesPanel.i18n).title
                        return Object.assign({}, base, {
                            kind: "plugin_action::" + def.id,
                            name: displayName,
                            group: grp
                        })
                    }
                    readonly property var selectedMeta: CatalogLogic.describeWidget(selectedSpec, false, propertiesPanel.i18n)
                    Layout.fillWidth: true
                    implicitHeight: 54
                    radius: 10
                    color: propertiesPanel.editorColors.bg
                    border.width: 1
                    border.color: propertiesPanel.editorColors.border

                    RowLayout {
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                        spacing: 10

                        Rectangle {
                            Layout.preferredWidth: 34
                            Layout.preferredHeight: 34
                            radius: 8
                            color: propertiesPanel.editorColors.surface
                            border.width: 1
                            border.color: propertiesPanel.editorColors.border

                            Image {
                                anchors.centerIn: parent
                                width: 18
                                height: 18
                                source: selectedWidgetCard.selectedMeta.iconPath ? Qt.resolvedUrl(selectedWidgetCard.selectedMeta.iconPath) : ""
                                sourceSize: Qt.size(36, 36)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                layer.enabled: !selectedWidgetCard.selectedMeta.isBrand && visible
                                layer.effect: MultiEffect {
                                    colorization: 1
                                    colorizationColor: propertiesPanel.editorColors.accentText
                                    autoPaddingEnabled: false
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 1
                            Text {
                                Layout.fillWidth: true
                                text: {
                                    const s = selectedWidgetCard.selectedSpec
                                    return s ? propertiesPanel.tr("catalog.widget." + s.kind, null, s.name) : ""
                                }
                                font.pixelSize: 14
                                font.bold: true
                                color: propertiesPanel.editorColors.text
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }
                            Text {
                                Layout.fillWidth: true
                                text: selectedWidgetCard.selectedSpec && selectedWidgetCard.selectedSpec.group
                                    ? CatalogLogic.categoryLabel(selectedWidgetCard.selectedSpec.group, selectedWidgetCard.selectedSpec.group, propertiesPanel.i18n)
                                    : ""
                                font.pixelSize: 11
                                color: propertiesPanel.editorColors.muted
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }
                        }

                        Rectangle {
                            implicitWidth: Math.max(42, selectedSizeLabel.implicitWidth + 14)
                            implicitHeight: 24
                            radius: 7
                            color: propertiesPanel.editorColors.surface
                            border.width: 1
                            border.color: propertiesPanel.editorColors.border
                            Text {
                                id: selectedSizeLabel
                                anchors.centerIn: parent
                                text: {
                                    win.store.revision
                                    if (!win.selected) return ""
                                    return Math.round(win.selected.gw) + " × " + Math.round(win.selected.gh)
                                }
                                font.pixelSize: 11
                                font.bold: true
                                color: propertiesPanel.editorColors.text
                                textFormat: Text.PlainText
                            }
                        }
                    }
                }
                Item {
                    id: generalSlot
                    Layout.fillWidth: true
                    implicitHeight: generalSectionContent.parent === generalSlot ? generalSectionContent.implicitHeight : 0
                    visible: generalSectionContent.parent === generalSlot
                    ColumnLayout {
                        id: generalSectionContent
                        anchors.left: parent.left
                        anchors.right: parent.right
                        spacing: 7
                        StudioFold {
                            id: generalFold
                            title: propertiesPanel.tr("studio.inspector.generalFold", null, "Général"); expanded:true
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        visible: propertiesPanel.singleCanToggleTitle || propertiesPanel.singleCanAlignText
                        StudioSwitch {
                            id: generalShowTitleSwitch
                            objectName: "widgetShowTitleSwitch"
                            visible: propertiesPanel.singleCanToggleTitle
                            Layout.fillWidth: true
                            text: propertiesPanel.tr("studio.inspector.showTitle", null, "Afficher le titre")
                            enabled: propertiesPanel.singleSelected && win.store.ready
                            checked: propertiesPanel.singleShowTitle
                            onToggled: propertiesPanel.setSingleShowTitle(checked)
                        }
                        Item { Layout.fillWidth: true; visible: !propertiesPanel.singleCanToggleTitle }
                        RowLayout {
                            visible: propertiesPanel.singleCanAlignText
                            spacing: 4
                            TextAlignButton {
                                objectName: "alignTextTopButton"
                                alignValue: "top"
                                iconFile: "align-top.svg"
                                tip: propertiesPanel.tr("studio.inspector.alignTextTop", null, "Aligner le texte en haut")
                                enabled: propertiesPanel.singleSelected && win.store.ready
                                active: propertiesPanel.singleEffectiveVAlign === "top"
                                onClicked: if (win.selected) win.store.setOption(win.selected.wid, "titleVAlign", "top")
                            }
                            TextAlignButton {
                                objectName: "alignTextCenterButton"
                                alignValue: "center"
                                iconFile: "align-middle.svg"
                                tip: propertiesPanel.tr("studio.inspector.alignTextCenter", null, "Centrer le texte verticalement")
                                enabled: propertiesPanel.singleSelected && win.store.ready
                                active: propertiesPanel.singleEffectiveVAlign === "center"
                                onClicked: if (win.selected) win.store.setOption(win.selected.wid, "titleVAlign", "center")
                            }
                            TextAlignButton {
                                objectName: "alignTextBottomButton"
                                alignValue: "bottom"
                                iconFile: "align-bottom.svg"
                                tip: propertiesPanel.tr("studio.inspector.alignTextBottom", null, "Aligner le texte en bas")
                                enabled: propertiesPanel.singleSelected && win.store.ready
                                active: propertiesPanel.singleEffectiveVAlign === "bottom"
                                onClicked: if (win.selected) win.store.setOption(win.selected.wid, "titleVAlign", "bottom")
                            }
                        }
                    }
                    StudioFieldLabel { theme: propertiesPanel.editorColors; text:propertiesPanel.tr("studio.inspector.customTitleLabel", null, "Titre / texte personnalisé") }
                    StudioPropertyInput { win: propertiesPanel.win; Layout.fillWidth:true; roleName:"label"; maximumLength:500; placeholderText:propertiesPanel.tr("studio.inspector.defaultTitlePlaceholder", null, "Titre par défaut") }
                        }
                    }
                }
                Item {
                    id: geometrySlot
                    Layout.fillWidth: true
                    implicitHeight: geometrySectionContent.parent === geometrySlot ? geometrySectionContent.implicitHeight : 0
                    visible: geometrySectionContent.parent === geometrySlot
                    ColumnLayout {
                        id: geometrySectionContent
                        anchors.left: parent.left
                        anchors.right: parent.right
                        spacing: 7
                        StudioFold {
                            id: geometryFold
                            title:propertiesPanel.tr("studio.inspector.geometryFold", null, "Position et dimensions"); expanded:true
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 8
                        rowSpacing: 6
                        StudioGeoField { win: propertiesPanel.win; compact: true; caption:propertiesPanel.tr("studio.inspector.geoXShort", null, "X"); roleName:"gx"; high: Math.max(1, (propertiesPanel.win.store && propertiesPanel.win.store.canvasCols ? propertiesPanel.win.store.canvasCols : 64) - 1) }
                        StudioGeoField { win: propertiesPanel.win; compact: true; caption:propertiesPanel.tr("studio.inspector.geoYShort", null, "Y"); roleName:"gy"; high: Math.max(1, (propertiesPanel.win.store && propertiesPanel.win.store.canvasRows ? propertiesPanel.win.store.canvasRows : 18) - 1) }
                        StudioGeoField { win: propertiesPanel.win; compact: true; caption:propertiesPanel.tr("studio.inspector.geoWShort", null, "L"); roleName:"gw"; low:1; high: propertiesPanel.win.store && propertiesPanel.win.store.canvasCols ? propertiesPanel.win.store.canvasCols : 64 }
                        StudioGeoField { win: propertiesPanel.win; compact: true; caption:propertiesPanel.tr("studio.inspector.geoHShort", null, "H"); roleName:"gh"; low:1; high: propertiesPanel.win.store && propertiesPanel.win.store.canvasRows ? propertiesPanel.win.store.canvasRows : 18 }
                    }
                    StudioSmallText { theme: propertiesPanel.editorColors; text:propertiesPanel.tr("studio.inspector.geoNote", null, "Saisis une valeur puis Entrée ou Tab. Échap annule. Les dimensions restent en cellules de grille.") }
                    StudioGeoField { win: propertiesPanel.win;
                        visible:!!win.selected && !["audio","audio_waveform","favorites","twitch_favorites","twitch","system","video","music_player","chat","image"].includes(win.selected.kind)
                        caption:propertiesPanel.tr("studio.inspector.geoFont", null, "Police (px logiques)"); roleName:"fontSize"; low:10; high:80
                    }
                        }
                    }
                }
                Item {
                    id: specificSlot
                    Layout.fillWidth: true
                    implicitHeight: specificSectionContent.parent === specificSlot ? specificSectionContent.implicitHeight : 0
                    visible: specificSectionContent.parent === specificSlot && propertiesPanel.singleHasSpecificConfig
                    ColumnLayout {
                        id: specificSectionContent
                        anchors.left: parent.left
                        anchors.right: parent.right
                        spacing: 7
                Wave.StudioWaveformProperties { store:win.store; selected:visible ? win.selected : null; audioNodes:visible && win.service ? win.service.audioNodes : []; i18n: propertiesPanel.i18n; visible: !!win.selected && win.selected.kind === "audio_waveform" }
                StudioObsSceneProperties { win: propertiesPanel.win; visible: !!win.selected && win.selected.kind === "obs_scene" }
                StudioObsSceneGridProperties { win: propertiesPanel.win; visible: !!win.selected && win.selected.kind === "obs_scene_grid" }
                StudioObsSourceProperties { win: propertiesPanel.win; visible: !!win.selected && ObsSource.isSourceKind(win.selected.kind) }
                StudioObsFilterProperties { win: propertiesPanel.win; visible: !!win.selected && ObsFilter.isFilterKind(win.selected.kind) }
                StudioObsMacroProperties { win: propertiesPanel.win; visible: !!win.selected && win.selected.kind === "obs_macro" }
                StudioPluginActionProperties { win: propertiesPanel.win; visible: !!win.selected && win.selected.kind === "plugin_action" }
                StudioStreamDeckPadProperties { win: propertiesPanel.win; visible: !!win.selected && win.selected.kind === "streamdeck_pad" }
                StudioCameraControlProperties { win: propertiesPanel.win; visible: !!win.selected && win.selected.kind === "camera_control" }
                StudioCameraImageProperties { win: propertiesPanel.win; visible: !!win.selected && win.selected.kind === "camera_image" }
                StudioWeatherProperties { win: propertiesPanel.win; visible: !!win.selected && win.selected.kind === "weather" }
                StudioGroupFrameProperties { win: propertiesPanel.win; visible: !!win.selected && win.selected.kind === "group_frame" }
                StudioMusicPlayerProperties { win: propertiesPanel.win; visible: !!win.selected && win.selected.kind === "music_player" }
                StudioTwitchAccountProperties { win: propertiesPanel.win; visible: !!win.selected && LayoutLogic.isTwitchWidget(win.selected.kind) }
                StudioFavoriteProperties { win: propertiesPanel.win; visible: !!win.selected && win.selected.kind === "twitch_favorites" }
                MonitorProperties { Layout.fillWidth:true; visible:propertiesPanel.singleIsMonitorOrSummary; store:win.store; service:win.service; selected:visible?win.selected:null; popupZoom:propertiesPanel.win.uiScale }
                StudioFieldLabel { theme: propertiesPanel.editorColors; visible:!!win.selected && ["image","video"].includes(win.selected.kind); text:propertiesPanel.tr("studio.inspector.filePathLabel", null, "Chemin absolu du fichier / dossier") }
                StudioPropertyInput { win: propertiesPanel.win; visible:!!win.selected && ["image","video"].includes(win.selected.kind); Layout.fillWidth:true; roleName:"path"; maximumLength:2000; placeholderText:"/home/…" }
                StudioAudioRoute {
                    visible: !!win.selected && ["favorites","video","music_player"].includes(win.selected.kind)
                    routing: propertiesPanel.win.service.audioRouting
                    i18n: propertiesPanel.i18n
                    popupZoom: propertiesPanel.win.uiScale
                    widgetId: visible ? propertiesPanel.win.selected.wid : ""
                    canEdit: propertiesPanel.win.store.ready
                }
                StudioFold {
                    visible: !!win.selected && !!win.store.spec(win.selected.kind) && !!win.store.spec(win.selected.kind).media
                    Layout.fillWidth: true
                    title: propertiesPanel.tr("studio.inspector.mprisFold", null, "Lecteur MPRIS")
                    StudioComboBox {
                        id: mediaChoice
                        Layout.fillWidth: true
                        popupZoom: propertiesPanel.win.uiScale
                        readonly property var candidates: win.service.mediaService.candidates
                        readonly property var keys: [""].concat(candidates.map(p=>p.key))
                        model: [propertiesPanel.tr("studio.inspector.mprisAuto", null, "Automatique")].concat(candidates.map(p=>p.name + (p.playing ? propertiesPanel.tr("studio.inspector.mprisPlaying", null, " · lecture") : "")))
                        Binding {
                            target: mediaChoice; property: "currentIndex"
                            value: Math.max(0,mediaChoice.keys.indexOf(win.service.mediaService.preferredKey))
                        }
                        onActivated: win.service.mediaService.preferredKey = keys[currentIndex]
                    }
                    StudioSmallText { theme: propertiesPanel.editorColors; text: propertiesPanel.tr("studio.inspector.mprisNote", null, "Sélection commune à tous les widgets multimédias, pour cette session. Automatique : priorité aux lecteurs en cours de lecture. L’aperçu ne déclenche aucune commande.") }
                    StudioSmallText { theme: propertiesPanel.editorColors; text: propertiesPanel.tr("studio.inspector.mprisActive", { name: win.service.mediaService.player ? win.service.mediaService.player.identity : propertiesPanel.tr("studio.inspector.mprisNone", null, "aucun lecteur MPRIS") }, "Actif : " + (win.service.mediaService.player ? win.service.mediaService.player.identity : "aucun lecteur MPRIS")) }
                }
                StudioFold {
                    visible: !!win.selected && win.selected.kind === "favorites"
                    Layout.fillWidth: true
                    title: propertiesPanel.tr("studio.inspector.twitchLatencyFold", null, "Latence Twitch")
                    StudioComboBox {
                        id: latencyChooser
                        Layout.fillWidth: true
                        popupZoom: propertiesPanel.win.uiScale
                        model: ["Stable", "Low Latency", "Ultra Low Latency"]
                        readonly property var profiles: ["stable", "low", "ultra"]
                        Binding {
                            target: latencyChooser; property: "currentIndex"
                            value: { win.store.revision; return win.selected ? Math.max(0, latencyChooser.profiles.indexOf(win.selected.latencyProfile)) : 1 }
                        }
                        onActivated: if (win.selected && win.selected.kind === "favorites") win.store.setOption(win.selected.wid, "latencyProfile", profiles[currentIndex])
                    }
                    StudioSmallText { theme: propertiesPanel.editorColors; text: propertiesPanel.tr("studio.inspector.twitchLatencyNote", null, "Appliqué au prochain lancement ou rechargement du flux. Stable : HLS direct. Low et Ultra : relais Streamlink avec repli direct. Analyse initiale de 1 Mio en Low et 512 Kio en Ultra.") }
                }
                StudioFold {
                    visible: !!win.selected && win.selected.kind === "favorites"
                    Layout.fillWidth: true
                    title: propertiesPanel.tr("studio.inspector.twitchToolbarFold", null, "Twitch View — Barre flottante")
                    expanded: true
                    StudioSwitch {
                        text: propertiesPanel.tr("studio.inspector.twitchToolbarShow", null, "Afficher la barre flottante")
                        enabled: win.store.ready && !!win.selected && win.selected.kind === "favorites"
                        checked: win.selected ? win.selected.twitchToolbarEnabled !== false : true
                        onToggled: if (enabled) win.store.setOption(win.selected.wid, "twitchToolbarEnabled", checked)
                    }
                    StudioSmallText { theme: propertiesPanel.editorColors; text: propertiesPanel.tr("studio.inspector.twitchToolbarShowNote", null, "Les changements de configuration réaffichent la barre si elle est activée. Désactivée, elle reste masquée même au toucher.") }
                    StudioSwitch {
                        text: propertiesPanel.tr("studio.inspector.twitchToolbarBorder", null, "Afficher le contour extérieur")
                        enabled: win.store.ready && !!win.selected && win.selected.kind === "favorites"
                        checked: win.selected ? win.selected.twitchToolbarShowBorder !== false : true
                        onToggled: if (enabled) win.store.setOption(win.selected.wid, "twitchToolbarShowBorder", checked)
                    }
                    StudioFieldLabel { theme: propertiesPanel.editorColors; text: propertiesPanel.tr("studio.inspector.twitchToolbarOpacity", null, "Opacité du fond") }
                    RowLayout {
                        Layout.fillWidth: true
                        StudioSlider {
                            id: toolbarAlpha
                            Layout.fillWidth: true; from: 0; to: 100; stepSize: 1
                            enabled: win.store.ready && !!win.selected && win.selected.kind === "favorites"
                            property string editingWid: ""
                            value: win.selected && win.selected.kind === "favorites" ? win.selected.twitchToolbarOpacity : 90
                            snapMode: Slider.SnapAlways
                            Accessible.name: propertiesPanel.tr("studio.inspector.twitchToolbarOpacityAccessible", null, "Opacité du fond de la barre Twitch")
                            onMoved: {
                                if (!enabled) return
                                if (pressed && editingWid === win.selected.wid) win.store.previewTwitchToolbar(editingWid, Math.round(value))
                                else if (!pressed) win.store.setOption(win.selected.wid, "twitchToolbarOpacity", Math.round(value))
                            }
                            onPressedChanged: {
                                if (pressed) {
                                    editingWid = enabled ? win.selected.wid : ""
                                    if (editingWid) win.store.previewTwitchToolbar(editingWid, Math.round(value))
                                } else {
                                    if (enabled && editingWid === win.selected.wid) win.store.setOption(editingWid, "twitchToolbarOpacity", Math.round(value))
                                    if (editingWid) win.store.clearTwitchToolbarPreview(editingWid)
                                    editingWid = ""
                                }
                            }
                            onEnabledChanged: if (!enabled && editingWid) { win.store.clearTwitchToolbarPreview(editingWid); editingWid = "" }
                            Component.onDestruction: if (editingWid && win && win.store) win.store.clearTwitchToolbarPreview(editingWid)
                        }
                        Text { Layout.minimumWidth: 42; color: propertiesPanel.editorColors.text; text: Math.round(toolbarAlpha.value) + " %" }
                    }
                    StudioSmallText { theme: propertiesPanel.editorColors; text: propertiesPanel.tr("studio.inspector.twitchToolbarOpacityNote", null, "0 % = transparent, 100 % = opaque. Les boutons et les icônes restent inchangés.") }
                    Rectangle {
                        Layout.fillWidth: true; Layout.preferredHeight: 76; radius: 6; clip: true
                        color: win.store.theme.bg
                        Repeater {
                            model: 12
                            Rectangle { required property int index; width: parent.width / 12; height: parent.height; x: index * width; color: index % 2 ? win.store.theme.surface : win.store.theme.bg }
                        }
                        Design.EdgeSurface {
                            anchors.centerIn: parent; width: Math.max(0, Math.min(parent.width - 12, 210)); height: 48; radius: Tokens.toolbarRadius
                            visible: !win.selected || win.selected.twitchToolbarEnabled !== false
                            readonly property color panelTone: Tokens.shade(win.store.theme, "#192437", "panel")
                            color: Qt.rgba(panelTone.r, panelTone.g, panelTone.b, Tokens.twitchToolbarBackgroundOpacity({twitchToolbarOpacity:toolbarAlpha.value}))
                            border.width: Tokens.twitchToolbarBorderWidth(win.selected)
                            border.color: win.store.theme.border
                            Row {
                                anchors.centerIn: parent; spacing: 5
                                Repeater {
                                    model: ["play", "volume-on", "more"]
                                    Design.EdgeButtonFace {
                                        required property string modelData
                                        width: 40; height: 40; appearance: win.store.theme; baseRadius: Tokens.buttonRadius
                                        normalColor: "transparent"
                                        selected: modelData === "volume-on"
                                        selectedColor: Tokens.shade(win.store.theme, "#23454e", "surface")
                                        filledColor: Tokens.shade(win.store.theme, "#253248", "surface")
                                        outlineColor: win.store.theme.border
                                        Design.EdgeCommandIcon { anchors.centerIn: parent; width: Tokens.iconSizeFor(win.store.theme, Tokens.iconSize, Math.min(parent.width,parent.height)); height: width; appearance: win.store.theme; source: Qt.resolvedUrl("../pages/icons/" + Tokens.iconPath(win.store.theme, modelData)) }
                                    }
                                }
                            }
                        }
                    }
                    StudioButton {
                        text: propertiesPanel.tr("studio.inspector.twitchToolbarReset", null, "Rétablir la barre flottante"); Layout.fillWidth: true
                        enabled: win.store.ready && !!win.selected && win.selected.kind === "favorites"
                        onClicked: {
                            win.store.setOption(win.selected.wid, "twitchToolbarEnabled", true)
                            win.store.setOption(win.selected.wid, "twitchToolbarShowBorder", true)
                            win.store.setOption(win.selected.wid, "twitchToolbarOpacity", 90)
                        }
                    }
                }
                StudioFold {
                    visible:!!win.selected && win.selected.kind==="audio"; Layout.fillWidth:true
                    title: propertiesPanel.tr("studio.inspector.audioTracksFold", null, "Pistes audio")
                    StudioSmallText { theme: propertiesPanel.editorColors; text: propertiesPanel.tr("studio.inspector.audioTracksNote", null, "Masquer une piste ne modifie ni son volume ni son routage.") }
                    CheckBox { text: propertiesPanel.tr("studio.inspector.audioOutputs", null, "Sorties audio"); checked:win.selected?win.selected.showOutputs:true; onToggled:if(win.selected)win.store.setOption(win.selected.wid,"showOutputs",checked) }
                    CheckBox { text: propertiesPanel.tr("studio.inspector.audioInputs", null, "Entrées audio"); checked:win.selected?win.selected.showInputs:true; onToggled:if(win.selected)win.store.setOption(win.selected.wid,"showInputs",checked) }
                    CheckBox { text: propertiesPanel.tr("studio.inspector.audioApps", null, "Applications / captures"); checked:win.selected?win.selected.showApps:true; onToggled:if(win.selected)win.store.setOption(win.selected.wid,"showApps",checked) }
                    Rectangle { Layout.fillWidth:true; height:1; color:propertiesPanel.editorColors.border }
                    StudioSmallText { theme: propertiesPanel.editorColors; text: propertiesPanel.tr("studio.inspector.audioDetected", null, "Périphériques et applications détectés") }
                    Repeater {
                        model:win.service.audioNodes
                        CheckBox {
                            id:nodeCheck
                            required property var modelData
                            readonly property string nodeKey:win.service.audioKey(modelData)
                            Layout.fillWidth:true; Layout.minimumWidth:0; clip:true
                            ToolTip.visible:hovered
                            ToolTip.text:text
                            text:(modelData.isStream?"APP · ":modelData.isSink?"OUT · ":"IN · ")+(modelData.description||modelData.name)
                            checked:{let s=win.selected;if(!s)return true;try{return JSON.parse(s.hiddenJson).indexOf(nodeKey)===-1}catch(e){return true}}
                            onToggled:{let s=win.selected;if(!s||s.kind!=="audio")return;let a=[];try{a=JSON.parse(s.hiddenJson)}catch(e){};a=a.filter(k=>k!==nodeKey);if(!checked)a.push(nodeKey);win.store.setOption(s.wid,"hiddenJson",JSON.stringify(a))}
                        }
                    }
                    StudioButton { Layout.fillWidth:true;text: propertiesPanel.tr("studio.inspector.audioShowAll", null, "Réafficher toutes les pistes");onClicked:if(win.selected)win.store.setOption(win.selected.wid,"hiddenJson","[]") }
                }
                    }
                }
                Item {
                    id: appearanceSlot
                    Layout.fillWidth: true
                    implicitHeight: appearanceSectionContent.parent === appearanceSlot ? appearanceSectionContent.implicitHeight : 0
                    visible: appearanceSectionContent.parent === appearanceSlot && propertiesPanel.singleSelected && !propertiesPanel.singleIsMonitorOrSummary
                    ColumnLayout {
                        id: appearanceSectionContent
                        anchors.left: parent.left
                        anchors.right: parent.right
                        spacing: 7
                        StudioFold {
                            id: appearanceFold
                            objectName: "widgetAppearanceInfoFold"
                            visible: propertiesPanel.singleSelected && !propertiesPanel.singleIsMonitorOrSummary
                            Layout.fillWidth: true
                            title: propertiesPanel.tr("studio.monitor.appearanceFold", null, "Apparence et informations")
                            expanded: false
                            StudioSwitch {
                                objectName: "widgetInheritGlobalSwitch"
                                text: propertiesPanel.tr("studio.monitor.inheritGlobal", null, "Hériter du design global")
                                enabled: false
                                checked: !propertiesPanel.singleIsFullPage
                            }
                            StudioSmallText {
                                objectName: "widgetInheritGlobalReason"
                                theme: propertiesPanel.editorColors
                                text: propertiesPanel.singleIsFullPage
                                    ? propertiesPanel.tr("studio.inspector.inheritGlobalFullPageNote", null, "Non applicable aux widgets pleine page.")
                                    : propertiesPanel.tr("studio.inspector.inheritGlobalAlwaysNote", null, "Ce widget suit toujours le design global (aucun style de carte local).")
                            }
                        }
                    }
                }
            }
        }
    }

    // Focused single-category modal opened from the retracted Inspector icon rail.
    Dialog {
        id: sectionModal
        objectName: "inspectorCategoryModal"
        parent: Overlay.overlay
        modal: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        readonly property real uiZoom: Math.max(0.75, Math.min(2.0, propertiesPanel.win && Number.isFinite(propertiesPanel.win.uiScale) ? propertiesPanel.win.uiScale : 1.0))
        readonly property real availW: Overlay.overlay ? Overlay.overlay.width : 1280
        readonly property real availH: Overlay.overlay ? Overlay.overlay.height : 800
        property bool userMoved: false

        width: Math.min(Math.round(520 * uiZoom), Math.max(360, Math.round(availW * 0.85)))
        height: Math.min(Math.round(640 * uiZoom), Math.max(320, Math.round(availH * 0.82)))
        padding: 0

        function recenter() {
            userMoved = false
            x = Math.max(0, Math.round((availW - width) / 2))
            y = Math.max(0, Math.round((availH - height) / 2))
        }

        onAboutToShow: recenter()
        onClosed: propertiesPanel.restoreModalSection()

        Overlay.modal: Rectangle { color: "#73000000" }

        background: Rectangle {
            radius: Math.round(13 * sectionModal.uiZoom)
            color: propertiesPanel.editorColors.panel
            border.width: 1
            border.color: propertiesPanel.editorColors.border
        }

        contentItem: Item {
            clip: true
            ColumnLayout {
                width: Math.max(320, Math.round(parent.width / sectionModal.uiZoom))
                height: Math.max(260, Math.round(parent.height / sectionModal.uiZoom))
                scale: sectionModal.uiZoom
                transformOrigin: Item.TopLeft
                spacing: 0

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 50
                    color: propertiesPanel.editorColors.surface
                    radius: 13
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        height: 13
                        color: parent.color
                    }
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        height: 1
                        color: propertiesPanel.editorColors.border
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        property real sx: 0
                        property real sy: 0
                        property real dx: 0
                        property real dy: 0
                        onPressed: function(mouse) {
                            if (!sectionModal.Overlay.overlay) return
                            const pt = mapToItem(sectionModal.Overlay.overlay, mouse.x, mouse.y)
                            sx = pt.x; sy = pt.y; dx = sectionModal.x; dy = sectionModal.y
                        }
                        onPositionChanged: function(mouse) {
                            if (!pressed || !sectionModal.Overlay.overlay) return
                            const pt = mapToItem(sectionModal.Overlay.overlay, mouse.x, mouse.y)
                            sectionModal.x = Math.max(0, Math.min(Math.max(0, sectionModal.availW - sectionModal.width), Math.round(dx + (pt.x - sx))))
                            sectionModal.y = Math.max(0, Math.min(Math.max(0, sectionModal.availH - sectionModal.height), Math.round(dy + (pt.y - sy))))
                            sectionModal.userMoved = true
                        }
                        onDoubleClicked: sectionModal.recenter()
                    }
                    RowLayout {
                        anchors { fill: parent; leftMargin: 16; rightMargin: 12 }
                        spacing: 10
                        Text {
                            Layout.fillWidth: true
                            text: {
                                const cat = propertiesPanel.activeModalCategory
                                const catLabel = cat === "general" ? propertiesPanel.tr("studio.inspector.generalFold", null, "Général")
                                    : cat === "geometry" ? propertiesPanel.tr("studio.inspector.geometryFold", null, "Position et dimensions")
                                    : cat === "appearance" ? propertiesPanel.tr("studio.monitor.appearanceFold", null, "Apparence et informations")
                                    : propertiesPanel.tr("studio.inspector.categoryConfig", null, "Configuration du widget")
                                const s = win.selected && win.store ? win.store.spec(win.selected.kind) : null
                                const wName = s ? propertiesPanel.tr("catalog.widget." + s.kind, null, s.name) : ""
                                return wName ? (catLabel + " · " + wName) : catLabel
                            }
                            font.pixelSize: 14
                            font.bold: true
                            color: propertiesPanel.editorColors.text
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                        Button {
                            id: closeModalBtn
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            padding: 0
                            hoverEnabled: true
                            focusPolicy: Qt.NoFocus
                            onClicked: sectionModal.close()
                            background: Rectangle {
                                radius: 7
                                color: closeModalBtn.down ? propertiesPanel.editorColors.pressed
                                    : closeModalBtn.hovered ? propertiesPanel.editorColors.hover : "transparent"
                            }
                            contentItem: Text {
                                text: "×"
                                font.pixelSize: 17
                                font.bold: true
                                color: closeModalBtn.hovered ? propertiesPanel.editorColors.text : propertiesPanel.editorColors.muted
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                }

                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: availableWidth
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                    Item {
                        id: modalSectionHost
                        width: Math.max(260, parent.width - 24)
                        x: 12
                        y: 12
                        implicitHeight: (propertiesPanel._detachedSection ? propertiesPanel._detachedSection.implicitHeight : 0) + 24
                    }
                }
            }
        }
    }
}
