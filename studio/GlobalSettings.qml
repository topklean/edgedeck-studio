import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../core/PropertyEdit.js" as EditLogic
import "../core/Layout.js" as LayoutLogic
import "../design/Tokens.js" as Tokens
import "StudioPalette.js" as StudioPalette

Item {
    id: panel
    readonly property var editorColors: StudioPalette.forItem(panel)
    required property var editorThemeContext
    required property var store
    property var iconThemes: null
    required property int zoom
    required property string zoomModifier
    property string canvasGridSize: "half"
    property bool exporting: false
    property string category: "themes"
    signal exportRequested()
    readonly property var categories: [
        {key:"themes", label:"Thèmes", group:"Apparence"},
        {key:"buttons", label:"Boutons", group:"Apparence"},
        {key:"widgets", label:"Widgets", group:"Apparence"},
        {key:"icons", label:"Icônes", group:"Apparence"},
        {key:"pageIcons", label:"Thèmes d’icônes", group:"Apparence"},
        {key:"audio", label:"Audio et réglettes", group:"Apparence"},
        {key:"navigation", label:"Navigation tactile", group:"Comportement"},
        {key:"overview", label:"Vue d’ensemble", group:"Comportement"},
        {key:"studio", label:"Interface Studio", group:"Comportement"}
    ]
    readonly property bool appearanceCategory: ["themes","buttons","widgets","icons","audio"].includes(category)
    readonly property bool pageIconsCategory: category === "pageIcons"
    readonly property string categoryLabel: categories.find(c => c.key === category).label
    signal zoomRequested(int percent)
    signal zoomModifierRequested(string modifier)
    signal canvasGridSizeRequested(string size)
    readonly property var gridSizeChoices: [
        {label:"Divisée par 2 (128 × 36)", value:"half"},
        {label:"Actuelle (64 × 18)", value:"normal"},
        {label:"Multipliée par 2 (32 × 9)", value:"double"}
    ]
    readonly property var zoomShortcuts: [
        {label:"Ctrl + molette", value:"ctrl"},
        {label:"Maj + molette", value:"shift"},
        {label:"Alt + molette", value:"alt"},
        {label:"Super + molette", value:"meta"},
        {label:"Ctrl + Maj + molette", value:"ctrlShift"},
        {label:"Ctrl + Alt + molette", value:"ctrlAlt"},
        {label:"Désactivé", value:"disabled"}
    ]
    component Heading: Text {
        Layout.fillWidth:true; color:panel.editorColors.accentText; font.bold:true; font.pixelSize:20
    }
    component Note: Text {
        Layout.fillWidth:true; color:panel.editorColors.muted; font.pixelSize:13; wrapMode:Text.WordWrap; textFormat:Text.PlainText
    }
    component SettingCheck: ColumnLayout {
        id: entry
        property string key
        property string caption
        property string detail
        Layout.fillWidth:true; spacing:2
        StudioSwitch {
            Layout.fillWidth:true; text:entry.caption; font.pixelSize:15
            checked: !!panel.store.globalSettings[entry.key]
            onToggled:panel.store.setGlobal(entry.key,checked)
        }
        Note { text:entry.detail; Layout.leftMargin:8 }
    }
    // Buffered numeric input: do not write to disk while typing or sliding.
    component SettingNumber: ColumnLayout {
        id: entry
        property string caption
        property string detail
        property int low:0
        property int high:100
        property int step:1
        property string suffix:""
        property int current:0
        signal committed(int number)
        Layout.fillWidth:true; spacing:3
        RowLayout {
            Layout.fillWidth:true
            Text { text:entry.caption; color:panel.editorColors.text; font.pixelSize:15; Layout.fillWidth:true; wrapMode:Text.WordWrap }
            StudioButton { text:"−"; enabled:entry.current>entry.low; onClicked:entry.committed(Math.max(entry.low,entry.current-entry.step)) }
            TextField {
                id: field
                Layout.preferredWidth:76; Layout.preferredHeight:34
                Accessible.name:entry.caption
                horizontalAlignment:TextInput.AlignHCenter; selectByMouse:true
                inputMethodHints:Qt.ImhDigitsOnly
                color:panel.editorColors.text; font.pixelSize:15
                property bool dirty:false
                function restore(){text=String(entry.current)}
                Component.onCompleted:restore()
                onTextEdited:dirty=true
                onActiveFocusChanged:if(activeFocus){if(!dirty)restore();selectAll()}
                onEditingFinished:{
                    if(!dirty)return
                    dirty=false
                    let v=EditLogic.integer(text,entry.low,entry.high)
                    if(v!==null)entry.committed(v)
                    restore()
                }
                Keys.onEscapePressed:{dirty=false;restore();selectAll()}
                Connections { target:entry; function onCurrentChanged(){if(!field.dirty)field.restore()} }
                background:Rectangle {radius:Tokens.compactRadius;color:panel.editorColors.surface;border.color:field.activeFocus?panel.editorColors.accent:panel.editorColors.border}
            }
            Text { text:entry.suffix; color:panel.editorColors.muted; font.pixelSize:13; visible:entry.suffix!=="" }
            StudioButton { text:"+"; enabled:entry.current<entry.high; onClicked:entry.committed(Math.min(entry.high,entry.current+entry.step)) }
        }
        Note { text:entry.detail }
    }
    RowLayout {
        anchors.fill: parent
        spacing: 16
        Rectangle {
            Layout.preferredWidth: 214; Layout.minimumWidth: 214; Layout.fillHeight: true
            color: panel.editorColors.panel; radius: 8
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 10; spacing: 4
                ScrollView {
                    id: navScroll
                    Layout.fillWidth: true; Layout.fillHeight: true
                    contentWidth: availableWidth; clip: true
                    ColumnLayout {
                        width: navScroll.availableWidth; spacing: 4
                        Repeater {
                            model: panel.categories
                            ColumnLayout {
                                id: categoryRow
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true; spacing: 4
                                Text {
                                    visible: categoryRow.index === 0 || categoryRow.index === 6
                                    text: categoryRow.modelData.group.toUpperCase()
                                    color: panel.editorColors.muted; font.pixelSize: 11; font.bold: true
                                    Layout.topMargin: categoryRow.index === 6 ? 12 : 4
                                    Layout.leftMargin: 8
                                }
                                StudioNavButton {
                                    Layout.fillWidth: true
                                    text: categoryRow.modelData.label
                                    selected: panel.category === categoryRow.modelData.key
                                    onClicked: panel.category = categoryRow.modelData.key
                                }
                            }
                        }
                    }
                }
                StudioButton {
                    objectName: "globalExportButton"
                    Layout.fillWidth: true
                    text: panel.exporting ? "Export…" : "Exporter la configuration"
                    enabled: panel.store.ready && !panel.exporting
                    onClicked: panel.exportRequested()
                }
                StudioButton { Layout.fillWidth:true; text:"Tout réinitialiser"; enabled:panel.store.ready; onClicked:resetGlobalsDialog.open() }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumWidth: 0; spacing: 10
            Text { text: panel.categoryLabel; color: panel.editorColors.text; font.pixelSize: 24; font.bold: true; Layout.fillWidth:true }
            Note { text:"Réglages globaux · Application et sauvegarde automatiques." }
            AppearanceSettings { store:panel.store; category:panel.category; visible:panel.appearanceCategory; editorThemeContext:panel.editorThemeContext; Layout.fillHeight:true }
            StudioIconThemeSettings {
                objectName: "globalIconThemeSettings"
                visible: panel.pageIconsCategory
                store: panel.store
                iconThemes: panel.iconThemes
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
            RowLayout {
                Layout.fillWidth:true; Layout.fillHeight:true; Layout.minimumWidth:0
                visible: !panel.appearanceCategory && !panel.pageIconsCategory; spacing:16
                ScrollView {
                    id: behaviorScroll
                    Layout.fillWidth:true; Layout.fillHeight:true; clip:true; contentWidth:availableWidth
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    ColumnLayout {
                        width:behaviorScroll.availableWidth; spacing:14
                        ColumnLayout {
                            Layout.fillWidth:true; visible:panel.category === "navigation"; spacing:12
                            SettingNumber {
                                caption:"Seuil du swipe"; suffix:"%"; low:5; high:90; step:5; current:panel.store.globalSettings.swipeThreshold
                                detail:"Part de la page voisine à afficher avant de relâcher. 25 % = 640 px sur le XENEON EDGE en pleine largeur."
                                onCommitted: n=>panel.store.setGlobal("swipeThreshold",n)
                            }
                            SettingCheck {key:"wrapPages"; caption:"Navigation circulaire"; detail:"Dernière page → première, première → dernière. Fonctionne aussi avec les commandes Suivant / Précédent."}
                            SettingNumber {
                                caption:"Durée des animations"; suffix:"%"; low:0; high:200; step:10; current:panel.store.globalSettings.animationPercent
                                detail:"100 % = durée normale ; 50 % = deux fois plus rapide ; 0 % = sans animation de fin (le doigt reste suivi)."
                                onCommitted:n=>panel.store.setGlobal("animationPercent",n)
                            }
                            SettingNumber {
                                caption:"Bande de swipe supérieure"; suffix:"px"; low:0; high:40; step:2; current:panel.store.globalSettings.gestureStripHeight
                                detail:"Hauteur en pixels logiques de la zone tactile invisible. 0 désactive le swipe horizontal sur cette bande. Si le tiroir est actif, 18 px minimum restent réservés à son ouverture. Les swipes des widgets restent disponibles."
                                onCommitted:n=>panel.store.setGlobal("gestureStripHeight",n)
                            }
                            SettingCheck {key:"showPageIndicator"; caption:"Afficher les indicateurs de pages"; detail:"Petits points en bas de l’écran, sans capturer les gestes."}
                            SettingCheck {
                                key:"chromeAutoHide"
                                caption:"Masquer automatiquement les indicateurs"
                                detail:"Estompe après inactivité les indicateurs de pages, les traits de tiroirs/slides et le bouton Vue monde. Ils réapparaissent dès une interaction."
                            }
                            SettingNumber {
                                caption:"Délai avant masquage"; suffix:" s"; low:1; high:15; step:1; current:panel.store.globalSettings.chromeAutoHideSeconds
                                enabled:panel.store.globalSettings.chromeAutoHide
                                detail:"Temps d’affichage après la dernière interaction avant de masquer automatiquement les indicateurs (2 s par défaut)."
                                onCommitted:n=>panel.store.setGlobal("chromeAutoHideSeconds",n)
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth:true; visible:panel.category === "overview"; spacing:12
                            SettingCheck {key:"showOverviewButton"; caption:"Afficher le bouton Vue monde"; detail:"Masque uniquement le bouton en haut à droite du dashboard."}
                            SettingCheck {key:"overviewGesture"; caption:"Activer le geste à trois doigts"; detail:"Vers le haut pour ouvrir l’Overview, vers le bas pour le fermer."}
                            SettingNumber {
                                caption:"Seuil du geste à trois doigts"; suffix:"px"; low:12; high:120; step:4; current:panel.store.globalSettings.overviewThreshold
                                enabled:panel.store.globalSettings.overviewGesture
                                detail:"Distance verticale minimale en pixels logiques. Une valeur basse rend le geste plus sensible."
                                onCommitted:n=>panel.store.setGlobal("overviewThreshold",n)
                            }
                            Note { visible:!panel.store.globalSettings.showOverviewButton&&!panel.store.globalSettings.overviewGesture; text:"Les deux accès tactiles sont désactivés. Utilise le menu tray ou ./overview.sh." }
                        }
                        ColumnLayout {
                            Layout.fillWidth:true; visible:panel.category === "studio"; spacing:12
                            Heading { text:"Comportement et sécurité" }
                            SettingCheck {
                                key:"confirmDeletion"
                                caption:"Confirmer les suppressions"
                                detail:"Demander confirmation avant de supprimer une page, un widget ou un favori Twitch. Le réglage s’applique aussi à la touche Suppr."
                            }
                            SettingNumber {
                                caption:"Zoom Studio"; suffix:"%"; low:75; high:200; step:10; current:panel.zoom
                                detail:"Agrandit l’interface de gestion uniquement, sans modifier la taille des widgets sur l’écran tactile."
                                onCommitted:n=>panel.zoomRequested(n)
                            }
                            RowLayout {
                                Layout.fillWidth:true
                                Text {text:"Raccourci zoom"; color:panel.editorColors.text; font.pixelSize:15; Layout.fillWidth:true; wrapMode:Text.WordWrap}
                                ComboBox {
                                    Layout.preferredWidth:230
                                    Accessible.name:"Raccourci zoom à la molette"
                                    model:panel.zoomShortcuts
                                    textRole:"label"
                                    valueRole:"value"
                                    currentIndex:panel.zoomShortcuts.findIndex(option => option.value === panel.zoomModifier)
                                    onActivated: panel.zoomModifierRequested(currentValue)
                                }
                            }
                            Note {text:"Molette vers le haut/bas avec la touche choisie : zoom ±10 points. Sans la touche : défilement normal. Si Niri intercepte Super, choisir Ctrl."}
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Taille de la grille d’aperçu"; color: panel.editorColors.text; font.pixelSize: 15; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                                StudioComboBox {
                                    objectName: "globalCanvasGridSizeCombo"
                                    Layout.preferredWidth: 230
                                    popupZoom: panel.zoom / 100
                                    Accessible.name: "Taille de la grille d’aperçu"
                                    model: panel.gridSizeChoices
                                    textRole: "label"
                                    valueRole: "value"
                                    currentIndex: Math.max(0, panel.gridSizeChoices.findIndex(option => option.value === panel.canvasGridSize))
                                    onActivated: idx => panel.canvasGridSizeRequested(panel.gridSizeChoices[idx].value)
                                }
                            }
                            Note { text: "Définit le pas de la grille d’édition dans Pages et widgets : divisée par 2 (plus fin), actuelle (64 × 18) ou multipliée par 2 (plus large)." }
                        }
                        StudioButton {
                            text:"Rétablir cette catégorie"; enabled:panel.store.ready
                            onClicked: {
                                const keys = panel.category === "navigation" ? ["swipeThreshold","wrapPages","animationPercent","gestureStripHeight","showPageIndicator","chromeAutoHide","chromeAutoHideSeconds"] : panel.category === "overview" ? ["showOverviewButton","overviewGesture","overviewThreshold"] : []
                                for (let key of keys) panel.store.setGlobal(key,LayoutLogic.globalDefaults[key])
                                if (panel.category === "studio") { panel.store.setGlobal("confirmDeletion",true); panel.zoomRequested(125); panel.zoomModifierRequested("ctrl"); panel.canvasGridSizeRequested("half") }
                            }
                        }
                    }
                    Connections { target:panel; function onCategoryChanged(){behaviorScroll.contentItem.contentY=0} }
                }
                StudioBehaviorPreview {
                    Layout.preferredWidth:350; Layout.minimumWidth:315; Layout.fillHeight:true
                    theme:panel.store.theme; settings:panel.store.globalSettings; category:panel.category; zoom:panel.zoom
                }
            }
        }
    }
    Dialog {
        palette: panel.palette
        id:resetGlobalsDialog; anchors.centerIn:parent; modal:true
        title:"Réinitialiser les réglages globaux ?"
        standardButtons:Dialog.Yes|Dialog.No
        Label {text:"Les thèmes du dashboard et de Studio, le design des boutons, widgets, icônes et réglettes, le zoom, son raccourci et le choix du tiroir seront également réinitialisés.\nLes pages et les widgets ne seront pas modifiés."; wrapMode:Text.WordWrap}
        onAccepted:{panel.editorThemeContext.reset();panel.store.resetGlobals();panel.zoomRequested(125);panel.zoomModifierRequested("ctrl");panel.canvasGridSizeRequested("half")}
    }
}
