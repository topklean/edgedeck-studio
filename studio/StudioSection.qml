import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens
import "../design" as Design

Design.EdgeSurface {
    required property var theme
    color:theme.panel; border.color:theme.border; radius:8
}
