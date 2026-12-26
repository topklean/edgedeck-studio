# Architecture modulaire cible — EdgeDeck Studio

> Synthèse des frontières M01–M06 (lots 0–16 clos, lot 17 reporté). Version longue archivée : [backup intégral](history/v0.6.10-full-2026-12-26/docs/ARCHITECTURE_TARGET.md).

## Objectif
Permettre d’ajouter ou maintenir des extensions (`plugins/<id>/`) de façon locale (reprise ciblée lot 15) sans alourdir `shell.qml`, sans dupliquer les services uniques et sans casser le schéma 1.

## Les 6 frontières (M01–M06)
| Frontière | Rôle | Implémentation actuelle |
|---|---|---|
| **M01 — Registre & manifestes** | Découverte hors ligne des `plugins/*/manifest.json` (API 1), validation stricte sans exécution. | `core/plugin_registry.py`, `plugins/README.md` |
| **M02 — Hôte de widgets** | Résolution/affichage de widgets externes dans un contexte borné, aperçus passifs. | `widgets/WidgetHost.qml`, `core/WidgetContribution.js` |
| **M03 — Onglets Studio** | Découverte unique à l’ouverture Studio, chargement différé (`StudioTabHost.qml`). | `studio/StudioTabs.js`, `studio/StudioTabHost.qml`, pilote `plugins/devices/` |
| **M04 — Paramètres locaux** | Enveloppe `pluginSettings: {version:1, values:{...}}` par `wid/kind` dans schéma 1, règles pures locales. | `core/LayoutPersistence.js`, `DashboardStore.pluginSetting/setPluginSetting` |
| **M05 — Services partagés** | Exposition en lecture/commandes bornées des services uniques (audio, médias, Twitch, OBS) sans duplication. | `shell.qml`, `modules/*` |
| **M06 — Design & Backend** | Tokens/composants `design/` + workers Python isolés JSON-lines (`backend_protocol.py`). | `design/*`, `backend/backend_protocol.py` |

## Règle de périmètre
- **Natifs** : Waveform (`audio_waveform`), Lecteur musique (`music_player`), Twitch, OBS, Monitoring, Profils.
- **Extension pilote M03** : `plugins/devices/` (EDID/DDC/CI, commandes réversibles 20 s).
- **Reprise ciblée** : autorisée uniquement si le changement reste dans `plugins/<id>/` et les contrats publics ; sinon **régime global**.
