# EdgeDeck Studio — v0.6.9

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

## État et suite
Complément utilisateur 0.6.9 : présentation de la liste réglable dans l’inspecteur, police par wid et gestion globale depuis Studio via le service partagé, distincte de l’aperçu passif. Panneau d’organisation agrandi.
Reprise 0.6.9 : 0.6.8 acceptée globalement par l'utilisateur. Groupes, ordre et mutations restent globaux sous verrou favoris ; widget dédié enrichi, préférences `favoritePrefs` validées et sauvegardées par DashboardStore (schéma 1), aperçu passif. VERSION 0.6.9 : recette R01–R10 acceptée globalement ; clôture lot 1 sur validations cumulées et dérogation QA limitée (gate 77, smoke non exécuté). Stabilisation ciblée effectuée, aucune livraison 0.7.0. Lot 2 clos sur le périmètre documentaire : architecture, dépendances et contrats minimaux définis ; aucune reconduction de dérogation.
v0.6.6 : lectures locales mutualisées et émission JSON commune. v0.6.6.1 : contexte documentaire compact, aucune modification métier. v0.6.7 : validation des échantillons collecteurs et tests de régression. v0.6.8-alpha.1 : état des favoris partagé implémenté, clôture technique sur validations hors interface et Qt utilisateur, smoke SKIP accepté, recette réelle restante ; optimisations et alpha.2 reportées. Voir [état de reprise](DEV_STATE.md). Voir [roadmap](docs/ROADMAP.md).

## Pilote Waveform
- [Contexte local Waveform](modules/audio/waveform/MODULE_CONTEXT.md) : intégration native bornée et réglages M04, broker audio partagé, lot 12 clos sous dérogation limitée (gate 77, validation globale utilisateur). Voir régime de reprise du lot 15 ; Waveform reste natif.

## Pilote Devices
- [Contexte local Devices](plugins/devices/MODULE_CONTEXT.md) : contribution M03, lecture native bornée, association de test en mémoire et diagnostic multi-Deck ; lot 13 clos sous dérogation limitée (gate 77, recette acceptée globalement). Coexistence et qualification croisée acceptées globalement au lot 15. Complément PR #19 clos sur accord du mainteneur (gate 77, recette matérielle XENEON EDGE acceptée globalement) : singleton Devices au démarrage du shell (URI canonique `qs.plugins.devices.runtime`, référence QObject partagée avec M03, module de vue Qt indépendant), lecture portable et commandes matérielles explicites avec confirmation/retour ; voir contexte local et DEV_STATE.

## Validation du parallèle
- Lot 14 clos sous dérogation limitée (PR #15, gate 77, recette acceptée globalement) : régressions Waveform et Devices séparées, intégration dans les deux ordres sans conflit central, test de coexistence avec doubles. Voir [DEV_STATE](DEV_STATE.md) et [QA](docs/QA.md#lot-14--validation-du-parallèle). Aucun changement applicatif, qualification complète réservée au lot 15.

## Qualification transversale
- Lot 15 clos (PR #16) : [matrice de sortie](docs/QA.md#lot-15--qualification-croisée-et-stabilisation), gate 0, FileView, Lab et recette réelle confirmés globalement par le mainteneur. Reprise ciblée active sous conditions, aucune dérogation active.

## Migration historique ciblée
- Lot 16 clos (PR #17, accord global sur candidat gate 77) : [politique de préférences Twitch](modules/twitch/MODULE_CONTEXT.md) séparée du Core, façades et schéma conservés. [Recette](docs/QA.md#lot-16--migration-ciblée-des-préférences-twitch). Aucun nouveau widget ou protocole.

## Extensions internes
- [Registre API 1 et commandes](plugins/README.md), [Lab](lab/README.md), [guide de reprise et frontières publiques](docs/EXTENSION_DEVELOPMENT.md).
- Pour une extension durable, consulter `plugins/<id>/MODULE_CONTEXT.md` et `plugin.json` ; [modèle de contexte](docs/templates/PLUGIN_CONTEXT.md). Aucun pilote actif ajouté au lot 11. Les dépendances et contrats partagés imposent une lecture élargie.
- La reprise limitée à une extension est active depuis le lot 15 uniquement si son périmètre local est démontré. Les règles racine, contrôles Git et exigences de qualification restent obligatoires.

## Références ciblées
[Référentiel fonctionnel et spécifications](docs/FUNCTIONALITIES.md) : inventaire, exigences, catalogue complet et recette transversale, à maintenir à chaque évolution.
[Architecture](docs/ARCHITECTURE.md), [contrats](docs/contracts/INDEX.md), [QA](docs/QA.md), [validation](docs/VALIDATION.txt). [Passation détaillée v0.6.6](docs/history/v0.6.6/PROJECT_CONTEXT.md) conserve les décisions et retours historiques. Ne pas confondre tests hors interface et recette réelle.

[Règles permanentes](AGENTS.md), [développement](docs/DEVELOPMENT.md), [publication Git et release](docs/RELEASE.md), [maintenance documentaire](docs/DOCS_GUIDE.md). Dépôt de référence exclusif : `https://github.com/topklean/edgedeck-studio.git`. La refonte documentaire ne change ni les sources applicatives ni leur qualification.

[Présentation EN](README.md) · [Présentation FR](README.fr.md) · [Guide utilisateur](docs/USER_GUIDE.md) · [Galerie de captures](docs/images/screenshots/README.md) · [README historique](docs/history/README_LEGACY.md).

## Architecture cible (planifiée)
[Modularisation progressive](docs/ARCHITECTURE_TARGET.md), [contrats M01–M06](docs/contracts/modular-boundaries.md) et [lots](docs/ROADMAP.md) : monolithe modulaire, extensions internes, registre et hôtes génériques, services existants. La cartographie et les contrats de conception du lot 2 distinguent l’actuel et la cible. Aucun changement runtime aux lots 0 et 2 ; le [registre hors ligne du lot 3](plugins/README.md) est accepté avec un gate 77 et une dérogation expirée à la clôture, avec injection en mémoire pour Deck (lot 4) et lecture à la première ouverture pour [Studio M03](studio/MODULE_CONTEXT.md) (lot 5 clos sous dérogation, gate 77 et recette M03 non confirmée). Les obligations de reprise globale restent applicables aux changements partagés ou incertains.

Lot 6 clos sous dérogation limitée, persistance additive par instance dans DashboardStore. Voir [Core](core/MODULE_CONTEXT.md) et le [contrat de persistance](docs/contracts/dashboard-schema.md).

Lot 7 M05 clos sous dérogation limitée, gate 77 et recette non confirmée. Demande de lecture portée par la page, disponibilité et validité des profils décidées par le service. Voir [Twitch](modules/twitch/MODULE_CONTEXT.md), [contrat des widgets](docs/contracts/widget-interface.md) et [recette](docs/QA.md).

Lot 8 clos sous dérogation limitée, gate 77 et recette sur poste non confirmée. [Contrat Deck et cible](docs/contracts/deck-target.md) en mémoire, sélection native inchangée. Aucun nouveau Deck actif.

Lot 10 — [Commandes des extensions](plugins/README.md) closes sous dérogation limitée, trois montages PASS et gate 77. [Recette](docs/QA.md).

Lot 9 — [Lab](lab/README.md) pour widget, aperçu ou onglet interne, hors shell de production. Trois montages Quickshell réussis, composants Qt validés après correction du test. Clôture sous dérogation limitée, gate 77.
