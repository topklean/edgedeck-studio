# Roadmap de refonte Tenor & Multiplateforme — EdgeDeck Studio

> Statut : **Cadrage architectural (non engagé sur `main`)** · Prototypage validé sur `feat/weather-tenor` (`weather_worker` Tenor : ~3,1 Mo `RssAnon`, 0 % CPU au repos).

## 1. Objectif & invariants préservés

Refondre progressivement le backend (~19 800 L Python) puis l'hôte d'interface en **Tenor** afin d'obtenir une application **native, légère et multiplateforme (Linux, Windows, macOS)**, tout en conservant strictement les contrats actifs d'EdgeDeck Studio :

- **Schéma 1 (`dashboard.json`)** et **profils autonomes isolés** (`profiles/<id>/`), zéro migration destructive.
- **Contrats M04 (`pluginSettings`)**, **services uniques M05** (zéro duplication de lecteur/worker/collecteur) et **bus d'actions M07** partagé Deck ↔ Stream Deck.
- **Aperçus Studio passifs en direct** (synchronisés sur les services uniques, sans duplication audio/vidéo ni déclenchement d'actions).
- **Localisation intégrale EN/FR** (`i18n/en.js` + `i18n/fr.js`).
- **Stratégie « Strangler Fig »** : l'application reste 100 % fonctionnelle et livrable à chaque phase.

## 2. Diagnostic actuel (verrous perf & multiplateforme)

| Couche | Volume / État actuel | Limite principale |
|---|---|---|
| Backend Python (`backend/`, `modules/`, `plugins/`) | ~19 800 L (~40 scripts), 6–8 workers séparés | ~20–35 Mo RAM privée par worker, dépendance Python + `streamdeck-venv` (`Pillow`/`rsvg`) |
| Musique (`music_*`) | ~6 600 L (SQLite 50K+, waveforms, LUFS, enrichissement) | Scans/waveforms CPU-bound en Python |
| Profils, icônes, transfert, artwork | ~3 500 L | Scripts ponctuels multiples |
| Stream Deck (`streamdeck_*`) | ~1 430 L | Dépend du venv Python + `Pillow` + `rsvg` |
| Caméra (`camera_worker.py`), Twitch, OBS, Monitoring | ~5 100 L cumulés | V4L2/UVC, PipeWire, `/proc`/`/sys`, `ydotool`/`wtype` liés à Linux |
| Frontend (`Quickshell` / Qt 6 QML) | Wayland / layer-shell / Niri | **Verrou n°1** : Quickshell est strictement Linux/Wayland |

## 3. Architecture cible adaptée à Tenor

Le SDK `tenor/` embarque déjà `tenor-web.folio` (HTTP/WebSocket RFC 6455), `tenor-svg.folio`, `tenor-sound.folio`, `tenor-ui.folio`, les threads virtuels, `struct`/`new<soa>`, SIMD (`vector<N, T>`) et le FFI C (`--native-lib`).

| Pilier | Conception cible Tenor | Gain attendu |
|---|---|---|
| **Daemon unique `edgedeck-core`** | 1 exécutable natif regroupant tous les services M05/M06 via threads virtuels | ~15–25 Mo RAM totale (vs 150–250 Mo), démarrage < 50 ms |
| **Bus WebSocket local** | Serveur JSON-RPC + EventBus sur `tenor-web.folio` (`ws://127.0.0.1:<port>`) | 1 connexion pour Deck, écrans secondaires, Studio (et futur client Web/Android) |
| **Couche HAL par OS (FFI C)** | Interfaces Tenor `AudioBackend`, `SystemMetricsBackend`, `CameraBackend`, `HidBackend`, `OsActionsBackend`, `DisplayBackend` (`linux/`, `windows/`, `macos/`) | Cœur métier 100 % portable, drivers OS isolés |
| **Rendu & stockage natifs** | FFI `libsqlite3` (Musique), FFI `libhidapi` + `tenor-svg.folio` (Stream Deck) | Suppression complète de Python, `Pillow`, `rsvg` et `streamdeck-venv` |
| **Plugins M07 sandboxés** | Moteur embarqué `TenorScriptEngine` (`tenor-compiler.folio`) + cache bytecode disque (`CompiledScript.loadSource`) + `ScriptHost` typé | Plugins `.tenor` 100 % multiplateformes sans binaire par OS, quotas RAM/CPU/timeout, isolation d'état par instance |
| **Calcul DSP & métriques** | `struct` (zéro allocation par tick), `new<soa>` et SIMD `vector<8, fp32>` (waveforms, EBU R128 LUFS) | Gains ×10 à ×50 sur scan, waveforms et collecte |

## 4. Roadmap incrémentale (6 phases)

| Phase | Périmètre | Livrable vérifiable | Estimation |
|---|---|---|---|
| **Phase 0 — Socle `edgedeck-core`** | Binaire unique Tenor + serveur WebSocket (`tenor-web.folio`), profils/schéma 1, i18n, intégration du service `weather` existant, socle plugins M07 sur `TenorScriptEngine`, client WS léger dans `shell.qml` | `shell.qml` dialogue avec `edgedeck-core` sans régression | 2–3 sem. |
| **Phase 1 — Services réseau portables** | Portage `obs_stream.py` (`tenor.web.WebSocket`) + Twitch (Helix, favoris, OAuth, IRC Chat) | -3 workers Python ; 100 % Linux/Windows/macOS | 3–4 sem. |
| **Phase 2 — Musique 50K+ & DSP SIMD** | Portage `music_*` (~6 600 L) avec FFI `libsqlite3`, waveforms & LUFS en `struct` + SIMD ; évaluation `tenor-sound.folio` | Plus gros bloc Python éliminé, scans/waveforms natifs | 4–6 sem. |
| **Phase 3 — Stream Deck natif** | Portage `streamdeck_worker` + `streamdeck_config` via FFI `libhidapi` + `tenor-svg.folio` ; HAL `OsActionsBackend` (raccourcis/apps/URLs) | Zéro `streamdeck-venv`, zéro `Pillow`/`rsvg` | 3–4 sem. |
| **Phase 4 — Couche HAL OS** | Backends natifs Linux / Windows / macOS pour `SystemMetrics` (`/proc` · PDH/NVML · `sysctl`), `Audio` (PipeWire · WASAPI · CoreAudio), `Camera` (V4L2 · DirectShow · AVFoundation), `Display` | **0 % Python** dans le runtime EdgeDeck Studio | 5–7 sem. |
| **Phase 5 — UI Multiplateforme** | Sortie de Quickshell selon la voie retenue (voir § 6) | Application exécutable nativement sur Linux, Windows et macOS | 6–10 sem. |

## 5. Moteur de plugins M07 (`TenorScriptEngine`)

- **Répartition des rôles** :
  - **Moteur embarqué (`tenor-compiler.folio`)** : plugins tiers M07, actions personnalisées, macros avancées, connecteurs API/REST et petits widgets distribués en source `.tenor` + `plugin.json` (portable Linux/Windows/macOS sans cross-compilation).
  - **Natif AOT dans `edgedeck-core`** : modules cœur lourds ou bas niveau (Audio DSP/SIMD, Waveform, Caméra V4L2/DirectShow, Stream Deck HID, Monitoring).
- **Garanties runtime** : cache bytecode sur disque (`CompiledScript.loadSource`), budgets stricts (`setTimeoutMs`, `setMemoryLimit`, `setOperationLimit`, `cancel()`), isolation par `ScriptInstance` et capacités exposées par allowlist via `ScriptHost` (API v1 versionnée, permissions déclarées dans le manifeste).

## 6. Choix UI pour la Phase 5 (à trancher en fin de Phase 4)

- **Voie A — Hôte Qt 6 / QML natif sans Quickshell *(recommandée en premier)*** :
  - Wrapper Qt 6 minimal (`QQmlApplicationEngine`) connecté à `edgedeck-core` en WebSocket.
  - Réutilise **~85 % des fichiers `.qml` actuels** (`widgets/`, `studio/`, `design/`, thèmes, gestes) sur Linux, Windows et macOS.
- **Voie B — UI 100 % Tenor (`tenor-ui.folio`) *(cible long terme)*** :
  - Réécriture progressive de l'UI en `tenor-ui.folio` pour un exécutable unique autonome sans dépendance Qt.

## 7. Protocole de validation & premier jalon

- **Build & benchmark** : itération rapide avec `tenorc --fast`, mesures et releases avec `tenorc --opt-level 3`, validation IR et benchmarks A/B via [TenorPerf.tenor](../.agents/skills/tenor-coding/scripts/TenorPerf.tenor) (skill `tenor-coding`).
- **Premier jalon concret** : après fusion de `feat/weather-tenor` dans `main`, prototyper `edgedeck-core` avec **`weather` + `OBS WS v5`** sur WebSocket `tenor-web.folio` pour valider le bus unifié, les threads virtuels et la latence réelle.
