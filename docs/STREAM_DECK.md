# Elgato Stream Deck — Guide d’installation (Arch Linux)

EdgeDeck Studio intègre le support des **Elgato Stream Deck** (Mini `3×2`, Original/MK.2 `5×3`, XL `8×4`, Neo `4×2`, **Stream Deck+** `4×2` + 4 molettes rotatives + bande tactile LCD `800×100`) fonctionnant :
- **sans aucune dépendance supplémentaire** en **mode aperçu virtuel** dans Studio ;
- avec un ou plusieurs appareils USB physiques simultanés via le worker Python M06 (`modules/streamdeck/streamdeck_worker.py`).

## 1. Prérequis système (Arch Linux)

```bash
sudo pacman -S --needed hidapi librsvg python-pillow
```

## 2. Librairie `python-elgato-streamdeck`

Deux options au choix :

### Option recommandée — Environnement virtuel dédié (détecté automatiquement)
EdgeDeck Studio détecte automatiquement `~/.local/share/edge-deck-studio/streamdeck-venv/bin/python` au lancement du worker (surchargeable via `EDGE_STREAMDECK_PYTHON`) :

```bash
python3 -m venv --system-site-packages ~/.local/share/edge-deck-studio/streamdeck-venv
~/.local/share/edge-deck-studio/streamdeck-venv/bin/pip install streamdeck pillow
```

### Alternative — Python système (AUR)
Installer `python-elgato-streamdeck` depuis l’AUR (avec `hidapi` et `python-pillow` installés via `pacman`).

## 3. Règle `udev` (accès USB sans `root`)

EdgeDeck Studio **ne modifie jamais** les fichiers système automatiquement. Pour autoriser votre session utilisateur à ouvrir un périphérique Elgato (`VID 0x0fd9`), créez `/etc/udev/rules.d/50-elgato.rules` :

```udev
# Elgato Stream Deck (accès utilisateur sans root)
SUBSYSTEM=="usb", ATTRS{idVendor}=="0fd9", TAG+="uaccess"
SUBSYSTEM=="hidraw", ATTRS{idVendor}=="0fd9", TAG+="uaccess"
```

Puis rechargez les règles et rebranchez le Stream Deck :

```bash
sudo udevadm control --reload-rules
sudo udevadm trigger
```

## 4. Persistance & Profils

La configuration des appareils, touches et molettes est stockée par profil dans :
- `~/.config/edge-deck-studio/profiles/<id>/streamdecks.json` (touches, pages, molettes)
- `~/.config/edge-deck-studio/profiles/<id>/macros.json` (macros partagées Deck ↔ Stream Deck)

Elle est automatiquement clonée avec les profils et ne modifie pas le schéma 1 de `dashboard.json`.

## 5. Widgets, macros & apparence intégrés (v0.8.6)

- **Rendu matériel & édition Studio** : les touches et zones de bande tactile non configurées sont affichées en **noir pur `#000000`** sur le matériel physique (`set_key_image(key, None)`). Chaque widget (Deck comme Stream Deck) partage la même bibliothèque sans préfixe redondant, la même carte d’identité dans l’inspecteur, les mêmes réglages d’apparence (couleur de fond complète inactif/actif, image de fond & icône inactif/actif `.png`/`.jpg`/`.webp`/`.svg`, « Masquer le titre ») et le clic librairie non destructif (toast centré en surimpression ; remplacement par drag & drop).

- **Macros partagées (`Macro` & `Macro bascule`)** : stockées par profil dans `macros.json` et éditables à l’identique depuis le Deck ou le Stream Deck (`+ Action`, `+ Pause`, `Aller-retour source OBS`, presets durée, suivi live `STOP` + chrono et annulation au 2e clic).
- **Stream Deck (touches)** : navigation (`Page`, `Précédente`, `Suivante`, `Accueil`, `Retour`, `Dossier` avec bouton Retour auto, `Numéro de page`), changement de profil EdgeDeck, luminosité (`+` / `−` / palier ou cycle), veille écran LCD (cet appareil ou **tous les Stream Deck** avec **réveil groupé** au premier appui sur n’importe quel appareil), `Minuterie` live, `Horloge / Date` live, `Séparateur`.
- **Stream Deck+ (4 molettes & bande tactile `800×100`)** : Volume audio PipeWire (`audio_volume`), Volume source OBS (`obs_input_volume`), Luminosité Stream Deck (`sd_brightness`), Pages Stream Deck (`sd_page_step`), Pages EdgeDeck (`deck_page_step`), Volume / piste musique (`music_volume_track`) — avec appui molette, tap sur la bande tactile et glissement gauche/droite pour changer de page.
- **OBS Studio** (`plugins/obs_actions/plugin.json`, partagées Stream Deck & Deck) : scènes, sources, filtres, macros, Stream ON/OFF, Enregistrement ON/OFF & Pause, Replay Buffer ON/OFF & Sauvegarde, Caméra virtuelle, Mode Studio & Transition, Scène d’aperçu, Collection de scènes, Profil OBS, Mute & Volume audio OBS, Contrôle média, Capture d’écran, Chapitre d’enregistrement et Reconnexion WebSocket.
- **Système (OS)** (`modules/streamdeck/streamdeck_sysaction.py`) : raccourcis clavier, bascule de raccourci, saisie de texte, ouverture d’application/fichier, ouverture d’URL, commande shell.  
  *Note Wayland (Niri/Hyprland/Sway)* : installez `wtype` (`sudo pacman -S wtype`) pour l’envoi de raccourcis clavier et la saisie de texte (ou `xdotool` sous X11).
