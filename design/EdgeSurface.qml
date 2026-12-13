import QtQuick
import "Tokens.js" as Tokens

// Shared rectangle primitive. Callers still own color, border, geometry,
// clipping and input. The default radius is the historical widget radius.
Rectangle {
    radius: Tokens.widgetRadius
}
