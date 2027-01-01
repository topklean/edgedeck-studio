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
    property var fileBrowser: null
    property var i18n: null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        return typeof fallbackText === "string" ? fallbackText : key
    }
    readonly property var languageChoices: i18n && typeof i18n.choices === "function"
        ? i18n.choices()
        : [{ value: "system", label: "Système" }, { value: "en", label: "English (US)" }, { value: "fr", label: "Français" }]
    readonly property string languagePreference: i18n ? i18n.normalizedPreference : "system"
    required property int zoom
    required property string zoomModifier
    property string canvasGridSize: "half"
    property string headerTabStyle: "label"
    property bool exporting: false
    property string category: "themes"
    signal exportRequested()
    readonly property var categories: [
        {key:"themes", label:panel.tr("studio.global.catThemes", null, "Thèmes"), group:panel.tr("studio.global.groupAppearance", null, "Apparence")},
        {key:"buttons", label:panel.tr("studio.global.catButtons", null, "Boutons"), group:panel.tr("studio.global.groupAppearance", null, "Apparence")},
        {key:"widgets", label:panel.tr("studio.global.catWidgets", null, "Widgets"), group:panel.tr("studio.global.groupAppearance", null, "Apparence")},
        {key:"icons", label:panel.tr("studio.global.catIcons", null, "Icônes"), group:panel.tr("studio.global.groupAppearance", null, "Apparence")},
        {key:"pageIcons", label:panel.tr("studio.global.catPageIcons", null, "Thèmes d’icônes"), group:panel.tr("studio.global.groupAppearance", null, "Apparence")},
        {key:"audio", label:panel.tr("studio.global.catAudio", null, "Audio et réglettes"), group:panel.tr("studio.global.groupAppearance", null, "Apparence")},
        {key:"navigation", label:panel.tr("studio.global.catNavigation", null, "Navigation tactile"), group:panel.tr("studio.global.groupBehavior", null, "Comportement")},
        {key:"overview", label:panel.tr("studio.global.catOverview", null, "Vue d’ensemble"), group:panel.tr("studio.global.groupBehavior", null, "Comportement")},
        {key:"studio", label:panel.tr("studio.global.catStudio", null, "Interface Studio"), group:panel.tr("studio.global.groupBehavior", null, "Comportement")}
    ]
    readonly property bool appearanceCategory: ["themes","buttons","widgets","icons","audio"].includes(category)
    readonly property bool pageIconsCategory: category === "pageIcons"
    readonly property string categoryLabel: categories.find(c => c.key === category).label
    signal zoomRequested(int percent)
    signal zoomModifierRequested(string modifier)
    signal canvasGridSizeRequested(string size)
    signal headerTabStyleRequested(string style)
    readonly property var headerTabStyleChoices: [
        {label:panel.tr("studio.global.headerTabStyleLabel", null, "Libellés"), value:"label"},
        {label:panel.tr("studio.global.headerTabStyleIcon", null, "Icônes"), value:"icon"},
        {label:panel.tr("studio.global.headerTabStyleBoth", null, "Icônes et libellés"), value:"both"}
    ]
    readonly property var gridSizeChoices: [
        {label:panel.tr("studio.global.gridHalf", null, "Divisée par 2 (128 × 36)"), value:"half"},
        {label:panel.tr("studio.global.gridNormal", null, "Actuelle (64 × 18)"), value:"normal"},
        {label:panel.tr("studio.global.gridDouble", null, "Multipliée par 2 (32 × 9)"), value:"double"}
    ]
    readonly property var zoomShortcuts: [
        {label:panel.tr("studio.global.zoomShortcutCtrl", null, "Ctrl + molette"), value:"ctrl"},
        {label:panel.tr("studio.global.zoomShortcutShift", null, "Maj + molette"), value:"shift"},
        {label:panel.tr("studio.global.zoomShortcutAlt", null, "Alt + molette"), value:"alt"},
        {label:panel.tr("studio.global.zoomShortcutMeta", null, "Super + molette"), value:"meta"},
        {label:panel.tr("studio.global.zoomShortcutCtrlShift", null, "Ctrl + Maj + molette"), value:"ctrlShift"},
        {label:panel.tr("studio.global.zoomShortcutCtrlAlt", null, "Ctrl + Alt + molette"), value:"ctrlAlt"},
        {label:panel.tr("studio.global.zoomShortcutDisabled", null, "Désactivé"), value:"disabled"}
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
            Layout.preferredWidth: 232; Layout.minimumWidth: 232; Layout.fillHeight: true
            color: panel.editorColors.panel; radius: 12
            border.width: 1; border.color: panel.editorColors.border
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 10; spacing: 10
                ScrollView {
                    id: navScroll
                    Layout.fillWidth: true; Layout.fillHeight: true
                    contentWidth: availableWidth; clip: true
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    ColumnLayout {
                        width: navScroll.availableWidth; spacing: 12

                        // Distinct card group 1: Appearance (categories 0..5)
                        Rectangle {
                            objectName: "globalNavGroupAppearance"
                            Layout.fillWidth: true
                            implicitHeight: appearanceGroupCol.implicitHeight + 16
                            radius: 10
                            color: panel.editorColors.bg
                            border.width: 1
                            border.color: panel.appearanceCategory || panel.pageIconsCategory ? panel.editorColors.accent : panel.editorColors.border

                            ColumnLayout {
                                id: appearanceGroupCol
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 4; Layout.rightMargin: 4; Layout.bottomMargin: 2
                                    spacing: 6
                                    Text {
                                        Layout.fillWidth: true
                                        text: panel.tr("studio.global.groupAppearance", null, "Apparence").toUpperCase()
                                        color: panel.editorColors.accentText
                                        font.pixelSize: 11
                                        font.bold: true
                                        font.letterSpacing: 0.7
                                        textFormat: Text.PlainText
                                    }
                                    Rectangle {
                                        implicitWidth: 20; implicitHeight: 18; radius: 9
                                        color: panel.editorColors.surface
                                        border.width: 1; border.color: panel.editorColors.border
                                        Text {
                                            anchors.centerIn: parent
                                            text: "6"
                                            color: panel.editorColors.muted
                                            font.pixelSize: 10
                                            font.bold: true
                                            textFormat: Text.PlainText
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.bottomMargin: 2
                                    height: 1
                                    color: panel.editorColors.border
                                    opacity: 0.65
                                }

                                Repeater {
                                    model: panel.categories.slice(0, 6)
                                    StudioNavButton {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        text: modelData.label
                                        selected: panel.category === modelData.key
                                        onClicked: panel.category = modelData.key
                                    }
                                }
                            }
                        }

                        // Distinct card group 2: Behavior (categories 6..8)
                        Rectangle {
                            objectName: "globalNavGroupBehavior"
                            Layout.fillWidth: true
                            implicitHeight: behaviorGroupCol.implicitHeight + 16
                            radius: 10
                            color: panel.editorColors.bg
                            border.width: 1
                            border.color: !panel.appearanceCategory && !panel.pageIconsCategory ? panel.editorColors.accent : panel.editorColors.border

                            ColumnLayout {
                                id: behaviorGroupCol
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 4; Layout.rightMargin: 4; Layout.bottomMargin: 2
                                    spacing: 6
                                    Text {
                                        Layout.fillWidth: true
                                        text: panel.tr("studio.global.groupBehavior", null, "Comportement").toUpperCase()
                                        color: panel.editorColors.accentText
                                        font.pixelSize: 11
                                        font.bold: true
                                        font.letterSpacing: 0.7
                                        textFormat: Text.PlainText
                                    }
                                    Rectangle {
                                        implicitWidth: 20; implicitHeight: 18; radius: 9
                                        color: panel.editorColors.surface
                                        border.width: 1; border.color: panel.editorColors.border
                                        Text {
                                            anchors.centerIn: parent
                                            text: "3"
                                            color: panel.editorColors.muted
                                            font.pixelSize: 10
                                            font.bold: true
                                            textFormat: Text.PlainText
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.bottomMargin: 2
                                    height: 1
                                    color: panel.editorColors.border
                                    opacity: 0.65
                                }

                                Repeater {
                                    model: panel.categories.slice(6)
                                    StudioNavButton {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        text: modelData.label
                                        selected: panel.category === modelData.key
                                        onClicked: panel.category = modelData.key
                                    }
                                }
                            }
                        }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: panel.editorColors.border
                    opacity: 0.6
                }
                StudioButton {
                    objectName: "globalExportButton"
                    Layout.fillWidth: true
                    text: panel.exporting
                        ? panel.tr("studio.global.exporting", null, "Export…")
                        : panel.tr("studio.global.export", null, "Exporter la configuration")
                    enabled: panel.store.ready && !panel.exporting
                    onClicked: panel.exportRequested()
                }
                StudioButton { Layout.fillWidth:true; text:panel.tr("studio.global.resetAll", null, "Tout réinitialiser"); enabled:panel.store.ready; onClicked:resetGlobalsDialog.open() }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumWidth: 0; spacing: 10
            Text { text: panel.categoryLabel; color: panel.editorColors.text; font.pixelSize: 24; font.bold: true; Layout.fillWidth:true }
            Note { text: panel.tr("studio.global.autoSaveNote", null, "Réglages globaux · Application et sauvegarde automatiques.") }
            AppearanceSettings { store:panel.store; category:panel.category; visible:panel.appearanceCategory; editorThemeContext:panel.editorThemeContext; fileBrowser:panel.fileBrowser; i18n:panel.i18n; Layout.fillHeight:true }
            StudioIconThemeSettings {
                objectName: "globalIconThemeSettings"
                visible: panel.pageIconsCategory
                store: panel.store
                iconThemes: panel.iconThemes
                i18n: panel.i18n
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
                                caption:panel.tr("studio.global.swipeThreshold", null, "Seuil du swipe"); suffix:"%"; low:5; high:90; step:5; current:panel.store.globalSettings.swipeThreshold
                                detail:panel.tr("studio.global.swipeThresholdDetail", null, "Part de la page voisine à afficher avant de relâcher. 25 % = 640 px sur le XENEON EDGE en pleine largeur.")
                                onCommitted: n=>panel.store.setGlobal("swipeThreshold",n)
                            }
                            SettingCheck {key:"wrapPages"; caption:panel.tr("studio.global.wrapPages", null, "Navigation circulaire"); detail:panel.tr("studio.global.wrapPagesDetail", null, "Dernière page → première, première → dernière. Fonctionne aussi avec les commandes Suivant / Précédent.")}
                            SettingNumber {
                                caption:panel.tr("studio.global.animationPercent", null, "Durée des animations"); suffix:"%"; low:0; high:200; step:10; current:panel.store.globalSettings.animationPercent
                                detail:panel.tr("studio.global.animationPercentDetail", null, "100 % = durée normale ; 50 % = deux fois plus rapide ; 0 % = sans animation de fin (le doigt reste suivi).")
                                onCommitted:n=>panel.store.setGlobal("animationPercent",n)
                            }
                            SettingNumber {
                                caption:panel.tr("studio.global.gestureStripHeight", null, "Bande de swipe supérieure"); suffix:"px"; low:0; high:40; step:2; current:panel.store.globalSettings.gestureStripHeight
                                detail:panel.tr("studio.global.gestureStripHeightDetail", null, "Hauteur en pixels logiques de la zone tactile invisible. 0 désactive le swipe horizontal sur cette bande. Si le tiroir est actif, 18 px minimum restent réservés à son ouverture. Les swipes des widgets restent disponibles.")
                                onCommitted:n=>panel.store.setGlobal("gestureStripHeight",n)
                            }
                            SettingCheck {key:"showPageIndicator"; caption:panel.tr("studio.global.showPageIndicator", null, "Afficher les indicateurs de pages"); detail:panel.tr("studio.global.showPageIndicatorDetail", null, "Petits points en bas de l’écran, sans capturer les gestes.")}
                            SettingCheck {
                                key:"chromeAutoHide"
                                caption:panel.tr("studio.global.chromeAutoHide", null, "Masquer automatiquement les indicateurs")
                                detail:panel.tr("studio.global.chromeAutoHideDetail", null, "Estompe après inactivité les indicateurs de pages, les traits de tiroirs/slides et le bouton Vue monde. Ils réapparaissent dès une interaction.")
                            }
                            SettingNumber {
                                caption:panel.tr("studio.global.chromeAutoHideSeconds", null, "Délai avant masquage"); suffix:" s"; low:1; high:15; step:1; current:panel.store.globalSettings.chromeAutoHideSeconds
                                enabled:panel.store.globalSettings.chromeAutoHide
                                detail:panel.tr("studio.global.chromeAutoHideSecondsDetail", null, "Temps d’affichage après la dernière interaction avant de masquer automatiquement les indicateurs (2 s par défaut).")
                                onCommitted:n=>panel.store.setGlobal("chromeAutoHideSeconds",n)
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth:true; visible:panel.category === "overview"; spacing:12
                            SettingCheck {key:"showOverviewButton"; caption:panel.tr("studio.global.showOverviewButton", null, "Afficher le bouton Vue monde"); detail:panel.tr("studio.global.showOverviewButtonDetail", null, "Masque uniquement le bouton en haut à droite du dashboard.")}
                            SettingCheck {key:"overviewGesture"; caption:panel.tr("studio.global.overviewGesture", null, "Activer le geste à trois doigts"); detail:panel.tr("studio.global.overviewGestureDetail", null, "Vers le haut pour ouvrir l’Overview, vers le bas pour le fermer.")}
                            SettingNumber {
                                caption:panel.tr("studio.global.overviewThreshold", null, "Seuil du geste à trois doigts"); suffix:"px"; low:12; high:120; step:4; current:panel.store.globalSettings.overviewThreshold
                                enabled:panel.store.globalSettings.overviewGesture
                                detail:panel.tr("studio.global.overviewThresholdDetail", null, "Distance verticale minimale en pixels logiques. Une valeur basse rend le geste plus sensible.")
                                onCommitted:n=>panel.store.setGlobal("overviewThreshold",n)
                            }
                            Note { visible:!panel.store.globalSettings.showOverviewButton&&!panel.store.globalSettings.overviewGesture; text:panel.tr("studio.global.overviewNoTouchNote", null, "Les deux accès tactiles sont désactivés. Utilise le menu tray ou ./overview.sh.") }
                        }
                        ColumnLayout {
                            Layout.fillWidth:true; visible:panel.category === "studio"; spacing:12
                            Heading { text:panel.tr("studio.global.studioHeading", null, "Comportement et sécurité") }
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: panel.tr("i18n.languageLabel", null, "Langue"); color: panel.editorColors.text; font.pixelSize: 15; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                                StudioComboBox {
                                    objectName: "globalLanguageCombo"
                                    Layout.preferredWidth: 230
                                    popupZoom: panel.zoom / 100
                                    Accessible.name: panel.tr("i18n.languageLabel", null, "Langue")
                                    model: panel.languageChoices
                                    textRole: "label"
                                    valueRole: "value"
                                    currentIndex: Math.max(0, panel.languageChoices.findIndex(option => option.value === panel.languagePreference))
                                    onActivated: idx => {
                                        if (panel.i18n && idx >= 0 && idx < panel.languageChoices.length)
                                            panel.i18n.setLanguage(panel.languageChoices[idx].value)
                                    }
                                }
                            }
                            Note { text: panel.tr("i18n.languageDetail", null, "Utilise la langue du système par défaut. Le changement s’applique immédiatement à Studio, aux Decks et au menu tray sans redémarrage.") }
                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: panel.tr("studio.global.webDeckLabel", null, "Web Deck (PWA)")
                                    color: panel.editorColors.text
                                    font.pixelSize: 15
                                    Layout.fillWidth: true
                                    wrapMode: Text.WordWrap
                                }
                                StudioButton {
                                    objectName: "openWebDeckButton"
                                    text: panel.tr("studio.global.webDeckOpen", null, "Ouvrir /deck ↗")
                                    onClicked: Qt.openUrlExternally("http://127.0.0.1:47620/deck")
                                }
                            }
                            Note { text: panel.tr("studio.global.webDeckDetail", null, "Contrôle ton Deck, tes macros, ton mixeur audio et tes médias depuis un navigateur local (http://127.0.0.1:47620/deck). Définis EDGE_WEBDECK_LAN=1 pour autoriser l’accès depuis un téléphone sur le réseau local.") }
                            SettingCheck {
                                key:"confirmDeletion"
                                caption:panel.tr("studio.global.confirmDeletion", null, "Confirmer les suppressions")
                                detail:panel.tr("studio.global.confirmDeletionDetail", null, "Demander confirmation avant de supprimer une page, un widget ou un favori Twitch. Le réglage s’applique aussi à la touche Suppr.")
                            }
                            SettingNumber {
                                caption:panel.tr("studio.global.studioZoom", null, "Zoom Studio"); suffix:"%"; low:75; high:200; step:10; current:panel.zoom
                                detail:panel.tr("studio.global.studioZoomDetail", null, "Agrandit l’interface de gestion uniquement, sans modifier la taille des widgets sur l’écran tactile.")
                                onCommitted:n=>panel.zoomRequested(n)
                            }
                            RowLayout {
                                Layout.fillWidth:true
                                Text {text:panel.tr("studio.global.zoomShortcut", null, "Raccourci zoom"); color:panel.editorColors.text; font.pixelSize:15; Layout.fillWidth:true; wrapMode:Text.WordWrap}
                                StudioComboBox {
                                    objectName: "globalZoomShortcutCombo"
                                    Layout.preferredWidth:230
                                    popupZoom: panel.zoom / 100
                                    Accessible.name:panel.tr("studio.global.zoomShortcutAccessible", null, "Raccourci zoom à la molette")
                                    model:panel.zoomShortcuts
                                    textRole:"label"
                                    valueRole:"value"
                                    currentIndex:Math.max(0, panel.zoomShortcuts.findIndex(option => option.value === panel.zoomModifier))
                                    onActivated: panel.zoomModifierRequested(currentValue)
                                }
                            }
                            Note {text:panel.tr("studio.global.zoomShortcutNote", null, "Molette vers le haut/bas avec la touche choisie : zoom ±10 points. Sans la touche : défilement normal. Si Niri intercepte Super, choisir Ctrl.")}
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: panel.tr("studio.global.canvasGridSize", null, "Taille de la grille d’aperçu"); color: panel.editorColors.text; font.pixelSize: 15; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                                StudioComboBox {
                                    objectName: "globalCanvasGridSizeCombo"
                                    Layout.preferredWidth: 230
                                    popupZoom: panel.zoom / 100
                                    Accessible.name: panel.tr("studio.global.canvasGridSize", null, "Taille de la grille d’aperçu")
                                    model: panel.gridSizeChoices
                                    textRole: "label"
                                    valueRole: "value"
                                    currentIndex: Math.max(0, panel.gridSizeChoices.findIndex(option => option.value === panel.canvasGridSize))
                                    onActivated: idx => panel.canvasGridSizeRequested(panel.gridSizeChoices[idx].value)
                                }
                            }
                            Note { text: panel.tr("studio.global.canvasGridSizeDetail", null, "Définit le pas de la grille d’édition dans Pages et widgets : divisée par 2 (plus fin), actuelle (64 × 18) ou multipliée par 2 (plus large).") }
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: panel.tr("studio.global.headerTabStyle", null, "Boutons d’onglets"); color: panel.editorColors.text; font.pixelSize: 15; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                                StudioComboBox {
                                    objectName: "globalHeaderTabStyleCombo"
                                    Layout.preferredWidth: 230
                                    popupZoom: panel.zoom / 100
                                    Accessible.name: panel.tr("studio.global.headerTabStyle", null, "Boutons d’onglets")
                                    model: panel.headerTabStyleChoices
                                    textRole: "label"
                                    valueRole: "value"
                                    currentIndex: Math.max(0, panel.headerTabStyleChoices.findIndex(option => option.value === panel.headerTabStyle))
                                    onActivated: idx => panel.headerTabStyleRequested(panel.headerTabStyleChoices[idx].value)
                                }
                            }
                            Note { text: panel.tr("studio.global.headerTabStyleDetail", null, "Choisit l’affichage des onglets dans la barre supérieure de Studio (libellés, icônes ou les deux). En fenêtre réduite, les onglets basculent automatiquement en icônes pour éviter toute coupure.") }
                        }
                        StudioButton {
                            text:panel.tr("studio.global.resetCategory", null, "Rétablir cette catégorie"); enabled:panel.store.ready
                            onClicked: {
                                const keys = panel.category === "navigation" ? ["swipeThreshold","wrapPages","animationPercent","gestureStripHeight","showPageIndicator","chromeAutoHide","chromeAutoHideSeconds"] : panel.category === "overview" ? ["showOverviewButton","overviewGesture","overviewThreshold"] : []
                                for (let key of keys) panel.store.setGlobal(key,LayoutLogic.globalDefaults[key])
                                if (panel.category === "studio") { panel.store.setGlobal("confirmDeletion",true); panel.zoomRequested(125); panel.zoomModifierRequested("ctrl"); panel.canvasGridSizeRequested("half"); panel.headerTabStyleRequested("label") }
                            }
                        }
                    }
                    Connections { target:panel; function onCategoryChanged(){behaviorScroll.contentItem.contentY=0} }
                }
                StudioBehaviorPreview {
                    Layout.preferredWidth:350; Layout.minimumWidth:315; Layout.fillHeight:true
                    theme:panel.store.theme; settings:panel.store.globalSettings; category:panel.category; zoom:panel.zoom; i18n:panel.i18n
                }
            }
        }
    }
    Dialog {
        palette: panel.palette
        id: resetGlobalsDialog
        parent: Overlay.overlay
        modal: true
        scale: Math.max(0.75, Math.min(2.0, panel.zoom / 100))
        title: panel.tr("studio.global.resetDialogTitle", null, "Réinitialiser les réglages globaux ?")
        standardButtons: Dialog.Yes | Dialog.No
        header: Item {
            implicitHeight: resetGlobalsTitle.implicitHeight + 16
            StudioDialogDragHandle { anchors.fill: parent; dialog: resetGlobalsDialog }
            Text {
                id: resetGlobalsTitle
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 16 }
                text: resetGlobalsDialog.title
                color: panel.editorColors.text
                font.pixelSize: 15
                font.bold: true
                elide: Text.ElideRight
            }
        }
        Label { text: panel.tr("studio.global.resetDialogBody", null, "Les thèmes du dashboard et de Studio, le design des boutons, widgets, icônes et réglettes, le zoom, son raccourci et le choix du tiroir seront également réinitialisés.\nLes pages et les widgets ne seront pas modifiés."); wrapMode: Text.WordWrap }
        onAccepted: { panel.editorThemeContext.reset(); panel.store.resetGlobals(); panel.zoomRequested(125); panel.zoomModifierRequested("ctrl"); panel.canvasGridSizeRequested("half"); panel.headerTabStyleRequested("label") }
    }
}
