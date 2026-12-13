import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens

Text {
    required property var theme
    color:theme.muted; font.pixelSize:Tokens.studioSmallFont; Layout.fillWidth:true; wrapMode:Text.Wrap; textFormat:Text.PlainText
}
