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

Le dépôt de référence est `https://github.com/topklean/edgedeck-studio.git`. `VERSION` indique `0.8.0`. Vérifier le [statut courant](../DEV_STATE.md) avant utilisation. Une configuration provenant de la branche Waveform nécessite une copie compatible sans le type `audio_waveform` ; conserver son original (voir [dépannage](TROUBLESHOOTING.md#dashboard-vide-après-changement-de-branche)).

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

Après vérification des dépendances ci-dessous :

```bash
EDGE_OUTPUT=DP-3 EDGE_STUDIO_OUTPUT=DP-1 EDGE_STUDIO_OPEN=1 ./launch.sh
```

Adapter les noms de sorties aux écrans réels. Une configuration neuve contient une page vide ; ajouter les widgets dans Studio. Ne pas lancer deux versions en parallèle. Les ZIP de release sont facultatifs ; pour une ancienne archive, respecter ses instructions historiques. Avant essai, sauvegarder également les favoris locaux si nécessaire (voir [configuration](CONFIGURATION.md)) sans partager de données privées ou de jetons OAuth.

Première installation Arch uniquement (commande héritée de la version précédente, à vérifier selon les paquets disponibles sur le poste) :

```bash
sudo pacman -Syu --needed quickshell qt6-multimedia qt6-svg pyside6 streamlink python-websockets python-pillow
```

- `python-pillow` (recommandé) : utilisé pour le redimensionnement et le **détourage automatique** (suppression du fond uni) des visuels de périphériques téléchargés dans le bandeau de *Pages et widgets*, ainsi que pour le rendu matériel Stream Deck.
- `wtype` (optionnel sous Wayland : Niri/Hyprland/Sway) ou `xdotool` (X11) : requis uniquement pour les widgets système *Raccourci clavier* et *Saisie de texte*.

Qt Multimedia 6.10+ requis pour les profils de latence. L'environnement cible rapporté utilise Quickshell 0.3.2 et Qt 6.12.1. Si Quickshell signale une divergence de version de Qt, traiter séparément ce problème de compatibilité des paquets ; ne pas rétrograder le système pour un bug QML. Sur le poste rapporté, paquet officiel `extra/quickshell` 0.3.2-1 compilé avec Qt 6.12.0, système Qt 6.12.1. Vérifier la disponibilité d’une reconstruction officielle et effectuer les mises à jour complètes Arch (`pacman -Syu`) lors d’une fenêtre adaptée. Si nécessaire, reconstruire le paquet officiel selon la procédure Arch, indépendamment du projet ; ne pas masquer l’avertissement. Noctalia partage potentiellement le même binaire. Aucune action système automatisée. Outils optionnels : smartmontools, iputils, bind, iw, iproute2, nvidia-smi, Docker/Podman/libvirt selon les métriques souhaitées. Ne pas exécuter EdgeDeck en root.

## Support Elgato Stream Deck (optionnel, Arch Linux)

EdgeDeck Studio intègre nativement les **Elgato Stream Deck** (**Mini 3×2**, **Original / MK.2 5×3**, **XL 8×4**, **Neo 4×2**, **Stream Deck+ 4×2 + 4 molettes + bande tactile 800×100**). Le **mode virtuel Studio** (onglet *Périphériques* → *Ajouter virtuel*) fonctionne immédiatement **sans aucune dépendance supplémentaire**.

Pour connecter un **boîtier USB physique** sous Arch Linux (aucune modification système n'est faite automatiquement par EdgeDeck) :

### 1. Dépendances système (HID + rendu d'icônes SVG/PNG)

```bash
sudo pacman -Syu --needed hidapi python-pillow librsvg
```

### 2. Bibliothèque Python `streamdeck` dans un environnement virtuel dédié (recommandé)

EdgeDeck Studio détecte automatiquement le venv `~/.local/share/edge-deck-studio/streamdeck-venv` (ou la variable `EDGE_STREAMDECK_PYTHON`) sans polluer le Python système :

```bash
python -m venv ~/.local/share/edge-deck-studio/streamdeck-venv
~/.local/share/edge-deck-studio/streamdeck-venv/bin/pip install --upgrade pip streamdeck pillow
```

### 3. Règle udev pour l'accès USB sans root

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
