import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens
import "../core/Audio.js" as AudioLogic
import "../design" as Design
import "../components" as Components
import "StudioPalette.js" as StudioPalette

Item {
    id: panel
    readonly property var editorColors: StudioPalette.forItem(panel)
    required property var store
    required property var service
    property real popupZoom: 1
    property var i18n: (service && service.i18n) ? service.i18n : null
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
    readonly property var audioSource: { panel.store.revision; return panel.store.overlaySource() }
    readonly property bool isAudio: audioSource !== null && audioSource.kind === "audio"
    readonly property string drawerAudioSelection: store.globalSettings.drawerAudioSelection
    readonly property bool customAudio: drawerAudioSelection !== ""
    readonly property var audioRows: {
        void panel.activeLocale
        return isAudio ? AudioLogic.selectionRows(service.audioNodes, drawerAudioSelection, panel.i18n) : []
    }
    readonly property var previewNodes: isAudio ? AudioLogic.ordered(AudioLogic.visible(service.audioNodes, audioSource.hiddenJson, audioSource.showInputs, audioSource.showOutputs, audioSource.showApps, audioSource.audioSelectionJson), store.globalSettings.drawerAudioOrder) : []
    readonly property var previewNames: previewNodes.map(n => n.description || n.nickname || n.name || AudioLogic.key(n))
    readonly property real previewLogicalWidth: isAudio ? Tokens.audioDrawerWidth(store.theme,2560,previewNodes.length) : 800
    readonly property real previewLogicalHeight: isAudio ? 350 : 320
    readonly property var visibleAudioKeys: isAudio ? AudioLogic.selectionKeys(AudioLogic.visible(service.audioNodes, audioSource.hiddenJson, audioSource.showInputs, audioSource.showOutputs, audioSource.showApps, audioSource.audioSelectionJson)) : []
    function selectDetected() {
        // Keep selected offline tracks when adding all currently detected ones.
        let keys = new Set(AudioLogic.parseKeys(drawerAudioSelection))
        for (let k of AudioLogic.selectionKeys(service.audioNodes)) keys.add(k)
        store.setGlobal("drawerAudioSelection", JSON.stringify([...keys]))
    }
    readonly property var overlayChoices: { void panel.activeLocale; panel.store.revision; return panel.store.overlayChoices() }
    readonly property bool drawerEnabled: store.globalSettings.overlayWidget !== "off"
    readonly property int scrollBarWidth: 5
    readonly property int scrollGutter: 10

    component Heading: Text {
        Layout.fillWidth: true
        color: panel.editorColors.text
        font.bold: true
        font.pixelSize: 20
    }
    component Note: Text {
        Layout.fillWidth: true
        color: panel.editorColors.muted
        font.pixelSize: 14
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
    }
    ColumnLayout {
        anchors.fill: parent; spacing: 12
        RowLayout {
            Layout.fillWidth:true
            Text { text:panel.tr("studio.drawer.title", null, "Tiroir"); color:panel.editorColors.text; font.pixelSize:24; font.bold:true }
            Item { Layout.fillWidth:true }
        }
        Note { text:panel.tr("studio.drawer.subtitle", null, "Configure le contenu et l’apparence de ton accès rapide. Les modifications sont sauvegardées automatiquement.") }
        SplitView {
            Layout.fillWidth:true; Layout.fillHeight:true; orientation:Qt.Horizontal
            handle: Rectangle { implicitWidth:6; color:SplitHandle.pressed || SplitHandle.hovered ? panel.editorColors.accent : panel.editorColors.bg }
            Rectangle {
                SplitView.preferredWidth:372; SplitView.minimumWidth:340; SplitView.maximumWidth:480
                color:panel.editorColors.panel; radius:12; border.width:1; border.color:panel.editorColors.border
                ColumnLayout {
                    anchors.fill:parent; anchors.margins:12; spacing:10
                    Text { text:panel.tr("studio.drawer.contentSection", null, "CONTENU DU TIROIR"); color:panel.editorColors.muted; font.pixelSize:11; font.bold:true; font.letterSpacing:0.7 }
                    ScrollView {
                        id: contentScroll
                        Layout.fillWidth:true; Layout.fillHeight:true; contentWidth:availableWidth; clip:true
                        ScrollBar.horizontal.policy:ScrollBar.AlwaysOff
                        ScrollBar.vertical: ScrollBar {
                            id: drawerContentScrollBar
                            objectName: "drawerContentScrollBar"
                            readonly property bool canScroll: size > 0 && size < 0.999
                            property bool scrollingRecent: false
                            readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed)
                            parent: contentScroll
                            x: contentScroll.width - width
                            y: contentScroll.topPadding
                            height: contentScroll.availableHeight
                            z: 5
                            width: panel.scrollBarWidth
                            implicitWidth: panel.scrollBarWidth
                            padding: 0
                            topPadding: 2
                            bottomPadding: 2
                            policy: ScrollBar.AsNeeded
                            visible: canScroll
                            hoverEnabled: true
                            minimumSize: 0.14
                            onCanScrollChanged: if (!canScroll) { drawerContentHideTimer.stop(); scrollingRecent = false }
                            onPositionChanged: if (canScroll) { scrollingRecent = true; drawerContentHideTimer.restart() }
                            onActiveChanged: if (active && canScroll) { scrollingRecent = true; drawerContentHideTimer.restart() }
                            Timer {
                                id: drawerContentHideTimer
                                interval: 450
                                repeat: false
                                onTriggered: drawerContentScrollBar.scrollingRecent = false
                            }
                            contentItem: Rectangle {
                                implicitWidth: panel.scrollBarWidth
                                implicitHeight: 24
                                radius: 2.5
                                color: drawerContentScrollBar.pressed ? panel.editorColors.accent : panel.editorColors.muted
                                opacity: !drawerContentScrollBar.shown ? 0.0 : drawerContentScrollBar.pressed ? 0.68 : drawerContentScrollBar.hovered ? 0.50 : 0.30
                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: drawerContentScrollBar.shown ? 110 : 240
                                        easing.type: drawerContentScrollBar.shown ? Easing.OutCubic : Easing.InOutQuad
                                    }
                                }
                            }
                            background: Rectangle { implicitWidth: panel.scrollBarWidth; radius: 2.5; color: "transparent" }
                        }
                        ColumnLayout {
                            width: Math.max(0, contentScroll.availableWidth - panel.scrollGutter); spacing: 12

                            // Distinct card 1: Widget selector & status
                            Rectangle {
                                objectName: "drawerCardWidget"
                                Layout.fillWidth: true
                                implicitHeight: drawerWidgetCardCol.implicitHeight + 20
                                radius: 10
                                color: panel.editorColors.bg
                                border.width: 1
                                border.color: panel.drawerEnabled ? panel.editorColors.accent : panel.editorColors.border

                                ColumnLayout {
                                    id: drawerWidgetCardCol
                                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        Text {
                                            Layout.fillWidth: true
                                            text: panel.tr("studio.drawer.widgetHeading", null, "Widget à afficher").toUpperCase()
                                            color: panel.editorColors.accentText
                                            font.pixelSize: 11
                                            font.bold: true
                                            font.letterSpacing: 0.7
                                            textFormat: Text.PlainText
                                        }
                                        Rectangle {
                                            implicitWidth: drawerStatusLabel.implicitWidth + 12
                                            implicitHeight: 20
                                            radius: 10
                                            color: panel.drawerEnabled ? panel.editorColors.selected : panel.editorColors.surface
                                            border.width: 1
                                            border.color: panel.drawerEnabled ? panel.editorColors.accent : panel.editorColors.border
                                            Text {
                                                id: drawerStatusLabel
                                                anchors.centerIn: parent
                                                text: panel.drawerEnabled ? panel.tr("studio.drawer.active", null, "Tiroir actif") : panel.tr("studio.drawer.disabled", null, "Tiroir désactivé")
                                                color: panel.drawerEnabled ? panel.editorColors.accentText : panel.editorColors.muted
                                                font.pixelSize: 10
                                                font.bold: true
                                                textFormat: Text.PlainText
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 1
                                        color: panel.editorColors.border
                                        opacity: 0.65
                                    }

                                    StudioComboBox {
                                        objectName: "drawerWidgetCombo"
                                        Layout.fillWidth: true
                                        popupZoom: panel.popupZoom
                                        enabled: panel.store.ready
                                        textRole: "label"
                                        valueRole: "value"
                                        Accessible.name: panel.tr("studio.drawer.widgetAccessible", null, "Widget du tiroir supérieur")
                                        model: panel.overlayChoices
                                        currentIndex: Math.max(0, panel.overlayChoices.findIndex(o => o.value === panel.store.globalSettings.overlayWidget))
                                        onActivated: panel.store.setGlobal("overlayWidget", currentValue)
                                    }
                                    Note { text: panel.tr("studio.drawer.audioHelp1", null, "Le mixeur Audio global ne nécessite aucune page. Tu peux aussi choisir un widget compatible déjà placé sur une page, avec ses réglages et ses filtres, sauf sélection audio personnalisée. Si le widget est supprimé, le mixeur global est utilisé à la place.") }
                                    Note { text: panel.tr("studio.drawer.audioHelp2", null, "Choisis Désactivé pour supprimer l'accès au tiroir. Les lecteurs vidéo, chats et panneaux composites système ne sont pas proposés.") }
                                }
                            }

                            // Distinct card 2: Audio tracks selection
                            Rectangle {
                                objectName: "drawerCardTracks"
                                Layout.fillWidth: true
                                visible: panel.isAudio
                                implicitHeight: drawerTracksCardCol.implicitHeight + 20
                                radius: 10
                                color: panel.editorColors.bg
                                border.width: 1
                                border.color: panel.customAudio ? panel.editorColors.accent : panel.editorColors.border

                                ColumnLayout {
                                    id: drawerTracksCardCol
                                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        Text {
                                            Layout.fillWidth: true
                                            text: panel.tr("studio.drawer.tracksHeading", null, "Pistes audio du tiroir").toUpperCase()
                                            color: panel.editorColors.accentText
                                            font.pixelSize: 11
                                            font.bold: true
                                            font.letterSpacing: 0.7
                                            textFormat: Text.PlainText
                                        }
                                        Rectangle {
                                            implicitWidth: Math.max(22, drawerTrackCountText.implicitWidth + 10)
                                            implicitHeight: 18
                                            radius: 9
                                            color: panel.editorColors.surface
                                            border.width: 1
                                            border.color: panel.editorColors.border
                                            Text {
                                                id: drawerTrackCountText
                                                anchors.centerIn: parent
                                                text: String(panel.audioRows.length)
                                                color: panel.editorColors.muted
                                                font.pixelSize: 10
                                                font.bold: true
                                                textFormat: Text.PlainText
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 1
                                        color: panel.editorColors.border
                                        opacity: 0.65
                                    }

                                    Note { text: panel.tr("studio.drawer.tracksHelp1", null, "Choisis les volumes à afficher. Ce réglage ne change ni les volumes, ni le routage, ni les widgets des pages.") }
                                    Note { text: panel.tr("studio.drawer.tracksHelp2", null, "Maintiens le nom d’une piste pendant 450 ms, puis glisse-la horizontalement. La largeur du tiroir s’adapte aux pistes visibles.") }
                                    StudioButton { Layout.fillWidth: true; text: panel.tr("studio.drawer.resetOrder", null, "Rétablir l’ordre automatique"); enabled: panel.store.ready && panel.store.globalSettings.drawerAudioOrder !== "[]"; onClicked: panel.store.setGlobal("drawerAudioOrder", "[]") }
                                    StudioSwitch {
                                        text: panel.tr("studio.drawer.customSelection", null, "Sélection personnalisée des pistes")
                                        enabled: panel.store.ready
                                        checked: panel.customAudio
                                        onToggled: panel.store.setGlobal("drawerAudioSelection", checked ? JSON.stringify(panel.visibleAudioKeys) : "")
                                    }
                                    Note { text: panel.customAudio ? panel.tr("studio.drawer.customNote", { count: panel.visibleAudioKeys.length }, panel.visibleAudioKeys.length + " piste(s) affichée(s). Les nouvelles pistes ne sont pas ajoutées automatiquement.") : panel.tr("studio.drawer.autoNote", null, "Mode automatique : toutes les pistes du mixeur global, ou les filtres du widget Audio choisi sur une page.") }
                                    Flow {
                                        visible: panel.customAudio
                                        Layout.fillWidth: true; spacing:6
                                        StudioButton { text: panel.tr("studio.drawer.selectAll", null, "Tout sélectionner"); enabled: panel.store.ready; onClicked: panel.selectDetected() }
                                        StudioButton { text: panel.tr("studio.drawer.selectNone", null, "Tout désélectionner"); enabled: panel.store.ready; onClicked: panel.store.setGlobal("drawerAudioSelection", "[]") }
                                    }
                                    Note { visible: panel.audioRows.length === 0; text: panel.tr("studio.drawer.noTracks", null, "Aucune piste détectée actuellement par PipeWire.") }
                                    GridLayout {
                                        Layout.fillWidth: true
                                        columns: 1
                                        columnSpacing: 12
                                        rowSpacing: 4
                                        Repeater {
                                            model: panel.audioRows
                                            StudioTrackCheckBox {
                                                id: audioCheck
                                                required property var modelData
                                                Layout.fillWidth: true
                                                Layout.preferredWidth: 1
                                                Layout.minimumWidth: 0
                                                clip: true
                                                text: modelData.label
                                                Accessible.name: modelData.label + " (" + modelData.key + ")"
                                                enabled: panel.store.ready && panel.customAudio
                                                checked: panel.customAudio ? AudioLogic.parseKeys(panel.drawerAudioSelection).includes(modelData.key) : panel.visibleAudioKeys.includes(modelData.key)
                                                onToggled: panel.store.setGlobal("drawerAudioSelection", AudioLogic.toggleSelection(panel.drawerAudioSelection, modelData.key, checked))
                                                ToolTip.visible: hovered
                                                ToolTip.text: modelData.label + "\n" + modelData.key
                                            }
                                        }
                                    }
                                    Note { visible: panel.customAudio; text: panel.tr("studio.drawer.offlineNote", null, "Les pistes sélectionnées mais indisponibles restent mémorisées. Désactiver la sélection personnalisée rétablit le mode automatique et efface cette sélection.") }
                                }
                            }
                        }
                    }
                }
            }
            ScrollView {
                id: appearanceScroll
                SplitView.fillWidth:true; SplitView.minimumWidth:460; clip:true; contentWidth:availableWidth
                ScrollBar.horizontal.policy:ScrollBar.AlwaysOff
                ScrollBar.vertical: ScrollBar {
                    id: drawerAppearanceScrollBar
                    objectName: "drawerAppearanceScrollBar"
                    readonly property bool canScroll: size > 0 && size < 0.999
                    property bool scrollingRecent: false
                    readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed)
                    parent: appearanceScroll
                    x: appearanceScroll.width - width
                    y: appearanceScroll.topPadding
                    height: appearanceScroll.availableHeight
                    z: 5
                    width: panel.scrollBarWidth
                    implicitWidth: panel.scrollBarWidth
                    padding: 0
                    topPadding: 2
                    bottomPadding: 2
                    policy: ScrollBar.AsNeeded
                    visible: canScroll
                    hoverEnabled: true
                    minimumSize: 0.14
                    onCanScrollChanged: if (!canScroll) { drawerAppearanceHideTimer.stop(); scrollingRecent = false }
                    onPositionChanged: if (canScroll) { scrollingRecent = true; drawerAppearanceHideTimer.restart() }
                    onActiveChanged: if (active && canScroll) { scrollingRecent = true; drawerAppearanceHideTimer.restart() }
                    Timer {
                        id: drawerAppearanceHideTimer
                        interval: 450
                        repeat: false
                        onTriggered: drawerAppearanceScrollBar.scrollingRecent = false
                    }
                    contentItem: Rectangle {
                        implicitWidth: panel.scrollBarWidth
                        implicitHeight: 24
                        radius: 2.5
                        color: drawerAppearanceScrollBar.pressed ? panel.editorColors.accent : panel.editorColors.muted
                        opacity: !drawerAppearanceScrollBar.shown ? 0.0 : drawerAppearanceScrollBar.pressed ? 0.68 : drawerAppearanceScrollBar.hovered ? 0.50 : 0.30
                        Behavior on opacity {
                            NumberAnimation {
                                duration: drawerAppearanceScrollBar.shown ? 110 : 240
                                easing.type: drawerAppearanceScrollBar.shown ? Easing.OutCubic : Easing.InOutQuad
                            }
                        }
                    }
                    background: Rectangle { implicitWidth: panel.scrollBarWidth; radius: 2.5; color: "transparent" }
                }
                ColumnLayout {
                    width: Math.max(0, appearanceScroll.availableWidth - panel.scrollGutter); spacing:14
                    Heading { text: panel.tr("studio.drawer.previewHeading", null, "Aperçu du tiroir") }
                    Note { text: panel.drawerEnabled ? panel.tr("studio.drawer.previewMeta", { width: Math.round(panel.previewLogicalWidth), height: Math.round(panel.previewLogicalHeight) }, "Coque " + Math.round(panel.previewLogicalWidth) + " × " + Math.round(panel.previewLogicalHeight) + " px logiques · aperçu à échelle adaptée, données audio simulées") : panel.tr("studio.drawer.previewDisabledNote", null, "Le tiroir est désactivé.") }
                    Item {
                        id: drawerPreview
                        Layout.fillWidth:true; Layout.preferredHeight:258; clip:true
                        readonly property real previewScale: Math.min(.68, Math.max(.01,(width-24)/(panel.previewLogicalWidth+160)))
                        readonly property real previewFlare: Tokens.drawerFlare(2560,panel.previewLogicalWidth,panel.previewLogicalHeight,radiusSlider.value)
                        Rectangle { anchors.fill:parent; color:panel.store.theme.bg; radius:8 }
                        Row {
                            anchors.fill:parent; anchors.margins:8; spacing:6
                            Repeater {
                                model:5
                                Rectangle { width:Math.max(0,(drawerPreview.width-40)/5); height:Math.max(0,drawerPreview.height-16); radius:5; color:panel.store.theme.panel; opacity:.5 }
                            }
                        }
                        Item {
                            id: previewShell
                            visible:panel.drawerEnabled
                            width:panel.previewLogicalWidth; height:panel.previewLogicalHeight
                            scale:drawerPreview.previewScale; transformOrigin:Item.Top
                            x:(drawerPreview.width-width)/2; y:0
                            Design.EdgeSurface {
                                anchors.fill:parent; anchors.topMargin:4
                                radius:Tokens.drawerRadius; color:panel.store.theme.panel
                                visible:!panel.store.globalSettings.drawerTopFlare
                                Components.CoqueRim {
                                    anchors.fill:parent; theme:panel.store.theme
                                    corner:Tokens.drawerRadius; thickness:Tokens.drawerRim
                                    visible: panel.store.globalSettings.drawerShowBorder
                                }
                            }
                            Design.DrawerFlare {
                                width:previewShell.width+2*drawerPreview.previewFlare; height:previewShell.height
                                anchors.horizontalCenter:parent.horizontalCenter
                                theme:panel.store.theme; flare:drawerPreview.previewFlare
                                showBorder: panel.store.globalSettings.drawerShowBorder
                                visible:panel.store.globalSettings.drawerTopFlare
                            }
                            Rectangle { anchors.horizontalCenter:parent.horizontalCenter; y:12; width:44; height:4; radius:2; color:panel.store.theme.muted }
                            StudioAudioPreview {
                                visible:panel.isAudio
                                anchors { left:parent.left; right:parent.right; top:parent.top; bottom:parent.bottom; leftMargin:8; rightMargin:8; topMargin:32; bottomMargin:8 }
                                theme:panel.store.theme; names:panel.previewNames; i18n:panel.i18n; compact:true
                                stripWidth:Tokens.audioStripWidth(theme,976,panel.previewNames.length)
                                color:"transparent"
                            }
                            Text { anchors.centerIn:parent; visible:!panel.isAudio; text:panel.tr("studio.drawer.selectedWidget", null, "Widget sélectionné"); color:panel.store.theme.text }
                        }
                        Text { anchors.centerIn:parent; visible:!panel.drawerEnabled; text:panel.tr("studio.drawer.disabled", null, "Tiroir désactivé"); color:panel.store.theme.muted }
                    }
                    Heading { text: panel.tr("studio.drawer.shellHeading", null, "Forme de la coque") }
                    StudioSwitch {
                        text: panel.tr("studio.drawer.topFlare", null, "Raccord supérieur arrondi vers l’extérieur")
                        checked: panel.store.globalSettings.drawerTopFlare
                        enabled: panel.store.ready
                        onToggled: panel.store.setGlobal("drawerTopFlare",checked)
                    }
                    StudioSwitch {
                        text: panel.tr("studio.drawer.showBorder", null, "Afficher le contour de la coque")
                        checked: panel.store.globalSettings.drawerShowBorder
                        enabled: panel.store.ready
                        onToggled: panel.store.setGlobal("drawerShowBorder",checked)
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        enabled: panel.store.ready && panel.store.globalSettings.drawerTopFlare
                        Text { text: panel.tr("studio.drawer.topRadius", null, "Rayon supérieur"); color: panel.editorColors.text; font.pixelSize: 15 }
                        StudioSlider {
                            id: radiusSlider
                            Layout.fillWidth: true
                            from: 0; to: 80; stepSize: 1
                            snapMode: Slider.SnapAlways
                            value: panel.store.globalSettings.drawerFlareRadius
                            Accessible.name: panel.tr("studio.drawer.topRadiusAccessible", null, "Rayon des raccords supérieurs")
                            // Preview while dragging; write once on release. Keyboard commits immediately.
                            onMoved: if (!pressed) panel.store.setGlobal("drawerFlareRadius", Math.round(value))
                            onPressedChanged: if (!pressed && enabled) panel.store.setGlobal("drawerFlareRadius", Math.round(value))
                        }
                        Text { text: Math.round(radiusSlider.value) + " px"; color: panel.editorColors.text; font.pixelSize: 15; Layout.minimumWidth: 55 }
                        StudioButton { text: "14 px"; Accessible.name: panel.tr("studio.drawer.resetRadiusAccessible", null, "Rétablir le rayon d’origine"); onClicked: panel.store.setGlobal("drawerFlareRadius",14) }
                    }
                    Note { text: panel.tr("studio.drawer.shellNote", null, "Activé : raccord affleurant au bord de l’écran, coins supérieurs concaves évasés. Désactivé : coque historique. Le contour peut être masqué dans les deux modes. Rayon 0–80 px logiques, limité par la place disponible ; aperçu à échelle adaptée. Le fond, le geste et le widget ne changent pas.") }
                    Rectangle { Layout.fillWidth: true; height: 1; color: panel.editorColors.border }
                    Heading { text: panel.tr("studio.drawer.gesturesHeading", null, "Gestes") }
                    Note { text: panel.tr("studio.drawer.gesturesHelp1", null, "Glisse depuis le bord supérieur vers le bas pour ouvrir le tiroir. Glisse vers le haut depuis la poignée, touche la croix, l'extérieur du panneau ou Échap pour le fermer.") }
                    Note { text: panel.tr("studio.drawer.gesturesHelp2", null, "La bande supérieure et la durée d'animation restent réglables dans Réglages globaux. Le tiroir utilise les mêmes services et ne coupe pas la lecture en cours.") }
                }
            }
        }
    }
}
