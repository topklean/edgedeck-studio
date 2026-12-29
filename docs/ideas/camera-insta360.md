# Idée — Caméra Insta360 (Link / Link 2 — PTZ, suivi IA & aperçu libérable)

- **Statut** : Implémenté (`v0.8.16`, Lots 1 & 2 livrés sur `main`)
- **Référence** : Backlog exploratoire ([IDEAS.md](../IDEAS.md))
- **Date** : 2026-12-29 (base `v0.8.2`)
- **Matériel cible** : Webcams USB Insta360 série **Link** (`Vendor ID 0x2e1a` : *Link* `0x4c01`, *Link 2* `0x4c04`, *Link 2C* `0x4c05`), contrôlées sous Linux sans logiciel propriétaire ni module noyau additionnel.

---

## 1. Principes & séparation contrôle / flux vidéo

Sous Linux (`uvcvideo`), le verrou exclusif ne porte que sur la **capture vidéo** (`VIDIOC_STREAMON`), **jamais sur les commandes de contrôle** :

- **Contrôles toujours actifs, même quand OBS utilise la caméra** : ouvrir `/dev/videoX` en mode contrôle (`O_RDWR` sans streaming) permet d’envoyer des `ioctl` pendant qu’OBS, Discord ou Zoom capture le flux vidéo.
- **Deux couches de commandes sur le même nœud `/dev/videoX`** :
  1. **V4L2 standard (`VIDIOC_G_CTRL` / `VIDIOC_S_CTRL`)** : Pan, Tilt, Zoom (absolus/relatifs), Focus, Exposition, Balance des blancs, Luminosité/Contraste/Saturation.
  2. **UVC Extension Units (`UVCIOC_CTRL_QUERY`)** — documentées par le SDK Linux `Insta360Develop/Link-SDK` et les implémentations open-source (`Link2Cam`, `linkctl`) :
     - **Suivi IA (AI Tracking)** : On / Off + cadrage (Tête, Buste, Corps entier).
     - **Modes intelligents** : Normal, DeskView, Whiteboard, Overhead.
     - **Mode Privacy / Veille gimbal** (la caméra baisse la tête et masque l’objectif).
     - **Presets de position** : sauvegarde/rappel Pan + Tilt + Zoom + état Tracking stockés côté EdgeDeck (100 % fiables et indépendants du firmware).
- **Modèle par capacités** : adaptation automatique selon le modèle détecté (ex. *Link / Link 2* avec gimbal motorisé vs *Link 2C* en ePTZ numérique).
- **Arbitrage Tracking / PTZ manuel** : une commande Pan/Tilt manuelle désactive ou suspend automatiquement le suivi IA au préalable pour éviter que le gimbal ne lutte contre le réglage manuel.

---

## 2. Gestion du flux vidéo : aperçu de réglage & libération garantie

Un périphérique V4L2 (`/dev/videoX`) étant exclusif à un seul consommateur vidéo, deux modes complémentaires couvrent 100 % des usages sans `v4l2loopback` ni modification système :

| Mode d’aperçu | Condition d’activation | Comportement |
|---|---|---|
| **A. Flux direct « À la demande »** (`QtMultimedia` `Camera` + `VideoOutput`) | `/dev/videoX` est **libre** (OBS fermé ou source inactive) | **Fermé par défaut** (caméra libre). Clic sur **« Aperçu »** → ouvre le flux local pour le réglage. Clic sur **« Libérer »** → désactive immédiatement la capture (`camera.active = false`) et rend `/dev/videoX` instantanément aux autres applications. |
| **B. Miroir OBS via WebSocket** (`GetSourceScreenshot` sur la connexion OBS v5 existante) | `/dev/videoX` est **déjà occupé par OBS** et une source OBS est associée | Affiche un aperçu léger (`5–10 FPS`, ~480p) tiré d’OBS **sans jamais ouvrir `/dev/videoX`**, permettant de régler Pan/Tilt/Tracking **même en plein live**. |

**Garde-fous anti-blocage (mode A) :**
- **Auto-libération** dès le changement de page du Deck, l’ouverture de l’Overview, la mise en veille, ou après un **timeout d’inactivité configurable** (ex. 60 s avec compteur visible).
- **Aperçu Studio strictement passif** : le flux caméra n’est jamais ouvert dans les aperçus Studio (invariant EdgeDeck).
- **Consommateur unique** arbitré par le service singleton (pas de double ouverture si plusieurs widgets coexistent).
- *(Bonus PipeWire)* : si OBS capture la caméra via une source **PipeWire** plutôt que V4L2 direct, le partage multi-clients fonctionne nativement en mode A.

---

## 3. Architecture technique (M05 / M06 / M07 — zéro dépendance externe)

### A. Worker Python isolé M06 (`modules/camera/camera_worker.py`)
Protocole JSON-lines conforme à [backend-protocol.md](../contracts/backend-protocol.md), 100 % **stdlib Python** (`fcntl.ioctl`, `ctypes`, `/sys/class/video4linux`), sans privilèges root :
- Auto-détection USB (`0x2e1a`) et sélection du nœud `VIDEO_CAPTURE` (filtrage du nœud metadata).
- Lecture/écriture V4L2 + UVC XU, détection d’occupation du flux (`EBUSY` / état libre).
- **Coalescing / lissage (`~50–70 ms`)** des mouvements continus (appui maintenu D-pad ou rotation des molettes Stream Deck+).

### B. Service unique M05 & persistance par profil (schéma 1 préservé)
- Singleton QML `modules/camera/runtime/CameraService.qml` démarré dans `shell.qml` (état temps réel, verrou unique d’aperçu direct/OBS, auto-release, gestion des presets).
- Persistance dédiée : `profiles/<id>/cameras.json` (caméras configurées, source OBS associée, presets nommés, délai d’auto-libération), cloné par `backend/profiles.py` sans modifier `dashboard.json`.

---

## 4. Intégration UX (Studio, Deck tactile & Stream Deck)

- **`Périphériques`** *(aucun nouvel onglet dans `StudioHeader`)* :
  - Section **Caméras** : détection auto Insta360, modèle et capacités, indicateur `Libre` / `Aperçu direct` / `Occupée`, association optionnelle d’une source OBS (mode miroir), réglage du délai d’auto-libération et gestion des presets nommés (*Face*, *Bureau*, *Plan large*…).
- **Widget Deck `camera_control`** :
  - Zone aperçu repliable/à la demande avec boutons **Aperçu / Libérer** et badge d’état (`Libre` / `Direct` / `Via OBS` + timer).
  - **D-pad Pan / Tilt** (appui court = pas, appui maintenu = mouvement continu), bouton **Centrer**, contrôle **Zoom**.
  - **Toggles rapides** : Suivi IA (On/Off + cadrage), Mode Privacy, Modes (*Normal* / *DeskView* / *Whiteboard*).
  - **Boutons Presets** (rappel en 1 tap).
- **Actions M07 (boutons Deck + Stream Deck XL / Stream Deck+)** :
  - **Touches** : `camera_tracking_toggle` (retour d’état live), `camera_privacy_toggle`, `camera_preset_recall`, `camera_ptz_step`, `camera_mode_set`, `camera_preview_release`.
  - **Molettes Stream Deck+** (bande tactile `800×100`) : Pan, Tilt, Zoom (clic molette = Centrer ou Toggle Tracking).

---

## 5. Découpage recommandé & points à valider sur matériel

1. **Prérequis matériel** : relever `lsusb` + `v4l2-ctl --list-ctrls` sur la caméra cible pour confirmer le PID exact et les sélecteurs UVC XU (AI Tracking, cadrage, modes, privacy).
2. **Lot 1** : socle `modules/camera/` (worker M06 V4L2 + UVC XU + coalescing, `CameraService` M05, persistance `cameras.json`), section `Périphériques`, actions M07 (boutons Deck + touches/molettes Stream Deck).
3. **Lot 2** : widget natif Deck `camera_control` (D-pad PTZ, presets, toggles + aperçu direct à la demande avec auto-libération + fallback miroir OBS WebSocket).

---

## 6. Points de vigilance & QA
- **Sécurité & permissions** : accès utilisateur standard `/dev/video*` (`uaccess` / groupe `video`), jamais de root, aucun flux vidéo ouvert silencieusement.
- **Tests sandbox** : backend V4L2/XU simulé dans `tests/test_camera.py` (parsing `/sys/class/video4linux`, payloads XU, coalescing, verrouillage/libération, arbitrage Tracking vs PTZ manuel) sans caméra physique ; validation réelle requise sur la machine cible.
