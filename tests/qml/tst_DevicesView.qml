import QtQuick
import QtTest
import "../../core" as Core
import "../../plugins/devices" as Devices
import "../../studio/StudioPalette.js" as Palette

Item {
    id: scene
    width: 900; height: 600
    property bool active: true
    property real studioZoom: 1
    property var intents: []
    property var deckMoves: []
    property string liveDeckOutput: "DP-3"
    property var colors: Palette.fallback
    property var activeI18n: null
    Core.I18n {
        id: testI18n
        preference: "fr"
    }
    QtObject {
        id: first
        property string name: "DP-3"
        property int width: 2560
        property int height: 720
        property string model: "CORSAIR XENEON EDGE"
        property string serialNumber: "fixture"
        property real scale: 2
        property real density: 10
    }
    readonly property var second: ({name:"DP-1", width:1920, height:1080})
    readonly property var third: ({name:"HDMI-A-1", width:1280, height:360})
    Devices.DevicesView {
        id: page
        anchors.fill: parent
        studioContext: ({tabId:"devices", colors:scene.colors, active:scene.active, windowVisible:scene.active, zoom:scene.studioZoom, i18n:scene.activeI18n})
        configuredOutput: "DP-3"
        configuredStudio: "DP-1"
        screens: [first, scene.second, scene.third]
        realAvailable: true
        applyReal: (kind, value, code) => { scene.intents = scene.intents.concat([[kind,value,code]]); return true }
    }
    TestCase {
        name: "DevicesView"
        when: windowShown
        function test_enriched_real_intentions() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            scene.active = true
            page.screens = [first, scene.second, scene.third]
            page.probeResult = {schema:1,status:"resolved",sources:{niri:"ok",edid:"ok",ddc:"ok"},target:{
                name:"DP-3",model:"XENEON EDGE",serial:"fixture",edid:null,
                display:{backend:"Niri",manufacturer:"Fixture",physicalMm:[360,110],scale:1,transform:"Normal",currentMode:"native",vrrSupported:false,vrrEnabled:false,
                    logicalSize:[2560,720],position:[0,0],maxBpc:null,modes:[
                      {id:"native",width:2560,height:720,refreshMilliHz:60266,preferred:true},
                      {id:"other",width:1920,height:1080,refreshMilliHz:59939,preferred:false}]},
                ddc:{serial:"fixture",bus:8,connector:"card1-DP-3",manufacturer:"Fixture",vcpVersion:"2.2",capabilityStatus:"ok",valueStatus:"ok",features:[
                    {code:"10",label:"Luminosité",kind:"continuous",current:50,maximum:100,declared:true,choices:[]},
                    {code:"14",label:"Préréglage",kind:"choice",current:"05",declared:true,choices:["01","05"]}]}}}
            compare(page.edge.status,"resolved")
            tryVerify(() => !!findChild(page, "value_Mode actuel et préféré"))
            verify(findChild(page, "value_Mode actuel et préféré").text.includes("60.266 Hz"))
            compare(findChild(page, "value_Taille physique").text, "360 × 110 mm")
            verify(!findChild(page, "value_Mode préféré"))
            compare(page.selectedMode.id,"native")
            scene.intents = []
            verify(page.setMode("other"))
            verify(page.setRotation(-90))
            compare(page.rotationGeometry.width,2560) // no fabricated live result
            verify(page.setScale(1.25))
            verify(page.setFeature("10",80))
            verify(page.setFeature("14","01"))
            compare(page.ddc.features[0].current,50)
            compare(scene.intents.length,5)
            compare(scene.intents[3][0],"vcp")
            compare(scene.intents[3][1],80)
            verify(!page.setFeature("10",101))
            verify(!page.setFeature("14","03"))
            page.probeBusy = true
            verify(!page.setFeature("10",0))
            verify(!page.requestScan())
            page.probeBusy = false
            page.probeResult = null
            compare(page.ddc,null)
            verify(!page.setRotation(0))
        }
        function test_portable_display() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            scene.active = true
            page.screens = [first, scene.second, scene.third]
            page.probeResult = {schema:1,status:"resolved",displayBackend:"KScreen",
                sources:{display:"ok",edid:"partial",ddc:"unavailable"},target:{
                    name:"DP-3",model:"XENEON EDGE",serial:"fixture",niri:null,edid:null,ddc:null,
                    display:{backend:"KScreen",physicalMm:[360,110],scale:1.25,transform:"normal",currentMode:"mode",
                        vrrSupported:null,vrrEnabled:null,position:[0,0],maxBpc:null,modes:[
                            {id:"mode",width:2560,height:720,refreshMilliHz:60266,preferred:true}]}}}
            tryVerify(() => !!findChild(page, "value_Échelle réelle (KScreen)"))
            compare(findChild(page, "value_Échelle réelle (KScreen)").text, "1.25×")
            verify(findChild(page, "probeStatus").text.includes("KScreen"))
            verify(page.setScale(1.5))
            compare(page.display.scale,1.25)
            page.probeResult = null
            page.probeState = "scheduled"
            verify(findChild(page, "probeStatus").text.includes("automatique"))
            page.probeState = "idle"
        }
        function test_association_and_loss() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            compare(page.candidate.status, "resolved")
            compare(page.edge.status, "resolved")
            compare(page.edge.target.name, "DP-3")
            tryVerify(() => !!findChild(page, "value_Échelle (Qt)"))
            compare(findChild(page, "value_Échelle (Qt)").text, "2×")
            verify(findChild(page, "probeStatus").text.includes("non lancé"))
            page.displaySubTab = "specs"
            const grid = findChild(page, "informationGrid")
            tryCompare(grid, "columns", 2)
            scene.width = 600
            tryCompare(grid, "columns", 1)
            scene.width = 900
            tryCompare(grid, "columns", 2)
            page.displaySubTab = "deck"
            const viewport = findChild(page, "devicesViewport")
            viewport.contentY = 0
            const scan = findChild(page, "scanDevices")
            verify(!!scan)
            verify(scan.height >= 44)
            verify(findChild(page, "scanSummary").text.includes("3 écran(s)"))
            const scanBefore = page.scanRevision
            mouseClick(scan)
            compare(page.scanRevision, scanBefore + 1)
            compare(page.requestedOutput, "DP-3")
            compare(page.edge.target.name, "DP-3")
            page.screens = []
            compare(findChild(page, "edgeStatus").text, "Aucun écran détecté par Qt.")
            page.screens = [first, scene.second, scene.third]
            first.model = "Autre écran"
            compare(page.edge.status, "missing")
            first.model = "CORSAIR XENEON EDGE"
            compare(page.edge.status, "resolved")
            for (const degrees of [90, -90, 180, -180, 0]) {
                const rotate = findChild(page, "rotate_" + degrees)
                verify(!!rotate)
                verify(rotate.height >= 44)
                verify(!page.setRotation(degrees)) // no verified backend yet
            }
            verify(!page.setRotation(45))
            first.model = "Autre écran"
            compare(page.rotationDegrees, null)
            verify(!page.setRotation(90))
            first.model = "CORSAIR XENEON EDGE"
            verify(page.checks.ready)
            // The Repeater has just replaced delegates after screen changes.
            // Wait for the real layout, without reducing the 44 px requirement.
            for (const name of ["DP-3", "DP-1", "HDMI-A-1"]) {
                tryVerify(() => {
                    const action = findChild(page, "choose_" + name)
                    return !!action && action.width > 0 && action.height >= 44
                }, 5000, "Association: hauteur tactile minimale de 44 px pour " + name)
            }
            const button = findChild(page, "choose_HDMI-A-1")
            verify(!!button)
            verify(button.height >= 44)
            // Ensure the visual delegate performs the same guarded action.
            viewport.contentY = Math.min(button.mapToItem(viewport.contentItem, 0, 0).y,
                                         viewport.contentHeight - viewport.height)
            tryVerify(() => {
                const y = button.mapToItem(viewport, 0, 0).y
                return y >= 0 && y + button.height <= viewport.height
            })
            mouseClick(button)
            compare(page.requestedOutput, "HDMI-A-1")
            compare(page.configuredOutput, "DP-3")
            page.screens = [first, scene.second]
            compare(page.candidate.status, "missing")
            compare(page.requestedOutput, "HDMI-A-1")
            verify(!page.checks.ready)
            verify(!page.choose("HDMI-A-1"))
            page.screens = [first, scene.second, scene.third, scene.third]
            compare(page.candidate.status, "ambiguous")
            verify(!page.choose("HDMI-A-1"))
            page.screens = [first, scene.second, scene.third]
            compare(page.candidate.status, "resolved")
            scene.active = false
            const inactiveRevision = page.scanRevision
            verify(!page.requestScan())
            compare(page.scanRevision, inactiveRevision)
            verify(!page.setRotation(90))
            verify(!page.choose("DP-3"))
            compare(page.requestedOutput, "HDMI-A-1")
            scene.active = true
            verify(page.choose("DP-3"))
            compare(page.requestedOutput, "DP-3")
            first.width = 0
            compare(page.candidate.target.capabilities.width, null)
            verify(!page.checks.ready)
            first.width = 2560
            verify(page.checks.ready)
            scene.colors = Palette.resolve({bg:"#f0f0f0",panel:"#eeeeee",surface:"#dddddd",border:"#aaaaaa",accent:"#005555",text:"#111111",muted:"#444444",secondary:"#555555"})
            compare(page.colors.text, scene.colors.text)
            compare(findChild(page, "choose_HDMI-A-1").editorColors.text, scene.colors.text)
        }
        function test_columns_quick_actions_and_combos() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            scene.active = true
            scene.width = 960
            scene.studioZoom = 1.25
            scene.colors = Palette.fallback
            page.screens = [first, scene.second, scene.third]
            page.probeResult = {schema:1,status:"resolved",displayBackend:"Niri",sources:{display:"ok",edid:"ok",ddc:"ok"},target:{
                name:"DP-3",model:"XENEON EDGE",serial:"fixture",edid:null,
                display:{backend:"Niri",manufacturer:"Fixture",physicalMm:[360,110],scale:1,transform:"Normal",currentMode:"other",vrrSupported:true,vrrEnabled:false,
                    logicalSize:[2560,720],position:[0,0],maxBpc:null,modes:[
                      {id:"native",width:2560,height:720,refreshMilliHz:60266,preferred:true},
                      {id:"other",width:1920,height:1080,refreshMilliHz:59939,preferred:false}]},
                ddc:{serial:"fixture",bus:8,connector:"card1-DP-3",manufacturer:"Fixture",vcpVersion:"2.2",capabilityStatus:"ok",valueStatus:"ok",features:[
                    {code:"10",label:"Luminosité",kind:"continuous",current:50,maximum:100,declared:true,choices:[]},
                    {code:"14",label:"Préréglage couleur",kind:"choice",current:"05",declared:true,choices:["01","05"]}]}}}

            verify(!!findChild(page, "devicesLeftRail"))
            verify(!!findChild(page, "devicesQuickActionsBar"))
            for (const name of ["scanDevices", "quickPreferredMode", "quickRotateNext", "quickResetDrafts", "quickToggleFold"]) {
                const btn = findChild(page, name)
                verify(!!btn, "Quick action missing: " + name)
                verify(btn.height >= 44, "Quick action touch height: " + name)
            }

            // Quick actions: preferred mode & rotate +90
            scene.intents = []
            const prefBtn = findChild(page, "quickPreferredMode")
            verify(prefBtn.enabled)
            mouseClick(prefBtn)
            compare(scene.intents.length, 1)
            compare(scene.intents[0][0], "mode")
            compare(scene.intents[0][1], "native")

            const rotBtn = findChild(page, "quickRotateNext")
            verify(rotBtn.enabled)
            mouseClick(rotBtn)
            compare(scene.intents.length, 2)
            compare(scene.intents[1][0], "rotation")
            compare(scene.intents[1][1], 90)

            // StudioComboBox zoom + theme coherence
            const modeCombo = findChild(page, "displayModeCombo")
            verify(!!modeCombo)
            compare(modeCombo.popupZoom, 1.25)
            compare(modeCombo.editorColors.text, scene.colors.text)
            tryVerify(() => !!findChild(page, "vcpChoiceCombo_14"))
            const vcpCombo = findChild(page, "vcpChoiceCombo_14")
            compare(vcpCombo.popupZoom, 1.25)
            compare(vcpCombo.editorColors.text, scene.colors.text)

            // Draft reset quick action
            const resetDraftsBtn = findChild(page, "quickResetDrafts")
            verify(!resetDraftsBtn.enabled)
            page.draftScale = 1.5
            verify(page.hasPendingDrafts)
            verify(resetDraftsBtn.enabled)
            mouseClick(resetDraftsBtn)
            compare(page.draftScale, 1)
            verify(!page.hasPendingDrafts)

            // Collapse/expand all sections quick action
            const toggleFoldBtn = findChild(page, "quickToggleFold")
            verify(page.allSectionsOpen)
            mouseClick(toggleFoldBtn)
            verify(!page.allSectionsOpen)
            mouseClick(toggleFoldBtn)
            verify(page.allSectionsOpen)

            // Contextual right panel switches cleanly when clicking a non-touch screen card in left column
            const hdmiCardBtn = findChild(page, "choose_HDMI-A-1")
            verify(!!hdmiCardBtn && hdmiCardBtn.height >= 44)
            mouseClick(hdmiCardBtn)
            compare(page.requestedOutput, "HDMI-A-1")
            verify(!page.selectedIsEdge)
            verify(!findChild(page, "sectionDisplay").visible)
            verify(!findChild(page, "sectionHardware").visible)
            verify(findChild(page, "selectedDisplayTitle").text.includes("HDMI-A-1"))

            // Global-style left-rail group cards (neutral border, no accent highlight on outer group)
            const grpScreens = findChild(page, "devicesNavGroupScreens")
            verify(!!grpScreens)
            compare(grpScreens.border.color, Qt.color(scene.colors.border))
            verify(!!findChild(page, "devicesNavGroupStreamDeck"))
            verify(!!findChild(page, "devicesNavGroupCameras"))

            // Compact fullscreen switch (does not stretch across full right panel)
            const fsSwitch = findChild(page, "deckFullscreenSwitch")
            verify(!!fsSwitch && fsSwitch.width < 320)

            // Switch back to Edge display in left column and test Option A pill sub-tabs
            mouseClick(findChild(page, "choose_DP-3"))
            compare(page.requestedOutput, "DP-3")
            verify(page.selectedIsEdge)
            verify(!!findChild(page, "displaySubTabsBar"))
            const tabDisplay = findChild(page, "displaySubTab_display")
            verify(!!tabDisplay)
            tabDisplay.clicked()
            compare(page.displaySubTab, "display")
            verify(findChild(page, "sectionDisplay").visible)
            verify(!findChild(page, "sectionHardware").visible)
            const tabHardware = findChild(page, "displaySubTab_hardware")
            verify(!!tabHardware)
            tabHardware.clicked()
            compare(page.displaySubTab, "hardware")
            verify(findChild(page, "sectionHardware").visible)
            verify(!findChild(page, "sectionDisplay").visible)
            page.displaySubTab = "deck"

            // Light theme (Arctic Light) propagation to StudioComboBox
            scene.colors = Palette.resolve({bg:"#f4f7fb",panel:"#ffffff",surface:"#e8eef5",border:"#c4d0df",accent:"#1976d2",text:"#16202a",muted:"#4a5a6a",secondary:"#5a6b7c"})
            compare(modeCombo.editorColors.text, scene.colors.text)
            compare(vcpCombo.editorColors.text, scene.colors.text)
            scene.studioZoom = 1
            scene.colors = Palette.fallback
            page.probeResult = null
        }
        function test_parallel_multi_deck_inside_profile() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            scene.active = true
            scene.width = 960
            scene.studioZoom = 1.25
            scene.colors = Palette.fallback
            const toggleCalls = []
            const fullscreenCalls = []
            const gridCalls = []
            const zoomCalls = []
            page.screens = [first, scene.second, scene.third]
            page.activeProfileName = "Principal"
            page.activeDisplays = ({"DP-3": {enabled:true, primary:true, fullscreen:true, zoomPercent:100, canvasCols:64, canvasRows:18, pageCount:2, widgetCount:5}})
            page.setDisplayDeckEnabledReal = (name, on, cols, rows) => {
                toggleCalls.push([name, on, cols, rows])
                const next = Object.assign({}, page.activeDisplays)
                const prev = next[name] || ({})
                const isPrimary = name === "DP-3"
                next[name] = {enabled: !!on, primary: isPrimary, fullscreen: typeof prev.fullscreen === "boolean" ? prev.fullscreen : isPrimary, zoomPercent: Number.isFinite(prev.zoomPercent) ? prev.zoomPercent : (isPrimary ? 100 : 150), canvasCols: cols, canvasRows: rows, pageCount: 0, widgetCount: 0}
                page.activeDisplays = next
                return true
            }
            page.setDisplayFullscreenReal = (name, fs, cols, rows) => {
                fullscreenCalls.push([name, fs, cols, rows])
                const next = Object.assign({}, page.activeDisplays)
                next[name] = Object.assign({}, next[name] || ({enabled:true, primary:name === "DP-3", zoomPercent:name === "DP-3" ? 100 : 150, canvasCols: cols, canvasRows: rows, pageCount: 0, widgetCount: 0}), {fullscreen: !!fs})
                page.activeDisplays = next
                return true
            }
            page.setDisplayGridReal = (name, cols, rows) => {
                gridCalls.push([name, cols, rows])
                const next = Object.assign({}, page.activeDisplays)
                next[name] = Object.assign({}, next[name] || ({enabled:true, primary:false, fullscreen:false, zoomPercent:150, pageCount:0, widgetCount:0}), {canvasCols: cols, canvasRows: rows})
                page.activeDisplays = next
                return true
            }
            page.setDisplayZoomReal = (name, z, cols, rows) => {
                zoomCalls.push([name, z, cols, rows])
                const next = Object.assign({}, page.activeDisplays)
                next[name] = Object.assign({}, next[name] || ({enabled:true, primary:false, fullscreen:false, pageCount:0, widgetCount:0}), {zoomPercent: z, canvasCols: cols, canvasRows: rows})
                page.activeDisplays = next
                return true
            }

            // No per-screen profile picker exists
            verify(!findChild(page, "displayProfileCombo"))

            // Initially only DP-3 is in Deck mode (fullscreen by default, 64x18); newly detected non-Edge DP-1 (1920x1080) defaults to windowed (fullscreen=false), 150% zoom -> 64x36 grid, 0 pages & 0 widgets
            compare(page.activeDeckCount, 1)
            verify(page.choose("DP-1"))
            verify(page.selectedIsNonTouch)
            compare(page.selectedDisplayZoom, 150)
            compare(page.selectedDisplayCfg.pageCount, 0)
            compare(page.selectedDisplayCfg.widgetCount, 0)
            compare(page.selectedRecommendedGrid.cols, 64)
            compare(page.selectedRecommendedGrid.rows, 36)
            verify(!page.selectedDisplayDeckEnabled)
            verify(!page.selectedDisplayFullscreen)
            verify(findChild(page, "deckZoomControl").visible)
            verify(findChild(page, "selectedDisplayContentSummary").text.includes("Aucune page"))

            // Turn ON independent Mode Deck switch in the bottom-right corner of the DP-1 device card (no duplicate switch in right column)
            verify(!findChild(page, "deckModeSwitch"))
            const cardDeckSwitchDp1 = findChild(page, "cardDeckSwitch_DP-1")
            const cardDeckSwitchDp3 = findChild(page, "cardDeckSwitch_DP-3")
            const fsSwitch = findChild(page, "deckFullscreenSwitch")
            verify(!!cardDeckSwitchDp1 && cardDeckSwitchDp1.enabled && !cardDeckSwitchDp1.checked)
            verify(!!cardDeckSwitchDp3 && cardDeckSwitchDp3.enabled && cardDeckSwitchDp3.checked)
            verify(!!fsSwitch && !fsSwitch.checked)
            // Enlarged left rail & device card containers
            verify(findChild(page, "devicesLeftRail").width >= 310)
            verify(findChild(page, "choose_DP-1").height >= 100)
            verify(page.toggleDisplayDeckMode("DP-1", true))
            compare(toggleCalls.length, 1)
            compare(toggleCalls[0][0], "DP-1")
            compare(toggleCalls[0][1], true)
            compare(toggleCalls[0][2], 64)
            compare(toggleCalls[0][3], 36)
            compare(page.activeDeckCount, 2)
            verify(page.selectedDisplayDeckEnabled)
            verify(cardDeckSwitchDp1.checked)
            verify(!page.selectedDisplayFullscreen)

            // Inline device rename via pencil button on the card
            const labelCalls = []
            page.setDisplayLabelReal = (name, lbl, cols, rows) => {
                labelCalls.push([name, lbl, cols, rows])
                const next = Object.assign({}, page.activeDisplays)
                next[name] = Object.assign({}, next[name] || ({enabled:true, primary:name === "DP-3", fullscreen:name === "DP-3", zoomPercent:name === "DP-3" ? 100 : 150, canvasCols: cols, canvasRows: rows, pageCount: 0, widgetCount: 0}), {label: lbl})
                page.activeDisplays = next
                return true
            }
            const renameBtn = findChild(page, "renameDisplayBtn_DP-1")
            verify(!!renameBtn && renameBtn.visible && renameBtn.enabled)
            mouseClick(renameBtn)
            compare(page.renamingOutput, "DP-1")
            const renameInput = findChild(page, "renameDisplayInput_DP-1")
            verify(!!renameInput && renameInput.visible)
            verify(page.renameDisplay("DP-1", "Écran Principal"))
            compare(labelCalls.length, 1)
            compare(labelCalls[0][0], "DP-1")
            compare(labelCalls[0][1], "Écran Principal")
            compare(page.renamingOutput, "")
            compare(findChild(page, "screenCardName_DP-1").text, "Écran Principal")
            verify(findChild(page, "selectedDisplayTitle").text.includes("Écran Principal"))
            // Clearing the name restores the native output name
            verify(page.renameDisplay("DP-1", "   "))
            compare(labelCalls.length, 2)
            compare(labelCalls[1][1], "")
            compare(findChild(page, "screenCardName_DP-1").text, "DP-1")
            page.setDisplayLabelReal = null

            // Quick 25%-step zoom presets (6 buttons: 75..200%) + fine 5% slider with Apply button
            for (const step of [75, 100, 125, 150, 175, 200]) {
                const btn = findChild(page, "deckZoomBtn_" + step)
                verify(!!btn && btn.height >= 44, "deckZoomBtn_" + step)
            }
            const zoomSlider = findChild(page, "deckZoomSlider")
            const applyZoomBtn = findChild(page, "applyDisplayZoom")
            verify(!!zoomSlider && zoomSlider.from === 75 && zoomSlider.to === 200 && zoomSlider.stepSize === 5)
            verify(!!applyZoomBtn && !applyZoomBtn.enabled)
            // Fine 5% slider draft -> enables Apply button and updates preview grid, then Apply commits
            page.draftDisplayZoom = 135
            verify(page.hasDisplayZoomDraft)
            verify(applyZoomBtn.enabled)
            verify(page.applyDisplayZoom(page.draftDisplayZoom))
            compare(zoomCalls.length, 1)
            compare(zoomCalls[0][1], 135)
            compare(page.selectedDisplayZoom, 135)
            verify(!applyZoomBtn.enabled)
            // Preset 100% -> 96x54 on 1920x1080, 75% -> 128x72, back to 150% -> 64x36
            verify(page.applyDisplayZoom(75))
            compare(page.selectedDisplayZoom, 75)
            compare(page.selectedRecommendedGrid.cols, 128)
            compare(page.selectedRecommendedGrid.rows, 72)
            verify(page.applyDisplayZoom(100))
            compare(zoomCalls[zoomCalls.length - 1][0], "DP-1")
            compare(zoomCalls[zoomCalls.length - 1][1], 100)
            compare(zoomCalls[zoomCalls.length - 1][2], 96)
            compare(zoomCalls[zoomCalls.length - 1][3], 54)
            compare(page.selectedDisplayZoom, 100)
            compare(page.selectedRecommendedGrid.cols, 96)
            compare(page.selectedRecommendedGrid.rows, 54)
            verify(page.applyDisplayZoom(150))
            compare(page.selectedDisplayZoom, 150)
            compare(page.selectedRecommendedGrid.cols, 64)
            compare(page.selectedRecommendedGrid.rows, 36)

            // XENEON EDGE (DP-3) ALSO exposes the harmonized 6-preset + slider zoom block (100% = 64x18, 200% = 32x9, 75% = 85x24)
            verify(page.choose("DP-3"))
            verify(page.selectedIsEdge)
            verify(findChild(page, "deckZoomControl").visible)
            compare(page.selectedDisplayZoom, 100)
            compare(page.selectedRecommendedGrid.cols, 64)
            compare(page.selectedRecommendedGrid.rows, 18)
            verify(page.applyDisplayZoom(200))
            compare(page.selectedDisplayZoom, 200)
            compare(page.selectedRecommendedGrid.cols, 32)
            compare(page.selectedRecommendedGrid.rows, 9)
            verify(page.applyDisplayZoom(75))
            compare(page.selectedDisplayZoom, 75)
            compare(page.selectedRecommendedGrid.cols, 85)
            compare(page.selectedRecommendedGrid.rows, 24)
            verify(page.applyDisplayZoom(100))
            compare(page.selectedDisplayZoom, 100)
            verify(page.choose("DP-1"))

            // Toggle Mode plein écran ON -> fullscreen, then back OFF -> windowed
            verify(page.toggleDisplayFullscreen("DP-1", true))
            compare(fullscreenCalls.length, 1)
            compare(fullscreenCalls[0][0], "DP-1")
            compare(fullscreenCalls[0][1], true)
            verify(page.selectedDisplayFullscreen)
            verify(fsSwitch.checked)
            verify(page.deckApplyFeedback.includes("plein écran"))
            verify(page.toggleDisplayFullscreen("DP-1", false))
            compare(fullscreenCalls.length, 2)
            compare(fullscreenCalls[1][1], false)
            verify(!page.selectedDisplayFullscreen)
            verify(!fsSwitch.checked)
            verify(page.deckApplyFeedback.includes("fenêtre"))

            // Empty display (0 widgets) with grid mismatch -> silently auto-fits to 64x36 (150% zoom) without showing manual button
            const emptyMismatch = Object.assign({}, page.activeDisplays)
            emptyMismatch["DP-1"] = Object.assign({}, emptyMismatch["DP-1"], {canvasCols: 64, canvasRows: 18, widgetCount: 0})
            page.activeDisplays = emptyMismatch
            tryVerify(() => gridCalls.length === 1 && !page.selectedGridDiffers)
            compare(gridCalls[0][0], "DP-1")
            compare(gridCalls[0][1], 64)
            compare(gridCalls[0][2], 36)
            verify(!findChild(page, "fitGridToScreenButton").visible)

            // Display WITH existing widgets (> 0) and grid mismatch -> NEVER auto-fits; shows manual confirmation button
            page.lastAutoFitKey = ""
            const occupiedMismatch = Object.assign({}, page.activeDisplays)
            occupiedMismatch["DP-1"] = Object.assign({}, occupiedMismatch["DP-1"], {canvasCols: 64, canvasRows: 18, widgetCount: 2})
            page.activeDisplays = occupiedMismatch
            verify(page.selectedGridDiffers)
            verify(page.selectedNeedsManualGridFit)
            compare(gridCalls.length, 1)
            tryVerify(() => {
                const fitBtn = findChild(page, "fitGridToScreenButton")
                return !!fitBtn && fitBtn.visible && fitBtn.height >= 44 && fitBtn.enabled
            })
            verify(page.fitDisplayGridToSelected())
            compare(gridCalls.length, 2)
            compare(gridCalls[1][0], "DP-1")
            compare(gridCalls[1][1], 64)
            compare(gridCalls[1][2], 36)
            verify(!page.selectedGridDiffers)
            verify(!findChild(page, "fitGridToScreenButton").visible)

            // Redundant "editDisplayLayoutButton" is removed (switching is done in Pages & Widgets)
            verify(!findChild(page, "editDisplayLayoutButton"))

            // Turn OFF DP-1 Mode Deck independently -> DP-3 remains active
            verify(page.toggleDisplayDeckMode("DP-1", false))
            compare(page.activeDeckCount, 1)
            verify(!page.selectedDisplayDeckEnabled)

            // Cleanup
            page.setDisplayDeckEnabledReal = null
            page.setDisplayFullscreenReal = null
            page.setDisplayGridReal = null
            page.setDisplayZoomReal = null
            page.activeDisplays = ({})
            page.activeProfileName = ""
            page.requestedOutput = page.configuredOutput
            page.deckApplyFeedback = ""
            scene.studioZoom = 1
        }
        function collectTexts(item, out) {
            if (!item) return
            if (item.hasOwnProperty("text") && typeof item.text === "string" && item.text.trim().length > 0)
                out.push(item.text)
            if (item.children) {
                for (let i = 0; i < item.children.length; ++i) collectTexts(item.children[i], out)
            }
        }
        function test_live_i18n_en_fr() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            scene.active = true
            scene.activeI18n = testI18n
            testI18n.setLanguage("en")
            page.screens = [first, scene.second, scene.third]
            page.activeProfileName = "Stream"
            page.activeDisplays = ({"DP-3": {enabled:true, primary:true, fullscreen:true, zoomPercent:100, canvasCols:64, canvasRows:18, pageCount:2, widgetCount:5}})
            page.setDisplayFullscreenReal = (name, fs, cols, rows) => true
            page.probeResult = {schema:1,status:"resolved",displayBackend:"Niri",sources:{display:"ok",edid:"ok",ddc:"ok"},target:{
                name:"DP-3",model:"XENEON EDGE",serial:"fixture",
                edid:{manufacturerId:"CRX",productCode:12345,binarySerial:42,year:2024,week:12,version:"1.4",digital:true,validExtensions:1,extensionCount:1,gamma:2.2,physicalMm:[360,110]},
                display:{backend:"Niri",manufacturer:"Corsair",physicalMm:[360,110],scale:1,transform:"Normal",currentMode:"native",vrrSupported:true,vrrEnabled:false,
                    logicalSize:[2560,720],position:[0,0],maxBpc:8,modes:[
                      {id:"native",width:2560,height:720,refreshMilliHz:60266,preferred:true},
                      {id:"other",width:1920,height:1080,refreshMilliHz:59939,preferred:false}]},
                ddc:{serial:"fixture",bus:8,connector:"card1-DP-3",manufacturer:"Corsair",vcpVersion:"2.2",capabilityStatus:"ok",valueStatus:"ok",features:[
                    {code:"10",label:"Luminosité",kind:"continuous",current:50,maximum:100,declared:true,choices:[]},
                    {code:"14",label:"Préréglage couleur",kind:"choice",current:"05",declared:true,choices:["01","05"]},
                    {code:"12",label:"Contraste",declared:false,choices:[]}]}}}

            // Trigger feedback in EN, then verify live switch to FR and back to EN
            verify(page.toggleDisplayFullscreen("DP-3", false))
            verify(page.deckApplyFeedback.includes("resizable window mode"))

            // Left column footer & screen cards in EN
            compare(findChild(page, "edgeStatus").text, "Edge recognized: DP-3")
            compare(findChild(page, "probeStatus").text, "Niri: Available · EDID: Available · DDC/CI: Available")

            // Right column Edge mode choices, DDC/CI & specs in EN
            verify(page.modeOptions[0].label.includes("current · preferred"))
            tryVerify(() => !!findChild(page, "value_Current & preferred mode"))
            compare(findChild(page, "value_Physical size").text, "360 × 110 mm")
            compare(findChild(page, "value_VRR").text, "Supported · disabled")
            compare(findChild(page, "value_Maximum depth").text, "8 bits/channel")

            const enEdgeTexts = []
            collectTexts(page, enEdgeTexts)
            const enEdgeJoined = enEdgeTexts.join("\n")
            verify(enEdgeJoined.includes("Brightness (0x10)"))
            verify(enEdgeJoined.includes("Color preset (0x14)"))
            verify(enEdgeJoined.includes("Unconfirmed: Contrast"))
            verify(enEdgeJoined.includes("Capabilities: Available"))
            for (const leakedFr of ["Edge reconnu", "Disponible", "Luminosité", "Contraste", "Préréglage", "actuel", "préféré", "Fabricant déclaré", "Taille physique", "Non supporté", "bits/canal"]) {
                verify(!enEdgeJoined.includes(leakedFr), "French text leaked in EN Edge view: " + leakedFr)
            }

            // Switch to non-touch display DP-1 in EN -> verify left & right specs
            verify(page.choose("DP-1"))
            tryVerify(() => !!findChild(page, "value_Connector"))
            compare(findChild(page, "value_Connector").text, "DP-1")
            compare(findChild(page, "value_Interaction type").text, "Standard display (non-touch · mouse)")
            verify(findChild(page, "value_Adapted Deck grid").text.includes("logical px"))
            const enNonTouchTexts = []
            collectTexts(page, enNonTouchTexts)
            const enNonTouchJoined = enNonTouchTexts.join("\n")
            for (const leakedFr of ["Connecteur", "Modèle (Qt)", "Non renseigné", "Type d’interaction", "Grille Deck adaptée", "px logiques", "Non tactile"]) {
                verify(!enNonTouchJoined.includes(leakedFr), "French text leaked in EN non-touch view: " + leakedFr)
            }

            // Live hot-switch EN -> FR updates feedback, left column and right column immediately
            testI18n.setLanguage("fr")
            compare(findChild(page, "edgeStatus").text, "Edge reconnu : DP-3")
            compare(findChild(page, "probeStatus").text, "Niri : Disponible · EDID : Disponible · DDC/CI : Disponible")
            verify(page.deckApplyFeedback.includes("mode fenêtre redimensionnable"))
            tryVerify(() => !!findChild(page, "value_Connecteur"))
            compare(findChild(page, "value_Connecteur").text, "DP-1")
            verify(page.choose("DP-3"))
            tryVerify(() => !!findChild(page, "value_Mode actuel et préféré"))
            verify(page.modeOptions[0].label.includes("actuel · préféré"))

            // Restore defaults for other tests
            page.probeResult = null
            page.setDisplayFullscreenReal = null
            page.activeDisplays = ({})
            page.activeProfileName = ""
            page.deckApplyFeedback = ""
            scene.activeI18n = null
            testI18n.setLanguage("fr")
        }

        function test_camera_power_and_video_test() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            scene.active = true
            scene.width = 960
            scene.colors = Palette.fallback

            const powerCalls = []
            const diagCalls = []
            const acquireCalls = []
            const releaseCalls = []

            page.camSetPowerReal = (cid, powerOn) => { powerCalls.push([cid, powerOn]); return true }
            page.camQuickDiagnosticReal = cid => { diagCalls.push(cid); return true }
            page.camAcquirePreviewReal = (cid, owner, mode) => { acquireCalls.push([cid, owner, mode]); return true }
            page.camReleasePreviewReal = cid => { releaseCalls.push(cid); return true }

            const onlineCam = {
                id: "insta360_link2_1",
                label: "Insta360 Link 2",
                model: "link2",
                modelName: "Insta360 Link 2",
                devicePath: "/dev/video2",
                vendorId: "2e1a",
                productId: "4c04",
                online: true,
                status: "free",
                obsSource: "",
                autoReleaseSec: 60,
                presets: [],
                controls: { pan: { min: -522000, max: 522000, step: 3600, value: 0 }, zoom: { min: 100, max: 400, step: 1, value: 100 } },
                xuUnits: [{ unitId: 6, guid: "faf1672d-b71b-4793-8c91-7b1c9b7f95f8", numControls: 8, bmControls: "ff" }],
                xuUnitId: 6,
                capabilities: { xuAvailable: true, pan: true, tilt: true, zoom: true },
                state: { pan: 0, tilt: 0, zoom: 100, tracking: false, privacy: false, busy: false }
            }

            page.camerasList = [onlineCam]
            page.selectedStreamDeckSerial = ""
            page.selectedCameraId = "insta360_link2_1"

            // Selecting a camera must deselect any previously selected display card
            const dp3Btn = findChild(page, "choose_DP-3")
            verify(!!dp3Btn && dp3Btn.parent && dp3Btn.parent.isSelected === false)

            tryVerify(() => !!findChild(page, "cameraPowerToggleBtn"))
            const powerBtn = findChild(page, "cameraPowerToggleBtn")
            verify(powerBtn.visible)
            verify(powerBtn.text.includes("veille"))
            powerBtn.clicked()
            compare(powerCalls.length, 1)
            compare(powerCalls[0][0], "insta360_link2_1")
            compare(powerCalls[0][1], false)

            // Quick hardware diagnostic
            const diagBtn = findChild(page, "cameraQuickDiagBtn")
            verify(!!diagBtn && diagBtn.visible)
            diagBtn.clicked()
            compare(diagCalls.length, 1)
            compare(diagCalls[0], "insta360_link2_1")
            tryVerify(() => !!findChild(page, "cameraQuickDiagSummary"))
            const diagTxt = findChild(page, "cameraQuickDiagSummary")
            verify(diagTxt.text.includes("V4L2 OK"))
            verify(diagTxt.text.includes("UVC XU OK"))

            // Video test acquire & release (using OBS mode to avoid opening a real camera in offscreen test)
            const testBtn = findChild(page, "cameraTestPreviewBtn")
            verify(!!testBtn && testBtn.visible)
            testBtn.clicked()
            compare(acquireCalls.length, 1)
            compare(acquireCalls[0][0], "insta360_link2_1")
            compare(acquireCalls[0][1], "studio_device_test")
            compare(acquireCalls[0][2], "auto")

            page.cameraPreviewCameraId = "insta360_link2_1"
            page.cameraPreviewOwnerId = "studio_device_test"
            page.cameraPreviewMode = "obs"
            verify(testBtn.text.includes("Arrêter"))
            testBtn.clicked()
            compare(releaseCalls.length, 1)
            compare(releaseCalls[0], "insta360_link2_1")

            // Option A Camera pill sub-tabs
            verify(!!findChild(page, "cameraSubTabsBar"))
            for (const key of ["control", "image", "presets", "profile"]) {
                const t = findChild(page, "cameraSubTab_" + key)
                verify(!!t, "Missing camera sub-tab: " + key)
                t.clicked()
            }
            findChild(page, "cameraSubTab_control").clicked()

            // Disabled camera banner & re-enable button
            const enableCalls = []
            page.camSetEnabledReal = (cid, en) => { enableCalls.push([cid, en]); return true }
            const disabledCam = Object.assign({}, onlineCam, { enabled: false, status: "disabled" })
            page.camerasList = [disabledCam]
            tryVerify(() => {
                const b = findChild(page, "cameraDisabledBanner")
                return !!b && b.visible
            })
            const reenableBtn = findChild(page, "cameraReenableBtn")
            verify(!!reenableBtn && reenableBtn.visible)
            reenableBtn.clicked()
            compare(enableCalls.length, 1)
            compare(enableCalls[0][0], "insta360_link2_1")
            compare(enableCalls[0][1], true)
            page.camSetEnabledReal = null

            // Cleanup
            page.cameraPreviewCameraId = ""
            page.cameraPreviewOwnerId = ""
            page.cameraPreviewMode = "none"
            page.selectedCameraId = ""
            page.camerasList = []
            page.camSetPowerReal = null
            page.camQuickDiagnosticReal = null
            page.camAcquirePreviewReal = null
            page.camReleasePreviewReal = null
        }
    }
}
