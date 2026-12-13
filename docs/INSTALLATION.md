# Installation et retour arrière — v0.5.14

## Installation / mise à jour

Arrêter l'ancienne instance d'EdgeDeck (Quitter dans la tray ou Ctrl+C dans son terminal). Sauvegarder les réglages existants, sans les supprimer :

```bash
cfg="${EDGE_STUDIO_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/edge-deck-studio}"
backup="$cfg/backup-pre-v05131-$(date +%Y%m%d-%H%M%S)"
mkdir -p -m 700 "$backup"
for f in dashboard.json studio.ini; do
    if [ -f "$cfg/$f" ]; then cp -a "$cfg/$f" "$backup/"; fi
done
```

Depuis le dossier parent de l'installation actuelle :

```bash
unzip ~/Downloads/edgedeck-studio-v0.5.14.zip
cd edgedeck-studio-v0.5.14
chmod +x launch.sh studio.sh overview.sh scripts/test.sh scripts/test-module.sh
EDGE_OUTPUT=DP-3 EDGE_STUDIO_OUTPUT=DP-1 EDGE_STUDIO_OPEN=1 ./launch.sh
```

Pour un autre écran, adapter les noms des sorties. Les anciens fichiers utilisateur sont lus automatiquement. La première page d'une configuration neuve est vide. Ne pas lancer deux versions en parallèle. Aucun nouveau paquet ni scope OAuth pour les utilisateurs de la v0.3.0 ; le module natif `QtQuick.Effects` de Qt 6 est utilisé pour désaturer les avatars.

Première installation Arch uniquement (commande héritée de la version précédente, à vérifier selon les paquets disponibles sur le poste) :

```bash
sudo pacman -Syu --needed quickshell qt6-multimedia qt6-svg pyside6 streamlink python-websockets
```

Qt Multimedia 6.10+ requis pour les profils de latence. L'environnement cible rapporté utilise Quickshell 0.3.2 et Qt 6.12.1. Si Quickshell signale une divergence de version de Qt, traiter séparément ce problème de compatibilité des paquets ; ne pas rétrograder le système pour un bug QML. Sur le poste rapporté, paquet officiel `extra/quickshell` 0.3.2-1 compilé avec Qt 6.12.0, système Qt 6.12.1. Vérifier la disponibilité d’une reconstruction officielle et effectuer les mises à jour complètes Arch (`pacman -Syu`) lors d’une fenêtre adaptée. Si nécessaire, reconstruire le paquet officiel selon la procédure Arch, indépendamment du projet ; ne pas masquer l’avertissement. Noctalia partage potentiellement le même binaire. Aucune action système automatisée. Outils optionnels : smartmontools, iputils, bind, iw, iproute2, nvidia-smi, Docker/Podman/libvirt selon les métriques souhaitées. Ne pas exécuter EdgeDeck en root.

## Retour arrière

Arrêter v0.5.14 ; relancer v0.5.13.1 depuis son propre dossier avec les mêmes variables d'environnement. Aucun changement de schéma ni migration à inverser. Si des réglages ont été modifiés depuis la sauvegarde, conserver aussi leur état actuel avant de restaurer les fichiers sauvegardés, uniquement si nécessaire. Ne pas copier des fichiers OAuth dans l'archive du projet et ne pas supprimer la configuration Twitch. Voir [configuration](CONFIGURATION.md) et [dépannage](TROUBLESHOOTING.md).
