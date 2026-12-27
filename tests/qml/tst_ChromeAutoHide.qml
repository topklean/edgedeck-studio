import QtQuick
import QtTest

// Runtime Qt 6 verification of DeckCanvas chrome auto-hide timer & passive observer contract
// (mirrors core/DeckCanvas.qml chromeAutoHideEnabled / chromeAutoHideMs / wakeChrome / hover filter / z:190 PointHandler).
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
        property string committedPage: ""
        property int knownCount: 0
        property real _lastHoverX: -1
        property real _lastHoverY: -1
        property int childClicks: 0
        // Short override for fast deterministic QtTest execution while still testing the binding math.
        property int testTimeoutOverrideMs: 0
        readonly property bool chromeAutoHideEnabled: mockStore.globalSettings.chromeAutoHide === true
        readonly property int chromeAutoHideMs: testTimeoutOverrideMs > 0
            ? testTimeoutOverrideMs
            : Math.max(1000, Math.min(15000, (mockStore.globalSettings.chromeAutoHideSeconds || 2) * 1000))
        readonly property bool showOverviewButtonEnabled: mockStore.globalSettings.showOverviewButton === true
        readonly property bool showPageIndicatorEnabled: mockStore.globalSettings.showPageIndicator === true
        property bool chromeAwake: true
        readonly property bool chromeIndicatorsVisible: !chromeAutoHideEnabled || chromeAwake || dragging || inOverview || drawerShown

        function wakeChrome() {
            chromeAwake = true
            chromeHideTimer.interval = chromeAutoHideMs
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
        onShowOverviewButtonEnabledChanged: if (showOverviewButtonEnabled) wakeChrome()
        onShowPageIndicatorEnabledChanged: if (showPageIndicatorEnabled) wakeChrome()
        onDraggingChanged: wakeChrome()
        onInOverviewChanged: wakeChrome()
        onDrawerShownChanged: wakeChrome()
        onCommittedIndexChanged: wakeChrome()
        onCommittedPageChanged: wakeChrome()
        onKnownCountChanged: wakeChrome()
        Component.onCompleted: wakeChrome()

        HoverHandler {
            acceptedDevices: PointerDevice.AllDevices
            onHoveredChanged: if (!hovered) { harness._lastHoverX = -1; harness._lastHoverY = -1 }
            onPointChanged: {
                if (!hovered) return
                const px = point.scenePosition.x
                const py = point.scenePosition.y
                if (harness._lastHoverX < 0 || Math.abs(px - harness._lastHoverX) >= 2 || Math.abs(py - harness._lastHoverY) >= 2) {
                    harness._lastHoverX = px
                    harness._lastHoverY = py
                    harness.wakeChrome()
                }
            }
        }

        Rectangle {
            id: dynamicWidget
            x: 80; y: 80; width: 180; height: 100; color: "#223344"
            property string tickText: "0"
            Text { anchors.centerIn: parent; text: dynamicWidget.tickText; color: "white" }
            MouseArea {
                id: widgetClickArea
                anchors.fill: parent
                onClicked: harness.childClicks++
            }
        }

        Rectangle {
            objectName: "indicator"
            width: 44; height: 4
            opacity: harness.chromeIndicatorsVisible ? 0.88 : 0.0
            Behavior on opacity { NumberAnimation { duration: 40 } }
        }

        Item {
            anchors.fill: parent
            z: 190
            visible: !harness.inOverview
            PointHandler {
                acceptedButtons: Qt.AllButtons
                grabPermissions: PointerHandler.ApprovesTakeOverByAnything
                onActiveChanged: if (active) harness.wakeChrome()
                onPointChanged: if (active) harness.wakeChrome()
            }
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

            // Adding page 1 on an empty screen keeps committedIndex == 0, but knownCount / committedPage change MUST wake & auto-hide
            harness.knownCount = 1
            harness.committedPage = "page-1"
            compare(harness.chromeIndicatorsVisible, true)
            tryCompare(harness, "chromeIndicatorsVisible", false, 500)

            // Changing page wakes indicators immediately, then hides again
            harness.committedIndex = 1
            harness.committedPage = "page-2"
            harness.knownCount = 2
            compare(harness.chromeIndicatorsVisible, true)
            tryCompare(harness, "chromeIndicatorsVisible", false, 500)

            // Enabling showPageIndicator while hidden wakes immediately and auto-hides
            mockStore.globalSettings = Object.assign({}, mockStore.globalSettings, {showPageIndicator: false})
            tryCompare(harness, "chromeIndicatorsVisible", false, 500)
            mockStore.globalSettings = Object.assign({}, mockStore.globalSettings, {showPageIndicator: true})
            compare(harness.chromeIndicatorsVisible, true)
            tryCompare(harness, "chromeIndicatorsVisible", false, 500)

            // Stationary mouse over a widget that repaints/resizes must NOT keep indicators awake forever
            mouseMove(harness, 140, 120)
            compare(harness.chromeIndicatorsVisible, true)
            for (let i = 1; i <= 4; ++i) {
                wait(35)
                dynamicWidget.tickText = String(i)
                dynamicWidget.width = 180 + (i % 2) * 4
            }
            tryCompare(harness, "chromeIndicatorsVisible", false, 500)

            // Clicking a child widget wakes chrome via z:190 PointHandler WITHOUT stealing the widget click
            harness.childClicks = 0
            mouseClick(widgetClickArea, 40, 40)
            compare(harness.childClicks, 1)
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
