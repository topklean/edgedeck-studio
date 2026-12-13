import QtQuick
import QtTest
import "../../design" as Design
import "../../design/Tokens.js" as Tokens
import "../../core/Audio.js" as AudioLogic

Item {
    id: fixture
    width: 240; height: 240
    Design.EdgeStereoMeter {
        id: meter
        x: 30; y: 30; height: 160
        mode: 2; levels: [.85, .25]; active: true
    }
    Design.EdgeSliderTrack {
        id: rail
        x: 70; y: 30; width: Tokens.audioFaderTrackWidth({sliderTrackWidth: 7}, "soft-b"); height: 160
        color: "#4c566a"; fillColor: "#88c0d0"; fraction: .65
        vertical: true; audioFace: true; softFill: true
    }
    Design.EdgeSliderHandle {
        id: knob
        x: 64; y: 80; width: 26; height: 24
        handleStyle: "soft-b"; color: "#4c566a"; accentColor: "#88c0d0"
    }
    TestCase {
        name: "StereoMeterRuntime"
        when: windowShown
        function init() { meter.mode = 2; meter.active = true; meter.levels = [.85,.25] }
        function test_independent_channels() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            const left = findChild(meter, "peakChannel0")
            const right = findChild(meter, "peakChannel1")
            verify(left !== null); verify(right !== null)
            compare(left.level, .85); compare(right.level, .25)
            compare(left.segmentCount, 14); compare(left.width, 6); compare(right.width, 6)
            compare(meter.width, 13)
            meter.levels = AudioLogic.peakValues([4,3], [.8,0], 2, 2,3,4)
            compare(left.level, 0); compare(right.level, .8)
            meter.active = false
            compare(left.receiving, false); compare(right.receiving, false)
            compare(left.lit, 0); compare(right.lit, 0)
        }
        function test_mono_and_unavailable() {
            meter.mode = 1; meter.levels = [.6]
            tryVerify(function() { return findChild(meter, "peakChannel0") !== null })
            compare(findChild(meter,"peakChannel0").level,.6)
            tryVerify(function() { return findChild(meter,"peakChannel1") === null })
            meter.levels = []
            compare(meter.unavailable, true)
            meter.mode = 0
            compare(meter.unavailable, true)
        }
        function test_soft_style() {
            compare(rail.width, 14)
            compare(knob.softFace, true)
            compare(knob.border.width, 0)
            compare(knob.width, 26)
            compare(knob.height, 24)
        }
    }
}
