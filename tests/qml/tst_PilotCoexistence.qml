import QtQuick
import QtTest
import "../../plugins/devices" as Devices
import "../../modules/audio" as Audio
import "../../modules/audio/waveform/Waveform.js" as Waveform
import "../../studio/StudioPalette.js" as Palette

// Real Qt components with doubles; no PipeWire capture and no native output changes.
Item {
    id: scene
    width: 900; height: 600
    property bool devicesActive: true
    readonly property var a: ({name:"DP-3",width:2560,height:720})
    readonly property var b: ({name:"DP-1",width:1920,height:1080})
    readonly property var c: ({name:"HDMI-A-1",width:1280,height:360})
    QtObject { id: audioNode }
    QtObject { id: monitorA }
    QtObject { id: monitorB }
    Audio.AudioPeakBroker { id: sharedBroker }
    Component { id: tapComponent; Audio.AudioPeakTap { broker: sharedBroker; node: audioNode } }
    Devices.DevicesView {
        id: devicesPage
        anchors.fill: parent
        studioContext: ({tabId:"devices",colors:Palette.fallback,active:scene.devicesActive,windowVisible:scene.devicesActive})
        configuredOutput: "DP-3"
        configuredStudio: "DP-1"
        screens: [scene.a,scene.b,scene.c]
    }
    TestCase {
        name: "PilotCoexistence"
        when: windowShown
        function test_independent_lifecycle() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            const first=createTemporaryObject(tapComponent,scene,{monitor:monitorA,wanted:true})
            const second=createTemporaryObject(tapComponent,scene,{monitor:monitorB,wanted:true})
            verify(first && second)
            tryCompare(first,"grantedNode",audioNode)
            compare(second.grantedNode,null)
            const rev=sharedBroker.revision
            verify(devicesPage.choose("HDMI-A-1"))
            devicesPage.screens=[scene.a,scene.b]
            compare(devicesPage.candidate.status,"missing")
            scene.devicesActive=false
            verify(!devicesPage.choose("DP-3"))
            compare(devicesPage.requestedOutput,"HDMI-A-1")
            compare(sharedBroker.revision,rev)
            compare(sharedBroker.monitorFor(audioNode),monitorA)
            first.wanted=false
            compare(sharedBroker.monitorFor(audioNode),monitorB)
            const opts=JSON.parse(Waveform.preferences("{}"))
            const frame=Waveform.advance(null,{left:.5,right:.8},20,opts)
            verify(frame.values.some(v=>v>0))
            compare(devicesPage.requestedOutput,"HDMI-A-1")
            devicesPage.screens=[scene.a,scene.b,scene.c]
            scene.devicesActive=true
            compare(devicesPage.candidate.status,"resolved")
            verify(devicesPage.choose("DP-3"))
            compare(devicesPage.requestedOutput,"DP-3")
            compare(sharedBroker.monitorFor(audioNode),monitorB)
            second.wanted=false
            compare(sharedBroker.monitorFor(audioNode),null)
        }
    }
}
