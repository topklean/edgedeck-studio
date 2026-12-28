# Idée — Intégration Elgato Stream Deck

- **Statut** : Analyse exploratoire (non engagée)
- **Référence** : Lot 17 ([ROADMAP.md](../ROADMAP.md))
- **Date** : 2026-12-28 (base `v0.7.4`)

---

## 1. Faisabilité & adéquation avec l’architecture

L’architecture modulaire d’EdgeDeck Studio est directement compatible avec l’ajout de périphériques Stream Deck :

- **Services uniques centralisés (M05)** : `shell.qml` expose déjà les commandes et états réactifs sans duplication : OBS WebSocket v5 (`switchObsScene`, `setObsSceneItem`, `toggleObsSourceFilter`, `runObsMacro`), Audio PipeWire (`AudioRoutingService`), Lecteur musique (`MusicService`), Twitch, Métriques (`DashboardCollectors`), et navigation Deck (`nextPage`, `overview`, `studio`).
- **Modularité (M01–M06)** : registre API 1 ([plugins/README.md](../../plugins/README.md)), onglets Studio M03 ([ARCHITECTURE_TARGET.md](../ARCHITECTURE_TARGET.md)), workers Python JSON-lines M06 ([backend-protocol.md](../contracts/backend-protocol.md)).
- **Profils autonomes** : `profiles/<id>/` (`backend/profile_paths.py`, `backend/profiles.py`, `core/ProfileManager.qml`) peut stocker la configuration Stream Deck sans toucher au schéma 1 de `dashboard.json` ([dashboard-schema.md](../contracts/dashboard-schema.md)).
- **Ressources réutilisables** : icônes SVG (`studio/icons/`, `backend/icon_themes.py`), palette (`studio/StudioPalette.js`) et i18n (`en`/`fr`).

### Différence structurelle clé
Contrairement au XENEON EDGE et aux écrans secondaires (framebuffers Wayland/Qt rendus par `core/DeckCanvas.qml`), un Stream Deck est un **périphérique USB HID** qui :
1. émet des événements discrets (appui/relâchement de touche, rotation/clic encodeur, tap/swipe sur touchstrip) ;
2. reçoit des **images bitmap par touche** (JPEG/BMP `72×72` à `120×120` px, ou `800×100` px sur la bande tactile du Stream Deck+) ainsi que la luminosité (`0–100 %`).

Il faut donc un **moteur de rendu de tuiles + pont HID** branché sur les services uniques du Deck, et non un `DeckCanvas.qml`.

---

## 2. Comparatif des stacks techniques

| Option | Stack technique | Adéquation EdgeDeck | Avantages | Limites / contraintes |
|---|---|---|---|---|
| **A. Worker Python HID (Recommandée)** | `python3` + `python-elgato-streamdeck` + `hidapi` (`libhidapi`) + `Pillow` (+ `cairosvg` ou `rsvg-convert` pour les SVG) | **Excellente** (100 % natif M06, même pattern que `obs_stream.py` et `tray.py`) | Zéro nouveau langage/runtime ; couvre toute la gamme (Mini, MK.2, XL, Neo, Plus + encodeurs/touchstrip, Pedal) ; rendu différentiel léger ; testable hors matériel via mock HID | Dépendances externes à installer (`hidapi`, `python-elgato-streamdeck`, `Pillow`) + règle `udev` Linux (accès sans root) |
| **A bis. Hybride QML offscreen + Python HID** | Rendu visuel via Qt/QML (`Item.grabToImage()`) → envoi vers worker Python `hidapi` | **Bonne** (réutilise `design/` et polices Qt) | Rendu fidèle aux thèmes/SVG Qt sans Cairo/Pillow | Overhead GPU/Wayland par touche rafraîchie ; moins adapté aux compteurs fréquents et au headless |
| **B. Worker Rust natif** | Binaire Rust (`elgato-streamdeck` crate + `hidapi` + `image`/`tiny-skia`) en JSON-lines M06 | **Moyenne** (protocole M06 respecté, nouvelle toolchain) | Latence minimale, binaire autonome, adapté aux animations 30+ fps sur touchstrip | Introduit `cargo`/Rust dans un dépôt 100 % QML/JS/Python ; coût de build et maintenance accru |
| **C. Pont vers daemon tiers** | **OpenDeck** ou **StreamController** relié via WebSocket / IPC `edgedeck` | **Faible** | Support matériel étendu (clones Mirabox/Ajazz/Loupedeck) | Double UI, double gestion de profils, synchronisation d’états temps réel (OBS/Audio/Musique) fragile |
| **D. Plugin C++ Qt/QML** | Module QML C++ compilé avec `libhidapi` + `QPainter` | **Déconseillée** | Intégration Qt directe | Rompt le modèle Quickshell pur ; recompilation à chaque montée de version Qt 6 sur Arch Linux |

**Choix recommandé** : **Option A** (worker Python `hidapi` + `python-elgato-streamdeck` + `Pillow`), avec mise en cache PNG des SVG existants (`icon_themes.py` / `studio/icons/`).

---

## 3. Architecture d’intégration proposée

### A. Découpage modulaire (M01 / M03 / M05 / M06)
- **Extension dédiée `plugins/streamdeck/`** (API 1, `manifest.json`, `MODULE_CONTEXT.md`, onglet Studio M03 *Stream Deck*, sur le modèle de [plugins/devices/](../../plugins/devices/MODULE_CONTEXT.md)) pour isoler la logique HID/rendu et permettre la reprise ciblée (lot 15).
- **Worker Python persistant** (`plugins/streamdeck/streamdeck_worker.py`) conforme à [backend-protocol.md](../contracts/backend-protocol.md) (`backend_protocol.emit`, `stdin`/`stdout` JSON-lines) :
  - **Worker → QML** :
    - `devices` : détection hotplug (`serial`, `model`, `cols`, `rows`, `keySize`, `dials`, `hasTouchstrip`, `brightness`).
    - `key_event` : `{serial, key, pressed}` (appui court / appui long géré côté service).
    - `dial_event` / `touch_event` : Stream Deck+ (`delta`, `pressed`, `tap`, `swipe`).
    - `status` / `error` : diagnostic permissions `udev`, déconnexion USB, reprise veille.
  - **QML → Worker** :
    - `set_key` : `{serial, key, label, sublabel, iconPath, bg, fg, accent, badge, state}` (rendu Pillow + cache SHA-1 en mémoire pour ne pousser sur USB que les touches modifiées).
    - `set_touchstrip`, `set_brightness`, `clear`, `rescan`, `shutdown` (extinction propre à `Qt.quit()`).

### B. Service unique & bus d’actions (M05 — zéro duplication)
- Singleton QML (`StreamDeckRuntime.qml`, démarré dans `shell.qml` comme `DeviceRuntime`) :
  - **Actions sortantes** : appels directs aux services uniques existants (OBS scènes/sources/filtres/macros, Audio mute/volume/routage, Musique play/pause/next/prev, changement de page Deck / profil, Overview, Studio, pages/dossiers internes au Stream Deck).
  - **Feedback entrant** : observation réactive de `obs`, `metrics`, `musicPlayerService`, `audioRoutingService`, `dashboard.currentPage` avec mises à jour différentielles throttlées (instantané pour OBS/Audio/Musique, `1–2 Hz` max pour les métriques).
  - **Collecteurs** : déclarer les besoins actifs dans `core/DashboardRequirements.qml` afin que `DashboardCollectors` reste actif si une touche OBS/Monitoring est mappée sans widget écran correspondant.

### C. Persistance & Profils (schéma 1 préservé)
- Fichier dédié par profil : `profiles/<id>/streamdecks.json` (résolu via `backend/profile_paths.py`) :
  - préférences par appareil (`serial` ou modèle générique : luminosité, veille, synchro de page avec le Deck principal) ;
  - pages/dossiers de touches et encodeurs (`actionType`, `params`, `appearance`).
- Intégré au clonage (`backend/profiles.py`) et au transfert (`backend/profile_transfer.py`) sans modifier `dashboard.json`.

### D. Interface Studio
- Vue cohérente avec `DevicesView.qml` et `studio/StudioPalette.js` :
  - **Colonne gauche** : appareils détectés + mode **Stream Deck virtuel / aperçu** hors matériel.
  - **Centre** : grille physique interactive (3×2, 5×3, 8×4, 4×2 + encodeurs/touchstrip) avec aperçu live et navigation pages/dossiers.
  - **Droite** : inspecteur de la touche/encodeur sélectionné (action EdgeDeck, paramètres, sélecteur d’icône réutilisant `icon_themes.py`, couleurs par état).

---

## 4. Points de vigilance & QA

1. **Permissions USB sans `root` (`udev`)** : sous Arch Linux, l’accès HID aux périphériques Elgato (`VID 0x0fd9`) sans privilèges root exige une règle `udev` (ex. `/etc/udev/rules.d/50-elgato.rules` avec `TAG+="uaccess"`). Aucune modification système automatique : fournir la documentation/procédure à valider explicitement par l’utilisateur et un diagnostic `EACCES` clair dans Studio.
2. **Dégradation gracieuse** : si `hidapi`, `python-elgato-streamdeck` ou `Pillow` sont absents, le worker signale l’état indisponible dans l’onglet Studio sans perturber le Deck ni Studio.
3. **Throttling USB** : cache de rendu par hash d’état et fréquence bornée pour le monitoring afin de ne pas saturer le bus USB ni le CPU.
4. **Tests en sandbox** : injecter un périphérique HID factice (`MockStreamDeck`) pour tester hotplug, rendu, routage d’actions, profils et UI Studio offscreen via `./scripts/test.sh` et `qmltestrunner` sans matériel branché.
