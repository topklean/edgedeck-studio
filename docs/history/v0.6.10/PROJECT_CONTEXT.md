# EdgeDeck Studio — v0.6.10

Dashboard tactile Arch Linux/Niri/Wayland/Quickshell, 2560 × 720, canvas logique 1280 × 360. Studio sur autre écran. Qt 6/QML/JS et Python.

## Architecture
shell.qml assemble ; core contient store, catalogue et orchestration ; widgets et pages portent les vues ; modules contient les services spécialisés (certains dossiers sont des cartes documentaires) ; design fournit les composants ; studio configure ; backend collecte. DashboardStore est l’autorité persistante (schéma 1). Layout.js reste la façade.

## Index des modules
- [core](core/MODULE_CONTEXT.md) : Store, catalogue, géométrie, suppression et orchestration des collecteurs.
- [backend](backend/MODULE_CONTEXT.md) : Workers Python, transport et collecte.
- [studio](studio/MODULE_CONTEXT.md) : Configuration, fenêtre et aperçus.
- [design](design/MODULE_CONTEXT.md) : Tokens, composants visuels et thèmes.
- [audio](modules/audio/MODULE_CONTEXT.md) : PipeWire, mixeur et routage.
- [drawer](modules/drawer/MODULE_CONTEXT.md) : Tiroir et commandes audio.
- [monitoring](modules/monitoring/MODULE_CONTEXT.md) : Métriques système et widgets.
- [system](modules/system/MODULE_CONTEXT.md) : Collecte système et intégration du poste.
- [media](modules/media/MODULE_CONTEXT.md) : Lecteurs locaux, MPRIS et sorties audio.
- [navigation](modules/navigation/MODULE_CONTEXT.md) : Swipe, Overview et arbitrage des gestes.
- [twitch](modules/twitch/MODULE_CONTEXT.md) : Favoris, lecture, chat et compte Twitch.

## État et frontières

- Lots 0–16 clos ; lot 17 reporté. Référence 0.6.10, aucune livraison 0.7.0 ; [état et qualification](DEV_STATE.md), [reprise active](docs/REPRISE.md), [roadmap](docs/ROADMAP.md).
- [Waveform](modules/audio/waveform/MODULE_CONTEXT.md) : kind natif, paramètres M04, broker unique ; aucune API audio générique M02.
- [Devices](plugins/devices/MODULE_CONTEXT.md) : onglet M03, écrans natifs, association en mémoire, aucun multi-Deck actif ; complément PR #19 clos sur accord du mainteneur (gate 77, recette matérielle XENEON EDGE acceptée globalement) : singleton au démarrage du shell (`qs.plugins.devices.runtime`, référence QObject partagée avec M03, vue Qt indépendante), lecture portable et commandes matérielles explicites avec confirmation/retour.
- [Twitch](modules/twitch/MODULE_CONTEXT.md) : favoris globaux, préférences par wid, aperçu passif, politique pure derrière Layout/LayoutOptions.
- [Architecture modulaire](docs/ARCHITECTURE_TARGET.md), [contrats M01–M06](docs/contracts/modular-boundaries.md), [registre et commandes API 1](plugins/README.md), [Lab](lab/README.md).
- [Guide des extensions](docs/EXTENSION_DEVELOPMENT.md) et [modèle local](docs/templates/PLUGIN_CONTEXT.md) ; reprendre par contexte/manifeste local si le périmètre est démontré (lot 15), sinon régime global. Aucun allègement des contrôles.

## Références ciblées

- [AGENTS](AGENTS.md), [développement](docs/DEVELOPMENT.md), [release](docs/RELEASE.md), [maintenance documentaire](docs/DOCS_GUIDE.md).
- [Fonctionnalités et catalogue](docs/FUNCTIONALITIES.md), [Design System](docs/DESIGN_SYSTEM.md), [contrats](docs/contracts/INDEX.md), [QA](docs/QA.md), [preuves](docs/VALIDATION.txt).
- [Présentation EN](README.md) · [Présentation FR](README.fr.md) · [Guide utilisateur](docs/USER_GUIDE.md) · [Galerie](docs/images/screenshots/README.md).
- [Archives de modularisation](docs/history/modularisation-0.6.9/README.md) : consultation ciblée uniquement, jamais comme état courant.
