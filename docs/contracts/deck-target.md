# Contrat Cible Deck (Matériel & Affichage)

> Version compacte. Version longue archivée : [backup intégral](../history/v0.6.10-full-2026-12-26/docs/contracts/deck-target.md).

- **Cible de référence** : écran tactile Corsair XENEON EDGE `2560 × 720` sous Arch Linux / Niri / Wayland / Quickshell.
- **Canvas logique** : `1280 × 360` (ratio `64:18`, échelle `2×`), grille `64 × 18` cellules.
- **Variables d’environnement clés** :
  - `EDGE_OUTPUT` (défaut `DP-3`) : sortie Wayland du Deck.
  - `EDGE_STUDIO_OUTPUT` (défaut `DP-1`) : écran secondaire de Studio.
  - `EDGE_STUDIO_CONFIG` (défaut `~/.config/edge-deck-studio`) : racine de configuration et des profils.
  - `EDGE_VIDEOS` (défaut `~/Videos/EdgeDeck`) : répertoire vidéos locales.
  - `EDGE_STUDIO_OPEN=1` : ouvre Studio dès le démarrage.
- **Contrôle externe** : tray (`backend/tray.py`) et IPC Quickshell `target: "edgedeck"` (`studio`, `overview`, `hide`, `next`, `previous`, `quit`, `audioOutputs`, `audioRoute`, `audioReset`).
