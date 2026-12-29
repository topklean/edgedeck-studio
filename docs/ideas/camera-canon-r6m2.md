# Idée — Canon EOS R6 Mark II (Contrôle boîtier, HDMI/USB-C & aperçu libérable)

- **Statut** : Analyse exploratoire (non engagée)
- **Référence** : Backlog exploratoire ([IDEAS.md](../IDEAS.md)) — architecture partageable avec [camera-insta360.md](camera-insta360.md)
- **Date** : 2026-12-29 (base `v0.8.2`)
- **Matériel cible** : **Canon EOS R6 Mark II** sous Linux, avec double connectique à évaluer :
  1. **Clean HDMI** (carte d’acquisition USB `/dev/videoX`) + contrôle séparé (**USB-C PTP** ou **Wi-Fi CCAPI**).
  2. **USB-C direct** (mode UVC webcam natif `/dev/videoX` ou mode PTP tethering).

---

## 1. Contrainte matérielle USB-C & scénarios de branchement

Le port USB-C du Canon EOS R6 Mark II est **exclusif entre deux protocoles** :
- **Mode « Appels vidéo / Streaming » (UVC/UAC)** : flux webcam natif `/dev/videoX` (1080p) sous Linux, **mais les commandes PTP (`gphoto2`) sont bloquées** sur ce même câble.
- **Mode « Connexion PC / Prise de vue à distance » (PTP)** : contrôle complet via `libgphoto2`, **mais plus de webcam UVC**.

| Scénario | Flux vidéo | Contrôle boîtier | Intérêt |
|---|---|---|---|
| **A. Clean HDMI + USB-C (PTP)** *(Recommandé studio/stream)* | HDMI propre 4K60 / 1080p60 → carte d’acquisition (`/dev/videoX`) | USB-C → `libgphoto2` (`gphoto2` / `python-gphoto2`) | **Zéro conflit** : contrôle temps réel complet pendant qu’OBS capture la carte HDMI. |
| **B. Clean HDMI + Wi-Fi CCAPI** | HDMI → carte d’acquisition (`/dev/videoX`) | Wi-Fi local → HTTP/JSON (`100 % stdlib Python`) | Un seul câble sur le boîtier, zéro dépendance `gphoto2`. Nécessite CCAPI activé dans le menu réseau du boîtier. |
| **C. USB-C seul (mode UVC)** | USB-C UVC 1080p → `/dev/videoX` | Aucun contrôle PTP par USB (éventuellement Wi-Fi CCAPI si autorisé par le firmware) | Branchement minimal pour tester la vidéo USB-C plug-and-play (aperçu libérable / miroir OBS identique). |

*(Le pipeline tout-PTP `gphoto2 --capture-movie | ffmpeg → v4l2loopback` est volontairement écarté en usage principal : basse résolution/FPS, latence, micro-coupures lors des commandes et dépendance noyau `v4l2loopback`.)*

---

## 2. Capacités & contrôles exposés

Contrairement à une webcam gimbal PTZ, le R6 Mark II expose des **capacités boîtier photo/vidéo** :
- **Exposition** : **ISO**, **Ouverture (`Av`)**, **Vitesse (`Tv`)**, **Correction d’exposition**, **Balance des blancs** (presets + **Kelvin**).
- **Mise au point & Suivi** : bascule **AF / MF**, **Suivi sujet / Yeux** (On/Off), **AF 1-tap** (demi-déclenchement), **Focus manuel pas-à-pas** (proche / loin), *Tap-to-focus* (en Live View CCAPI).
- **Capture** : **Rec Vidéo Start/Stop** (enregistrement interne sur carte SD), **Déclenchement photo**.
- **Télémétrie temps réel** : **batterie %** (ou alimentation secteur), **alerte température boîtier**, **état Rec SD**, **espace carte SD**.
- **Presets EdgeDeck** : rappel en 1 tap d’un jeu complet (`ISO + Av + Tv + Kelvin`, ex. *Stream Jour*, *Stream Soir*, *Plan Produit*).

---

## 3. Gestion du flux vidéo : aperçu de réglage & libération garantie

Un périphérique V4L2 (`/dev/videoX` de la carte d’acquisition HDMI ou du mode UVC USB-C) étant exclusif à un seul programme, on réutilise le même mécanisme anti-conflit que [camera-insta360.md](camera-insta360.md) :

| Mode d’aperçu | Condition d’activation | Comportement |
|---|---|---|
| **1. Flux direct « À la demande »** (`QtMultimedia` `Camera` + `VideoOutput`) | `/dev/videoX` est **libre** (OBS fermé ou source inactive) | **Fermé par défaut**. Clic sur **« Aperçu »** → ouvre le flux local ; clic sur **« Libérer »** → détruit immédiatement la capture (`camera.active = false`) et rend `/dev/videoX` instantanément. |
| **2. Miroir OBS via WebSocket** (`GetSourceScreenshot` sur la connexion OBS v5 existante) | `/dev/videoX` est **déjà occupé par OBS** et une source OBS est liée | Aperçu léger (`5–10 FPS`, ~480p) tiré d’OBS **sans jamais ouvrir `/dev/videoX`**, permettant d’ajuster ISO/Kelvin/Focus **même en plein live**. |
| **3. Live View boîtier (optionnel hors OBS)** | Mode tethering `CCAPI` ou `gphoto2` sans carte HDMI | Flux JPEG direct depuis le boîtier (basse bande passante), libérable au clic. |

**Garde-fous anti-blocage :**
- **Auto-libération** au changement de page, à l’ouverture de l’Overview, en veille ou après un **timeout d’inactivité configurable** (ex. 60 s).
- **Aperçu Studio strictement passif** (jamais d’ouverture de flux vidéo en aperçu Studio).
- **Consommateur unique** arbitré par le service singleton M05.

---

## 4. Architecture technique unifiée (`modules/camera/`, M05 / M06 / M07)

Un socle unique `modules/camera/` peut fédérer **Canon EOS R6 Mark II** et **Insta360 Link** derrière le même contrat de **capacités** :

- **Worker Python isolé M06 (`modules/camera/camera_worker.py`)** conforme à [backend-protocol.md](../contracts/backend-protocol.md), avec deux drivers Canon sélectionnables/testables :
  - **`canon_gphoto2` (USB-C PTP)** : pilotage via `libgphoto2` (`gphoto2` / binding Python), détection USB Canon (`Vendor ID 0x04a9`), coalescing des pas de molette (`~70 ms`).
  - **`canon_ccapi` (Wi-Fi HTTP/JSON)** : 100 % **stdlib Python** (`http.client` / `urllib`), découverte/IP statique, polling d’événements (`/ccapi/ver100/event/polling`), authentification locale si activée (stockée `chmod 0600` dans `profiles/<id>/accounts/`, jamais dans stdout/logs).
- **Service unique M05 (`modules/camera/runtime/CameraService.qml`)** : état temps réel, verrou unique d’aperçu direct/OBS, auto-libération, presets persistés dans `profiles/<id>/cameras.json` (schéma 1 préservé).

---

## 5. Intégration UX (Studio, Deck tactile & Stream Deck)

- **`Périphériques`** *(aucun nouvel onglet dans `StudioHeader`)* :
  - Section **Caméras** : sélection du mode de contrôle (**USB PTP** ou **Wi-Fi CCAPI**), liaison avec le périphérique vidéo `/dev/videoX` (carte HDMI ou UVC) et/ou la source OBS (mode miroir), réglage du timeout d’auto-libération, gestion des presets d’exposition.
- **Widget Deck `camera_control`** (adapté aux capacités Canon) :
  - Zone aperçu repliable/à la demande avec **Aperçu / Libérer** + badge (`Libre` / `Direct` / `Via OBS`).
  - **Triangle d’exposition** (ISO, `Av`, `Tv`) + **Kelvin**, **AF / Suivi yeux** + pas Focus manuel, **Rec SD**, **Presets** 1-tap, badges **Batterie %** et **Température**.
- **Actions M07 (boutons Deck + Stream Deck XL / Stream Deck+)** :
  - **Touches** : `camera_rec_toggle`, `camera_af_trigger`, `camera_eye_tracking_toggle`, `camera_preset_recall`, `camera_shutter_photo`, `camera_preview_release` + retour visuel batterie/température.
  - **Molettes Stream Deck+** (bande tactile `800×100`) : **Molette 1 = ISO**, **Molette 2 = Ouverture (`Av`)**, **Molette 3 = Vitesse (`Tv`)**, **Molette 4 = Kelvin** (clic molette = Auto / Reset).

---

## 6. Prérequis de vérification matérielle & découpage

1. **Vérifications rapides sur la machine cible** :
   - **HDMI + USB-C (PTP)** : boîtier en mode *Connexion PC*, vérifier `lsusb | grep -i canon` et `gphoto2 --auto-detect --list-config`.
   - **Wi-Fi CCAPI** : vérifier dans le menu réseau/Wi-Fi du R6 Mark II si l’entrée *Camera Control API* est déjà présente (sinon, activation unique via l’outil Canon Developer) et tester `GET http://<ip>:8080/ccapi/ver100/deviceinformation`.
   - **USB-C (UVC)** : boîtier en mode *Appels vidéo / Streaming*, vérifier le nœud `/dev/videoX` (`v4l2-ctl --list-devices`) et confirmer si le Wi-Fi CCAPI reste accessible en parallèle.
2. **Lot 1** : socle `modules/camera/` + drivers `canon_gphoto2` (USB PTP) et `canon_ccapi` (Wi-Fi HTTP/JSON) + persistance `cameras.json` + section `Périphériques` + actions M07 (Deck + Stream Deck XL / +).
3. **Lot 2** : widget natif Deck `camera_control` (contrôles exposition/AF/télémétrie + aperçu direct libérable + fallback miroir OBS WebSocket).

---

## 7. Points de vigilance & QA
- **Sécurité** : contrôle strictement local (USB ou LAN Wi-Fi), identifiants CCAPI éventuels en `0600`, aucun secret dans les logs ou commits, jamais de root.
- **Dégradation gracieuse** : si `gphoto2` n’est pas installé sur la machine, le driver `canon_ccapi` (100 % stdlib) et l’aperçu vidéo/miroir OBS restent utilisables sans bloquer EdgeDeck.
- **Tests sandbox** : serveur HTTP CCAPI simulé (`http.server`) et adaptateur `gphoto2` mocké dans `tests/test_camera_canon.py` (parsing capacités, coalescing molettes, verrouillage/libération aperçu, télémétrie batterie/température) ; recette matérielle réelle requise sur la machine cible.
