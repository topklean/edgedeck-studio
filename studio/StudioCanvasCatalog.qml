import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import "../design/Tokens.js" as Tokens
import "../widgets"
import "../widgets/ObsScene.js" as ObsScene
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
        if (["obs_scene", "stream_status"].includes(kind))
            return "icons/brands/obs.svg"
        if (kind === "packages_updates")
            return "icons/brands/archlinux.svg"
        if (["service_state", "services_failed", "journal_errors"].includes(kind))
            return "icons/brands/systemd.svg"
        return ""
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
            MouseArea { anchors.fill:parent; onClicked:win.store.selectedWidget="" }
            Repeater { model:65; Rectangle { required property int index; x:index*preview.cell; width:1; height:preview.height; color:win.store.theme.border; opacity:.2 } }
            Repeater { model:19; Rectangle { required property int index; y:index*preview.cellY; height:1; width:preview.width; color:win.store.theme.border; opacity:.2 } }
            Repeater {
                model:win.store.widgets
                delegate: Rectangle {
                    id:block
                    required property string wid; required property string pid; required property string kind; required property string label
                    required property int gx; required property int gy; required property int gw; required property int gh
                    visible:pid===win.store.currentPage
                    x:gx*preview.cell; y:gy*preview.cellY; width:gw*preview.cell; height:gh*preview.cellY
                    color:block.graphical?"transparent":win.store.theme.panel; radius:3; border.width:block.graphical?0:win.store.selectedWidget===wid?2:1
                    border.color:win.store.selectedWidget===wid?win.store.theme.accent:win.store.theme.border
                    clip:true; z:win.store.selectedWidget===wid?2:1
                    readonly property var widgetSpec: win.store.spec(kind)
                    readonly property bool graphical: !!widgetSpec && !!(widgetSpec.monitor || widgetSpec.summary || widgetSpec.media || widgetSpec.kind === "twitch_favorites" || widgetSpec.kind === "audio_waveform" || widgetSpec.kind === "stream_status" || widgetSpec.kind === "obs_scene")
                    Loader {
                        id: livePreview
                        active: win.pagesTab && block.visible && block.graphical && win.visible
                        width:Math.max(1,block.gw*20-4); height:Math.max(1,block.gh*20-4)
                        scale:block.width/(block.gw*20); transformOrigin:Item.TopLeft
                        x:2*scale; y:2*scale
                        enabled:false
                        sourceComponent: block.kind === "audio_waveform" ? waveformPreview : block.kind === "twitch_favorites" ? favoritesPreview : block.kind === "stream_status" ? streamStatusPreview : block.kind === "obs_scene" ? obsScenePreview : block.widgetSpec && block.widgetSpec.media ? mediaPreview : block.widgetSpec && block.widgetSpec.summary ? summaryPreview : metricPreview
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
                        anchors.fill:parent; color:"transparent"; radius:3
                        border.width:win.store.selectedWidget===block.wid?2:0
                        border.color:canvasPanel.editorColors.accent
                    }
                    MouseArea {
                        id:drag; anchors.fill:parent; cursorShape:Qt.SizeAllCursor; preventStealing:true
                        property point origin; property int ox; property int oy; property int ow; property int oh
                        Keys.onPressed: event => {
                            if (drag.activeFocus && !drag.pressed && win.store.selectedWidget === block.wid)
                                win.deleteKey(event, "widget", block.wid)
                        }
                        onPressed: mouse=>{drag.forceActiveFocus();win.store.selectedWidget=block.wid;origin=mapToItem(preview,mouse.x,mouse.y);ox=block.gx;oy=block.gy;ow=block.gw;oh=block.gh}
                        onPositionChanged: mouse=>{if(pressed){let p=mapToItem(preview,mouse.x,mouse.y);win.store.setGeometry(block.wid,ox+(p.x-origin.x)/preview.cell,oy+(p.y-origin.y)/preview.cellY,ow,oh,false)}}
                        onReleased:win.store.save()
                        onCanceled:win.store.save()
                    }
                    Rectangle {
                        width:Math.min(16,block.width/3); height:Math.min(16,block.height/3); anchors.right:parent.right; anchors.bottom:parent.bottom
                        color:win.store.theme.accent; radius:2; visible:win.store.selectedWidget===block.wid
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
            Layout.preferredWidth:195
            implicitHeight:36
            readonly property real menuZoom: Math.max(.75, Math.min(2, win && Number.isFinite(win.uiScale) ? win.uiScale : 1))
            model:["Tout"].concat(Array.from(new Set(win.store.catalog.map(c=>c.group))))
            font.pixelSize:15
            leftPadding:10; rightPadding:30
            contentItem: Text {
                text: categoryFilter.displayText; font: categoryFilter.font
                color: categoryFilter.enabled ? canvasPanel.editorColors.text : canvasPanel.editorColors.disabled
                textFormat: Text.PlainText; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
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
                required property string modelData
                objectName: "catalogCategoryOption-" + index
                width: Math.max(0, catMenu.availableWidth - catMenu.scrollWidth)
                implicitHeight: catMenu.rowHeight
                height: implicitHeight
                padding: Math.round(10 * categoryFilter.menuZoom)
                font.pixelSize: Math.round(categoryFilter.font.pixelSize * categoryFilter.menuZoom)
                text: modelData
                highlighted: categoryFilter.highlightedIndex === index
                readonly property bool chosen: categoryFilter.currentIndex === index
                contentItem: Item {
                    Text {
                        anchors { left: parent.left; right: catCheck.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                        text: catOption.text; font.pixelSize: catOption.font.pixelSize; font.bold: catOption.chosen; textFormat: Text.PlainText
                        color: catOption.chosen || catOption.highlighted ? canvasPanel.editorColors.accentText : canvasPanel.editorColors.text
                        elide: Text.ElideRight
                    }
                    Text {
                        id: catCheck
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        text: catOption.chosen ? "✓" : ""
                        font: catOption.font; color: canvasPanel.editorColors.accentText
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
                model:win.store.catalog.filter(c=>(categoryFilter.currentIndex===0||c.group===categoryFilter.currentText)&&(c.name+" "+c.group).toLowerCase().indexOf(filter.text.toLowerCase())>=0)
                Button {
                    id:catalogCard
                    required property var modelData
                    readonly property string iconRelPath: canvasPanel.brandIcon(catalogCard.modelData.kind)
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
                    background:Rectangle { radius:7; color:catalogCard.hovered?canvasPanel.editorColors.surface:canvasPanel.editorColors.panel; border.color:catalogCard.visualFocus || catalogCard.hovered?canvasPanel.editorColors.accent:canvasPanel.editorColors.border }
                }
            }
        }
    }
}
