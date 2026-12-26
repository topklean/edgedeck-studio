# Référentiel fonctionnel — EdgeDeck Studio (`0.6.10`)

> Version compacte synchronisée avec `core/LayoutCatalog.js` (`130` kinds natifs). Spécification longue archivée : [backup intégral](history/v0.6.10-full-2026-12-26/docs/FUNCTIONALITIES.md).

## 1. Domaines fonctionnels actifs
| Domaine | Périmètre & invariants | Modules clés |
|---|---|---|
| **Dashboard & grille** | Canvas nominal `1280×360` (`2560×720` physique), grille `64×18`, max `32` pages / `128` widgets, pas d’édition `÷2 / 1× / ×2`, aimant, multi-sélection, copier/coller inter-pages, Undo/Redo 10 étapes par profil. | `shell.qml`, `core/DashboardStore.qml`, `core/Layout*.js` |
| **Profils complets** | Profils isolés (`dashboard.json`, `studio.ini`, `playlists/`, `accounts/` `0700` + secrets `0600`), migration M1 non destructive vers « Principal », bascule à chaud B1, sélecteur d’en-tête H2 (`< 1050 px` compact), clonage sélectif, transfert Copier/Déplacer T1 (pages, widgets, Twitch, OBS, playlists, réglages). | `backend/profile*.py`, `core/ProfileManager.qml`, `studio/StudioProfile*.qml` |
| **Studio & catalogue** | 4 onglets natifs (`Pages et widgets`, `Réglages globaux`, `Tiroir`, `Comptes`) + extensions M03 (`Devices`). Catalogue Option A+C (`SplitView` vertical, rail 2 blocs `48 px`, recherche sans accents, cartes/liste dense). Rail Pages rétractable `48 px`, bulles haute visibilité, inspecteur Option B (`StudioFold` + accordéon), scrollbars fines `4–5 px` auto-masquées, export JSON, barre d’état (zoom + sauvegarde). Aperçus strictement passifs. | `studio/*` |
| **Icônes de pages & thèmes** | `pages[].icon` (à droite du titre + rail `48 px`, repli `page.svg`), clic droit immédiat sur la barre d’actions, dialogue modal sélecteur, section *Réglages globaux → Thèmes d’icônes* : pack intégré monochrome (24 SVG), Openclipart Classic (24 SVG CC0 téléchargeables avec prévisualisation), import local dossier/`.zip`. | `backend/icon_themes.py`, `studio/StudioIconTheme*.qml`, `studio/StudioPageIconDialog.qml` |
| **Navigation & gestes** | Swipe horizontal inter-pages (circulaire optionnel, bande supérieure réglable), Vue d’ensemble (Overview) via bouton ou geste 3 doigts, tiroir global haut→bas, arbitrage exclusif des gestes (audio, pan/pinch vidéo, chat, tiroir playlists musique). | `core/Swipe.js`, `core/Overview.js`, `core/Drawer.js`, `shell.qml` |
| **Design & thèmes** | Thèmes sombres + *Arctic Light*, palette Studio indépendante (`StudioPalette.js`), formes/styles globaux boutons, widgets, icônes, réglettes et poignées (`soft-b` inclus), `EdgeRoundedClip`, `font.pixelSize` strictement entiers. | `design/Tokens.js`, `design/*`, `studio/StudioPalette.js` |
| **Audio & Waveform** | PipeWire unique (`AudioService`), mixeur pages & tiroir (ordre/masquage indépendants, vumètres réels pondérés par le volume), routage audio individuel par `audioDeviceId` (`favorites`, `video`, `music_player`), Waveform natif (`audio_waveform`, 10 formes, M04). | `modules/audio/*`, `widgets/AudioMixer.qml` |
| **Lecteur musique local** | `music_player` multi-formats lossy/lossless (`QtMultimedia` isolé), playlists standard (`.m3u`/`.m3u8`/`.pls`/`.xspf`) dans tiroir haut→bas, drag & drop avec ordre sauvegardé par playlist, jaquettes de répertoire, 7 waveforms modernes scrubbables, sync temps réel Deck↔Studio (`musicLibraryRevision`), routage audio individuel. | `backend/music_library.py`, `widgets/MusicPlayer*`, `studio/StudioMusicPlayerProperties.qml` |
| **Monitoring & Système** | Collecteur `monitoring.py`, styles (`auto`, `number`, `ring`, `bar`, `line`, `area`, `bars`, `gauge`, `table`, `status`), couleurs 3 zones (`0–70 / 70–90 / 90–100 %`), simulation éphémère Deck, preset page Monitoring. | `backend/monitoring.py`, `widgets/Monitor*.qml`, `studio/MonitorProperties.qml` |
| **Twitch** | Multi-comptes privés (`twitch-accounts.json` `0600`), favoris affiliés par compte (`favorites-<uid>.json`), import Helix paginé, groupes à 1 niveau + exclusions par ID, sélecteur `twitchAccountId` sur les 9 widgets Twitch, lecteur historique unique (Streamlink/QtMultimedia, pan/pinch), chat EventSub + envoi + réponses + emotes/badges. | `backend/chat*.py`, `backend/twitch*.py`, `backend/favorites*.py`, `modules/twitch/*`, `pages/FavoritesPage.qml` |
| **OBS WebSocket v5** | Connexion persistante unique (`obs.json` `0600`, `auto_reconnect`), 8 widgets (scènes, objets afficher/masquer/basculer, filtres afficher/masquer/basculer, macros séquentielles `ObsMacroRunner`), état déconnecté désaturé + badge. | `backend/obs_*.py`, `core/Obs*.qml`, `widgets/Obs*`, `studio/StudioObs*.qml` |
| **Extensions M03** | Registre hors ligne API 1 (`core/plugin_registry.py`), onglet `Devices` (`plugins/devices/`, EDID/DDC/CI, commandes réversibles 20 s). | `plugins/*`, `studio/StudioTabHost.qml` |

## 2. Catalogue des `130` widgets natifs (`core/LayoutCatalog.js`)
- **CPU (`12`)** : `cpu`, `cpu_core`, `cpu_cores`, `cpu_freq`, `cpu_power`, `load1`, `load5`, `load15`, `cpu_iowait`, `top_cpu`, `temp`, `psi_cpu`
- **RAM (`13`)** : `ram`, `ram_used`, `ram_total`, `ram_available`, `ram_cache`, `ram_buffers`, `swap`, `swap_used`, `swap_total`, `zram_used`, `zram_ratio`, `psi_memory`, `top_ram`
- **GPU (`15`)** : `gpu`, `vram`, `vram_total`, `vram_pct`, `gpu_temp`, `gpu_hotspot`, `gpu_mem_temp`, `gpu_clock`, `gpu_mem_clock`, `gpu_power`, `gpu_fan`, `gpu_fan_pct`, `gpu_encoder`, `gpu_decoder`, `gpu_mem_busy`
- **Stockage (`14`)** : `smart_health`, `ssd_wear`, `smart_temp`, `disk`, `disk_used`, `disk_free`, `disk_total`, `disk_read`, `disk_write`, `disk_iops`, `disk_latency`, `disk_busy`, `disk_temp`, `psi_io`
- **Réseau (`19`)** : `ping`, `jitter`, `packet_loss`, `dns_latency`, `rx`, `tx`, `net_rx_total`, `net_tx_total`, `net_rx_errors`, `net_tx_errors`, `net_rx_drops`, `net_tx_drops`, `net_state`, `net_speed`, `local_ip`, `tcp_connections`, `wifi_signal`, `wifi_ssid`, `wifi_freq`
- **Matériel (`10`)** : `sensor_temp`, `fan_rpm`, `sensor_power`, `sensor_voltage`, `sensor_current`, `liquid_temp`, `pump_rpm`, `battery`, `battery_runtime`, `power_profile`
- **Linux (`11`)** : `uptime`, `hostname`, `kernel`, `distro`, `process_count`, `service_state`, `services_failed`, `journal_errors`, `packages_updates`, `containers`, `vms`
- **Monitoring (`3`)** : `monitor_temperatures`, `monitor_network`, `monitor_storage`
- **Système (`1`)** : `system`
- **Audio (`2`)** : `audio`, `audio_waveform`
- **Twitch (`2`)** : `favorites` *(single)*, `twitch_favorites`
- **Streaming (`8`)** : `twitch` *(single)*, `stream_status`, `chat`, `viewers`, `peak`, `average`, `duration`, `streamtitle`
- **OBS (`8`)** : `obs_scene`, `obs_source_show`, `obs_source_hide`, `obs_source`, `obs_filter_show`, `obs_filter_hide`, `obs_filter_toggle`, `obs_macro`
- **Multimédia (`7`)** : `media_previous`, `media_play`, `media_next`, `media_controls`, `media_info`, `video`, `music_player`
- **Utilitaires (`5`)** : `clock`, `date`, `text`, `group_frame` *(backdrop)*, `image`

## 3. Paramètres de référence (schéma 1)
- **Pages (`pages[]`)** : `pid`, `name` (`<=80`), `icon` (`^[a-z0-9][a-z0-9_-]{0,63}$`, défaut `""`).
- **Widgets (`widgets[]`)** : `wid`, `pid`, `kind`, `gx`, `gy`, `gw`, `gh`, `label`, `titleVAlign`, `path`, `hiddenJson`, `audioOrderJson`, `showInputs/Outputs/Apps`, `fontSize` (`10–80`), `latencyProfile`, `audioDeviceId`, `twitchAccountId`, `waveformPrefs`, `favoritePrefs`, options `monitor*`, `twitchToolbar*`, `pluginSettings` (M04).
- **Globaux (`globalSettings`)** : `swipeThreshold` (`25`), `wrapPages`, `showOverviewButton`, `overviewGesture`, `overviewThreshold` (`32`), `animationPercent` (`100`), `gestureStripHeight` (`18`), `showPageIndicator`, `overlayWidget` (`audio`), `drawerAudioSelection`, `drawerAudioOrder`, `drawerTopFlare`, `drawerShowBorder`, `drawerFlareRadius` (`14`), `buttonShape/Style`, `widgetShape/Style/Opacity`, `iconScale/Color/Weight`, `pageIconTheme` (`builtin`), `sliderTrackWidth/Shape/Style/HandleStyle`, `audioStripWidth` (`0`), `audioPeakMeter` (`true`), `confirmDeletion` (`true`).
