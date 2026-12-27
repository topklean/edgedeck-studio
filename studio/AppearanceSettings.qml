import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens
import "../design" as Design
import "StudioPalette.js" as StudioPalette

SplitView {
    id: settings
    readonly property var editorColors: StudioPalette.forItem(settings)
    required property var editorThemeContext
    required property var store
    property var i18n: null
    property string category: "themes"
    Layout.fillWidth: true
    orientation:Qt.Horizontal
    handle: Rectangle { implicitWidth:6; color:SplitHandle.pressed || SplitHandle.hovered ? settings.editorColors.accent : settings.editorColors.bg }
    readonly property var theme: store.theme
    readonly property var shapeOptions: [
        {label:"Original", value:"original"},
        {label:"Carré", value:"square"},
        {label:"Arrondi", value:"rounded"},
        {label:"Capsule", value:"pill"}
    ]
    readonly property var styleOptions: [
        {label:"Original", value:"original"},
        {label:"Contour", value:"outline"},
        {label:"Plein", value:"filled"}
    ]
    readonly property var familyDefaults: ({
        widgets:{widgetShape:"original",widgetStyle:"original",widgetOpacity:100},
        icons:{iconScale:100,iconColor:"original",iconWeight:"original"},
        audio:{sliderTrackWidth:7,audioStripWidth:0,audioPeakMeter:true,sliderShape:"original",sliderStyle:"original",sliderHandleStyle:"original"}
    })
    function resetFamilies(names) {
        if (!store.ready) return
        for (let name of names) {
            const defaults = familyDefaults[name]
            if (defaults) for (let key in defaults) store.setGlobal(key,defaults[key])
        }
    }
    component Caption: Text {
        Layout.fillWidth: true
        font.pixelSize: 15
        color: settings.editorColors.text
        wrapMode: Text.WordWrap
    }
    component PreviewButton: Button {
        id: sample
        property bool selectedMode: false
        property bool iconOnly: false
        implicitWidth: iconOnly ? 40 : 110
        implicitHeight: 40
        font.pixelSize: 15
        Accessible.name: text
        contentItem: Text {
            text: sample.text
            font: sample.font
            color: sample.selectedMode && (!sample.iconOnly || !sample.down) ? settings.theme.bg : settings.theme.text
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            opacity: sample.enabled ? 1 : 0.45
        }
        background: Design.EdgeButtonFace {
            appearance: settings.theme
            baseRadius: sample.iconOnly ? Tokens.buttonRadius : Tokens.compactRadius
            normalColor: sample.iconOnly ? "transparent" : settings.theme.surface
            filledColor: settings.theme.surface
            pressedColor: settings.theme.border
            selectedColor: settings.theme.accent
            selected: sample.selectedMode
            selectedFirst: !sample.iconOnly
            pressed: sample.down
            focused: sample.activeFocus
            strokeColor: sample.activeFocus ? settings.theme.accent : settings.theme.border
            outlineColor: settings.theme.border
            strokeWidth: sample.iconOnly && !sample.activeFocus ? 0 : 1
        }
    }
    component AppearanceChoice: RowLayout {
        id: rowChoice
        property string key
        property string caption
        property var choices: []
        Layout.fillWidth: true
        Caption { text: rowChoice.caption }
        ComboBox {
            Layout.preferredWidth: 210
            Accessible.name: rowChoice.caption
            model: rowChoice.choices; textRole: "label"; valueRole: "value"
            currentIndex: Math.max(0,rowChoice.choices.findIndex(o => o.value === settings.store.globalSettings[rowChoice.key]))
            enabled: settings.store.ready
            onActivated: settings.store.setGlobal(rowChoice.key,currentValue)
        }
    }
    component AppearancePercent: RowLayout {
        id: percentChoice
        property string key
        property string caption
        property int low: 0
        property int high: 100
        Layout.fillWidth: true
        Caption { text: percentChoice.caption }
        SpinBox {
            from: percentChoice.low; to: percentChoice.high; stepSize: 5
            value: settings.store.globalSettings[percentChoice.key]
            editable: true; enabled: settings.store.ready
            Accessible.name: percentChoice.caption
            onValueModified: settings.store.setGlobal(percentChoice.key,value)
        }
        Text { text: "%"; color: settings.editorColors.muted }
    }
    component FamilyTitle: Text {
        Layout.fillWidth: true; font.bold: true; font.pixelSize: 17; color: settings.editorColors.text
    }
    ScrollView {
        id: controlsScroll
        SplitView.fillWidth:true; SplitView.minimumWidth:390
        clip: true; contentWidth: availableWidth
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        ColumnLayout {
            width: controlsScroll.availableWidth; spacing: 12
            ColumnLayout {
                Layout.fillWidth: true; spacing: 12; visible: settings.category === "themes"
                StudioThemeSettings {
                    Layout.fillWidth: true
                    controller: settings.editorThemeContext
                    i18n: settings.i18n
                }
            }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 12; visible: settings.category === "buttons"
                Caption { text: "Forme des boutons" }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: settings.shapeOptions
                        Button {
                            id: choice
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 78
                            text: modelData.label
                            readonly property bool chosen: settings.store.globalSettings.buttonShape === modelData.value
                            enabled: settings.store.ready
                            onClicked: settings.store.setGlobal("buttonShape", modelData.value)
                            contentItem: ColumnLayout {
                                spacing: 4
                                Design.EdgeButtonFace {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: 52; Layout.preferredHeight: 36
                                    appearance: ({buttonShape: choice.modelData.value, buttonStyle: "original"})
                                    normalColor: settings.theme.surface
                                    strokeColor: settings.theme.accent
                                    strokeWidth: 1
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: choice.text
                                    color: settings.theme.text
                                    horizontalAlignment: Text.AlignHCenter
                                    font.pixelSize: 12
                                }
                            }
                            background: Rectangle {
                                radius: Tokens.sectionRadius
                                color: choice.down ? settings.theme.surface : settings.theme.bg
                                border.color: choice.chosen || choice.activeFocus ? settings.theme.accent : settings.theme.border
                                border.width: choice.chosen ? 2 : 1
                            }
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Caption { text: "Style des boutons" }
                    ComboBox {
                        Layout.preferredWidth: 210
                        Accessible.name: "Style des boutons"
                        model: settings.styleOptions
                        textRole: "label"; valueRole: "value"
                        currentIndex: Math.max(0, settings.styleOptions.findIndex(o => o.value === settings.store.globalSettings.buttonStyle))
                        enabled: settings.store.ready
                        onActivated: settings.store.setGlobal("buttonStyle", currentValue)
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: "Appliqué aux commandes Twitch Favoris, au bouton de fermeture du tiroir et aux boutons multimédia sans pochette ni icône d’application (hors mode sans cadre). Les dimensions tactiles et les contrôles Qt natifs ne changent pas."
                    color: settings.editorColors.muted; font.pixelSize: 13; wrapMode: Text.WordWrap
                }
                StudioButton {
                    text: "Rétablir le design des boutons"
                    enabled: settings.store.ready && (settings.store.globalSettings.buttonShape !== "original" || settings.store.globalSettings.buttonStyle !== "original")
                    onClicked: {
                        settings.store.setGlobal("buttonShape", "original")
                        settings.store.setGlobal("buttonStyle", "original")
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 12; visible: settings.category === "widgets"
                AppearanceChoice { key: "widgetShape"; caption: "Forme"; choices: settings.shapeOptions }
                AppearanceChoice { key: "widgetStyle"; caption: "Surface"; choices: [{label:"Original",value:"original"},{label:"Contour sans fond",value:"outline"},{label:"Sans bordure",value:"flat"}] }
                AppearancePercent { key: "widgetOpacity"; caption: "Opacité du fond" }
                Text { Layout.fillWidth: true; wrapMode: Text.WordWrap; font.pixelSize: 12; color: settings.editorColors.muted; text: "Widgets simples, image, chat, Audio et groupe média. Monitoring : active l’héritage global dans les propriétés du widget. Les panneaux composites historiques restent inchangés." }
            }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 12; visible: settings.category === "icons"
                AppearancePercent { key: "iconScale"; caption: "Taille"; low: 75; high: 125 }
                AppearanceChoice { key: "iconWeight"; caption: "Épaisseur des traits Twitch"; choices: [{label:"Original",value:"original"},{label:"Fin",value:"thin"},{label:"Épais",value:"bold"}] }
                AppearanceChoice { key: "iconColor"; caption: "Couleur"; choices: [{label:"Original",value:"original"},{label:"Accent",value:"accent"},{label:"Texte",value:"text"},{label:"Atténuée",value:"muted"}] }
            }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 12; visible: settings.category === "audio"
                StudioSwitch {
                    text: "Afficher les vumètres audio (signal réel)"
                    checked: settings.store.globalSettings.audioPeakMeter
                    enabled: settings.store.ready
                    onToggled: settings.store.setGlobal("audioPeakMeter", checked)
                }
                Caption { text: "Mesure des crêtes PipeWire sur les pistes visibles, y compris les entrées. Aucun enregistrement audio."; font.pixelSize: 12; color: settings.editorColors.muted }
                Caption { text: "Largeur des pistes audio (mixeur)" }
                RowLayout {
                    Layout.fillWidth: true
                    StudioSlider {
                        id: stripWidthSlider
                        Layout.fillWidth: true
                        from: 70; to: 150; stepSize: 1
                        snapMode: Slider.SnapAlways
                        value: settings.store.globalSettings.audioStripWidth || 90
                        enabled: settings.store.ready
                        Accessible.name: "Largeur des pistes audio"
                        onMoved: if (!pressed) settings.store.setGlobal("audioStripWidth", Math.round(value))
                        onPressedChanged: if (!pressed && enabled) settings.store.setGlobal("audioStripWidth", Math.round(value))
                    }
                    Text {
                        Layout.minimumWidth: 76
                        text: !stripWidthSlider.pressed && settings.store.globalSettings.audioStripWidth === 0 ? "Auto" : Math.round(stripWidthSlider.value) + " px"
                        color: settings.editorColors.text
                    }
                    StudioButton {
                        text: "Auto"
                        highlighted: settings.store.globalSettings.audioStripWidth === 0
                        enabled: settings.store.ready
                        Accessible.name: "Rétablir la largeur automatique des pistes"
                        onClicked: settings.store.setGlobal("audioStripWidth",0)
                    }
                }
                Caption { text: "Largeur de chaque colonne du mixeur (pages et tiroir). Auto conserve l’ajustement historique. Indépendant de l’épaisseur de la réglette."; font.pixelSize: 12; color: settings.editorColors.muted }
                AppearanceChoice { key: "sliderShape"; caption: "Forme piste / poignée"; choices: settings.shapeOptions }
                RowLayout {
                    Layout.fillWidth: true
                    Caption { text: "Épaisseur piste audio" }
                    SpinBox {
                        from: 4; to: 12; value: settings.store.globalSettings.sliderTrackWidth
                        editable: true; enabled: settings.store.ready
                        Accessible.name: "Épaisseur piste audio"
                        onValueModified: settings.store.setGlobal("sliderTrackWidth",value)
                    }
                    Text { text: "px"; color: settings.editorColors.muted }
                }
                AppearanceChoice { key: "sliderStyle"; caption: "Couleur poignée audio"; choices: [{label:"Original",value:"original"},{label:"Accent",value:"accent"},{label:"Atténuée",value:"muted"}] }
                AppearanceChoice { key: "sliderHandleStyle"; caption: "Design de la poignée audio"; choices: [{label:"Original",value:"original"},{label:"Console",value:"console"},{label:"Aluminium",value:"metal"},{label:"Caoutchouc rainuré",value:"rubber"},{label:"Studio Pro",value:"studio-pro"},{label:"Aluminium Minimal",value:"aluminium-minimal"},{label:"EdgeDeck Precision",value:"precision"},{label:"Épuré — B",value:"soft-b"}] }
                Caption { text: "Les sept modèles d’origine gardent leur forme sans contours noirs. Épuré — B ajoute un rail large et un sabot compact."; font.pixelSize: 12; color: settings.editorColors.muted }
                GridLayout {
                    Layout.fillWidth: true
                    columns: Math.max(2, Math.min(4, Math.floor(width / 145)))
                    columnSpacing: 8
                    rowSpacing: 8
                    Repeater {
                        model: [{label:"Original",value:"original"},{label:"Console",value:"console"},{label:"Aluminium",value:"metal"},{label:"Rainuré",value:"rubber"},{label:"Studio Pro",value:"studio-pro"},{label:"Aluminium Minimal",value:"aluminium-minimal"},{label:"Precision",value:"precision"},{label:"Épuré — B",value:"soft-b"}]
                        ColumnLayout {
                            id: handlePreview
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 3
                            Item {
                                id: previewTrack
                                Layout.fillWidth: true; Layout.preferredHeight: 126
                                readonly property bool proStyle: Tokens.audioProStyle(handlePreview.modelData.value)
                                readonly property real knobHeight: Tokens.audioFaderHandleHeight(handlePreview.modelData.value, height)
                                Design.EdgeSliderTrack {
                                    anchors.centerIn: parent; width: Tokens.audioFaderTrackWidth(settings.theme, handlePreview.modelData.value); height: parent.height-previewTrack.knobHeight; vertical: true; fraction: .65
                                    radius: Tokens.familyRadius(settings.theme,"sliderShape",handlePreview.modelData.value === "soft-b" ? width/2 : Tokens.audioTrackRadius,width,height)
                                    color: settings.theme.border; fillColor: settings.theme.accent
                                    consoleTrack: previewTrack.proStyle
                                    audioFace: true; softFill: handlePreview.modelData.value === "soft-b"
                                }
                                Design.EdgeSliderHandle {
                                    anchors.horizontalCenter: parent.horizontalCenter; y: (parent.height-height)*.35
                                    height: previewTrack.knobHeight
                                    width: Tokens.audioFaderHandleWidth(handlePreview.modelData.value, height)
                                    accentColor: settings.theme.accent
                                    radius: Tokens.familyRadius(settings.theme,"sliderShape",handlePreview.modelData.value === "soft-b" ? 6 : Tokens.audioHandleRadius,width,height)
                                    color: previewTrack.proStyle ? "transparent" : Tokens.sliderInk(settings.theme,handlePreview.modelData.value === "soft-b" ? settings.theme.border : settings.theme.text); border.color: settings.theme.border
                                    markColor: settings.theme.sliderStyle === "muted" ? settings.theme.bg : settings.theme.panel
                                    handleStyle: handlePreview.modelData.value
                                }
                            }
                            StudioButton {
                                Layout.fillWidth: true
                                text: handlePreview.modelData.label
                                highlighted: settings.store.globalSettings.sliderHandleStyle === handlePreview.modelData.value
                                enabled: settings.store.ready
                                onClicked: settings.store.setGlobal("sliderHandleStyle",handlePreview.modelData.value)
                            }
                        }
                    }
                }

            }
            StudioButton {
                visible: ["widgets","icons","audio"].includes(settings.category)
                text:"Rétablir cette catégorie"; enabled:settings.store.ready
                onClicked:settings.resetFamilies([settings.category])
            }
            StudioButton {
                visible: settings.category === "audio"
                text:"Rétablir widgets, icônes et réglettes"; enabled:settings.store.ready
                onClicked:settings.resetFamilies(["widgets","icons","audio"])
            }
        }
        Connections { target:settings; function onCategoryChanged(){controlsScroll.contentItem.contentY=0} }
    }
    Rectangle {
        SplitView.preferredWidth:350; SplitView.minimumWidth:315; SplitView.maximumWidth:500
        radius:8; color:settings.editorColors.panel; border.color:settings.editorColors.border
        ColumnLayout {
            anchors.fill:parent; anchors.margins:12; spacing:12
            Text { text:"APERÇU EN DIRECT"; color:settings.editorColors.muted; font.pixelSize:11; font.bold:true }
            ScrollView {
                id: previewScroll
                Layout.fillWidth:true; Layout.fillHeight:true; clip:true; contentWidth:availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                ColumnLayout {
                    width:previewScroll.availableWidth; spacing:12
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 12; visible: settings.category === "themes"
                        GridLayout {
                            Layout.fillWidth: true; columns: 2; columnSpacing: 8; rowSpacing: 8
                            Repeater {
                                model: [{label:"Fond",color:settings.theme.bg},{label:"Surface",color:settings.theme.panel},{label:"Accent",color:settings.theme.accent},{label:"Texte",color:settings.theme.text}]
                                ColumnLayout {
                                    required property var modelData
                                    Layout.fillWidth:true; spacing:4
                                    Rectangle { Layout.fillWidth:true; Layout.preferredHeight:52; radius:6; color:modelData.color; border.color:settings.editorColors.border }
                                    Text { text:modelData.label; color:settings.editorColors.muted; font.pixelSize:12 }
                                }
                            }
                        }
                        Design.EdgeSurface {
                            Layout.fillWidth: true; Layout.preferredHeight: 65
                            color: Tokens.widgetFill(settings.theme, settings.theme.panel, false)
                            radius: Tokens.familyRadius(settings.theme,"widgetShape",Tokens.widgetRadius,width,height)
                            border.color: settings.theme.border; border.width: Tokens.widgetBorder(settings.theme,1,false)
                            Text { anchors.centerIn: parent; text: "CPU   42 % · Aperçu"; color: settings.theme.text; font.pixelSize: 16 }
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 12; visible: settings.category === "buttons"
                        Design.EdgeSurface {
                            Layout.fillWidth: true
                            implicitHeight: previewColumn.implicitHeight + 24
                            color: settings.theme.bg
                            border.color: settings.theme.border
                            ColumnLayout {
                                id: previewColumn
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 9
                                Text { text: "APERÇU INTERACTIF"; color: settings.theme.accent; font.bold: true; font.pixelSize: 13 }
                                RowLayout {
                                    Layout.fillWidth: true
                                    PreviewButton { text: "‹"; iconOnly: true }
                                    PreviewButton { text: "▶"; iconOnly: true; checkable: true; selectedMode: checked }
                                    PreviewButton { text: "›"; iconOnly: true }
                                    Item { Layout.fillWidth: true }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    PreviewButton { text: "Actif"; selectedMode: true }
                                    PreviewButton { text: "Inactif"; enabled: false }
                                    Item { Layout.fillWidth: true }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: "Teste les états normal, pressé et sélectionné. Aucune commande réelle n’est envoyée."
                                    color: settings.theme.muted; font.pixelSize: 12; wrapMode: Text.WordWrap
                                }
                            }
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 12; visible: settings.category === "widgets"
                        Design.EdgeSurface {
                            Layout.fillWidth: true; Layout.preferredHeight: 65
                            color: Tokens.widgetFill(settings.theme, settings.theme.panel, false)
                            radius: Tokens.familyRadius(settings.theme,"widgetShape",Tokens.widgetRadius,width,height)
                            border.color: settings.theme.border; border.width: Tokens.widgetBorder(settings.theme,1,false)
                            Text { anchors.centerIn: parent; text: "CPU   42 % · Aperçu"; color: settings.theme.text; font.pixelSize: 16 }
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 12; visible: settings.category === "icons"
                        Rectangle {
                            Layout.fillWidth:true; Layout.preferredHeight:70; radius:6; color:settings.theme.bg
                            RowLayout {
                                anchors.fill:parent; anchors.margins:12
                                Repeater {
                                    model: ["volume-on","play","zoom-in"]
                                    Design.EdgeCommandIcon {
                                        required property string modelData
                                        appearance: settings.theme
                                        Layout.preferredWidth: Tokens.iconSizeFor(settings.theme,20,30)
                                        Layout.preferredHeight: Layout.preferredWidth
                                        source: Qt.resolvedUrl("../pages/icons/"+Tokens.iconPath(settings.theme,modelData))
                                    }
                                }
                                Item { Layout.fillWidth: true }
                            }
                        }
                        Caption { text:"Twitch et MPRIS (hors teinte sur pochette)."; font.pixelSize:12 }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 12; visible: settings.category === "audio"
                        StudioAudioPreview {
                            Layout.fillWidth:true; Layout.preferredHeight:300
                            theme:settings.theme; stripWidth:stripWidthSlider.value
                            names:["Master","Music","Discord","Micro"]
                        }
                        Caption { text:"Signal et volumes simulés. Le dessin suit les paramètres du dashboard. Largeur Auto illustrée à 90 px. Les icônes Son/Muet sont interactives localement."; font.pixelSize:12 }
                    }
                }
                Connections { target:settings; function onCategoryChanged(){previewScroll.contentItem.contentY=0} }
            }
            Caption { text:"Aucune commande réelle n’est envoyée par cet aperçu."; font.pixelSize:12; color:settings.editorColors.muted }
        }
    }
}
