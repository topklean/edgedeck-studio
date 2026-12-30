import QtQuick
import QtQuick.Layouts
import "../../widgets/MusicPlayer.js" as MusicLogic

// Quick glassmorphic backdrop switcher popover (lazy-loaded via Loader).
Item {
    id: quickOverlay
    required property var host
    anchors.fill: parent
    z: 36

    MouseArea {
        anchors.fill: parent
        onClicked: host.backdropMenuOpen = false
    }

    Rectangle {
        id: card
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: host.compactHeight ? 52 : 58
        width: Math.min(parent.width - 24, 460)
        height: Math.min(parent.height - (host.compactHeight ? 64 : 74), contentCol.implicitHeight + 22)
        radius: 14
        color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.94)
        border.width: 1
        border.color: Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.85)
        clip: true

        MouseArea { anchors.fill: parent }

        Flickable {
            anchors.fill: parent
            anchors.margins: 11
            clip: true
            contentWidth: width
            contentHeight: contentCol.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: contentCol
            width: parent.width
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                MusicIconGlyph {
                    width: 14; height: 14
                    name: "backdrop"
                    ink: host.theme.accent
                }
                Text {
                    Layout.fillWidth: true
                    text: host.tr("music.backdropQuickTitle", null, "FOND D’ÉCRAN")
                    color: host.theme.accent
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 1
                    textFormat: Text.PlainText
                }
                MusicPlayerBtn {
                    theme: quickOverlay.host.theme
                    preview: quickOverlay.host.preview
                    btnSize: 32
                    glyph: "close"
                    glyphSize: 15
                    onClicked: quickOverlay.host.backdropMenuOpen = false
                }
            }

            // 5 mode chips
            Flow {
                Layout.fillWidth: true
                spacing: 5
                Repeater {
                    model: MusicLogic.BACKDROP_MODES
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isSelected: quickOverlay.host.prefs.backdropMode === modelData.id
                        height: 26
                        width: modeLbl.implicitWidth + 16
                        radius: 13
                        color: isSelected
                            ? Qt.rgba(quickOverlay.host.accentCol.r, quickOverlay.host.accentCol.g, quickOverlay.host.accentCol.b, 0.24)
                            : (modeArea.containsMouse ? Qt.rgba(quickOverlay.host.textCol.r, quickOverlay.host.textCol.g, quickOverlay.host.textCol.b, 0.10) : Qt.rgba(quickOverlay.host.surfaceCol.r, quickOverlay.host.surfaceCol.g, quickOverlay.host.surfaceCol.b, 0.55))
                        border.width: 1
                        border.color: isSelected ? quickOverlay.host.theme.accent : Qt.rgba(quickOverlay.host.borderCol.r, quickOverlay.host.borderCol.g, quickOverlay.host.borderCol.b, 0.55)
                        Text {
                            id: modeLbl
                            anchors.centerIn: parent
                            text: {
                                void quickOverlay.host.activeLocale
                                return MusicLogic.backdropModeShortLabel(modelData.id, quickOverlay.host.i18n)
                            }
                            color: isSelected ? quickOverlay.host.theme.accent : quickOverlay.host.theme.text
                            font.pixelSize: 11
                            font.bold: isSelected
                            textFormat: Text.PlainText
                        }
                        MouseArea {
                            id: modeArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: quickOverlay.host.setBackdropSetting("backdropMode", modelData.id)
                        }
                    }
                }
            }

            // Quick blur control (when cover_blur)
            RowLayout {
                visible: quickOverlay.host.prefs.backdropMode === "cover_blur"
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: quickOverlay.host.tr("music.backdropBlurShort", null, "Flou")
                    color: quickOverlay.host.theme.muted
                    font.pixelSize: 10
                    textFormat: Text.PlainText
                }
                Item {
                    Layout.fillWidth: true
                    height: 22
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width; height: 4; radius: 2
                        color: Qt.rgba(quickOverlay.host.borderCol.r, quickOverlay.host.borderCol.g, quickOverlay.host.borderCol.b, 0.65)
                        Rectangle {
                            width: parent.width * (quickOverlay.host.prefs.backdropBlur / 100.0)
                            height: parent.height; radius: 2
                            color: quickOverlay.host.theme.accent
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function applyX(mx) {
                            const pct = Math.round(Math.max(0, Math.min(100, (mx / Math.max(1, width)) * 100)))
                            quickOverlay.host.setBackdropSetting("backdropBlur", pct)
                        }
                        onPressed: mouse => applyX(mouse.x)
                        onPositionChanged: mouse => { if (pressed) applyX(mouse.x) }
                    }
                }
                Text {
                    text: quickOverlay.host.prefs.backdropBlur + "%"
                    color: quickOverlay.host.theme.muted
                    font.pixelSize: 10
                    textFormat: Text.PlainText
                }
            }

            // Quick animated backdrop style chips (when animated mode or animated fallback)
            Flow {
                visible: quickOverlay.host.prefs.backdropMode === "plasma"
                    || (quickOverlay.host.prefs.backdropMode === "cover_blur" && quickOverlay.host.prefs.backdropFallback === "plasma")
                Layout.fillWidth: true
                spacing: 5
                Repeater {
                    model: MusicLogic.BACKDROP_ANIM_STYLES
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isSel: quickOverlay.host.prefs.backdropAnimStyle === modelData.id
                        height: 22
                        width: animLbl.implicitWidth + 12
                        radius: 11
                        color: isSel
                            ? Qt.rgba(quickOverlay.host.accentCol.r, quickOverlay.host.accentCol.g, quickOverlay.host.accentCol.b, 0.24)
                            : Qt.rgba(quickOverlay.host.surfaceCol.r, quickOverlay.host.surfaceCol.g, quickOverlay.host.surfaceCol.b, 0.45)
                        border.width: 1
                        border.color: isSel ? quickOverlay.host.theme.accent : Qt.rgba(quickOverlay.host.borderCol.r, quickOverlay.host.borderCol.g, quickOverlay.host.borderCol.b, 0.45)
                        Text {
                            id: animLbl
                            anchors.centerIn: parent
                            text: {
                                void quickOverlay.host.activeLocale
                                return MusicLogic.backdropAnimStyleLabel(modelData.id, quickOverlay.host.i18n)
                            }
                            color: isSel ? quickOverlay.host.theme.accent : quickOverlay.host.theme.muted
                            font.pixelSize: 10
                            font.bold: isSel
                            textFormat: Text.PlainText
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: quickOverlay.host.setBackdropSetting("backdropAnimStyle", modelData.id)
                        }
                    }
                }
            }

            // Quick dynamic reactivity slider (0..200 %)
            RowLayout {
                visible: quickOverlay.host.prefs.backdropMode === "plasma"
                    || (quickOverlay.host.prefs.backdropMode === "cover_blur" && quickOverlay.host.prefs.backdropFallback === "plasma")
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: quickOverlay.host.tr("music.backdropReactivityShort", null, "Dynamique")
                    color: quickOverlay.host.theme.muted
                    font.pixelSize: 10
                    textFormat: Text.PlainText
                }
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 22
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width; height: 4; radius: 2
                        color: Qt.rgba(quickOverlay.host.borderCol.r, quickOverlay.host.borderCol.g, quickOverlay.host.borderCol.b, 0.65)
                        Rectangle {
                            width: parent.width * (quickOverlay.host.prefs.backdropReactivity / 200.0)
                            height: parent.height; radius: 2
                            color: quickOverlay.host.theme.accent
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function applyX(mx) {
                            const pct = Math.round(Math.max(0, Math.min(200, (mx / Math.max(1, width)) * 200)) / 10) * 10
                            quickOverlay.host.setBackdropSetting("backdropReactivity", pct)
                        }
                        onPressed: mouse => applyX(mouse.x)
                        onPositionChanged: mouse => { if (pressed) applyX(mouse.x) }
                    }
                }
                Text {
                    text: quickOverlay.host.prefs.backdropReactivity + "%"
                    color: quickOverlay.host.theme.muted
                    font.pixelSize: 10
                    textFormat: Text.PlainText
                }
            }

            // Quick animation speed slider (20..300 %)
            RowLayout {
                visible: quickOverlay.host.prefs.backdropMode === "plasma"
                    || (quickOverlay.host.prefs.backdropMode === "cover_blur" && quickOverlay.host.prefs.backdropFallback === "plasma")
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: quickOverlay.host.tr("music.backdropSpeedShort", null, "Vitesse")
                    color: quickOverlay.host.theme.muted
                    font.pixelSize: 10
                    textFormat: Text.PlainText
                }
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 22
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width; height: 4; radius: 2
                        color: Qt.rgba(quickOverlay.host.borderCol.r, quickOverlay.host.borderCol.g, quickOverlay.host.borderCol.b, 0.65)
                        Rectangle {
                            width: parent.width * ((quickOverlay.host.prefs.backdropAnimSpeed - 20) / 280.0)
                            height: parent.height; radius: 2
                            color: quickOverlay.host.theme.accent
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function applyX(mx) {
                            const raw = 20 + (mx / Math.max(1, width)) * 280
                            const pct = Math.round(Math.max(20, Math.min(300, raw)) / 10) * 10
                            quickOverlay.host.setBackdropSetting("backdropAnimSpeed", pct)
                        }
                        onPressed: mouse => applyX(mouse.x)
                        onPositionChanged: mouse => { if (pressed) applyX(mouse.x) }
                    }
                }
                Text {
                    text: quickOverlay.host.prefs.backdropAnimSpeed + "%"
                    color: quickOverlay.host.theme.muted
                    font.pixelSize: 10
                    textFormat: Text.PlainText
                }
            }

            // Quick plasma palette chips (when plasma or cover_blur with plasma fallback)
            Flow {
                visible: quickOverlay.host.prefs.backdropMode === "plasma"
                    || (quickOverlay.host.prefs.backdropMode === "cover_blur" && quickOverlay.host.prefs.backdropFallback === "plasma")
                Layout.fillWidth: true
                spacing: 5
                Repeater {
                    model: MusicLogic.BACKDROP_PLASMA_PALETTES
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isSel: quickOverlay.host.prefs.backdropPlasmaPalette === modelData.id
                        height: 22
                        width: palLbl.implicitWidth + 12
                        radius: 11
                        color: isSel
                            ? Qt.rgba(quickOverlay.host.accentCol.r, quickOverlay.host.accentCol.g, quickOverlay.host.accentCol.b, 0.22)
                            : Qt.rgba(quickOverlay.host.surfaceCol.r, quickOverlay.host.surfaceCol.g, quickOverlay.host.surfaceCol.b, 0.45)
                        border.width: 1
                        border.color: isSel ? quickOverlay.host.theme.accent : Qt.rgba(quickOverlay.host.borderCol.r, quickOverlay.host.borderCol.g, quickOverlay.host.borderCol.b, 0.45)
                        Text {
                            id: palLbl
                            anchors.centerIn: parent
                            text: {
                                void quickOverlay.host.activeLocale
                                return MusicLogic.backdropPlasmaPaletteLabel(modelData.id, quickOverlay.host.i18n)
                            }
                            color: isSel ? quickOverlay.host.theme.accent : quickOverlay.host.theme.muted
                            font.pixelSize: 10
                            font.bold: isSel
                            textFormat: Text.PlainText
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: quickOverlay.host.setBackdropSetting("backdropPlasmaPalette", modelData.id)
                        }
                    }
                }
            }
        }
        }
    }
}
