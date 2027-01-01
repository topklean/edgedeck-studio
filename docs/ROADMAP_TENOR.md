# Roadmap de refonte Tenor & Multiplateforme — EdgeDeck Studio

> Statut : **Bascule zéro-Python Linux livrée (`0.8.31`)** · `edgedeck-core` (16 modules Tenor) + hôte natif Qt 6/C++ `edgedeck-desktop` (`hidapi-libusb`, `libpipewire-0.3`, `libsqlite3`, `QSystemTrayIcon`, `Qt6::Svg`) + Web Deck PWA (`/deck`). Mesures réelles `edgedeck-core` : `RssAnon` **`2,36 Mo`** au repos, démarrage `< 1 ms`, latence WS JSON-RPC médiane **`0,043 ms`**, plugin M07 sandboxé **`21–39 µs`**. · **0 processus Python au quotidien**.

## 1. Objectif & invariants préservés

Refondre progressivement le backend (~19 800 L Python) puis l'hôte d'interface en **Tenor** afin d'obtenir une application **native, légère et multiplateforme (Linux, Windows, macOS + Web/tablette)**, tout en conservant strictement les contrats actifs d'EdgeDeck Studio :

- **Schéma 1 (`dashboard.json`)** et **profils autonomes isolés** (`profiles/<id>/`), zéro migration destructive.
- **Contrats M04 (`pluginSettings`)**, **services uniques M05** (zéro duplication de lecteur/worker/collecteur) et **bus d'actions M07** partagé Deck ↔ Stream Deck.
- **Aperçus Studio passifs en direct** (synchronisés sur les services uniques, sans duplication audio/vidéo ni déclenchement d'actions).
- **Localisation intégrale EN/FR** (`i18n/en.js` + `i18n/fr.js`).
- **Stratégie « Strangler Fig »** : l'application reste 100 % fonctionnelle et livrable à chaque phase.

## 2. Vision cible : `edgedeck-core` unifié & multi-surfaces

```text
┌─────────────────────────────────────────────────────────────────────────┐
│               edgedeck-core (1 binaire Tenor --opt-level 3 --compress)  │
│  • Autorité Profils / Schéma 1 / i18n    • Threads virtuels (services)  │
│  • Serveur HTTP + WebSocket (tenor-web)  • Moteur plugins M07 sandboxé  │
│  • SIMD / struct (Audio DSP, Métriques)  • Rendu LCD SVG (tenor-svg)    │
│  ────────────────────────── HAL OS (FFI C) ──────────────────────────   │
│  Linux (PipeWire/V4L2/proc/hidapi) · Windows (WASAPI/KS/PDH) · macOS    │
└───────────────┬──────────────────────┬────────────────────┬─────────────┘
                │ WebSocket JSON-RPC   │ HID natif          │ HTTP + WASM
                ▼                      ▼                    ▼
     Deck + Studio (Qt 6/QML     Stream Deck (Mini,      Client Web/PWA
     sans Quickshell, ou         MK.2, XL, Neo, Plus)    (Tablette / Android
     tenor-ui à terme)                                   = Lot 17)
```

## 3. Cartographie de transformation module par module

| Module actuel | Volume / État actuel | Transformation Tenor | Gain concret |
|---|---|---|---|
| **Profils, Schéma 1, `DashboardStore`** | ~3 500 L Python + QML | Centralisés dans `edgedeck-core` (persistance atomique JSON + diff WebSocket) | Source de vérité unique entre Deck, écrans secondaires et Studio |
| **Météo (`weather_worker`)** | Déjà en Tenor (`feat/weather-tenor`) | Intégré en thread virtuel dans `edgedeck-core` | 0 processus externe, ~3 Mo RAM |
| **OBS WS v5 & Twitch (Helix, IRC, Favoris)** | ~2 430 L Python | `tenor.web.WebSocket` + `HttpClient` + threads virtuels | 100 % portable Linux/Windows/macOS, -3 workers Python |
| **Musique 50K+ (`music_*`)** | ~6 600 L Python | FFI `libsqlite3` + `struct`/`new<soa>` + **SIMD `vector<8, fp32>`** (waveforms & LUFS) + évaluation `tenor-sound.folio` | Scans/waveforms ×10 à ×50, suppression du plus gros bloc Python |
| **Stream Deck (`streamdeck_*`)** | ~1 430 L Python + venv | FFI `libhidapi` + **`tenor-svg.folio`** (rendu LCD) + HAL `OsActionsBackend` | Zéro `streamdeck-venv`, zéro `Pillow`/`rsvg`, identique sur les 3 OS |
| **Plugins M07 (`plugins/*`)** | Scripts Python libres | **`TenorScriptEngine`** (`tenor-compiler.folio`) + cache bytecode disque + `ScriptHost` | Plugins `.tenor` portables sans compilation côté auteur, sandboxés |
| **Monitoring, Audio, Caméra, Écrans** | ~2 650 L Python (Linux-only) | **Couche HAL OS en FFI C** (`linux/`, `windows/`, `macos/`) en `struct` zéro-alloc | **0 % Python** dans le runtime, collecte ultra-légère |
| **Contrats partagés (validation/formatage)** | JS/QML | Compilables en **`--target wasm`** | Réutilisables directement dans le client Web/PWA |

## 4. Moteur de plugins M07 sandboxé (`TenorScriptEngine`)

- **Répartition des rôles** :
  - **Moteur embarqué (`tenor-compiler.folio`)** : plugins tiers M07, actions personnalisées, macros avancées, connecteurs API/REST et petits widgets distribués en source `.tenor` + `plugin.json` (1 seul paquet pour Linux, Windows et macOS).
  - **Natif AOT dans `edgedeck-core`** : modules cœur lourds ou bas niveau (Audio DSP/SIMD, Waveform, Caméra V4L2/DirectShow, Stream Deck HID, Monitoring).
- **Garanties runtime** : cache bytecode sur disque (`CompiledScript.loadSource`), budgets stricts (`setTimeoutMs`, `setMemoryLimit`, `setOperationLimit`, `cancel()`), isolation par `ScriptInstance` et capacités exposées par allowlist via `ScriptHost` (API v1 versionnée, permissions déclarées dans le manifeste).

## 5. Choix UI multiplateforme (sortie de Quickshell)

Le découplage WebSocket (`tenor-web.folio`) rend l'UI interchangeable :

- **Option A — Hôte Qt 6 / QML natif sans Quickshell *(recommandée en premier)*** :
  - Wrapper Qt 6 minimal (~500 L C++/`QQmlApplicationEngine`) connecté à `edgedeck-core` en WebSocket.
  - Réutilise **~85 % des fichiers `.qml` actuels** (`widgets/`, `studio/`, `design/`, thèmes, gestes, lecteur Twitch/vidéo) sur Linux, Windows et macOS.
- **Option B — UI 100 % Tenor (`tenor-ui.folio`) *(cible long terme)*** :
  - Exécutable unique autonome sans Qt ; à engager uniquement après un POC dédié validant drag & drop canvas, zoom, gestes tactiles et vidéo.
- **Option C — Hybride *(la plus rentable)*** :
  - Option A pour le Desktop/Xeneon Edge + **client Web/PWA léger** servi par `edgedeck-core` (`tenor-web.folio` + `--target wasm`) pour utiliser une tablette ou un smartphone Android comme Deck secondaire (couvre le Lot 17 sans appli native dédiée).

## 6. Gains attendus & risques à maîtriser

| Critère | Avant (actuel) | Après (cible Tenor) |
|---|---|---|
| **RAM backend** | ~150–250 Mo (6–8 workers Python + venv) | **~15–25 Mo** (1 daemon natif) |
| **Démarrage backend** | 1–3 s | **< 100 ms** |
| **Dépendances utilisateur** | Python 3, pip, venv, Pillow, rsvg, Quickshell | **Binaire natif compressé (`--compress`)** |
| **Sécurité plugins tiers** | Exécution Python libre | **Sandbox RAM/CPU/timeout + allowlist `ScriptHost`** |
| **OS supportés** | Linux Wayland uniquement | **Linux + Windows + macOS (+ Web/tablette)** |

**Risques & parades :**
- *Évolution du SDK Tenor* → épingler la version SDK (`tenor/`), tests d'intégration et benchmarks A/B systématiques (`TenorPerf.tenor`).
- *FFI C multi-OS* → isoler chaque OS derrière une interface HAL stricte + compilation CI Linux/Windows/macOS.
- *Effet tunnel* → migration **Strangler Fig** par jalons livrables sans casser l'app existante.

## 7. Plan de transformation incrémental (6 jalons)

| Jalon | Périmètre | Livrable vérifiable | État |
|---|---|---|---|
| **Jalon 0 — POC Go/No-Go** | Embryon `edgedeck-core` : `weather` + `OBS WS v5` + serveur WebSocket `tenor-web.folio` + 1 plugin test `TenorScriptEngine` | Mesures réelles : `RssAnon 2,36 Mo`, WS `0,043 ms`, plugin `21 µs` (`loadedFromCache`) — **GO** | **Clos (`0.8.28`)** |
| **Jalon 1 — Socle & Réseau** | Profils/Schéma 1, OBS WS v5 complet (`EventSubscription::All`), Twitch IRC (`TwitchChatModule.tenor`), registre plugins `PluginRegistryModule.tenor` + `TenorScriptEngine` | `obs_stream.py`, `chat.py`, `plugin_registry.py` remplacés par `edgedeck-core` | **Clos (`0.8.31`)** |
| **Jalon 2 — Musique 50K+ & DSP SIMD** | `NativeMusicLibrary` C++ `libsqlite3` + miniatures Qt 512 px (`SHA-256[:24]`) + `MusicDspModule.tenor` SIMD waveforms/LUFS + `MusicLibraryModule.tenor` | `music_worker.py` éliminé du quotidien ; scans/recherches natifs | **Clos (`0.8.31`)** |
| **Jalon 3 — Stream Deck natif** | `NativeStreamDeckHid` C++ (`hidapi-libusb` 250 Hz non-bloquant, `QPainter`/`Qt6::Svg` LCD + touchstrip 800×100, XL + Plus) + `StreamDeckRuntime.qml` | Zéro `streamdeck_worker.py`, zéro `streamdeck-venv` au quotidien | **Clos (`0.8.31`)** |
| **Jalon 4 — Couche HAL OS Linux** | `SystemHalModule.tenor` (`/proc`, `hwmon`, DRM, PipeWire, MPRIS, V4L2) + `PipewirePeakMonitor` C++ (`libpipewire-0.3` dBFS) + porte caméra V4L2 | **0 processus Python** au quotidien sous Linux (repli `EDGE_LEGACY_*=1` conservé) ; portage Windows/macOS en backlog | **Linux clos (`0.8.31`)** |
| **Jalon 5 — Hôte natif & Web Deck** | Hôte natif Qt 6/C++ `edgedeck-desktop` (sans Quickshell), tray natif, lazy-load `StudioWindow` + `trimMemory()`, `./scripts/build-all.sh`, Web Deck PWA `/deck` | Exécutable natif Linux + Web/tablette ; packaging Windows/macOS à venir | **Linux clos (`0.8.31+`)** |

## 8. Protocole de build & mesure

- **Développement** : `tenorc --fast` (itérations rapides) + `tenorc --api "<symbole>"` pour interroger la stdlib.
- **Release & benchmarks** : `tenorc --opt-level 3 --compress` (et `--emit-ll`), audit IR et benchmarks A/B alternés via [TenorPerf.tenor](../.agents/skills/tenor-coding/scripts/TenorPerf.tenor) (skill `tenor-coding`).
