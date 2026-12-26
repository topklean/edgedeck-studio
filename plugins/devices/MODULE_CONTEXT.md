# Contexte local — `devices` (M03)

- **Identité** : extension interne `devices` `1.0.0`, API 1 ([plugin.json](plugin.json)), onglet `devices` (ordre 10), aucun `kind` widget.
- **Points d’entrée** : `runtime/DeviceRuntime.qml` (singleton `qs.plugins.devices.runtime`, démarré par `shell.qml`), `StudioPage.qml`, `DevicesView.qml`, `Devices.js`, `device_probe.py`, `device_apply.py`.
- **Invariants** : scan multi-backends (Qt/DRM/EDID/DDC/CI/Niri/wlroots/Hyprland/KScreen/XRandR) sans polling ni modification de fichiers de config ; Lab (`EDGE_LAB`) passif ; entrée `0x60` lecture seule ; commandes réversibles avec confirmation explicite 20 s (restauration auto si annulation/timeout/fermeture d’onglet) ; boutons ≥ 44 px.
- **Point connu** : 5 `SyntaxWarning` Python 3.14 non bloquants dans `device_apply.py` (L193–202).
- **Validation** : `./scripts/test-plugin devices --static` · `node tests/test_devices.js` · `python3 -m unittest discover -s tests -p 'test_device*.py'` · archive : [backup 0.6.10](../../docs/history/v0.6.10-full-2026-12-26/plugins/devices/MODULE_CONTEXT.md).
