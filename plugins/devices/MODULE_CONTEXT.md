# Contexte local — Devices

## Identité et responsabilité

- Extension interne `devices`, version `1.0.0`, API 1, [manifeste](plugin.json), onglet stable `devices` (ordre 10 après les natifs). Aucun `kind` widget.
- Couvre F02.10 et F12.09 : reconnaissance matérielle XENEON EDGE, caractéristiques réelles multi-backends, association en mémoire du Deck logique `primary`, diagnostic conservateur des préconditions multi-Deck et réglages affichage/DDC/CI réversibles avec confirmation 20 s.
- Architecture isolée :
  - [runtime/DeviceRuntime.qml](runtime/DeviceRuntime.qml) (singleton `qs.plugins.devices.runtime`, [qmldir](runtime/qmldir)) : démarré par `shell.qml` (exception M03 autorisée), sérialise découverte (`device_probe.py`) et transactions (`device_apply.py`).
  - [StudioPage.qml](StudioPage.qml) : consomme `DeviceRuntime.instance`, annule toute confirmation si inactif, reste passif en Lab (`EDGE_LAB`).
  - [DevicesView.qml](DevicesView.qml) & [Devices.js](Devices.js) : vue Qt pure ([qmldir](qmldir) n’exporte que `DevicesView` pour `QtTest` sans Quickshell).

## Dépendances publiques

| Fournisseur | Contrat public | Usage | Limite |
|---|---|---|---|
| Core | [M01](../../docs/contracts/modular-boundaries.md#m01--registre-et-identités) | Manifeste découvert par le registre | Aucun enregistrement manuel |
| Studio | [M03](../../docs/contracts/modular-boundaries.md#m03--core--studio--contributions) | `studioContext`, Loader différé | Aucune référence au store ou à la fenêtre |
| Core | [Deck/cible](../../docs/contracts/deck-target.md) | `resolveDeck("primary", outputName, screens)` en mémoire | Pas de mutation du shell ; nom exact |
| Qt/Quickshell | `Quickshell.screens`, `Quickshell.env` | Lecture noms, dimensions, modèle, série, échelle, DPI | Aucun handle transmis à la vue ; tactile inconnu |
| Système (autorisé) | Qt, DRM/EDID, DDC/CI, Niri, wlroots, Hyprland, KScreen, XRandR | `device_probe.py` / `device_apply.py` (un processus à la fois, commandes fixes sans shell ni `sudo`) | Aucun polling, aucun fichier de config modifié ; Lab passif |
| Design / Studio | [M06](../../docs/contracts/modular-boundaries.md#m06--frontière-backend-et-design-commun) | Tokens, `EdgeSurface`, `StudioButton`, `StudioSlider`, palette injectée | Pas de palette concurrente ni double zoom |

## Comportement et invariants

- **Découverte & portabilité** : scan au démarrage du shell + changement d’identité Qt + relance manuelle (debounce 180 ms, garde 55 s, annulé si périmé, suspendu pendant transaction). Noms exacts prioritaires, rapprochement uniquement sur modèle Edge + série textuelle unique (aucune inférence géométrique). Outils absents = repli propre sur Qt/DRM/DDC.
- **Transactions réelles (confirmation 20 s)** : `device_apply.py` revérifie connecteur, série, modèle, backend et capacités avant écriture ; entrée vidéo `0x60` en lecture seule. Après commande + relecture, confirmation explicite « Conserver » 20 s ; annulation/timeout/fermeture d’onglet tente une restauration vérifiée sur même identité/état (refus si connecteur réutilisé). Aucun réglage automatique au démarrage, aucune écriture `dashboard.json`/`studio.ini`/Niri.
- **UI** : 4 sections (Identification, Caractéristiques, Affichage réel, Réglages matériels réels) + association/diagnostic ; boutons ≥ 44 px (carte association ≥ 64 px) ; demandes refusées si vue inactive.
- **Point technique connu** : 5 `SyntaxWarning` Python 3.14 (PEP 765) non bloquants dans `device_apply.py` (lignes 193–202).

## Validation et archives

- `python3 -m unittest discover -s tests -p 'test_device*.py'`
- `node tests/test_devices.js` · `python3 scripts/test-devices-runtime.py`
- `./scripts/test-plugin devices --static` · `./scripts/test-plugin devices` · [tst_DevicesView.qml](../../tests/qml/tst_DevicesView.qml)
- Historique complet PR #14 / PR #19 : [archive v0.6.10](../../docs/history/v0.6.10/plugins/devices/MODULE_CONTEXT.md).
