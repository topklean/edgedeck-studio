# Idée — Éclairages Wi-Fi (Elgato Key Light & Philips Hue)

- **Statut** : Analyse exploratoire (non engagée)
- **Référence** : Backlog exploratoire ([IDEAS.md](../IDEAS.md))
- **Date** : 2026-12-29 (base `v0.8.2`)
- **Matériel cible** : Elgato Key Light (Key Light, Air, Mini, Neo, Ring Light, Light Strip) & Philips Hue (**Bridge v2** carré blanc, API CLIP v2).

---

## 1. Principes & modèle unifié par capacités

Plutôt que deux intégrations séparées, un module unique **`modules/lights/`** pilote tous les éclairages LAN via un **modèle de capacités dynamiques** (`capabilities`). Chaque cible (lampe individuelle, **pièce/zone Hue**, ou **groupe mixte EdgeDeck**) n’affiche dans l’UI que les contrôles réellement supportés :

| Capacité | Elgato Key Light / Air / Mini / Ring | Elgato Light Strip | Hue White | Hue White Ambiance | Hue Color / Play / Strip | Pièce / Zone Hue |
|---|:---:|:---:|:---:|:---:|:---:|:---:|
| **Allumage (`power`)** | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ (groupé) |
| **Intensité (`brightness` %)** | ✓ (`3–100`) | ✓ | ✓ | ✓ | ✓ | ✓ (groupé) |
| **Température (`colorTemp` K)** | ✓ (`2900–7000 K`) | ✓ | — | ✓ (`2000–6500 K`) | ✓ (`2000–6500 K`) | ✓ (si compatible) |
| **Couleur (`color` RGB/HSV)** | — | ✓ | — | — | ✓ | ✓ (si compatible) |
| **Ambiances / Scènes (`scenes`)** | Presets EdgeDeck | Presets EdgeDeck | Presets | Presets | Presets + Effets Hue | **Scènes natives Hue** + Presets |

- **Adaptation automatique de l’UI** :
  - *Hue White* → ON/OFF + Intensité uniquement.
  - *Key Light / Hue White Ambiance* → + slider Température (`K`, chaud ↔ froid).
  - *Hue Color / Light Strip* → + sélecteur Couleur (+ effets natifs Hue *Bougie*, *Cheminée*, *Prisme*…).
  - *Pièce / Zone Hue* → import automatique des **ambiances natives** du Bridge (*Détente*, *Concentration*, scènes perso et dynamiques).

---

## 2. Architecture technique (M05 / M06 / M07 — zéro dépendance pip obligatoire)

### A. Worker Python isolé M06 (`modules/lights/lights_worker.py`)
Protocole JSON-lines conforme à [backend-protocol.md](../contracts/backend-protocol.md), 100 % **stdlib Python** (`urllib`, `http.client`, `ssl`, `json`) avec 2 drivers :

1. **Driver Elgato (`elgato`)** :
   - API HTTP locale `http://<ip>:9123/elgato/lights` et `/elgato/accessory-info` (sans cloud, sans compte).
   - Découverte mDNS `_elg._tcp.local.` (via `avahi-browse` si présent) + saisie IP manuelle.
   - Polling léger (`3–5 s`) + rafraîchissement immédiat après commande.
2. **Driver Philips Hue (`hue`, API CLIP v2 sur Bridge v2)** :
   - Découverte mDNS `_hue._tcp.local.` + saisie IP manuelle.
   - **Appairage sécurisé 1 clic** : clic *Appairer* dans Studio → appui sur le bouton physique du Bridge → `POST https://<ip>/api` → `hue-application-key` stockée en **`chmod 0600`** dans `profiles/<id>/accounts/hue-bridge.json` (comme Twitch/OBS, jamais dans stdout/logs).
   - **Flux temps réel SSE (`/eventstream/clip/v2`)** : synchronisation instantanée si une lampe est modifiée depuis un téléphone ou un interrupteur mural.
   - **Groupes natifs (`grouped_light`)** : pilotage d’une pièce entière en 1 requête (sans effet « popcorn »).
3. **Throttling / coalescing (`~70 ms`)** : fusionne les variations rapides (indispensable pour les **molettes du Stream Deck+** afin de ne pas saturer le Bridge Hue ni le Wi-Fi des Key Light).

### B. Service unique M05 & persistance par profil (schéma 1 préservé)
- Singleton QML `modules/lights/runtime/LightsService.qml` démarré dans `shell.qml` (zéro duplication de connexions entre Deck, Studio et Stream Deck).
- Persistance dédiée : `profiles/<id>/lights.json` (lampes configurées, groupes mixtes, ambiances EdgeDeck) + `profiles/<id>/accounts/hue-bridge.json` (`0600`), clonés par `backend/profiles.py` sans modifier `dashboard.json`.

---

## 3. Intégration UX (Studio, Stream Deck & Deck tactile)

- **`Périphériques`** *(aucun nouvel onglet dans `StudioHeader`)* :
  - Section **Éclairages Wi-Fi** : scan Elgato, assistant appairage Hue Bridge, ajout IP manuel, liste des lampes/pièces avec badges de capacités, renommage, test live et gestion des **Ambiances EdgeDeck** (bouton *Capturer l’état actuel* permettant de combiner Elgato + Hue dans une même ambiance).
- **Stream Deck (XL / MK.2 / Mini / Neo / +)** :
  - **Touches** : `ON/OFF`, `Intensité +/−/palier`, `Température +/−/palier`, `Couleur`, `Activer une ambiance / scène`, `Tout éteindre` (utilisables en **Multi-actions**, retour visuel live ON/OFF, `%`, `K`, couleur).
  - **Molettes Stream Deck+** (avec affichage live sur la bande tactile `800×100`) :
    - *Intensité* (rotation = `%`, appui = ON/OFF)
    - *Température* (rotation = `K`, appui = ON/OFF)
    - *Ambiances* (rotation = cycle des scènes de la pièce / ambiances, appui = ON/OFF)
- **Deck tactile** :
  - **Boutons simples** (*1 widget = 1 action* via socle plugins M07 `plugins/wifi_lights/`).
  - **Widget natif `light_control`** adaptatif selon les capacités de la cible (ON/OFF, sliders Intensité/Température, pastilles Couleur si `RGB`, grille d’Ambiances en 1 tap, aperçu Studio live lecture seule).

---

## 4. Découpage recommandé

1. **Lot 1** : socle `modules/lights/` (worker M06 `elgato` + `hue` CLIP v2/SSE + coalescing, `LightsService` M05, persistance `lights.json` + `hue-bridge.json` `0600`), section `Périphériques`, actions Stream Deck (touches + molettes Stream Deck+) et boutons Deck M07.
2. **Lot 2** : widget natif Deck tactile `light_control` (sliders, couleurs et ambiances adaptatifs par capacités + aperçu Studio live).

---

## 5. Points de vigilance & QA
- **Sécurité** : réseau local uniquement (aucun cloud), clé Hue en `0600`, aucun secret dans les logs ou commits.
- **Dégradation gracieuse** : si `avahi-browse` est absent ou mDNS bloqué, la saisie IP manuelle reste toujours fonctionnelle ; reconnexion automatique SSE en cas de redémarrage du Bridge.
- **Tests sandbox** : serveurs HTTP locaux simulés (`http.server`) dans `tests/test_lights.py` pour valider découverte, appairage Hue, CLIP v2, Elgato `9123`, coalescing et capacités sans matériel physique.
