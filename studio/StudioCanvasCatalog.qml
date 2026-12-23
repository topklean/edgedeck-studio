import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Window
import "../design/Tokens.js" as Tokens
import "../widgets"
import "../widgets/ObsScene.js" as ObsScene
import "../widgets/ObsSource.js" as ObsSource
import "../widgets/ObsMacro.js" as ObsMacro
import "../modules/audio/waveform" as Wave
import "../modules/audio/waveform/Waveform.js" as Waveform
import "StudioPalette.js" as StudioPalette

ColumnLayout {
    id: canvasPanel
    readonly property var editorColors: StudioPalette.forItem(canvasPanel)
    required property var win
    required property real viewportHeight
    function brandIcon(kind) {
        if (["favorites", "twitch_favorites", "twitch", "chat", "viewers", "peak", "average", "duration", "streamtitle"].includes(kind))
            return "icons/brands/twitch.svg"
        if (["obs_scene", "obs_source", "obs_macro", "stream_status"].includes(kind))
            return "icons/brands/obs.svg"
        if (kind === "packages_updates")
            return "icons/brands/archlinux.svg"
        if (["service_state", "services_failed", "journal_errors"].includes(kind))
            return "icons/brands/systemd.svg"
        return ""
    }
    function categoryIconInfo(group) {
        switch (group) {
        case "Tout": return {path: "icons/categories/all.svg", brand: false}
        case "CPU": return {path: "icons/categories/cpu.svg", brand: false}
        case "RAM": return {path: "icons/categories/ram.svg", brand: false}
        case "GPU": return {path: "icons/categories/gpu.svg", brand: false}
        case "Stockage": return {path: "icons/categories/storage.svg", brand: false}
        case "Réseau": return {path: "icons/categories/network.svg", brand: false}
        case "Matériel": return {path: "icons/categories/hardware.svg", brand: false}
        case "Linux": return {path: "icons/categories/linux.svg", brand: false}
        case "Monitoring": return {path: "icons/categories/monitoring.svg", brand: false}
        case "Système": return {path: "icons/categories/system.svg", brand: false}
        case "Audio": return {path: "icons/categories/audio.svg", brand: false}
        case "Twitch": return {path: "icons/brands/twitch.svg", brand: true}
        case "Streaming": return {path: "icons/categories/streaming.svg", brand: false}
        case "OBS": return {path: "icons/brands/obs.svg", brand: true}
        case "Multimédia": return {path: "icons/categories/media.svg", brand: false}
        case "Utilitaires": return {path: "icons/categories/utilities.svg", brand: false}
        default: return {path: "", brand: false}
        }
    }
    readonly property var categoryEntries: {
        const list = win && win.store && Array.isArray(win.store.catalog) ? win.store.catalog : []
        const order = []
        const counts = Object.create(null)
        for (const item of list) {
            const g = item.group
            if (!(g in counts)) { order.push(g); counts[g] = 0 }
            counts[g]++
        }
        const allInfo = categoryIconInfo("Tout")
        const entries = [{name: "", label: "Tout (" + list.length + ")", count: list.length, icon: allInfo.path, brand: allInfo.brand}]
        for (const g of order) {
            const info = categoryIconInfo(g)
            entries.push({name: g, label: g + " (" + counts[g] + ")", count: counts[g], icon: info.path, brand: info.brand})
        }
        return entries
    }
    Layout.fillWidth:true; Layout.fillHeight:true; Layout.minimumWidth:0; spacing:8
    RowLayout {
        Layout.fillWidth:true
        StudioHeading { theme: canvasPanel.editorColors; text:win.pageName() }
        Text { text:"2560 × 720 · 64 × 18"; color:canvasPanel.editorColors.muted; font.pixelSize:12 }
    }
    StudioSection { theme: canvasPanel.editorColors;
        id:previewFrame; Layout.fillWidth:true; Layout.preferredHeight:Math.min(width*18/64+16,canvasPanel.viewportHeight*.43)
        Rectangle {
            id:preview; anchors.centerIn:parent; width:Math.max(1,Math.min(parent.width-16,(parent.height-16)*64/18)); height:width*18/64; color:win.store.theme.bg; clip:true
            property real cell: width/64
            property real cellY:height/18
            property bool marqueeActive: false
            property real marqueeX: 0
            property real marqueeY: 0
            property real marqueeW: 0
            property real marqueeH: 0
            MouseArea {
                id: marqueeArea
                objectName: "studioMarqueeArea"
                anchors.fill:parent
                acceptedButtons: Qt.LeftButton
                preventStealing: true
                property point origin: Qt.point(0, 0)
                property bool additive: false
                property var baseSelection: []
                function updateMarquee(mx, my) {
                    const cx = Math.max(0, Math.min(preview.width, mx))
                    const cy = Math.max(0, Math.min(preview.height, my))
                    const rx = Math.min(origin.x, cx)
                    const ry = Math.min(origin.y, cy)
                    const rw = Math.abs(cx - origin.x)
                    const rh = Math.abs(cy - origin.y)
                    preview.marqueeX = rx
                    preview.marqueeY = ry
                    preview.marqueeW = rw
                    preview.marqueeH = rh
                    const hits = additive ? baseSelection.slice() : []
                    const pageItems = win.store.items(win.store.currentPage)
                    for (const it of pageItems) {
                        const bx = it.gx * preview.cell
                        const by = it.gy * preview.cellY
                        const bw = it.gw * preview.cell
                        const bh = it.gh * preview.cellY
                        if (bx < rx + rw && bx + bw > rx && by < ry + rh && by + bh > ry) {
                            if (hits.indexOf(it.wid) < 0) hits.push(it.wid)
                        }
                    }
                    win.store.setWidgetSelection(hits)
                }
                onPressed: mouse => {
                    origin = Qt.point(Math.max(0, Math.min(preview.width, mouse.x)), Math.max(0, Math.min(preview.height, mouse.y)))
                    additive = !!(mouse.modifiers & Qt.ControlModifier)
                    baseSelection = additive ? win.store.selectedWidgets.slice() : []
                    preview.marqueeActive = false
                    preview.marqueeX = origin.x
                    preview.marqueeY = origin.y
                    preview.marqueeW = 0
                    preview.marqueeH = 0
                    win.restoreSelectionFocus()
                }
                onPositionChanged: mouse => {
                    if (!pressed) return
                    const dx = mouse.x - origin.x
                    const dy = mouse.y - origin.y
                    if (!preview.marqueeActive && (dx * dx + dy * dy >= 16))
                        preview.marqueeActive = true
                    if (preview.marqueeActive) updateMarquee(mouse.x, mouse.y)
                }
                onReleased: {
                    if (!preview.marqueeActive && !additive) win.store.clearSelection()
                    preview.marqueeActive = false
                }
                onCanceled: { preview.marqueeActive = false }
            }
            Repeater { model:65; Rectangle { required property int index; x:index*preview.cell; width:1; height:preview.height; color:win.store.theme.border; opacity:.2 } }
            Repeater { model:19; Rectangle { required property int index; y:index*preview.cellY; height:1; width:preview.width; color:win.store.theme.border; opacity:.2 } }
            Repeater {
                model:win.store.widgets
                delegate: Rectangle {
                    id:block
                    required property string wid; required property string pid; required property string kind; required property string label
                    required property int gx; required property int gy; required property int gw; required property int gh
                    readonly property bool isSelected: win.store.selectedWidgets.indexOf(wid) >= 0
                    readonly property bool isSingleSelected: win.store.selectedWidgets.length === 1 && win.store.selectedWidget === wid
                    visible:pid===win.store.currentPage
                    x:gx*preview.cell; y:gy*preview.cellY; width:gw*preview.cell; height:gh*preview.cellY
                    color:block.graphical?"transparent":win.store.theme.panel; radius:3; border.width:block.graphical?0:block.isSelected?2:1
                    border.color:block.isSelected?win.store.theme.accent:win.store.theme.border
                    clip:true; z:block.isSelected?2:1
                    readonly property var widgetSpec: win.store.spec(kind)
                    readonly property bool graphical: !!widgetSpec && !!(widgetSpec.monitor || widgetSpec.summary || widgetSpec.media || widgetSpec.kind === "twitch_favorites" || widgetSpec.kind === "audio_waveform" || widgetSpec.kind === "stream_status" || widgetSpec.kind === "obs_scene" || widgetSpec.kind === "obs_source" || widgetSpec.kind === "obs_macro")
                    Loader {
                        id: livePreview
                        active: win.pagesTab && block.visible && block.graphical && win.visible
                        width:Math.max(1,block.gw*20-4); height:Math.max(1,block.gh*20-4)
                        scale:block.width/(block.gw*20); transformOrigin:Item.TopLeft
                        x:2*scale; y:2*scale
                        enabled:false
                        sourceComponent: block.kind === "audio_waveform" ? waveformPreview : block.kind === "twitch_favorites" ? favoritesPreview : block.kind === "stream_status" ? streamStatusPreview : block.kind === "obs_scene" ? obsScenePreview : block.kind === "obs_source" ? obsSourcePreview : block.kind === "obs_macro" ? obsMacroPreview : block.widgetSpec && block.widgetSpec.media ? mediaPreview : block.widgetSpec && block.widgetSpec.summary ? summaryPreview : metricPreview
                    }
                    Component {
                        id:streamStatusPreview
                        StreamStatusWidget {
                            theme:win.store.theme; label:block.label; preview:true
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:24}
                        }
                    }
                    Component {
                        id:obsScenePreview
                        ObsSceneWidget {
                            theme:win.store.theme; label:block.label; preview:true
                            preferencesJson:{win.store.revision;return ObsScene.effective(win.store,block.wid)}
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:16}
                        }
                    }
                    Component {
                        id:obsSourcePreview
                        ObsSourceWidget {
                            theme:win.store.theme; label:block.label; preview:true
                            preferencesJson:{win.store.revision;return ObsSource.effective(win.store,block.wid)}
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:16}
                        }
                    }
                    Component {
                        id:obsMacroPreview
                        ObsMacroWidget {
                            theme:win.store.theme; widgetId:block.wid; label:block.label; preview:true
                            preferencesJson:{win.store.revision;return ObsMacro.effective(win.store,block.wid)}
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:16}
                        }
                    }
                    Component {
                        id:waveformPreview
                        Wave.AudioWaveformWidget {
                            theme:win.store.theme; label:block.label; preview:true
                            preferencesJson:{win.store.revision;let w=win.store.widget(block.wid);return w?Waveform.effective(win.store,w.wid,w.waveformPrefs):"{}"}
                        }
                    }
                    Component {
                        id:favoritesPreview
                        TwitchFavoritesWidget {
                            favorites:win.service.twitchFavorites; theme:win.store.theme; label:block.label; preview:true
                            preferencesJson:{win.store.revision;let w=win.store.widget(block.wid);return w?w.favoritePrefs:"{}"}
                        }
                    }
                    Component {
                        id:mediaPreview
                        MediaWidget {
                            theme:win.store.theme; media:win.service.mediaService; kind:block.kind; label:block.label; preview:true
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:24}
                        }
                    }
                    Component {
                        id:metricPreview
                        MonitorWidget {
                            theme:win.store.theme; service:win.service; spec:block.widgetSpec
                            options:{win.store.revision;return win.store.monitorOptionsFor(block.wid)}
                            customTitle:block.label
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:24}
                        }
                    }
                    Component {
                        id:summaryPreview
                        MonitorSummary {
                            theme:win.store.theme; service:win.service; spec:block.widgetSpec
                            options:{win.store.revision;return win.store.monitorOptionsFor(block.wid)}
                            customTitle:block.label
                            valueSize:{win.store.revision;let w=win.store.widget(block.wid);return w?w.fontSize:24}
                        }
                    }
                    Text {
                        visible:!block.graphical
                        anchors.fill:parent; anchors.margins:5; text:block.label||win.store.spec(block.kind).name
                        color:win.store.theme.text; font.pixelSize:13; fontSizeMode:Text.Fit; minimumPixelSize:7
                        wrapMode:Text.Wrap; verticalAlignment:Text.AlignVCenter; horizontalAlignment:Text.AlignHCenter; textFormat:Text.PlainText
                    }
                    Rectangle {
                        anchors.fill:parent
                        color: block.isSelected ? Qt.rgba(canvasPanel.editorColors.accent.r, canvasPanel.editorColors.accent.g, canvasPanel.editorColors.accent.b, 0.12) : "transparent"
                        radius:3
                        border.width:block.isSelected?2:0
                        border.color:canvasPanel.editorColors.accent
                    }
                    MouseArea {
                        id:drag; anchors.fill:parent; cursorShape:Qt.SizeAllCursor; preventStealing:true
                        property point origin; property int ox; property int oy; property int ow; property int oh
                        property bool modifierSelect: false
                        property bool multiDrag: false
                        property bool didMove: false
                        property var groupOrigins: []
                        Keys.onPressed: event => {
                            if (drag.activeFocus && !drag.pressed) {
                                if (win.clipboardKey(event)) return
                                if (win.store.selectedWidgets.length > 1)
                                    win.deleteKey(event, "widgets", win.store.selectedWidgets)
                                else if (win.store.selectedWidget === block.wid)
                                    win.deleteKey(event, "widget", block.wid)
                            }
                        }
                        onPressed: mouse=>{
                            drag.forceActiveFocus()
                            didMove = false
                            const ctrlHeld = !!(mouse.modifiers & Qt.ControlModifier)
                            const shiftHeld = !!(mouse.modifiers & Qt.ShiftModifier)
                            if (shiftHeld) {
                                modifierSelect = true
                                win.store.selectWidgetRange(block.wid)
                                multiDrag = false
                                groupOrigins = []
                                return
                            }
                            if (ctrlHeld) {
                                modifierSelect = true
                                win.store.toggleWidgetSelection(block.wid)
                                multiDrag = false
                                groupOrigins = []
                                return
                            }
                            modifierSelect = false
                            if (win.store.isWidgetSelected(block.wid) && win.store.selectedWidgets.length > 1) {
                                multiDrag = true
                                groupOrigins = win.store.selectedWidgets.map(id => {
                                    const w = win.store.widget(id)
                                    return w ? {wid: w.wid, kind: w.kind, gx: w.gx, gy: w.gy, gw: w.gw, gh: w.gh} : null
                                }).filter(x => !!x)
                            } else {
                                multiDrag = false
                                groupOrigins = []
                                win.store.selectWidget(block.wid)
                            }
                            origin=mapToItem(preview,mouse.x,mouse.y);ox=block.gx;oy=block.gy;ow=block.gw;oh=block.gh
                        }
                        onPositionChanged: mouse=>{
                            if(!pressed || modifierSelect) return
                            let p=mapToItem(preview,mouse.x,mouse.y)
                            let dx=(p.x-origin.x)/preview.cell
                            let dy=(p.y-origin.y)/preview.cellY
                            if (!didMove && (Math.abs(p.x - origin.x) >= 3 || Math.abs(p.y - origin.y) >= 3))
                                didMove = true
                            if (multiDrag && groupOrigins.length > 1) {
                                win.store.moveWidgetsGroup(groupOrigins, dx, dy, false)
                            } else {
                                win.store.setGeometry(block.wid,ox+dx,oy+dy,ow,oh,false)
                            }
                        }
                        onReleased: {
                            if (modifierSelect) { modifierSelect = false; return }
                            if (multiDrag && !didMove) {
                                win.store.selectWidget(block.wid)
                            } else if (didMove) {
                                win.store.save()
                            }
                            multiDrag = false
                            groupOrigins = []
                        }
                        onCanceled: {
                            if (didMove) win.store.save()
                            modifierSelect = false; multiDrag = false; groupOrigins = []
                        }
                    }
                    Rectangle {
                        width:Math.min(16,block.width/3); height:Math.min(16,block.height/3); anchors.right:parent.right; anchors.bottom:parent.bottom
                        color:win.store.theme.accent; radius:2; visible:block.isSingleSelected
                        MouseArea {
                            anchors.fill:parent; cursorShape:Qt.SizeFDiagCursor; preventStealing:true
                            property point origin; property int ox; property int oy; property int ow; property int oh
                            onPressed:mouse=>{origin=mapToItem(preview,mouse.x,mouse.y);ox=block.gx;oy=block.gy;ow=block.gw;oh=block.gh}
                            onPositionChanged:mouse=>{if(pressed){let p=mapToItem(preview,mouse.x,mouse.y);win.store.setGeometry(block.wid,ox,oy,ow+(p.x-origin.x)/preview.cell,oh+(p.y-origin.y)/preview.cellY,false)}}
                            onReleased:win.store.save()
                            onCanceled:win.store.save()
                        }
                    }
                }
            }
            // Translucent rubber-band selection rectangle with bright borders.
            Rectangle {
                id: marqueeRect
                objectName: "studioMarqueeRect"
                visible: preview.marqueeActive && preview.marqueeW > 0 && preview.marqueeH > 0
                z: 50
                x: preview.marqueeX
                y: preview.marqueeY
                width: preview.marqueeW
                height: preview.marqueeH
                radius: 3
                readonly property color accentTint: win.store.theme.accent
                color: Qt.rgba(accentTint.r, accentTint.g, accentTint.b, 0.18)
                border.width: 2
                border.color: Qt.lighter(accentTint, 1.38)
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: 2
                    color: "transparent"
                    border.width: 1
                    border.color: "#73ffffff"
                }
            }
        }
    }
    StudioSmallText { theme: canvasPanel.editorColors; text:"Aperçu réel du monitoring, du multimédia et des favoris Twitch ; waveform sur exemple statique. Glisse un bloc pour le déplacer, tire sa poignée pour le redimensionner. Les autres modules restent schématiques." }
    StudioHeading { theme: canvasPanel.editorColors; text:"CATALOGUE DE WIDGETS" }
    RowLayout {
        Layout.fillWidth:true
        TextField { id:filter; Layout.fillWidth:true; implicitHeight:36; font.pixelSize:14; placeholderText:"Filtrer le catalogue…" }
        ComboBox {
            id:categoryFilter
            objectName:"catalogCategoryFilter"
            Layout.preferredWidth:225
            implicitHeight:36
            readonly property real menuZoom: Math.max(.75, Math.min(2, win && Number.isFinite(win.uiScale) ? win.uiScale : 1))
            model: canvasPanel.categoryEntries
            textRole: "label"
            readonly property var currentEntry: currentIndex >= 0 && currentIndex < canvasPanel.categoryEntries.length ? canvasPanel.categoryEntries[currentIndex] : canvasPanel.categoryEntries[0]
            readonly property string selectedGroup: currentEntry ? currentEntry.name : ""
            font.pixelSize:15
            leftPadding:10; rightPadding:30
            contentItem: RowLayout {
                spacing: 8
                Item {
                    visible: !!categoryFilter.currentEntry && categoryFilter.currentEntry.icon.length > 0
                    Layout.preferredWidth: 18; Layout.preferredHeight: 18
                    Layout.alignment: Qt.AlignVCenter
                    Image {
                        anchors.fill: parent
                        source: categoryFilter.currentEntry && categoryFilter.currentEntry.icon ? Qt.resolvedUrl(categoryFilter.currentEntry.icon) : ""
                        sourceSize: Qt.size(28, 28)
                        fillMode: Image.PreserveAspectFit; smooth: true
                        opacity: categoryFilter.currentEntry && categoryFilter.currentEntry.brand ? 1.0 : 0.85
                        layer.enabled: !(categoryFilter.currentEntry && categoryFilter.currentEntry.brand)
                        layer.effect: MultiEffect {
                            colorization: 1
                            colorizationColor: categoryFilter.enabled ? canvasPanel.editorColors.text : canvasPanel.editorColors.disabled
                            autoPaddingEnabled: false
                        }
                    }
                }
                Text {
                    Layout.fillWidth: true; Layout.minimumWidth: 0
                    text: categoryFilter.currentEntry ? categoryFilter.currentEntry.label : ""
                    font.pixelSize: categoryFilter.font.pixelSize
                    color: categoryFilter.enabled ? canvasPanel.editorColors.text : canvasPanel.editorColors.disabled
                    textFormat: Text.PlainText; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
                }
            }
            indicator: Item {
                width: 14; height: 14
                x: categoryFilter.width - width - 10; y: (categoryFilter.height - height) / 2
                rotation: categoryFilter.popup.visible ? 180 : 0
                Rectangle { x: 2; y: 6; width: 7; height: 1.5; radius: 1; rotation: 45; color: canvasPanel.editorColors.muted }
                Rectangle { x: 6; y: 6; width: 7; height: 1.5; radius: 1; rotation: -45; color: canvasPanel.editorColors.muted }
            }
            background: StudioControlBackground {
                owner: categoryFilter
                ink: canvasPanel.editorColors
                focused: categoryFilter.activeFocus || categoryFilter.popup.visible
            }
            delegate: ItemDelegate {
                id: catOption
                required property int index
                required property var modelData
                objectName: "catalogCategoryOption-" + index
                width: Math.max(0, catMenu.availableWidth - catMenu.scrollWidth)
                implicitHeight: catMenu.rowHeight
                height: implicitHeight
                padding: Math.round(10 * categoryFilter.menuZoom)
                font.pixelSize: Math.round(categoryFilter.font.pixelSize * categoryFilter.menuZoom)
                text: modelData.label
                highlighted: categoryFilter.highlightedIndex === index
                readonly property bool chosen: categoryFilter.currentIndex === index
                readonly property real glyphSize: Math.round(18 * categoryFilter.menuZoom)
                readonly property color itemInk: chosen || highlighted ? canvasPanel.editorColors.accentText : canvasPanel.editorColors.text
                contentItem: RowLayout {
                    spacing: Math.round(8 * categoryFilter.menuZoom)
                    Item {
                        visible: !!catOption.modelData && catOption.modelData.icon.length > 0
                        Layout.preferredWidth: catOption.glyphSize
                        Layout.preferredHeight: catOption.glyphSize
                        Layout.alignment: Qt.AlignVCenter
                        Image {
                            anchors.fill: parent
                            source: catOption.modelData && catOption.modelData.icon ? Qt.resolvedUrl(catOption.modelData.icon) : ""
                            sourceSize: Qt.size(32, 32)
                            fillMode: Image.PreserveAspectFit; smooth: true
                            opacity: catOption.modelData && catOption.modelData.brand ? 1.0 : 0.85
                            layer.enabled: !(catOption.modelData && catOption.modelData.brand)
                            layer.effect: MultiEffect {
                                colorization: 1
                                colorizationColor: catOption.itemInk
                                autoPaddingEnabled: false
                            }
                        }
                    }
                    Text {
                        Layout.fillWidth: true; Layout.minimumWidth: 0
                        text: catOption.text
                        font.pixelSize: catOption.font.pixelSize
                        font.bold: catOption.chosen
                        textFormat: Text.PlainText
                        color: catOption.itemInk
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                    }
                    Text {
                        id: catCheck
                        visible: catOption.chosen
                        text: "✓"
                        font.pixelSize: catOption.font.pixelSize
                        color: canvasPanel.editorColors.accentText
                        verticalAlignment: Text.AlignVCenter
                    }
                }
                background: Rectangle {
                    radius: 4
                    color: catOption.chosen || catOption.highlighted ? canvasPanel.editorColors.selected : catOption.down ? canvasPanel.editorColors.bg : canvasPanel.editorColors.panel
                }
            }
            popup: Popup {
                id: catMenu
                objectName: "catalogCategoryMenu"
                popupType: Popup.Item
                readonly property real rowHeight: Math.round(Tokens.studioAudioOptionHeight * categoryFilter.menuZoom)
                readonly property real scrollWidth: Math.round(10 * categoryFilter.menuZoom)
                readonly property var hostWindow: categoryFilter.Window.window
                margins: 6
                padding: 2
                y: categoryFilter.height - 1
                width: Math.max(0, Math.min(categoryFilter.width * categoryFilter.menuZoom, hostWindow ? hostWindow.width - 2 * margins : categoryFilter.width * categoryFilter.menuZoom))
                height: Math.max(0, Math.min(rowHeight * Math.min(categoryFilter.count, 9) + 2 * padding,
                                          hostWindow ? hostWindow.height - 2 * margins : rowHeight * 9 + 2 * padding))
                contentItem: ListView {
                    clip: true
                    model: categoryFilter.delegateModel
                    currentIndex: categoryFilter.highlightedIndex
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {
                        width: catMenu.scrollWidth
                        policy: ScrollBar.AsNeeded
                        minimumSize: .12
                        contentItem: Rectangle { implicitWidth: catMenu.scrollWidth; radius: 3; color: canvasPanel.editorColors.muted }
                        background: Rectangle { radius: 3; color: canvasPanel.editorColors.surface }
                    }
                }
                background: Rectangle { radius: 6; color: canvasPanel.editorColors.panel; border.color: canvasPanel.editorColors.border }
            }
        }
    }
    ScrollView {
        id:catalogScroll; Layout.fillWidth:true; Layout.fillHeight:true; Layout.minimumHeight:0; Layout.preferredHeight:200; clip:true; contentWidth:availableWidth
        GridLayout {
            width:catalogScroll.availableWidth; columns:Math.max(1,Math.floor(width/185)); columnSpacing:6; rowSpacing:6
            Repeater {
                model:win.store.catalog.filter(c=>(!categoryFilter.selectedGroup||c.group===categoryFilter.selectedGroup)&&(c.name+" "+c.group).toLowerCase().indexOf(filter.text.toLowerCase())>=0)
                Button {
                    id:catalogCard
                    required property var modelData
                    readonly property string iconRelPath: canvasPanel.brandIcon(catalogCard.modelData.kind)
                    readonly property string watermarkRelPath: iconRelPath.length === 0 ? canvasPanel.categoryIconInfo(catalogCard.modelData.group).path : ""
                    Layout.fillWidth:true; Layout.preferredHeight:68; Layout.minimumWidth:0
                    text:modelData.name+"\n"+modelData.group; font.pixelSize:12
                    hoverEnabled:true
                    Accessible.name:"Ajouter " + modelData.name
                    onClicked:win.store.addWidget(modelData.kind)
                    contentItem:RowLayout {
                        spacing:8
                        Image {
                            visible:catalogCard.iconRelPath.length > 0
                            source:catalogCard.iconRelPath ? Qt.resolvedUrl(catalogCard.iconRelPath) : ""
                            sourceSize:Qt.size(32,32)
                            Layout.preferredWidth:22; Layout.preferredHeight:22
                            Layout.alignment:Qt.AlignVCenter
                            fillMode:Image.PreserveAspectFit; smooth:true
                        }
                        ColumnLayout {
                            Layout.fillWidth:true; Layout.minimumWidth:0; spacing:3
                            Text { Layout.fillWidth:true; text:catalogCard.modelData.name; font.pixelSize:13; font.bold:true; color:canvasPanel.editorColors.text; elide:Text.ElideRight; textFormat:Text.PlainText }
                            Text { Layout.fillWidth:true; text:catalogCard.modelData.group; font.pixelSize:11; color:canvasPanel.editorColors.muted; elide:Text.ElideRight; textFormat:Text.PlainText }
                        }
                    }
                    background:Rectangle {
                        radius:7; clip:true
                        color:catalogCard.hovered?canvasPanel.editorColors.surface:canvasPanel.editorColors.panel
                        border.color:catalogCard.visualFocus || catalogCard.hovered?canvasPanel.editorColors.accent:canvasPanel.editorColors.border
                        Image {
                            visible:catalogCard.watermarkRelPath.length > 0
                            anchors { right:parent.right; verticalCenter:parent.verticalCenter; rightMargin:6 }
                            width:38; height:38
                            source:catalogCard.watermarkRelPath ? Qt.resolvedUrl(catalogCard.watermarkRelPath) : ""
                            sourceSize:Qt.size(48,48)
                            fillMode:Image.PreserveAspectFit; smooth:true
                            opacity:catalogCard.hovered ? 0.24 : 0.14
                            layer.enabled:true
                            layer.effect:MultiEffect {
                                colorization:1
                                colorizationColor:canvasPanel.editorColors.text
                                autoPaddingEnabled:false
                            }
                        }
                    }
                }
            }
        }
    }
}
