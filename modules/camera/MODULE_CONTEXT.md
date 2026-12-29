# Contexte local — `camera` (M05 / M06 / M07)

- **Identité** : module matériel `camera` pour webcams USB **Insta360 Link / Link 2 / Link 2C** (`Vendor ID 0x2e1a`, PIDs `0x4c01` / `0x4c04` / `0x4c05`), intégré à `Périphériques` et au bus d’actions M07 (Deck `plugin_action`, Stream Deck & molettes Stream Deck+). Aucun onglet supplémentaire dans `StudioHeader`.
- **Backend Python isolé M06 (`camera_worker.py`, `camera_config.py`)** :
  - 100 % stdlib Python (`fcntl.ioctl`, `ctypes`, `/sys/class/video4linux`, `/sys/bus/usb/devices`).
  - Découverte dynamique USB + V4L2 (`VIDIOC_QUERYCAP` filtrant `VIDEO_CAPTURE`, `VIDIOC_QUERYCTRL`/`G_CTRL`/`S_CTRL`) sans jamais ouvrir `VIDIOC_STREAMON`.
  - Parsing binaire dynamique des descripteurs USB `VC_EXTENSION_UNIT` (`bUnitID`, `guidExtensionCode`, `bmControls`) et commandes `UVCIOC_CTRL_QUERY` (Suivi IA, cadrage, DeskView/Whiteboard/Overhead, Privacy).
  - Arbitrage Tracking ↔ PTZ manuel (désactivation auto du suivi IA avant un Pan/Tilt manuel) et coalescing ~60 ms pour lisser les mouvements continus.
  - Détection non-destructive d’occupation vidéo (`VIDIOC_REQBUFS` `1 → 0`) et mode diagnostic `--probe`.
  - Persistance atomique par profil : `profiles/<id>/cameras.json` (cloné par `backend/profiles.py`, schéma 1 `dashboard.json` inchangé).
- **Service unique M05 (`runtime/CameraService.qml`)** :
  - Singleton démarré dans `shell.qml`, synchronisé sur les changements de profil, verrou unique d’aperçu + minuteur d’auto-libération (prêt pour le Lot 2 `camera_control`), dispatch `executeCommand()`.
- **UI Studio (`ui/CameraDevicesSection.qml`, `ui/CameraHardwarePanel.qml`)** :
  - Intégré dans `plugins/devices/DevicesView.qml` : détection auto, badge `Libre` / `Aperçu direct` / `Occupée` / `Hors ligne`, source OBS miroir optionnelle, délai d’auto-libération, contrôles rapides sans flux vidéo, presets nommés et diagnostic V4L2 / UVC XU repliable.
- **Actions M07 (`plugins/camera_actions/plugin.json` + molettes Stream Deck+)** :
  - 6 actions : `camera_actions.tracking_toggle`, `camera_actions.privacy_toggle`, `camera_actions.preset_recall`, `camera_actions.ptz_step`, `camera_actions.mode_set`, `camera_actions.preview_release`.
  - 3 actions molette Stream Deck+ : `camera_pan`, `camera_tilt`, `camera_zoom` (appui = Centrer ou Basculer Suivi IA).
- **Validation** : `python3 -m unittest tests/test_camera.py` · `node tests/test_camera.js` · `python3 scripts/test-qml.py lint` · `node tests/test_i18n.js` · `node tests/test_streamdeck.js`.
