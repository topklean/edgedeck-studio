<p align="center"><img src="assets/tray.svg" width="84" alt="Icône EdgeDeck Studio"></p>

# EdgeDeck Studio

**Ton centre de contrôle tactile sous Linux.** Un dashboard personnalisable pour le Corsair XENEON EDGE (2560 × 720), accompagné de Studio, un éditeur de pages et de widgets utilisable depuis un autre écran.

[English](README.md) · [Installation](docs/INSTALLATION.md) · [Guide utilisateur](docs/USER_GUIDE.md) · [Roadmap](docs/ROADMAP.md)

**Linux · Wayland · Quickshell · Qt 6 / QML · Python · PipeWire**

> État du développement : 0.6.8 est la dernière référence acceptée ; le candidat 0.6.9 est en qualification runtime. Il ne s'agit pas d'une release 0.6.9 stable. Voir [l'état du développement](DEV_STATE.md).

![Dashboard de monitoring (CPU, GPU, mémoire, réseau, stockage)](docs/images/screenshots/dashboard.webp)

## Fonctionnalités

| Domaine | Possibilités |
|---|---|
| Dashboard tactile | Créer des pages, placer et redimensionner les widgets, naviguer par balayage, utiliser l'Overview et le tiroir global. |
| Studio | Configurer les pages, les propriétés des widgets, les réglages globaux, le tiroir et le compte Twitch depuis un autre écran. |
| Audio | Volume et mute PipeWire, vumètres mono/stéréo compatibles, styles de réglettes et routage par widget vers les sorties existantes. Candidat Waveform : dix formes stationnaires animées par les crêtes (barres/scope inspirés de Winamp, ruban maillé et double onde néon), choix de source, sensibilité et animation dans Studio (qualification restante). |
| Twitch | Regarder les directs, choisir qualité et latence, zoomer/déplacer la vidéo, consulter les statistiques et le chat ; parcourir les favoris sans démarrage automatique du flux. |
| Monitoring | Afficher CPU, GPU, mémoire, stockage, réseau et autres métriques système disponibles. |
| Multimédia | Contrôler les lecteurs externes MPRIS et lire les vidéos locales. |
| Apparence | Huit thèmes du dashboard, palette Studio indépendante, commandes personnalisables et zoom de Studio. |

**Nouveautés du candidat 0.6.9 :** organiser les favoris Twitch par groupes, rechercher, trier, filtrer, basculer liste/grille, sélectionner plusieurs chaînes et les réordonner. Régler la police (12–32 px) et la présentation de chaque widget dans Studio ou ouvrir directement le gestionnaire commun. Qualification runtime restante.

## Aperçu visuel

Captures réelles fournies par le mainteneur : dashboard Nord, Studio Minimal. Le candidat 0.6.9 reste en qualification.

### Deck — navigation et widgets

![Vue d’ensemble des six pages](docs/images/screenshots/overview.webp)

![Lecteur Twitch et chat](docs/images/screenshots/twitch-player.webp)

![Tiroir global avec mixeur PipeWire et vumètres](docs/images/screenshots/audio-drawer.webp)

![Favoris Twitch organisés en groupes, vue grille](docs/images/screenshots/twitch-favorites.webp)

### Studio — éditeur de pages

![Studio : pages, aperçu, catalogue et inspecteur](docs/images/screenshots/studio-pages-and-widgets.webp)

Voir les neuf captures dans la [galerie complète](docs/images/screenshots/README.md), notamment les réglages des thèmes, du tiroir et du compte Twitch. Les [illustrations conceptuelles et schémas techniques](docs/images/architecture/README.md) restent séparés.

## Démarrage rapide

L'environnement de référence est Arch Linux avec Niri/Wayland et Quickshell. Installer les dépendances compatibles décrites dans le [guide d'installation](docs/INSTALLATION.md), puis :

```bash
git clone https://github.com/topklean/edgedeck-studio.git
cd edgedeck-studio
EDGE_OUTPUT=DP-3 EDGE_STUDIO_OUTPUT=DP-1 EDGE_STUDIO_OPEN=1 ./launch.sh
```

Adapter les noms des sorties aux écrans réels. Une configuration neuve comporte une page vide : ajouter les widgets depuis Studio. `./studio.sh` ouvre Studio, `./overview.sh` bascule l'Overview. Arrêter l'instance et sauvegarder ses réglages avant une mise à jour ; ne jamais lancer deux versions simultanément.

## Documentation

| Sujet | Référence |
|---|---|
| Installation et dépannage | [Installation](docs/INSTALLATION.md) · [Dépannage](docs/TROUBLESHOOTING.md) |
| Utilisation | [Guide utilisateur](docs/USER_GUIDE.md) · [Configuration](docs/CONFIGURATION.md) |
| Fonctions et catalogue des widgets | [Spécifications fonctionnelles](docs/FUNCTIONALITIES.md) |
| Conception technique | [Architecture](docs/ARCHITECTURE.md) · [Routage audio](docs/AUDIO_ROUTING.md) · [Design System](docs/DESIGN_SYSTEM.md) |
| Développement et contribution | [AGENTS.md](AGENTS.md) · [Développement](docs/DEVELOPMENT.md) · [Livraison](docs/RELEASE.md) |
| État et historique | [Roadmap](docs/ROADMAP.md) · [Changelog](CHANGELOG.md) · [État de développement](DEV_STATE.md) |
| Tests et sécurité | [QA](docs/QA.md) · [Résultats de validation](docs/VALIDATION.txt) · [Sécurité](docs/SECURITY.md) |

## Vérifications de développement

```bash
./scripts/test.sh
./scripts/test-release.sh
```

La première commande exécute les contrôles hors interface ; le gate strict exige également les contrôles Qt et Quickshell applicables. Un contrôle ignoré n'est pas une réussite. Voir [QA](docs/QA.md) pour la recette runtime et matérielle.

GitHub est la source de vérité. [L'ancien README](docs/history/README_LEGACY.md) est conservé pour la traçabilité. OBS, YouTube et le lecteur musical intégré ne sont pas des fonctionnalités actuelles.
