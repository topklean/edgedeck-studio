import QtQuick
import QtTest
import "../../plugins/devices" as Devices
import "../../studio/StudioPalette.js" as Palette

Item {
    id: scene
    width: 900; height: 600
    property bool active: true
    property var intents: []
    property var colors: Palette.fallback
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
        studioContext: ({tabId:"devices", colors:scene.colors, active:scene.active, windowVisible:scene.active})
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
            compare(page.currentDeck.status, "resolved")
            compare(page.edge.status, "resolved")
            compare(page.edge.target.name, "DP-3")
            tryVerify(() => !!findChild(page, "value_Échelle (Qt)"))
            compare(findChild(page, "value_Échelle (Qt)").text, "2×")
            verify(findChild(page, "probeStatus").text.includes("non lancé"))
            const grid = findChild(page, "informationGrid")
            tryCompare(grid, "columns", 2)
            scene.width = 600
            tryCompare(grid, "columns", 1)
            scene.width = 900
            tryCompare(grid, "columns", 2)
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
                    return !!action && action.height >= 44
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
            compare(page.currentDeck.outputName, "DP-3")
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
            page.resetChoice()
            compare(page.requestedOutput, "HDMI-A-1")
            scene.active = true
            page.resetChoice()
            compare(page.requestedOutput, "DP-3")
            first.width = 0
            compare(page.currentDeck.target.capabilities.width, null)
            verify(!page.checks.ready)
            first.width = 2560
            verify(page.checks.ready)
            scene.colors = Palette.resolve({bg:"#f0f0f0",panel:"#eeeeee",surface:"#dddddd",border:"#aaaaaa",accent:"#005555",text:"#111111",muted:"#444444",secondary:"#555555"})
            compare(page.colors.text, scene.colors.text)
            compare(findChild(page, "choose_HDMI-A-1").editorColors.text, scene.colors.text)
        }
    }
}
