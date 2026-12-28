# Elgato Stream Deck — Guide d’installation (Arch Linux)

EdgeDeck Studio intègre un onglet **Stream Deck** (Mini `3×2`, Original/MK.2 `5×3`, XL `8×4`, Neo `4×2`) fonctionnant :
- **sans aucune dépendance supplémentaire** en **mode aperçu virtuel** dans Studio ;
- avec un appareil USB physique via le worker Python M06 (`modules/streamdeck/streamdeck_worker.py`).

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

La configuration des appareils et des touches est stockée par profil dans :
`~/.config/edge-deck-studio/profiles/<id>/streamdecks.json`

Elle est automatiquement clonée avec les profils et ne modifie pas le schéma 1 de `dashboard.json`.
