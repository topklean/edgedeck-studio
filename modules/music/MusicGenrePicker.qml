import QtQuick
import QtQuick.Layouts

// Lazy-loaded touch-friendly Genre filter overlay for the music player.
Rectangle {
    id: genrePicker
    required property var host

    radius: 12
    color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.97)
    border.width: 1
    border.color: host.theme.accent
    MouseArea { anchors.fill: parent }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            MusicIconGlyph { width: 14; height: 14; name: "spark"; ink: host.theme.accent }
            Text {
                Layout.fillWidth: true
                text: host.tr("music.genrePickerHeading", { count: host.availableGenres.length }, "FILTRER PAR GENRE · " + host.availableGenres.length)
                color: host.theme.accent
                font.pixelSize: 12
                font.bold: true
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            MusicPlayerBtn {
                theme: host.theme
                preview: host.preview
                visible: host.genreFilter.length > 0
                btnSize: 32
                danger: true
                caption: host.tr("music.genreFilterAll", null, "Tous")
                captionSize: 11
                onClicked: {
                    host.setGenreFilterAction("")
                    host.genrePickerOpen = false
                }
            }
            MusicPlayerBtn {
                theme: host.theme
                preview: host.preview
                btnSize: 32
                glyph: "close"; glyphSize: 15
                tip: host.tr("music.close", null, "Fermer")
                onClicked: host.genrePickerOpen = false
            }
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 4
            model: host.availableGenres
            delegate: Rectangle {
                required property var modelData
                readonly property bool selected: host.genreFilter.toLowerCase() === String(modelData.name || "").toLowerCase()
                width: ListView.view.width
                height: 38
                radius: 8
                color: selected
                    ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.22)
                    : gArea.containsMouse
                        ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.12)
                        : host.theme.surface
                border.width: 1
                border.color: (selected || gArea.containsMouse) ? host.theme.accent : host.theme.border
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 9; anchors.rightMargin: 9
                    spacing: 6
                    Text {
                        Layout.fillWidth: true
                        text: modelData.name || ""
                        color: selected ? host.theme.accent : host.theme.text
                        font.pixelSize: 13
                        font.bold: selected
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    Text {
                        text: String(modelData.count || 0)
                        color: host.theme.muted
                        font.pixelSize: 11
                        textFormat: Text.PlainText
                    }
                }
                MouseArea {
                    id: gArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        host.setGenreFilterAction(selected ? "" : (modelData.name || ""))
                        host.genrePickerOpen = false
                    }
                }
            }
        }
    }
}
