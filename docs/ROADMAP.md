# Roadmap — EdgeDeck Studio

> Historique détaillé archivé : [v0.8.1](history/v0.8.1/DEV_STATE.md) · [v0.6.10-full](history/v0.6.10-full-2026-12-26/docs/ROADMAP.md) · [modularisation 0.6.9](history/modularisation-0.6.9/docs/ROADMAP.md).

## Jalons livrés sur `main`
- **0.6.8 – 0.6.11 (clos)** : Twitch multi-comptes/favoris par compte, suite OBS WS v5 (`9` widgets dont `obs_scene_grid`), `group_frame`, refonte Studio (catalogue A+C, inspecteur B, rail Pages `48 px`, icônes de pages + thèmes CC0), jauges audio pondérées, lecteur musique local 50K+ SQLite & enrichissement opt-in, profils complets Lots A+B, multi-Deck parallèle & `Périphériques` 2 colonnes, modularisation lots 0–16.
- **0.7.0 – 0.7.6 (clos)** : multilangue intégral `system`/EN/FR, refonte UX Studio indigo-violet & *Hériter du design global* universel, zoom harmonisé `75–200 %`, aperçus Studio live lecture seule + mode maximisé + 8 sabots interactifs + `WheelHandler` natif, drag & drop `Pages`.
- **0.8.0 – 0.8.11 (clos)** : Elgato Stream Deck (Mini/MK.2/XL/Neo/Plus + virtuels, molettes & bande tactile LCD `800×100`, veille groupée), socle plugins M07 (`actions[]`, `obs_actions`), unification complète Deck ↔ Stream Deck, bandeau produit horizontal `StudioDeviceBar`, recherche/import visuels produit.
- **0.8.12 – 0.8.27 (clos)** : barre d’en-tête Studio centrée (`StudioHeader.qml`), lecteur musical local refondu (Lots A, B & C : ReplayGain/LUFS, pochettes HD + flip 3D, 11 fonds animés audio-réactifs, mini-lecteur Bibliothèque), caméra **Insta360 Link / Link 2 / Link 2C** (V4L2 + UVC XU), widget **Météo & prévisions** (`weather`), explorateur de fichiers natif Tenor (`FileBrowserOverlay`), éditeur de **macros nodal** 3 colonnes (`StudioMacroNodeCanvas.qml`, minimap, cadres, copier/coller).
- **0.8.28 – 0.8.35 (clos)** : bascule complète **zéro-Python au quotidien** — daemon natif Tenor `edgedeck-core` (`24` modules : OBS WS v5, Twitch IRC/EventSub, HAL monitoring, plugins, DSP SIMD, sélecteur `.desktop`, Web Deck `/deck`) + hôte natif C++/Qt 6 `edgedeck-desktop` (Wayland `wlr-layer-shell`, `QSystemTrayIcon`, `libpipewire-0.3` dBFS, `hidapi-hidraw` Stream Deck 250 Hz, `NativeMusicLibrary` SQLite, compte YouTube OAuth 2.0, Stream Deck virtuel `streamdeck_pad`, optimisation RAM `-183 Mo`).
- **0.8.36 – 0.8.39 (clos)** : galerie de widgets modale (~88 %, 59 vignettes PNG, déplaçable), Monitoring HAL v2 (`94` sondes Linux + framework multiplateforme 5 OS Linux/Windows/macOS/BSD/Android + filtrage auto par OS), focus clavier Wayland `OnDemand` sur Deck plein écran & reprise session musicale au démarrage.
- **0.8.40 – 0.8.41 (clos)** : catalogue de **16 thèmes intégrés** (+8 thèmes populaires, 4 thèmes clairs avec détection auto par luminance), **thèmes personnalisés JSON v2** (`themes.json`, couleurs sémantiques, dégradé de fond Deck, préréglages opt-in, éditeur WCAG), **sélecteur de couleur visuel HSV partagé** (7 écrans / 25 champs) & **13 boîtes de dialogue centrées à l’ouverture et déplaçables**.

## Chantiers ouverts & prochaines pistes
- **QA & hygiène technique (`0.8.42+`)** : suite `./scripts/test.sh` 100 % verte, suivi continu de [TECH_DEBT.md](TECH_DEBT.md), qualification matérielle complète (`smoke` Wayland + `tst_AudioRouting.qml` avec matériel audio réel).
- **Éclairages Wi-Fi (Elgato Key Light & Philips Hue)** *(exploratoire cadré : [ideas/wifi-lights.md](ideas/wifi-lights.md))* : découverte LAN, service natif Tenor dans `edgedeck-core`, onglet *Périphériques*, widgets Deck & actions/molettes Stream Deck+.
- **Web Deck PWA v2 / Tablettes Android comme Deck** *(Lot 17 : [ideas/android-deck.md](ideas/android-deck.md))* : rendu des vraies pages et thèmes sur `/deck`, QR code de connexion rapide dans Studio, sécurité session LAN opt-in.
- **Backlog matériel / API** : widget Quota Google Cloud / Gemini API (Option A, ADC), contrôle boîtier **Canon EOS R6 Mark II** ([ideas/camera-canon-r6m2.md](ideas/camera-canon-r6m2.md)).

## Contrat transversal Twitch (invariant)
- Multi-comptes privés (`twitch-accounts.json` `0600`), favoris isolés par compte (`favorites-<uid>.json`), sélection par widget (`twitchAccountId`, auto si 1 seul compte).
- Import Helix manuel paginé sans retrait auto ni désabonnement ; exclusions par ID persistantes ; groupes à 1 niveau (`Non classés` protégé) ; gestion dans `Studio → Comptes → Twitch`.
- Lecteur historique unique (zéro lecture auto à l’import ou dans Studio) ; conservation locale sur erreur API.

## Qualification
Aucune dérogation active. Avant tout refactoring QML structurel : gate compatible `0` ou accord explicite limité ; recette [QA](QA.md) et rollback obligatoires.
