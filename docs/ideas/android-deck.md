# Idée — Tablettes et mobiles Android comme périphérique Deck

- **Statut** : Analyse exploratoire (non engagée)
- **Référence** : Lot 17 ([ROADMAP.md](../ROADMAP.md))
- **Synergie** : Bus d’actions/états M05 mutualisable avec [stream-deck.md](stream-deck.md)
- **Date** : 2026-12-28 (base `v0.7.4`)

---

## 1. Faisabilité & adéquation avec l’architecture

L’ajout de tablettes et smartphones Android comme Decks s’appuie directement sur le socle **multi-Deck** déjà en place (`v0.6.11`–`v0.7.4`) :
- **Stores indépendants par appareil** : `core/DeckSecondaryStore.qml`, `profiles/<id>/displays.json`, `profiles/<id>/displays/<id>.json`, grille et zoom adaptatifs (`canvasCols × canvasRows`).
- **Services uniques M05** : `shell.qml` centralise déjà OBS WebSocket v5, Audio PipeWire (`AudioRoutingService`), Lecteur musique (`MusicService`), Twitch, Métriques (`DashboardCollectors`) et navigation Deck.
- **Modularité (M01–M06)** : extension API 1 ([plugins/README.md](../../plugins/README.md)), onglet Studio M03 ([ARCHITECTURE_TARGET.md](../ARCHITECTURE_TARGET.md)), worker Python JSON-lines M06 ([backend-protocol.md](../contracts/backend-protocol.md)).

Contrairement au Stream Deck (USB HID à images fixes par touche), Android dispose d’un **écran tactile haute densité** et d’un **moteur de rendu complet**, ce qui ouvre trois approches techniques.

---

## 2. Comparatif des stacks techniques

| Approche | Principe & stack | Widgets disponibles | Connexion | Contraintes / limites |
|---|---|---|---|---|
| **Option A — PWA Android + Worker Python WebSocket (Recommandée)** | Worker Python M06 (`asyncio` + HTTP/WebSocket) servant une **PWA** (plein écran immersif, WakeLock, zéro APK) qui rend la grille schéma 1 et pilote les services uniques M05 | **Progressif** (par familles : OBS, Audio, Musique, Monitoring, Navigation, Chat…) | **USB** (`adb reverse`, latence < 5 ms) **+ Wi-Fi** (LAN + QR code/PIN) | Renderer Web léger (HTML/CSS/JS) à maintenir en parallèle de QML ; widgets vidéo lourds (Twitch natif) limités ou traités en télécommande |
| **Option B — Écran virtuel Wayland + Streaming vidéo/tactile** | Sortie virtuelle Wayland (`vkms` / dummy plug / screencast) affichant le **vrai `DeckCanvas.qml`**, streamé vers Android (`Sunshine`+`Moonlight`, `Weylus`, VNC/WebRTC) | **100 % des 131 widgets natifs immédiatement** (Twitch vidéo, Waveform, animations Qt) | **USB** (`adb reverse`) **+ Wi-Fi** | Dépend du compositeur (Niri/Wayland), de l’encodage vidéo (CPU/GPU/batterie) et de l’injection tactile (`libei`/`uinput`/portail) |
| **Option C — App Android native (Kotlin/Compose, Flutter ou Qt Android)** | Même pont WebSocket M06 que l’Option A, avec application Android compilée (ou wrapper TWA/WebView) | Identique à l’Option A (Qt Android ne peut pas compiler Quickshell/Wayland tel quel sans fort découplage) | **USB** (`adb` ou AOA) **+ Wi-Fi** (mDNS natif) | Ajoute une toolchain lourde (Android SDK/Gradle ou NDK), packaging APK et maintenance d’un second projet |

---

## 3. Architecture recommandée (**Option A : PWA + Pont M06**)

### A. Extension dédiée `plugins/android_deck/` (M01 / M03 / M06)
- **Worker Python persistant** (`android_bridge.py`, protocole [backend-protocol.md](../contracts/backend-protocol.md)) :
  - Sert les assets statiques de la PWA (HTML/JS/CSS + icônes SVG de `studio/icons/` et `backend/icon_themes.py`).
  - Expose un WebSocket local authentifié vers les appareils Android connectés.
  - **Mode USB plug-and-play** : détection optionnelle `adb devices` + `adb reverse tcp:<port> tcp:<port>` → serveur lié exclusivement à `127.0.0.1` (surface réseau nulle, latence minimale, charge simultanée de la tablette).
  - **Mode Wi-Fi LAN (opt-in)** : écoute locale avec appairage par **QR code + jeton PIN** affiché dans Studio.
- **Runtime QML unique** (`AndroidDeckRuntime.qml`, démarré dans `shell.qml`) :
  - Associe chaque appareil (`android:<id>`) à un `DashboardStore` dédié dans `DeckSecondaryStore` (`profiles/<id>/displays/android-<id>.json`, schéma 1 intact).
  - L’appareil apparaît dans le sélecteur d’écran de **Pages et widgets** (édition de la grille adaptée au ratio tablette/mobile, portrait ou paysage).
  - Déclare les besoins actifs dans `core/DashboardRequirements.qml` pour maintenir `DashboardCollectors` actif si nécessaire.

### B. Protocole temps réel & mutualisation M05
- **PC → Android** :
  - `layout_sync` : pages, grille `canvasCols × canvasRows`, widgets de la page active, thème (`design/Tokens.js`).
  - `state_patch` : différentiels throttlés (`obs`, `metrics`, `music`, `audio`, `twitch` stats/chat) filtrés sur les seuls widgets affichés.
- **Android → PC** :
  - `action` : `{type, target, payload}` (`obs.switchScene`, `audio.setVolume`, `audio.mute`, `music.toggle`, `deck.setPage`, etc.) routé vers les **services uniques** de `shell.qml` (zéro duplication).
- **Mutualisation Lot 17** : concevoir une couche commune `ActionBus` / `StateSnapshot` (M05) permet d’alimenter à la fois **Stream Deck** et **Android Deck**.

### C. Expérience Android & couverture widgets par vagues
- Scan du QR code Studio (ou URL locale en USB) → « Ajouter à l’écran d’accueil » (PWA plein écran), **Screen Wake Lock API**, swipe entre pages + Overview, orientation portrait/paysage.
- **Vague 1 (MVP)** : OBS (scènes, grille de scènes, sources, filtres, macros), Audio (mute, volumes PipeWire), Lecteur musique (contrôles + jaquette/titre), Monitoring (cartes/barres/jauges), Horloge/Date/Texte, Navigation.
- **Vague 2** : Chat Twitch, Favoris Twitch (lancement sur le Deck principal), raccourcis système.
- **Hors périmètre PWA** : lecteur vidéo Twitch haute bande passante et Waveform PipeWire temps réel (ou mode télécommande simplifié).
- **Évolution optionnelle** : wrapper Android minimal (TWA/WebView + mDNS) uniquement si des fonctions OS natives (luminosité matérielle, mode kiosque) deviennent nécessaires, sans réécrire l’UI.

---

## 4. Alternative « 100 % identique au XENEON EDGE » (**Option B**)

Pour afficher **exactement les 131 widgets QML** (y compris Twitch vidéo et Waveform) sans réécriture :
- Réutiliser le mode fenêtre (`FloatingWindow`) et le multi-Deck déjà présents, couplés à un profil/assistant dans [plugins/devices/](../../plugins/devices/MODULE_CONTEXT.md) vers une sortie virtuelle + streaming existant (`Sunshine`+`Moonlight` ou `Weylus` via `adb reverse`).
- Effort minimal côté EdgeDeck, mais dépendance externe forte et consommation CPU/batterie plus élevée.

---

## 5. Sécurité, permissions & QA (Arch Linux)

1. **Zéro secret transmis au client Android** : aucun token Twitch, mot de passe OBS ni fichier `0600` ne quitte le PC ; seules des données d’affichage publiques et des IDs d’actions bornées transitent.
2. **Authentification obligatoire en Wi-Fi** : jeton d’appairage par appareil stocké en `0600` dans `profiles/<id>/accounts/android-devices.json`, révocable en 1 clic dans Studio ; mode USB strictement sur `127.0.0.1`.
3. **Dépendances optionnelles & sans root** : `android-tools` (`adb`) optionnel pour l’USB ; aucune permission root ni règle `udev` bloquante requise en Wi-Fi ; dégradation gracieuse si absent.
4. **Tests en sandbox** : testable dans `./scripts/test.sh` par client WebSocket Python simulé (handshake, auth, révocation, `layout_sync`, `state_patch`, `action` → services mockés) sans matériel Android branché.
