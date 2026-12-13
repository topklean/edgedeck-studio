# v0.2.16 - Flush Studio Tabs

The tab bar now uses unstyled Qt Quick Templates with an explicitly sized ListView and tabs. Top gap: 2 logical pixels. The underline ends directly before the one-pixel header separator. Top corner radius scales from 5 to 12 logical pixels; bottom corners stay square. A fine theme border makes the corners visible. Zoom and wheel handling are unchanged.

Patch: stop EdgeDeck, back up studio/StudioWindow.qml, extract the patch in the application folder, and restart. Restore the backup to roll back. No configuration changes or extra dependencies. Validated with JavaScript geometry simulations and existing tests; QML rendering and compositor borders need testing on the target machine.
