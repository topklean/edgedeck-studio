# Fiche de reprise active — EdgeDeck Studio

> Fiche vivante mise à jour à chaque avancée, en cohérence avec [AGENTS.md](../AGENTS.md), [DEV_STATE.md](../DEV_STATE.md) et [VALIDATION.txt](VALIDATION.txt). Historique antérieur complet archivé dans [docs/history/v0.6.10/docs/REPRISE.md](history/v0.6.10/docs/REPRISE.md).

## 1. Référence courante

- **Dépôt exclusif** : `https://github.com/topklean/edgedeck-studio` (`git@github.com:topklean/edgedeck-studio.git`)
- **Branche `main`** : fusion `feat/music-player-widget` (base `ee0f418`, candidat `7d05e52`) · **`VERSION`** : `0.6.10` (tag historique `v0.6.9-modularisation.1` `672ea6c` conservé ; aucun tag `0.6.10`, aucune livraison `0.7.0`)
- **Dérogations actives** : **aucune** (toutes les dérogations locales des lots clos ont expiré à la fusion)
- **Régime de reprise** : reprise ciblée lot 15 uniquement sur périmètre local démontré ; **régime global** pour tout changement partagé ou nouveau widget natif.

## 2. Synthèse des livraisons récentes sur `main` (`0.6.10`)

| Date | Lot / branche | Fusion `main` | Contenu clé |
|---|---|---|---|
| 2026-12-24 | `feature/obs-filters-sources` (`0.6.10`) | `87341b6` / `7f09180` | Passage `0.6.10`, 8 widgets OBS (scènes, objets, filtres, macros sur socket unique), cadre arrière-plan `group_frame`, `titleVAlign`, switch titre en `Général` |
| 2026-12-25 | `fix/page-drag-skip-origin` | `7130c78` | Drag pages conservant ombre source vide, jauge semi-circulaire non tronquée, simulation éphémère sur le Deck, transitions couleurs 3 zones (`0–70 / 70–90 / 90–100 %`) |
| 2026-12-25 | `style/inspector-fold-option-b` | `fe0f69d` | Inspecteur Option B (`StudioFold` pilule + guide vertical `2 px`), barre d’icônes unifiée + mode accordéon (`inspectorAutoCollapse`), focus clavier après ajout/copie/collage |
| 2026-12-25 | `feature/twitch-multi-account` | `f7b722c` | Multi-comptes Twitch (`twitch-accounts.json`), favoris affiliés par compte (`favorites-<uid>.json`) déplacés dans `Comptes → Twitch`, sélecteur compte sur les 9 widgets Twitch, export JSON (`GlobalSettings`), barre d’état séparée (résolution, grille, aimant, repli auto, statut d’enregistrement 3 états) |
| 2026-12-25 | `style/catalog-rail-split` | `6d3627a` | Catalogue widgets Option A (rail 2 blocs rétractable, recherche sans accents, cartes `52 px` / liste dense `34 px`) + Option C (`SplitView` vertical, repli `38 px`, cadre aperçu uniforme `8 px`), scrollbars fines `4–5 px` auto-masquées avec gouttière dédiée (`Pages`, `Catalogue`, `Inspecteur`, `Tiroir`, `Devices`), zoom en barre d’état et icône `minimize-tray.svg` |
| 2026-12-25 | `feat/audio-meter-follow-volume` | `ee0f418` | Pondération temps réel de toutes les jauges de son (`AudioMixer` Deck/tiroir, `AudioWaveformWidget`, `StudioAudioPreview`) par le réglage de volume (`AudioLogic.peakValues(..., volume)` / `scalePeaks`) |
| 2026-12-26 | `feat/music-player-widget` | fusion `--no-ff` (`7d05e52`) | Widget natif `music_player` (« Lecteur de musique ») multi-formats lossy/lossless, playlists standard (`.m3u`/`.m3u8`/`.pls`/`.xspf`), tiroir haut→bas calqué sur Twitch, drag & drop avec ordre sauvegardé par playlist, sync temps réel Deck↔Studio, jaquettes de répertoire, 7 waveforms modernes scrubbables, séparateur Twitch et routage audio individuel |

## 3. État des validations (dernier état `7d05e52`)

- **Conteneur / environnement isolé** (Python 3.14.10, Node.js v26.15.1, Quickshell Qt 6.12.1 offscreen, Bash, Git ; `qmllint`, `qmltestrunner`, `sway` absents) :
  - Python : **PASS (`243/243`)** (dont `test_music_library.py` ; 5 `SyntaxWarning` Python 3.14 préexistants sur `plugins/devices/device_apply.py`).
  - JS périmètre actif (`test_music_player` `161` assertions, `test_studio_catalog`, `test_tab_geometry`, `test_studio_minimal`, `test_favorites_view`, `test_widget_drawer`, `test_audio_peak_meter`, `test_waveform`, `test_devices`, `test_zoom_wheel`, `test_layout`, `test_monitor_options`) : **PASS**.
  - Bash / AST / JSON / SVG / `./scripts/test-plugin devices --static` / Quickshell offscreen (`MusicPlayerWidget`, `StudioMusicPlayerProperties`, suppression `.m3u8` live) : **PASS**.
  - `./scripts/test.sh` global : **FAIL** sur 10 suites JS préexistantes sur `main` (`test_audio_persistence`, `test_audio_routing`, `test_canvas_drag`, `test_dashboard_collectors`, `test_deletion`, `test_layout_persistence`/`test_store_settings` `EACCES /tmp`, `test_module_architecture`, `test_studio_theme`, `test_twitch_chat_controller`).
- **Machine cible mainteneur** : tests visuels/runtime conduits sur `./launch.sh` avant chaque accord de fusion ; aucun journal automatisé Qt6/Quickshell (`lint`, `components`, `smoke`, gate `0`) communiqué depuis `0.6.10`.

## 4. Prochaines pistes ouvertes (sur demande explicite uniquement)

1. **Qualification complète machine cible / `0.7.0`** : `python3 scripts/test-qml.py lint|components`, `./scripts/test-release.sh`, réalignement des 10 suites JS préexistantes et des 5 `SyntaxWarning` Python 3.14 dans [device_apply.py](../plugins/devices/device_apply.py).
2. **Widget quota Google Cloud / Gemini API (cadrage Option A verrouillé, non démarré)** : API REST officielles `cloudquotas.googleapis.com` / `cloudbilling.googleapis.com` (`generativelanguage` & `aiplatform`), authentification ADC (`gcloud auth application-default`, aucun nouvel OAuth ni secret dans `dashboard.json`), `kind` natif en régime global, aperçu Studio passif.
