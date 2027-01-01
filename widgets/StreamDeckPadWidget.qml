import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "../core/Swipe.js" as SwipeLogic
import "../design" as Design
import "../design/Tokens.js" as Tokens
import "../modules/streamdeck/StreamDeck.js" as SD
import "StreamDeckPad.js" as StreamDeckPad

// Virtual Stream Deck widget on any Deck page (M05 live sync on the single StreamDeckRuntime).
// Strictly read-only when preview === true (Studio canvas never triggers actions).
Rectangle {
    id: pad
    required property var theme
    property var service: null
    property var store: null
    property string widgetId: ""
    property string title: ""
    property bool preview: false
    property var navigation: null
    property var i18n: null

    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    readonly property var sdRuntime: service && service.streamDeckRuntime ? service.streamDeckRuntime : null
    readonly property var prefs: {
        if (store) { store.ready; store.revision }
        return JSON.parse(StreamDeckPad.effective(store, widgetId))
    }
    readonly property bool isFrameless: prefs.frameless === true
    readonly property bool showHeaderBar: prefs.showHeader !== false
    readonly property bool showDialsBar: prefs.showDials !== false
    readonly property int configuredKeyPadding: Number.isFinite(Number(prefs.keyPadding)) ? Math.max(0, Math.min(32, Math.round(Number(prefs.keyPadding)))) : 10

    readonly property var allDevices: {
        if (!sdRuntime) return []
        sdRuntime.configRevision
        const cfg = sdRuntime.config
        if (!cfg || !cfg.devices) return []
        const list = []
        const serials = Object.keys(cfg.devices)
        for (let i = 0; i < serials.length; ++i) {
            const ser = serials[i]
            const d = cfg.devices[ser]
            if (d && d.enabled !== false) list.push(Object.assign({ serial: ser }, d))
        }
        return list
    }

    readonly property string targetSerial: {
        const wanted = String(prefs.deviceSerial || "").trim()
        if (wanted) {
            for (let i = 0; i < allDevices.length; ++i) {
                if (allDevices[i].serial === wanted) return wanted
            }
        }
        // Auto: prefer first virtual Stream Deck, then first enabled Stream Deck
        for (let i = 0; i < allDevices.length; ++i) {
            if (allDevices[i].virtual === true) return allDevices[i].serial
        }
        return allDevices.length > 0 ? allDevices[0].serial : ""
    }

    readonly property var devCfg: {
        if (!sdRuntime || !targetSerial) return null
        sdRuntime.configRevision
        const cfg = sdRuntime.config
        return cfg && cfg.devices && cfg.devices[targetSerial] ? cfg.devices[targetSerial] : null
    }
    readonly property var modelMeta: devCfg ? SD.deviceModelInfo(devCfg) : null
    readonly property int gridCols: modelMeta ? Math.max(1, modelMeta.cols) : 5
    readonly property int gridRows: modelMeta ? Math.max(1, modelMeta.rows) : 3
    readonly property int keyCount: modelMeta ? Math.max(0, modelMeta.keys) : 0
    readonly property int dialCount: modelMeta && modelMeta.dials > 0 ? modelMeta.dials : 0
    readonly property var activePageObj: {
        if (!devCfg || !Array.isArray(devCfg.pages) || devCfg.pages.length === 0) return null
        const targetId = String(devCfg.activePageId || "")
        if (targetId) {
            for (let i = 0; i < devCfg.pages.length; ++i) {
                if (devCfg.pages[i] && devCfg.pages[i].id === targetId) return devCfg.pages[i]
            }
        }
        return devCfg.pages[0]
    }
    readonly property var pageList: devCfg && Array.isArray(devCfg.pages) ? devCfg.pages : []
    readonly property var pluginActions: sdRuntime && Array.isArray(sdRuntime.pluginActions) ? sdRuntime.pluginActions : []
    readonly property var liveState: {
        if (sdRuntime) { sdRuntime.liveRevision; sdRuntime.configRevision }
        return sdRuntime && typeof sdRuntime.liveStateSnapshot === "function"
            ? sdRuntime.liveStateSnapshot(targetSerial) : ({})
    }

    function iconUrlFor(relPath) {
        if (!relPath || relPath === "none") return ""
        if (relPath.indexOf("://") >= 0) return relPath
        if (relPath.indexOf("/") === 0) return "file://" + relPath
        return Qt.resolvedUrl("../" + relPath)
    }

    function shouldTintSvg(relPath) {
        return typeof relPath === "string"
            && relPath.toLowerCase().endsWith(".svg")
            && relPath.indexOf("/") !== 0
            && relPath.indexOf("icons/brands/") < 0
    }

    color: isFrameless ? "transparent" : Tokens.widgetFill(theme, theme.panel, false)
    border.color: isFrameless ? "transparent" : theme.border
    border.width: isFrameless ? 0 : Tokens.widgetBorder(theme, 1, false)
    radius: isFrameless ? 0 : Tokens.familyRadius(theme, "widgetShape", Tokens.widgetRadius, width, height)
    clip: true

    readonly property var drawerCtrl: navigation && navigation.drawerController ? navigation.drawerController : null

    // Background swipe/drawer gesture handler on margins and gaps between keys
    MouseArea {
        id: padBgGesture
        anchors.fill: parent
        enabled: !pad.preview && !!pad.navigation
        acceptedButtons: Qt.LeftButton
        preventStealing: false
        scrollGestureEnabled: false
        property point origin
        property int axis: 0
        property bool ownsSwipe: false
        property bool ownsDrawer: false
        function mapped(mouse) { return mapToItem(pad.navigation || padBgGesture, mouse.x, mouse.y) }
        function update(mouse) {
            const p = mapped(mouse)
            const dx = p.x - origin.x
            const dy = p.y - origin.y
            const old = axis
            axis = SwipeLogic.lockedAxis(axis, dx, dy)
            if (old === 0 && axis === 1 && pad.navigation) {
                ownsSwipe = pad.navigation.beginSwipe(origin)
            } else if (old === 0 && axis === -1 && dy > 0 && pad.drawerCtrl && pad.drawerCtrl.available && !pad.drawerCtrl.opened) {
                pad.drawerCtrl.beginDrag(false)
                ownsDrawer = true
            }
            if (ownsSwipe && pad.navigation) pad.navigation.moveSwipe(p)
            else if (ownsDrawer && pad.drawerCtrl) pad.drawerCtrl.moveDrag(dy)
        }
        onPressed: mouse => { origin = mapped(mouse); axis = 0; ownsSwipe = false; ownsDrawer = false }
        onPositionChanged: mouse => { if (pressed) update(mouse) }
        onReleased: mouse => {
            update(mouse)
            const p = mapped(mouse)
            const swipe = ownsSwipe
            const drawerDrag = ownsDrawer
            ownsSwipe = false; ownsDrawer = false; axis = 0
            if (swipe && pad.navigation) pad.navigation.endSwipe()
            else if (drawerDrag && pad.drawerCtrl) pad.drawerCtrl.finishDrag(p.y - origin.y)
        }
        onCanceled: {
            const swipe = ownsSwipe
            const drawerDrag = ownsDrawer
            ownsSwipe = false; ownsDrawer = false; axis = 0
            if (swipe && pad.navigation) pad.navigation.cancelSwipe()
            else if (drawerDrag && pad.drawerCtrl) pad.drawerCtrl.cancelDrag()
        }
        Component.onDestruction: {
            if (ownsSwipe && pad.navigation) pad.navigation.cancelSwipe()
            else if (ownsDrawer && pad.drawerCtrl) pad.drawerCtrl.cancelDrag()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: pad.isFrameless ? 4 : 8
        spacing: Math.max(4, Math.round(Math.min(pad.width, pad.height) * 0.015))

        // Optional compact header with device name + page pills
        RowLayout {
            visible: pad.showHeaderBar && !!pad.devCfg
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: pad.title || (pad.devCfg ? (pad.devCfg.label || pad.devCfg.name || pad.modelMeta.name) : "")
                color: pad.theme.text
                font.pixelSize: Math.max(11, Math.min(15, Math.round(pad.height * 0.045)))
                font.bold: true
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }

            Rectangle {
                visible: !!pad.modelMeta
                implicitWidth: modelBadgeTxt.implicitWidth + 10
                implicitHeight: 18
                radius: 9
                color: pad.theme.surface
                border.width: 1
                border.color: pad.theme.border
                Text {
                    id: modelBadgeTxt
                    anchors.centerIn: parent
                    text: pad.modelMeta ? (pad.gridCols + "×" + pad.gridRows) : ""
                    color: pad.theme.muted
                    font.pixelSize: 10
                    font.bold: true
                    textFormat: Text.PlainText
                }
            }

            Item { Layout.fillWidth: true }

            Row {
                spacing: 4
                visible: pad.pageList.length > 1
                Repeater {
                    model: pad.pageList
                    delegate: Rectangle {
                        id: pagePill
                        required property var modelData
                        required property int index
                        readonly property bool isCurrent: !!(pad.activePageObj && pad.activePageObj.id === modelData.id)
                        implicitWidth: Math.max(32, pillTxt.implicitWidth + 20)
                        implicitHeight: 26
                        radius: 7
                        color: isCurrent ? pad.theme.accent : pad.theme.surface
                        border.width: 1
                        border.color: isCurrent ? pad.theme.accent : pad.theme.border
                        Text {
                            id: pillTxt
                            anchors.centerIn: parent
                            text: String(pagePill.modelData.name || ("P" + (pagePill.index + 1)))
                            color: pagePill.isCurrent ? "#090e18" : pad.theme.muted
                            font.pixelSize: 11
                            font.bold: pagePill.isCurrent
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            textFormat: Text.PlainText
                        }
                        MouseArea {
                            id: pillGesture
                            anchors.fill: parent
                            enabled: !pad.preview
                            acceptedButtons: Qt.LeftButton
                            preventStealing: false
                            scrollGestureEnabled: false
                            cursorShape: pad.preview ? Qt.ArrowCursor : Qt.PointingHandCursor
                            property point origin
                            property int axis: 0
                            property bool ownsSwipe: false
                            property bool ownsDrawer: false
                            function mapped(mouse) { return mapToItem(pad.navigation || pillGesture, mouse.x, mouse.y) }
                            function update(mouse) {
                                const p = mapped(mouse)
                                const dx = p.x - origin.x
                                const dy = p.y - origin.y
                                const old = axis
                                axis = SwipeLogic.lockedAxis(axis, dx, dy)
                                if (old === 0 && axis === 1 && pad.navigation) {
                                    ownsSwipe = pad.navigation.beginSwipe(origin)
                                } else if (old === 0 && axis === -1 && dy > 0 && pad.drawerCtrl && pad.drawerCtrl.available && !pad.drawerCtrl.opened) {
                                    pad.drawerCtrl.beginDrag(false)
                                    ownsDrawer = true
                                }
                                if (ownsSwipe && pad.navigation) pad.navigation.moveSwipe(p)
                                else if (ownsDrawer && pad.drawerCtrl) pad.drawerCtrl.moveDrag(dy)
                            }
                            onPressed: mouse => { origin = mapped(mouse); axis = 0; ownsSwipe = false; ownsDrawer = false }
                            onPositionChanged: mouse => { if (pressed) update(mouse) }
                            onReleased: mouse => {
                                update(mouse)
                                const p = mapped(mouse)
                                const swipe = ownsSwipe
                                const drawerDrag = ownsDrawer
                                const tap = axis === 0 && mouse.x >= 0 && mouse.x <= width && mouse.y >= 0 && mouse.y <= height
                                ownsSwipe = false; ownsDrawer = false; axis = 0
                                if (swipe && pad.navigation) pad.navigation.endSwipe()
                                else if (drawerDrag && pad.drawerCtrl) pad.drawerCtrl.finishDrag(p.y - origin.y)
                                else if (tap && !pad.preview && pad.sdRuntime && pad.targetSerial) {
                                    pad.sdRuntime.setDevicePage(pad.targetSerial, pagePill.modelData.id, false)
                                }
                            }
                            onCanceled: {
                                const swipe = ownsSwipe
                                const drawerDrag = ownsDrawer
                                ownsSwipe = false; ownsDrawer = false; axis = 0
                                if (swipe && pad.navigation) pad.navigation.cancelSwipe()
                                else if (drawerDrag && pad.drawerCtrl) pad.drawerCtrl.cancelDrag()
                            }
                            Component.onDestruction: {
                                if (ownsSwipe && pad.navigation) pad.navigation.cancelSwipe()
                                else if (ownsDrawer && pad.drawerCtrl) pad.drawerCtrl.cancelDrag()
                            }
                        }
                    }
                }
            }
        }

        // Empty state when no Stream Deck exists
        Item {
            visible: !pad.devCfg
            Layout.fillWidth: true
            Layout.fillHeight: true
            ColumnLayout {
                anchors.centerIn: parent
                width: Math.min(parent.width - 24, 340)
                spacing: 6
                Text {
                    Layout.fillWidth: true
                    text: pad.tr("widget.streamDeckPad.emptyTitle", null, "Aucun Stream Deck configuré")
                    color: pad.theme.text
                    font.pixelSize: 14
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    textFormat: Text.PlainText
                }
                Text {
                    Layout.fillWidth: true
                    text: pad.tr("widget.streamDeckPad.emptyHint", null, "Crée un Stream Deck virtuel dans Studio → Périphériques, puis sélectionne-le dans l’inspecteur.")
                    color: pad.theme.muted
                    font.pixelSize: 12
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    textFormat: Text.PlainText
                }
            }
        }

        // Strict 1:1 square key grid (centered cleanly inside available space)
        Item {
            id: keyGridContainer
            visible: !!pad.devCfg && pad.keyCount > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            readonly property int gridGap: Math.max(6, Math.round(Math.min(width, height) * 0.018))
            readonly property int tileSize: Math.max(
                28,
                Math.floor(Math.min(
                    (width - Math.max(0, pad.gridCols - 1) * gridGap) / Math.max(1, pad.gridCols),
                    (height - Math.max(0, pad.gridRows - 1) * gridGap) / Math.max(1, pad.gridRows)
                ))
            )

            Grid {
                id: keyGrid
                anchors.centerIn: parent
                columns: pad.gridCols
                rows: pad.gridRows
                columnSpacing: keyGridContainer.gridGap
                rowSpacing: keyGridContainer.gridGap

                Repeater {
                    model: pad.devCfg ? pad.keyCount : 0
                    delegate: Item {
                        id: keyCell
                        required property int index
                        width: keyGridContainer.tileSize
                        height: keyGridContainer.tileSize
                        readonly property int innerPad: Math.min(Math.floor(width * 0.35), pad.configuredKeyPadding)

                        readonly property var keyCfg: {
                            if (pad.sdRuntime) pad.sdRuntime.configRevision
                            const pg = pad.activePageObj
                            const keys = pg && pg.keys ? pg.keys : null
                            return (keys && keys[String(index)]) ? SD.normalizeKey(keys[String(index)]) : SD.defaultKey()
                        }
                        readonly property var vis: SD.resolveKeyVisual(
                            keyCfg,
                            pad.liveState,
                            pad.theme,
                            pad.i18n,
                            pad.pluginActions,
                            pad.targetSerial + ":" + index
                        )

                        Rectangle {
                            id: tileFace
                            anchors.fill: parent
                            radius: Math.max(8, Math.min(16, Math.round(width * 0.14)))
                            color: "transparent"
                            border.width: keyCell.vis.active ? 2 : 1
                            border.color: keyCell.vis.active ? keyCell.vis.accent : pad.theme.border
                            scale: (!pad.preview && keyMouse.pressed && keyMouse.axis === 0 && keyCell.keyCfg.actionType !== "none") ? 0.95 : 1.0
                            clip: true
                            Behavior on scale { NumberAnimation { duration: 70 } }

                            // Padded inner block: border stays fixed on tileFace with transparent gap showing page background
                            Rectangle {
                                id: tileInnerBg
                                anchors.fill: parent
                                anchors.margins: Math.max(1, keyCell.innerPad)
                                radius: Math.max(4, tileFace.radius - Math.max(1, Math.round(keyCell.innerPad * 0.45)))
                                color: keyCell.vis.bg
                                clip: true

                                Design.EdgeRoundedClip {
                                    visible: !!keyCell.vis.bgImagePath
                                    anchors.fill: parent
                                    radius: tileInnerBg.radius
                                    Image {
                                        anchors.fill: parent
                                        source: keyCell.vis.bgImagePath ? pad.iconUrlFor(keyCell.vis.bgImagePath) : ""
                                        sourceSize: Qt.size(256, 256)
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        smooth: true
                                    }
                                }

                                // Badge top-right
                                Rectangle {
                                    visible: !!keyCell.vis.badge
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.margins: 4
                                    radius: 4
                                    implicitWidth: badgeLbl.implicitWidth + 8
                                    implicitHeight: 15
                                    color: keyCell.vis.accent
                                    Text {
                                        id: badgeLbl
                                        anchors.centerIn: parent
                                        text: keyCell.vis.badge
                                        color: "#ffffff"
                                        font.pixelSize: 9
                                        font.bold: true
                                        textFormat: Text.PlainText
                                    }
                                }

                                // Centered icon inside padded plate
                                Item {
                                    visible: !!keyCell.vis.iconPath
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.verticalCenterOffset: (!keyCell.vis.hideLabel && keyCell.vis.label) ? -Math.round(parent.height * 0.14) : 0
                                    readonly property int contentSpan: Math.max(16, Math.min(parent.width, parent.height) - 8)
                                    width: Math.max(16, Math.round(contentSpan * ((!keyCell.vis.hideLabel && keyCell.vis.label) ? 0.50 : 0.64)))
                                    height: width
                                    readonly property bool tintSvg: pad.shouldTintSvg(keyCell.vis.iconPath)
                                    Image {
                                        id: keyIconImg
                                        anchors.fill: parent
                                        source: pad.iconUrlFor(keyCell.vis.iconPath)
                                        sourceSize: Qt.size(width * 2, height * 2)
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        smooth: true
                                        visible: !parent.tintSvg
                                    }
                                    MultiEffect {
                                        visible: parent.tintSvg
                                        anchors.fill: keyIconImg
                                        source: keyIconImg
                                        colorization: 1.0
                                        colorizationColor: keyCell.vis.fg
                                    }
                                }

                                // Label inside padded plate
                                Text {
                                    visible: !keyCell.vis.hideLabel && !!keyCell.vis.label
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    anchors.leftMargin: 4
                                    anchors.rightMargin: 4
                                    anchors.bottomMargin: 4
                                    text: keyCell.vis.label
                                    color: keyCell.vis.fg
                                    font.pixelSize: Math.max(9, Math.min(14, Math.round(tileFace.width * 0.13)))
                                    font.bold: true
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    maximumLineCount: 2
                                    wrapMode: Text.Wrap
                                    textFormat: Text.PlainText
                                }
                            }

                            MouseArea {
                                id: keyMouse
                                anchors.fill: parent
                                enabled: !pad.preview
                                acceptedButtons: Qt.LeftButton
                                preventStealing: false
                                scrollGestureEnabled: false
                                cursorShape: (!pad.preview && keyCell.keyCfg.actionType !== "none") ? Qt.PointingHandCursor : Qt.ArrowCursor
                                property point origin
                                property int axis: 0
                                property bool ownsSwipe: false
                                property bool ownsDrawer: false
                                function mapped(mouse) { return mapToItem(pad.navigation || keyMouse, mouse.x, mouse.y) }
                                function update(mouse) {
                                    const p = mapped(mouse)
                                    const dx = p.x - origin.x
                                    const dy = p.y - origin.y
                                    const old = axis
                                    axis = SwipeLogic.lockedAxis(axis, dx, dy)
                                    if (old === 0 && axis === 1 && pad.navigation) {
                                        ownsSwipe = pad.navigation.beginSwipe(origin)
                                    } else if (old === 0 && axis === -1 && dy > 0 && pad.drawerCtrl && pad.drawerCtrl.available && !pad.drawerCtrl.opened) {
                                        pad.drawerCtrl.beginDrag(false)
                                        ownsDrawer = true
                                    }
                                    if (ownsSwipe && pad.navigation) pad.navigation.moveSwipe(p)
                                    else if (ownsDrawer && pad.drawerCtrl) pad.drawerCtrl.moveDrag(dy)
                                }
                                onPressed: mouse => { origin = mapped(mouse); axis = 0; ownsSwipe = false; ownsDrawer = false }
                                onPositionChanged: mouse => { if (pressed) update(mouse) }
                                onReleased: mouse => {
                                    update(mouse)
                                    const p = mapped(mouse)
                                    const swipe = ownsSwipe
                                    const drawerDrag = ownsDrawer
                                    const tap = axis === 0 && mouse.x >= 0 && mouse.x <= width && mouse.y >= 0 && mouse.y <= height
                                    ownsSwipe = false; ownsDrawer = false; axis = 0
                                    if (swipe && pad.navigation) pad.navigation.endSwipe()
                                    else if (drawerDrag && pad.drawerCtrl) pad.drawerCtrl.finishDrag(p.y - origin.y)
                                    else if (tap && !pad.preview && keyCell.keyCfg.actionType !== "none" && pad.sdRuntime && pad.targetSerial) {
                                        pad.sdRuntime.triggerKey(pad.targetSerial, keyCell.index)
                                    }
                                }
                                onCanceled: {
                                    const swipe = ownsSwipe
                                    const drawerDrag = ownsDrawer
                                    ownsSwipe = false; ownsDrawer = false; axis = 0
                                    if (swipe && pad.navigation) pad.navigation.cancelSwipe()
                                    else if (drawerDrag && pad.drawerCtrl) pad.drawerCtrl.cancelDrag()
                                }
                                Component.onDestruction: {
                                    if (ownsSwipe && pad.navigation) pad.navigation.cancelSwipe()
                                    else if (ownsDrawer && pad.drawerCtrl) pad.drawerCtrl.cancelDrag()
                                }
                            }
                        }
                    }
                }
            }
        }

        // Stream Deck+ Touchstrip & Dials row (when model has dials)
        RowLayout {
            visible: !!pad.devCfg && pad.dialCount > 0 && pad.showDialsBar
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(54, Math.min(82, Math.round(pad.height * 0.22)))
            spacing: Math.max(4, Math.round(Math.min(pad.width, pad.height) * 0.014))

            Repeater {
                model: pad.devCfg && pad.dialCount > 0 ? pad.dialCount : 0
                delegate: Rectangle {
                    id: dialZone
                    required property int index
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 8
                    color: pad.theme.surface
                    border.width: 1
                    border.color: dialVis.muted ? pad.theme.accent : pad.theme.border
                    clip: true

                    readonly property var dialCfg: {
                        if (pad.sdRuntime) pad.sdRuntime.configRevision
                        const pg = pad.activePageObj
                        const dials = pg && pg.dials ? pg.dials : null
                        return (dials && dials[String(index)]) ? dials[String(index)] : SD.defaultDial()
                    }
                    readonly property var dialVis: SD.resolveDialVisual(
                        dialCfg,
                        pad.liveState,
                        pad.theme,
                        pad.i18n
                    )

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Text {
                                Layout.fillWidth: true
                                text: dialZone.dialVis.label || ("D" + (dialZone.index + 1))
                                color: pad.theme.text
                                font.pixelSize: 11
                                font.bold: true
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }
                            Text {
                                text: dialZone.dialVis.valueText || ""
                                color: dialZone.dialVis.accent || pad.theme.accent
                                font.pixelSize: 11
                                font.bold: true
                                textFormat: Text.PlainText
                            }
                        }

                        // Progress bar
                        Rectangle {
                            Layout.fillWidth: true
                            height: 4
                            radius: 2
                            color: pad.theme.bg
                            Rectangle {
                                width: Math.max(0, Math.min(parent.width, Math.round(parent.width * Math.max(0, Math.min(1, Number(dialZone.dialVis.ratio) || 0)))))
                                height: parent.height
                                radius: 2
                                color: dialZone.dialVis.accent || pad.theme.accent
                            }
                        }

                        // Touch controls (− / Press / +)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            visible: dialZone.dialCfg.actionType !== "none"

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 22
                                radius: 5
                                color: pad.theme.bg
                                border.width: 1; border.color: pad.theme.border
                                Text { anchors.centerIn: parent; text: "−"; color: pad.theme.text; font.pixelSize: 13; font.bold: true }
                                MouseArea {
                                    id: dialDecGesture
                                    anchors.fill: parent
                                    enabled: !pad.preview
                                    acceptedButtons: Qt.LeftButton
                                    preventStealing: false
                                    scrollGestureEnabled: false
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    property point origin; property int axis: 0; property bool ownsSwipe: false; property bool ownsDrawer: false
                                    function mapped(mouse) { return mapToItem(pad.navigation || dialDecGesture, mouse.x, mouse.y) }
                                    function update(mouse) {
                                        const p = mapped(mouse); const dx = p.x - origin.x; const dy = p.y - origin.y; const old = axis
                                        axis = SwipeLogic.lockedAxis(axis, dx, dy)
                                        if (old === 0 && axis === 1 && pad.navigation) ownsSwipe = pad.navigation.beginSwipe(origin)
                                        else if (old === 0 && axis === -1 && dy > 0 && pad.drawerCtrl && pad.drawerCtrl.available && !pad.drawerCtrl.opened) { pad.drawerCtrl.beginDrag(false); ownsDrawer = true }
                                        if (ownsSwipe && pad.navigation) pad.navigation.moveSwipe(p)
                                        else if (ownsDrawer && pad.drawerCtrl) pad.drawerCtrl.moveDrag(dy)
                                    }
                                    onPressed: mouse => { origin = mapped(mouse); axis = 0; ownsSwipe = false; ownsDrawer = false }
                                    onPositionChanged: mouse => { if (pressed) update(mouse) }
                                    onReleased: mouse => {
                                        update(mouse); const p = mapped(mouse); const swipe = ownsSwipe; const drawerDrag = ownsDrawer
                                        const tap = axis === 0 && mouse.x >= 0 && mouse.x <= width && mouse.y >= 0 && mouse.y <= height
                                        ownsSwipe = false; ownsDrawer = false; axis = 0
                                        if (swipe && pad.navigation) pad.navigation.endSwipe()
                                        else if (drawerDrag && pad.drawerCtrl) pad.drawerCtrl.finishDrag(p.y - origin.y)
                                        else if (tap && !pad.preview && pad.sdRuntime && pad.targetSerial) pad.sdRuntime.triggerDialTurn(pad.targetSerial, dialZone.index, -1)
                                    }
                                    onCanceled: { const swipe = ownsSwipe; const drawerDrag = ownsDrawer; ownsSwipe = false; ownsDrawer = false; axis = 0; if (swipe && pad.navigation) pad.navigation.cancelSwipe(); else if (drawerDrag && pad.drawerCtrl) pad.drawerCtrl.cancelDrag() }
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 22
                                radius: 5
                                color: dialZone.dialVis.muted ? (dialZone.dialVis.accent || pad.theme.accent) : pad.theme.bg
                                border.width: 1; border.color: pad.theme.border
                                Text { anchors.centerIn: parent; text: "●"; color: dialZone.dialVis.muted ? "#090e18" : pad.theme.text; font.pixelSize: 10 }
                                MouseArea {
                                    id: dialPressGesture
                                    anchors.fill: parent
                                    enabled: !pad.preview
                                    acceptedButtons: Qt.LeftButton
                                    preventStealing: false
                                    scrollGestureEnabled: false
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    property point origin; property int axis: 0; property bool ownsSwipe: false; property bool ownsDrawer: false
                                    function mapped(mouse) { return mapToItem(pad.navigation || dialPressGesture, mouse.x, mouse.y) }
                                    function update(mouse) {
                                        const p = mapped(mouse); const dx = p.x - origin.x; const dy = p.y - origin.y; const old = axis
                                        axis = SwipeLogic.lockedAxis(axis, dx, dy)
                                        if (old === 0 && axis === 1 && pad.navigation) ownsSwipe = pad.navigation.beginSwipe(origin)
                                        else if (old === 0 && axis === -1 && dy > 0 && pad.drawerCtrl && pad.drawerCtrl.available && !pad.drawerCtrl.opened) { pad.drawerCtrl.beginDrag(false); ownsDrawer = true }
                                        if (ownsSwipe && pad.navigation) pad.navigation.moveSwipe(p)
                                        else if (ownsDrawer && pad.drawerCtrl) pad.drawerCtrl.moveDrag(dy)
                                    }
                                    onPressed: mouse => { origin = mapped(mouse); axis = 0; ownsSwipe = false; ownsDrawer = false }
                                    onPositionChanged: mouse => { if (pressed) update(mouse) }
                                    onReleased: mouse => {
                                        update(mouse); const p = mapped(mouse); const swipe = ownsSwipe; const drawerDrag = ownsDrawer
                                        const tap = axis === 0 && mouse.x >= 0 && mouse.x <= width && mouse.y >= 0 && mouse.y <= height
                                        ownsSwipe = false; ownsDrawer = false; axis = 0
                                        if (swipe && pad.navigation) pad.navigation.endSwipe()
                                        else if (drawerDrag && pad.drawerCtrl) pad.drawerCtrl.finishDrag(p.y - origin.y)
                                        else if (tap && !pad.preview && pad.sdRuntime && pad.targetSerial) pad.sdRuntime.triggerDialPress(pad.targetSerial, dialZone.index)
                                    }
                                    onCanceled: { const swipe = ownsSwipe; const drawerDrag = ownsDrawer; ownsSwipe = false; ownsDrawer = false; axis = 0; if (swipe && pad.navigation) pad.navigation.cancelSwipe(); else if (drawerDrag && pad.drawerCtrl) pad.drawerCtrl.cancelDrag() }
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 22
                                radius: 5
                                color: pad.theme.bg
                                border.width: 1; border.color: pad.theme.border
                                Text { anchors.centerIn: parent; text: "+"; color: pad.theme.text; font.pixelSize: 13; font.bold: true }
                                MouseArea {
                                    id: dialIncGesture
                                    anchors.fill: parent
                                    enabled: !pad.preview
                                    acceptedButtons: Qt.LeftButton
                                    preventStealing: false
                                    scrollGestureEnabled: false
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    property point origin; property int axis: 0; property bool ownsSwipe: false; property bool ownsDrawer: false
                                    function mapped(mouse) { return mapToItem(pad.navigation || dialIncGesture, mouse.x, mouse.y) }
                                    function update(mouse) {
                                        const p = mapped(mouse); const dx = p.x - origin.x; const dy = p.y - origin.y; const old = axis
                                        axis = SwipeLogic.lockedAxis(axis, dx, dy)
                                        if (old === 0 && axis === 1 && pad.navigation) ownsSwipe = pad.navigation.beginSwipe(origin)
                                        else if (old === 0 && axis === -1 && dy > 0 && pad.drawerCtrl && pad.drawerCtrl.available && !pad.drawerCtrl.opened) { pad.drawerCtrl.beginDrag(false); ownsDrawer = true }
                                        if (ownsSwipe && pad.navigation) pad.navigation.moveSwipe(p)
                                        else if (ownsDrawer && pad.drawerCtrl) pad.drawerCtrl.moveDrag(dy)
                                    }
                                    onPressed: mouse => { origin = mapped(mouse); axis = 0; ownsSwipe = false; ownsDrawer = false }
                                    onPositionChanged: mouse => { if (pressed) update(mouse) }
                                    onReleased: mouse => {
                                        update(mouse); const p = mapped(mouse); const swipe = ownsSwipe; const drawerDrag = ownsDrawer
                                        const tap = axis === 0 && mouse.x >= 0 && mouse.x <= width && mouse.y >= 0 && mouse.y <= height
                                        ownsSwipe = false; ownsDrawer = false; axis = 0
                                        if (swipe && pad.navigation) pad.navigation.endSwipe()
                                        else if (drawerDrag && pad.drawerCtrl) pad.drawerCtrl.finishDrag(p.y - origin.y)
                                        else if (tap && !pad.preview && pad.sdRuntime && pad.targetSerial) pad.sdRuntime.triggerDialTurn(pad.targetSerial, dialZone.index, 1)
                                    }
                                    onCanceled: { const swipe = ownsSwipe; const drawerDrag = ownsDrawer; ownsSwipe = false; ownsDrawer = false; axis = 0; if (swipe && pad.navigation) pad.navigation.cancelSwipe(); else if (drawerDrag && pad.drawerCtrl) pad.drawerCtrl.cancelDrag() }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
