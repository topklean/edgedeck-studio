import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design" as Design

// Lazy-loaded album cover picker overlay (local folder images + online candidates + file picker + reset).
Item {
    id: pickerOverlay
    required property var host
    anchors.fill: parent
    z: 22

    MouseArea {
        anchors.fill: parent
        onClicked: host.closeCoverPicker()
    }

    Rectangle {
        id: card
        anchors.fill: parent
        anchors.margins: 10
        radius: 12
        color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.97)
        border.width: 1
        border.color: host.theme.accent

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                MusicIconGlyph {
                    Layout.preferredWidth: 16; Layout.preferredHeight: 16
                    name: "backdrop"
                    ink: host.theme.accent
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        text: host.tr("music.coverPickerTitle", null, "Changer la jaquette")
                        color: host.theme.accent
                        font.pixelSize: 12
                        font.bold: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    Text {
                        visible: text.length > 0
                        Layout.fillWidth: true
                        text: [host.coverPickerArtist, host.coverPickerAlbum].filter(Boolean).join(" · ")
                        color: host.theme.muted
                        font.pixelSize: 10
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }
                MusicPlayerBtn {
                    theme: host.theme
                    preview: host.preview
                    btnSize: 28
                    glyph: "refresh"; glyphSize: 14
                    enabled: !host.preview && !host.coverPickerLoading && !host.coverPickerApplying
                    tip: host.tr("music.coverPickerRefreshTip", null, "Relancer la recherche de jaquettes")
                    onClicked: host.reloadCoverCandidates(true)
                }
                MusicPlayerBtn {
                    theme: host.theme
                    preview: host.preview
                    btnSize: 28
                    glyph: "close"; glyphSize: 14
                    tip: host.tr("music.close", null, "Fermer")
                    onClicked: host.closeCoverPicker()
                }
            }

            // Loading / Applying indicator
            RowLayout {
                visible: host.coverPickerLoading || host.coverPickerApplying
                Layout.fillWidth: true
                spacing: 6
                Rectangle {
                    width: 7; height: 7; radius: 4
                    color: host.theme.accent
                    SequentialAnimation on opacity {
                        running: host.coverPickerLoading || host.coverPickerApplying
                        loops: Animation.Infinite
                        NumberAnimation { from: 1.0; to: 0.25; duration: 500 }
                        NumberAnimation { from: 0.25; to: 1.0; duration: 500 }
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: host.coverPickerApplying
                        ? host.tr("music.coverPickerApplying", null, "Application de la jaquette à l’album…")
                        : host.tr("music.coverPickerLoading", null, "Recherche des images locales et en ligne…")
                    color: host.theme.accent
                    font.pixelSize: 11
                    font.bold: true
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }

            // Scrollable grid of local + online candidates
            Flickable {
                id: candScroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: width
                contentHeight: candCol.implicitHeight
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: candCol
                    width: candScroll.width
                    spacing: 10

                    // Section 1: Local folder images
                    Text {
                        visible: host.coverLocalCandidates.length > 0
                        Layout.fillWidth: true
                        text: host.tr("music.coverPickerLocalHeading", { count: host.coverLocalCandidates.length }, "Images du répertoire (" + host.coverLocalCandidates.length + ")")
                        color: host.theme.text
                        font.pixelSize: 11
                        font.bold: true
                        textFormat: Text.PlainText
                    }

                    Flow {
                        visible: host.coverLocalCandidates.length > 0
                        Layout.fillWidth: true
                        spacing: 8
                        Repeater {
                            model: host.coverLocalCandidates
                            delegate: Rectangle {
                                id: locTile
                                required property var modelData
                                readonly property bool isCurrent: !!(host.coverPickerCurrentPath && modelData.localPath === host.coverPickerCurrentPath)
                                width: 92
                                height: 110
                                radius: 8
                                color: locArea.containsMouse || isCurrent
                                    ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, isCurrent ? 0.22 : 0.14)
                                    : host.theme.surface
                                border.width: isCurrent ? 2 : 1
                                border.color: (locArea.containsMouse || isCurrent) ? host.theme.accent : host.theme.border

                                MouseArea {
                                    id: locArea
                                    anchors.fill: parent
                                    enabled: !host.preview && !host.coverPickerApplying
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: host.applyCoverCandidate("local", locTile.modelData.localPath)
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 5
                                    spacing: 4
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 6
                                        color: host.theme.panel
                                        clip: true
                                        Design.EdgeRoundedClip {
                                            anchors.fill: parent
                                            radius: 6
                                            Image {
                                                anchors.fill: parent
                                                source: locTile.modelData.previewUrl || ""
                                                fillMode: Image.PreserveAspectCrop
                                                sourceSize: Qt.size(256, 256)
                                                asynchronous: true
                                                smooth: true
                                                mipmap: true
                                                cache: true
                                            }
                                        }
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: locTile.modelData.label || ""
                                        color: locTile.isCurrent ? host.theme.accent : host.theme.text
                                        font.pixelSize: 10
                                        font.bold: locTile.isCurrent
                                        elide: Text.ElideMiddle
                                        horizontalAlignment: Text.AlignHCenter
                                        textFormat: Text.PlainText
                                    }
                                }
                            }
                        }
                    }

                    // Section 2: Online candidates
                    Text {
                        visible: host.coverOnlineCandidates.length > 0
                        Layout.fillWidth: true
                        text: host.tr("music.coverPickerOnlineHeading", { count: host.coverOnlineCandidates.length }, "Propositions en ligne (" + host.coverOnlineCandidates.length + ")")
                        color: host.theme.text
                        font.pixelSize: 11
                        font.bold: true
                        textFormat: Text.PlainText
                    }

                    Flow {
                        visible: host.coverOnlineCandidates.length > 0
                        Layout.fillWidth: true
                        spacing: 8
                        Repeater {
                            model: host.coverOnlineCandidates
                            delegate: Rectangle {
                                id: onlTile
                                required property var modelData
                                width: 92
                                height: 110
                                radius: 8
                                color: onlArea.containsMouse
                                    ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.16)
                                    : host.theme.surface
                                border.width: 1
                                border.color: onlArea.containsMouse ? host.theme.accent : host.theme.border

                                MouseArea {
                                    id: onlArea
                                    anchors.fill: parent
                                    enabled: !host.preview && !host.coverPickerApplying
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: host.applyCoverCandidate("url", onlTile.modelData.imageUrl)
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 5
                                    spacing: 4
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 6
                                        color: host.theme.panel
                                        clip: true
                                        Design.EdgeRoundedClip {
                                            anchors.fill: parent
                                            radius: 6
                                            Image {
                                                id: onlImg
                                                anchors.fill: parent
                                                source: onlTile.modelData.previewUrl || ""
                                                fillMode: Image.PreserveAspectCrop
                                                sourceSize: Qt.size(256, 256)
                                                asynchronous: true
                                                smooth: true
                                                mipmap: true
                                                cache: true
                                            }
                                        }
                                        MusicIconGlyph {
                                            visible: onlImg.status !== Image.Ready
                                            anchors.centerIn: parent
                                            width: 18; height: 18
                                            name: "backdrop"
                                            ink: host.theme.muted
                                            opacity: 0.5
                                        }
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: onlTile.modelData.label || ""
                                        color: host.theme.text
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                        horizontalAlignment: Text.AlignHCenter
                                        textFormat: Text.PlainText
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        visible: !host.coverPickerLoading && host.coverLocalCandidates.length === 0 && host.coverOnlineCandidates.length === 0
                        Layout.fillWidth: true
                        Layout.topMargin: 12
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        text: host.tr("music.coverPickerEmpty", null, "Aucune image trouvée dans le dossier ni en ligne.\nUtilise « Fichier local… » ci-dessous pour choisir une image sur ton disque.")
                        color: host.theme.muted
                        font.pixelSize: 11
                        textFormat: Text.PlainText
                    }
                }
            }

            // Footer actions: Browse local file + Reset to automatic
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                MusicPlayerBtn {
                    theme: host.theme
                    preview: host.preview
                    btnSize: 30
                    primary: true
                    enabled: !host.preview && !host.coverPickerApplying
                    caption: host.tr("music.coverPickerBrowseLocal", null, "Fichier local…")
                    captionSize: 11
                    tip: host.tr("music.coverPickerBrowseLocalTip", null, "Choisir une image sur le disque pour cet album")
                    onClicked: host.browseLocalCoverAction()
                }

                Item { Layout.fillWidth: true }

                MusicPlayerBtn {
                    theme: host.theme
                    preview: host.preview
                    btnSize: 30
                    danger: true
                    enabled: !host.preview && !host.coverPickerApplying
                    caption: host.tr("music.coverPickerReset", null, "Réinitialiser")
                    captionSize: 11
                    tip: host.tr("music.coverPickerResetTip", null, "Revenir à la jaquette automatique du fichier ou du dossier")
                    onClicked: host.applyCoverCandidate("reset", "")
                }
            }
        }
    }
}
