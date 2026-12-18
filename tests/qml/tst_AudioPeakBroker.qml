import QtQuick
import QtTest
import "../../modules/audio" as Audio

Item {
    id: fixture
    Audio.AudioPeakBroker { id: peakBroker }
    Audio.AudioPeakBroker { id: replacement }
    QtObject { id: n1 }
    QtObject { id: n2 }
    QtObject { id: m1 }
    QtObject { id: m2 }
    Component { id: tapComponent; Audio.AudioPeakTap { broker: peakBroker } }

    TestCase {
        name: "AudioPeakBrokerRuntime"
        function test_rebind_and_release() {
            const a=createTemporaryObject(tapComponent,fixture,{node:n1,monitor:m1,wanted:true})
            verify(a)
            compare(a.grantedNode,n1)
            a.broker=null
            compare(a.grantedNode,null)
            compare(peakBroker.monitorFor(n1),null)
            a.broker=replacement
            compare(a.grantedNode,n1)
            compare(replacement.monitorFor(n1),m1)
            a.destroy()
            tryVerify(()=>replacement.taps.length===0)
        }
        function test_exclusive_grants_and_lifetime() {
            const a=createTemporaryObject(tapComponent,fixture,{node:n1,monitor:m1,wanted:true})
            const b=createTemporaryObject(tapComponent,fixture,{node:n1,monitor:m2,wanted:true})
            verify(a && b)
            compare(a.grantedNode,n1)
            compare(b.grantedNode,null)
            compare(peakBroker.monitorFor(n1),m1)
            a.wanted=false
            compare(a.grantedNode,null)
            compare(b.grantedNode,n1)
            compare(peakBroker.monitorFor(n1),m2)
            a.node=n2
            a.wanted=true
            compare(peakBroker.monitorFor(n2),m1)
            b.node=n2
            compare(b.grantedNode,null)
            compare(peakBroker.monitorFor(n1),null)
            a.destroy()
            tryCompare(b,"grantedNode",n2)
            compare(peakBroker.monitorFor(n2),m2)
            b.wanted=false
            compare(peakBroker.monitorFor(n2),null)
            b.destroy()
            tryVerify(()=>peakBroker.taps.length===0)
        }
    }
}
