<p align="center"><img src="assets/tray.svg" width="84" alt="EdgeDeck Studio icon"></p>

# EdgeDeck Studio

**Your Linux touchscreen control center.** A customizable dashboard for the Corsair XENEON EDGE (2560 × 720), with a separate Studio editor for configuring pages and widgets from another screen.

[Français](README.fr.md) · [Installation](docs/INSTALLATION.md) · [User guide (FR)](docs/USER_GUIDE.md) · [Roadmap](docs/ROADMAP.md)

**Linux · Wayland · Quickshell · Qt 6 / QML · Python · PipeWire**

> Development status: 0.6.8 is the last accepted baseline; the current 0.6.9 candidate is undergoing runtime qualification. This is not a stable 0.6.9 release. See [development status](DEV_STATE.md).

![System monitoring dashboard (CPU, GPU, memory, network, storage)](docs/images/screenshots/dashboard.webp)

## Features

| Area | What you can do |
|---|---|
| Touch dashboard | Create pages, position and resize widgets, swipe between pages, use the Overview and global drawer. |
| Studio | Edit layouts, widget properties, global settings, drawer contents and Twitch accounts from a separate screen. |
| Audio | Control PipeWire volume and mute, compatible mono/stereo peak meters, fader styles and per-widget routing to existing outputs. Waveform candidate: ten stationary peak-envelope styles (including Winamp-inspired bars/scope, wire mesh and dual neon), configurable audio source, visual gain and animation in Studio (runtime qualification pending). |
| Twitch | Watch live streams, choose quality and latency profiles, zoom/pan, view statistics and chat; browse favorites without starting a stream automatically. |
| Monitoring | Display CPU, GPU, memory, storage, network and other available system metrics. |
| Media | Control external MPRIS players and play local video. |
| Appearance | Eight dashboard themes, independent Studio palette, customizable controls and Studio zoom. |

**New in the 0.6.9 candidate:** organize Twitch favorites into groups, search, sort, filter, switch list/grid, multi-select and reorder. Adjust font size (12–32 px) and presentation per widget in Studio, or open the shared favorites manager directly there. Runtime qualification remains open.

## Visual preview

Real screenshots supplied by the maintainer: Nord dashboard theme and Studio Minimal. The 0.6.9 candidate is still undergoing qualification.

### Deck — navigation and widgets

![Overview of six pages](docs/images/screenshots/overview.webp)

![Twitch player and chat](docs/images/screenshots/twitch-player.webp)

![Global drawer with PipeWire mixer and peak meters](docs/images/screenshots/audio-drawer.webp)

![Twitch favorites grouped in grid view](docs/images/screenshots/twitch-favorites.webp)

### Studio — page editor

![Studio: pages, canvas, catalog and inspector](docs/images/screenshots/studio-pages-and-widgets.webp)

See all nine screenshots in the [complete gallery](docs/images/screenshots/README.md), including theme, drawer and Twitch account settings. The [conceptual illustrations and technical diagrams](docs/images/architecture/README.md) remain separate.

## Getting started

The reference environment is Arch Linux with Niri/Wayland and Quickshell. Install compatible dependencies as described in the [installation guide (FR)](docs/INSTALLATION.md), then:

```bash
git clone https://github.com/topklean/edgedeck-studio.git
cd edgedeck-studio
EDGE_OUTPUT=DP-3 EDGE_STUDIO_OUTPUT=DP-1 EDGE_STUDIO_OPEN=1 ./launch.sh
```

Replace the output names with those of your displays. A new configuration starts with an empty page: add widgets in Studio. Use `./studio.sh` to open Studio and `./overview.sh` to toggle the page overview. Stop the running instance and back up your settings before updating; do not run two versions simultaneously.

## Documentation

Most detailed project documentation is currently in French.

| Topic | Reference |
|---|---|
| Setup and troubleshooting | [Installation](docs/INSTALLATION.md) · [Troubleshooting](docs/TROUBLESHOOTING.md) |
| Using the application | [User guide](docs/USER_GUIDE.md) · [Configuration](docs/CONFIGURATION.md) |
| Features and widget catalog | [Functional specifications](docs/FUNCTIONALITIES.md) |
| Technical design | [Architecture](docs/ARCHITECTURE.md) · [Audio routing](docs/AUDIO_ROUTING.md) · [Design system](docs/DESIGN_SYSTEM.md) |
| Development and contributions | [AGENTS.md](AGENTS.md) · [Development](docs/DEVELOPMENT.md) · [Release process](docs/RELEASE.md) |
| Status and history | [Roadmap](docs/ROADMAP.md) · [Changelog](CHANGELOG.md) · [Development state](DEV_STATE.md) |
| Tests and security | [QA](docs/QA.md) · [Validation results](docs/VALIDATION.txt) · [Security](docs/SECURITY.md) |

## Development checks

```bash
./scripts/test.sh
./scripts/test-release.sh
```

The first command runs non-GUI checks; the strict release gate also requires the applicable Qt and Quickshell checks. A skipped check is not a pass. See [QA](docs/QA.md) for runtime and hardware validation.

GitHub is the source of truth. The [historical README](docs/history/README_LEGACY.md) is preserved for traceability. OBS integration, YouTube and an integrated music player are not current features.
