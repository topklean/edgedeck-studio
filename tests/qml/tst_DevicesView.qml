import QtQuick
import QtTest
import "../../plugins/devices" as Devices
import "../../studio/StudioPalette.js" as Palette

Item {
    id: scene
    width: 900; height: 600
    property bool active: true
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
    }
    TestCase {
        name: "DevicesView"
        when: windowShown
        function test_enriched_simulation() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            scene.active = true
            page.screens = [first, scene.second, scene.third]
            page.probeResult = {schema:1,status:"resolved",sources:{niri:"ok",edid:"ok",ddc:"ok"},target:{
                name:"DP-3",model:"XENEON EDGE",serial:"fixture",edid:null,
                niri:{manufacturer:"Fixture",physicalMm:[360,110],scale:1,transform:"Normal",currentMode:"native",vrrSupported:false,vrrEnabled:false,
                    logicalSize:[2560,720],position:[0,0],maxBpc:null,modes:[
                      {id:"native",width:2560,height:720,refreshMilliHz:60266,preferred:true},
                      {id:"other",width:1920,height:1080,refreshMilliHz:59939,preferred:false}]},
                ddc:{bus:8,connector:"card1-DP-3",manufacturer:"Fixture",vcpVersion:"2.2",capabilityStatus:"ok",valueStatus:"ok",features:[
                    {code:"10",label:"Luminosité",kind:"continuous",current:50,maximum:100,declared:true,choices:[]},
                    {code:"14",label:"Préréglage",kind:"choice",current:"05",declared:true,choices:["01","05"]}]}}}
            compare(page.edge.status,"resolved")
            verify(findChild(page,"nativeCharacteristics").text.includes("60.266 Hz"))
            tryCompare(page,"simulatedModeId","native")
            verify(page.setMode("other"))
            verify(page.setRotation(-90))
            compare(page.rotationGeometry.width,1080)
            verify(page.setScale(1.25))
            verify(page.setFeature("10",80))
            verify(page.setFeature("14","01"))
            compare(page.ddc.features[0].current,50)
            compare(page.simulatedVcp["10"],80)
            verify(!page.setFeature("10",101))
            verify(!page.setFeature("14","03"))
            page.probeBusy = true
            verify(!page.setFeature("10",0))
            verify(!page.requestScan())
            page.probeBusy = false
            page.probeResult = null
            compare(page.ddc,null)
            compare(page.simulatedVcp["10"],undefined)
            page.resetSimulation()
            page.setRotation(0)
        }
        function test_association_and_loss() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            compare(page.currentDeck.status, "resolved")
            compare(page.edge.status, "resolved")
            compare(page.edge.target.name, "DP-3")
            verify(findChild(page, "edgeCharacteristics").text.includes("2×"))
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
                verify(page.setRotation(degrees))
                compare(page.rotationDegrees, degrees)
                compare(page.rotationGeometry.width, Math.abs(degrees) === 90 ? 720 : 2560)
                compare(page.rotationGeometry.height, Math.abs(degrees) === 90 ? 2560 : 720)
            }
            verify(!page.setRotation(45))
            verify(page.setRotation(-90))
            first.model = "Autre écran"
            compare(page.rotationDegrees, 0)
            verify(!page.setRotation(90))
            first.model = "CORSAIR XENEON EDGE"
            verify(page.checks.ready)
            const button = findChild(page, "choose_HDMI-A-1")
            verify(!!button)
            verify(button.height >= 44)
            // Ensure the visual delegate performs the same guarded action.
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
