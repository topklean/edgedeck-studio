import QtQuick
import QtTest

// Runtime Qt 6 verification of DeckCanvas chrome auto-hide timer contract
// (mirrors core/DeckCanvas.qml chromeAutoHideEnabled / chromeAutoHideMs / wakeChrome).
Item {
    id: root
    width: 640
    height: 360

    QtObject {
        id: mockStore
        property var globalSettings: ({
            chromeAutoHide: true,
            chromeAutoHideSeconds: 2,
            showPageIndicator: true,
            showOverviewButton: true
        })
    }

    Item {
        id: harness
        anchors.fill: parent
        property bool dragging: false
        property bool inOverview: false
        property bool drawerShown: false
        property int committedIndex: 0
        // Short override for fast deterministic QtTest execution while still testing the binding math.
        property int testTimeoutOverrideMs: 0
        readonly property bool chromeAutoHideEnabled: mockStore.globalSettings.chromeAutoHide === true
        readonly property int chromeAutoHideMs: testTimeoutOverrideMs > 0
            ? testTimeoutOverrideMs
            : Math.max(1000, Math.min(15000, (mockStore.globalSettings.chromeAutoHideSeconds || 2) * 1000))
        property bool chromeAwake: true
        readonly property bool chromeIndicatorsVisible: !chromeAutoHideEnabled || chromeAwake || dragging || inOverview || drawerShown

        function wakeChrome() {
            chromeAwake = true
            if (chromeAutoHideEnabled) chromeHideTimer.restart()
            else chromeHideTimer.stop()
        }

        Timer {
            id: chromeHideTimer
            interval: harness.chromeAutoHideMs
            repeat: false
            onTriggered: {
                if (harness.chromeAutoHideEnabled && !harness.dragging && !harness.inOverview && !harness.drawerShown)
                    harness.chromeAwake = false
            }
        }

        onChromeAutoHideEnabledChanged: wakeChrome()
        onChromeAutoHideMsChanged: if (chromeAutoHideEnabled) wakeChrome()
        onDraggingChanged: wakeChrome()
        onInOverviewChanged: wakeChrome()
        onDrawerShownChanged: wakeChrome()
        onCommittedIndexChanged: wakeChrome()
        Component.onCompleted: wakeChrome()

        Rectangle {
            objectName: "indicator"
            width: 44; height: 4
            opacity: harness.chromeIndicatorsVisible ? 0.88 : 0.0
            Behavior on opacity { NumberAnimation { duration: 40 } }
        }
    }

    TestCase {
        name: "ChromeAutoHide"
        when: windowShown

        function test_default_2s_math_and_auto_hide_lifecycle() {
            failOnWarning(/Binding loop detected|ReferenceError|TypeError/)
            // Default 2s calculation (clamped to [1000, 15000] ms)
            harness.testTimeoutOverrideMs = 0
            compare(harness.chromeAutoHideEnabled, true)
            compare(harness.chromeAutoHideMs, 2000)

            mockStore.globalSettings = Object.assign({}, mockStore.globalSettings, {chromeAutoHideSeconds: 5})
            compare(harness.chromeAutoHideMs, 5000)

            // Fast timer for deterministic auto-hide verification
            harness.testTimeoutOverrideMs = 80
            harness.wakeChrome()
            compare(harness.chromeIndicatorsVisible, true)
            const indicator = findChild(harness, "indicator")
            verify(!!indicator)

            // Auto-hides after inactivity
            tryCompare(harness, "chromeIndicatorsVisible", false, 500)
            tryCompare(indicator, "opacity", 0.0, 500)

            // Changing page wakes indicators immediately, then hides again
            harness.committedIndex = 1
            compare(harness.chromeIndicatorsVisible, true)
            tryCompare(harness, "chromeIndicatorsVisible", false, 500)

            // Opening drawer keeps indicators visible until closed
            harness.drawerShown = true
            compare(harness.chromeIndicatorsVisible, true)
            wait(120)
            compare(harness.chromeIndicatorsVisible, true)
            harness.drawerShown = false
            tryCompare(harness, "chromeIndicatorsVisible", false, 500)

            // Disabling switch keeps indicators permanently visible
            mockStore.globalSettings = Object.assign({}, mockStore.globalSettings, {chromeAutoHide: false})
            compare(harness.chromeAutoHideEnabled, false)
            compare(harness.chromeIndicatorsVisible, true)
            wait(120)
            compare(harness.chromeIndicatorsVisible, true)
            tryCompare(indicator, "opacity", 0.88, 500)

            // Re-enabling switch resumes auto-hide
            mockStore.globalSettings = Object.assign({}, mockStore.globalSettings, {chromeAutoHide: true, chromeAutoHideSeconds: 2})
            compare(harness.chromeIndicatorsVisible, true)
            tryCompare(harness, "chromeIndicatorsVisible", false, 500)
        }
    }
}
