#pragma once

#include <QScreen>
#include <QString>
#include <QWindow>

namespace NativeLayerShell {

// Attaches a native Wayland zwlr_layer_shell_v1 surface to `win` anchored fullscreen
// on `screen` (excluded from compositor overview/workspaces such as Niri, and non-focus-stealing
// when keyboardFocus == 0 so apps launched from Deck buttons open on the primary monitor).
// Returns true if Wayland wlr-layer-shell was attached; false if unavailable (caller falls back).
bool attachFullscreenDeckWindow(
    QWindow *win,
    QScreen *screen,
    int layer = 2,
    int keyboardFocus = 0,
    int exclusiveZone = -1,
    const QString &ns = QStringLiteral("edgedeck-deck")
);

} // namespace NativeLayerShell
