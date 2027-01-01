# Installation, mise à jour Git et retour arrière

## Installation / mise à jour

Arrêter l'ancienne instance d'EdgeDeck (Quitter dans la tray ou Ctrl+C dans son terminal). Sauvegarder les réglages existants, sans les supprimer :

```bash
cfg="${EDGE_STUDIO_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/edge-deck-studio}"
backup="$cfg/backup-pre-update-$(date +%Y%m%d-%H%M%S)"
mkdir -p -m 700 "$backup"
for f in dashboard.json studio.ini streamdecks.json; do
    if [ -f "$cfg/$f" ]; then cp -a "$cfg/$f" "$backup/"; fi
done
```

## Depuis GitHub

Le dépôt de référence est `https://github.com/topklean/edgedeck-studio.git`. Vérifier `VERSION` et le [statut courant](../DEV_STATE.md) avant utilisation. Une configuration provenant de la branche Waveform nécessite une copie compatible sans le type `audio_waveform` ; conserver son original (voir [dépannage](TROUBLESHOOTING.md#dashboard-vide-après-changement-de-branche)).

Première récupération, depuis le dossier parent choisi :

```bash
git clone https://github.com/topklean/edgedeck-studio.git
cd edgedeck-studio
```

Mise à jour d'un clone existant : arrêter l'instance, sauvegarder les réglages, vérifier que l'origine est le dépôt ci-dessus, que la branche active est `main` et que l'arbre de travail est propre. Préserver les modifications locales et traiter toute divergence avant mise à jour.

```bash
git remote get-url origin
git branch --show-current
git status --short
git rev-parse HEAD
# Seulement après vérification :
git pull --ff-only origin main
```

## Compilation et lancement natif (recommandé, sans Quickshell ni Python au quotidien)

EdgeDeck Studio fonctionne désormais avec son hôte natif Qt 6/C++ (`desktop/build/edgedeck-desktop`) et son daemon Tenor (`core/bin/edgedeck-core`), avec **0 processus Python** en fonctionnement quotidien.

### Dépendances système (Arch Linux)

```bash
sudo pacman -Syu --needed cmake pkgconf base-devel qt6-base qt6-declarative qt6-multimedia qt6-svg qt6-websockets hidapi pipewire sqlite
```

- `streamlink` (optionnel) : requis uniquement pour la lecture vidéo Twitch en direct.
- `wtype` (optionnel sous Wayland : Niri/Hyprland/Sway) ou `xdotool` (X11) : requis uniquement pour les widgets système *Raccourci clavier* et *Saisie de texte*.
- Outils optionnels : `smartmontools`, `iputils`, `bind`, `iw`, `iproute2`, `nvidia-smi`, `Docker`/`Podman`/`libvirt` selon les métriques souhaitées. Ne pas exécuter EdgeDeck en root.

### Compilation unifiée (`edgedeck-core` + `edgedeck-desktop`)

```bash
./scripts/build-all.sh           # build rapide (dev)
# ou pour un build optimisé (-O3 + compress) :
./scripts/build-all.sh --release
```

### Lancement

```bash
# Lance automatiquement desktop/build/edgedeck-desktop (avec MALLOC_ARENA_MAX=2) :
./launch.sh

# Démarrage discret dans le tray sans ouvrir la fenêtre Studio (~250–350 Mo RAM économisés) :
./launch.sh --tray

# Repli historique Quickshell (si besoin) :
./launch.sh --quickshell
```

Adapter les noms de sorties aux écrans réels via `EDGE_OUTPUT` / `EDGE_STUDIO_OUTPUT` si nécessaire. Une configuration neuve contient une page vide ; ajouter les widgets dans Studio. Ne pas lancer deux versions en parallèle. Avant essai, sauvegarder également les favoris locaux si nécessaire (voir [configuration](CONFIGURATION.md)) sans partager de données privées ou de jetons OAuth.

## Support Elgato Stream Deck (Arch Linux)

EdgeDeck Studio pilote nativement en C++ (`hidapi-libusb` + `Qt6::Svg`, sans venv Python ni Pillow) les **Elgato Stream Deck** (**Mini 3×2**, **Original / MK.2 5×3**, **XL 8×4**, **Neo 4×2**, **Stream Deck+ 4×2 + 4 molettes + bande tactile 800×100**). Le **mode virtuel Studio** (onglet *Périphériques* → *Ajouter virtuel*) fonctionne immédiatement **sans aucune dépendance supplémentaire**.

Pour connecter un **boîtier USB physique** sous Arch Linux (aucune modification système n'est faite automatiquement par EdgeDeck) :

### 1. Règle udev pour l'accès USB sans root

Créer le fichier `/etc/udev/rules.d/50-elgato.rules` :

```bash
sudo tee /etc/udev/rules.d/50-elgato.rules >/dev/null <<'EOF'
# Elgato Stream Deck (USB + hidraw, accès utilisateur local via uaccess)
SUBSYSTEM=="usb", ATTRS{idVendor}=="0fd9", TAG+="uaccess"
SUBSYSTEM=="hidraw", ATTRS{idVendor}=="0fd9", TAG+="uaccess"
EOF
sudo udevadm control --reload-rules && sudo udevadm trigger
```

Débrancher puis rebrancher le câble USB du Stream Deck. Dans **EdgeDeck Studio**, ouvrir l'onglet **Périphériques** pour vérifier la détection (ou cliquer sur *Scanner*), régler la luminosité et renommer le boîtier, puis configurer les boutons dans **Pages et widgets** via le sélecteur d'appareil.

Pour le dépannage USB/udev et la liste complète des actions disponibles, voir [docs/STREAM_DECK.md](STREAM_DECK.md).

## Retour arrière

Arrêter l'instance, puis relancer l'état précédent identifié par son commit Git, de préférence depuis un worktree ou un dossier distinct, avec les mêmes variables d'environnement. Ne pas réécrire l'historique distant. Vérifier les notes du lot pour la compatibilité des données et les éventuelles migrations ; un retour de code ne restaure pas automatiquement des données modifiées. Si des réglages ont été modifiés depuis la sauvegarde, conserver aussi leur état actuel avant de restaurer les fichiers sauvegardés, uniquement si nécessaire. Ne pas copier des fichiers OAuth dans l'archive du projet et ne pas supprimer la configuration Twitch. Voir [configuration](CONFIGURATION.md) et [dépannage](TROUBLESHOOTING.md).
