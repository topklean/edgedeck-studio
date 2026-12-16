# Architecture cible — modularisation progressive

Décision de cadrage du 16 décembre 2026, lot 0. Ce document décrit une cible, non une implémentation ni une qualification. L'existant reste décrit dans [PROJECT_CONTEXT](../PROJECT_CONTEXT.md), les exigences dans [FUNCTIONALITIES](FUNCTIONALITIES.md), le calendrier dans [ROADMAP](ROADMAP.md).

## Objectif et limites

Monolithe modulaire, dépôt unique, Qt/QML/Quickshell, JavaScript et Python conservés. Réduire les points d'intégration manuels et permettre des développements parallèles sans relire ni modifier tout le projet. Pas de framework graphique universel, gestionnaire de paquets, chargement à chaud, IPC, serveur distant ou pilote propriétaire dans le socle initial. Les extensions sont du code interne de confiance, pas un sandbox pour code tiers.

## Responsabilités

- Core : registre, validation, orchestration, persistance via DashboardStore (schéma 1), cycle de vie.
- Deck : placement, navigation, hébergement et interactions ; aucune logique métier spécifique nouvelle dans l'hôte.
- Studio : hébergement des inspecteurs et onglets, thème, zoom, focus, dialogues ; identifiants stables plutôt qu'indices.
- Extension : fonctionnalité, logique, vue QML et réglages nécessaires ; aucune dépendance au transport ou au matériel. Réutiliser les composants graphiques partagés, sans imposer un renderer universel.
- Services : conserver les services existants, interfaces publiques étroites, collecteurs et lecteurs uniques, activation selon consommateurs ; aperçus passifs sans collecte ni lecture.

## Intégration minimale

Un dossier plugins/<id>/ contient plugin.json et seulement les sources utiles (Widget.qml, Settings.qml, StudioPage.qml, Logic.js, tests, AGENTS.md, DEV_STATE.md, README.md selon besoin). Les dossiers historiques restent en place. Le manifeste déclare id, nom, version, apiVersion, dépendances et contributions widgets/studioTabs. Pour un widget : identifiant stable, vue, réglages facultatifs, catégorie et dimensions. Pour un onglet : identifiant, titre, vue et ordre. Registre déterministe généré et validé, sans catalogue manuel supplémentaire. Rejeter doublons, chemins invalides et incompatibilités ; signaler les erreurs sans perdre les configurations. Les formats exacts seront spécifiés et testés au lot 3, pas figés ici.

Contexte minimal proposé : id, theme, settings, services autorisés, active, preview ; actions et écritures encadrées par l'hôte. Ne pas exposer tout le shell ou le store. Les paramètres génériques par wid (pluginSettings et version de paramètres) sont une piste additive à valider au lot 6. Préserver les anciens champs, IDs et défauts ; aucune migration implicite. Une extension absente ou incompatible conserve ses données et reçoit une représentation de secours. Les réglages globaux restent distincts des préférences individuelles.

## Devices

Distinguer Deck logique et cible physique. Écrans locaux et tactile utilisent les interfaces natives Wayland/Qt ; aucun pilote Corsair spécifique. L'onglet Devices concerne exclusivement les cibles Deck, pas l'inventaire audio, USB ou Bluetooth généraliste. Détection des écrans et association à un Deck comme pilote Studio ; capacités minimales à préciser au lot 8. Multi-Deck effectif à qualifier avant engagement. Stream Deck (HID), Android Wi-Fi/USB (transport réseau ou autre solution à étudier), authentification et rendu distant sont des évolutions ultérieures, non des dépendances du socle. Aucun engagement de compatibilité universelle.

## Développement et validation

Un Lab générique charge une contribution avec doubles de services, mêmes composants et thèmes que le runtime ; aucun accès réel implicite. Commandes envisagées create-plugin, dev-plugin, test-plugin et test-contracts ; elles ne sont pas encore disponibles. Branches/worktrees indépendants dans le même dépôt, PR selon règles existantes. Un changement de contrat partagé est transversal et doit être coordonné ; ne pas modifier silencieusement le Core pour un besoin local.

Les règles de reprise ciblée ne deviennent applicables qu'après qualification du registre, des contrats et des pilotes. Jusqu'alors les lectures globales actuelles restent obligatoires. Après activation explicite : règles racine, état global et lot pertinent, contrat public et contexte local ; élargir si dépendance ou contrat partagé touché. Aucun assouplissement de QA.

Critères : ajouter un widget sans modifier shell.qml ; ajouter un réglage sans modifier DashboardStore.qml ; ajouter un onglet sans modifier StudioWindow.qml ; développer et tester deux extensions isolément et en parallèle ; préserver configurations, services uniques, gestes, navigation, thème, zoom et aperçu passif. Tests ciblés puis intégration globale ; gate QML préalable 0 ou dérogation explicite limitée. Aucun PASS fictif. Migration progressive uniquement sur bénéfice démontré, rollback par revert et sauvegarde si données concernées.

## Reprise

Lire [AGENTS](../AGENTS.md), [DEV_STATE](../DEV_STATE.md) et le lot dans [ROADMAP](ROADMAP.md). Indiquer le lot demandé, vérifier la tête distante, analyser les dépendances, réaliser uniquement le périmètre autorisé, tester, documenter et publier selon [RELEASE](RELEASE.md). Une nouvelle conversation par lot est recommandée ; Git seul fait foi.
