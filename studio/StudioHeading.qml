import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens

Text {
    required property var theme
    color:theme.text; font.pixelSize:Tokens.studioHeadingFont; font.bold:true; Layout.fillWidth:true; elide:Text.ElideRight
}
