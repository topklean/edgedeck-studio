import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtMultimedia
import "../modules/audio" as Audio
import Qt.labs.folderlistmodel
import "../core"
import "../design/Tokens.js" as Tokens
Item {
    id: page
    required property var audioRouting
    required property string widgetId
    property var theme
    function shade(original,role) { return Tokens.shade(theme, original, role) }
    property string folderPath: ""
    property bool activePage: false
    property var navigation: null
    property bool seeking: seek.pressed || volume.pressed
    property int selected: -1
    property string message: "Sélectionne une vidéo dans la liste."
    function openVideo(i) {
        if (i<0 || i>=files.count) return
        selected=i; player.source=files.get(i,"fileUrl"); message=""; player.play()
    }
    onActivePageChanged: if (!activePage) player.pause()
    FolderListModel {
        id: files
        folder: "file://" + page.folderPath
        nameFilters: ["*.mp4","*.mkv","*.webm","*.mov","*.avi","*.m4v"]
        showDirs:false; caseSensitive:false; sortField:FolderListModel.Name
    }
    MediaPlayer {
        id: player
        audioOutput: Audio.RoutedAudioOutput { route: page.audioRouting.routeFor(page.widgetId); id: audio; volume:0.35; routingService: page.audioRouting; widgetId: page.widgetId }
        videoOutput: video
        onErrorOccurred: (error,errorString) => { page.message = "Lecture impossible : " + errorString }
    }
    RowLayout {
        anchors.fill:parent; spacing:10
        Rectangle {
            Layout.fillWidth:true; Layout.fillHeight:true; Layout.preferredWidth:2; radius:10; color:page.shade("#121c2c","panel"); border.color:page.shade("#26364d","border")
            ColumnLayout {
                anchors.fill:parent; anchors.margins:8; spacing:5
                Item {
                    Layout.fillWidth:true; Layout.fillHeight:true
                    VideoOutput { id:video; anchors.fill:parent; fillMode:VideoOutput.PreserveAspectFit }
                    Text { anchors.centerIn:parent; width:parent.width-20; horizontalAlignment:Text.AlignHCenter; wrapMode:Text.Wrap; color:page.shade("#9baec8","muted"); font.pixelSize:15; text:page.message; visible:page.message.length>0 }
                    SwipeSurface { navigation: page.navigation }
                }
                RowLayout {
                    Layout.fillWidth:true; spacing:6
                    Button { text:"‹"; Layout.preferredHeight:36; enabled:page.selected>0; onClicked:page.openVideo(page.selected-1) }
                    Button { text:player.playbackState===MediaPlayer.PlayingState ? "Pause" : "Lecture"; Layout.preferredHeight:36; enabled:page.selected>=0; onClicked:player.playbackState===MediaPlayer.PlayingState ? player.pause() : player.play() }
                    Button { text:"›"; Layout.preferredHeight:36; enabled:page.selected>=0 && page.selected<files.count-1; onClicked:page.openVideo(page.selected+1) }
                    Slider { id:seek; Layout.fillWidth:true; from:0; to:Math.max(1,player.duration); value:player.position; enabled:player.seekable; onMoved:player.position=value }
                    Text { text:"VOL"; color:page.shade("#9baec8","muted"); font.pixelSize:12 }
                    Slider { id:volume; Layout.preferredWidth:90; from:0; to:1; value:audio.volume; onMoved:audio.volume=value }
                }
            }
        }
        Rectangle {
            Layout.fillWidth:true; Layout.fillHeight:true; Layout.preferredWidth:1; radius:10; color:page.shade("#121c2c","panel"); border.color:page.shade("#26364d","border")
            ColumnLayout {
                anchors.fill:parent; anchors.margins:12; spacing:6
                Text { text:"VIDÉOTHÈQUE  /  "+files.count; color:page.shade("#63e6e2","accent"); font.pixelSize:15; font.bold:true }
                Text { text:page.folderPath; color:page.shade("#9baec8","muted"); font.pixelSize:12; Layout.fillWidth:true; elide:Text.ElideMiddle }
                ListView {
                    Layout.fillWidth:true; Layout.fillHeight:true; clip:true; model:files; spacing:4
                    delegate: Button {
                        required property int index
                        required property string fileName
                        width:ListView.view.width; height:36; text:fileName; highlighted:page.selected===index
                        onClicked:page.openVideo(index)
                    }
                }
                Text { visible:files.count===0; text:"Ajoute des fichiers MP4, MKV ou WebM au dossier."; color:page.shade("#9baec8","muted"); font.pixelSize:12; Layout.fillWidth:true; wrapMode:Text.Wrap }
            }
        }
    }
}
