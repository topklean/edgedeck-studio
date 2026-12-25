# Module backend

## Responsabilité
Workers Python, transport et collecte.

## Points d’entrée
collector.py, monitoring.py, system_io.py, backend_protocol.py, twitch_transport.py, chat_auth.py. Rechercher les symboles dans les sources si nécessaire.

## Invariants
CLI et JSON-lines stables ; workers non importés comme services ; verrous et secrets préservés ; relais local confidentiel.

## Contrat détaillé
[Référence v0.6.6](../docs/history/v0.6.6/backend/MODULE_CONTEXT.md) : lire les sections pertinentes avant modification ; les repères historiques ne remplacent pas le code courant.

## Validation
`./scripts/test-module.sh system` et `./scripts/test-module.sh twitch` selon le worker ; suite complète avant livraison. Recette réelle si impact runtime.

## Alpha.2 (en cours)

`followed_channels.py` : import manuel Helix avec le compte existant, pagination bornée, vérification identité et scope, fusion atomique via `favorites.transact`. Exclusions persistées par ID et résolution différée des logins supprimés ; aucun changement de schemaVersion. `favorite_profiles.py` : lots de 100. Tests simulés, pas de compte réel.


0.6.9 : organize() sous le verrou transact existant, création/renommage/suppression/réorganisation, déplacements et suppressions multiples, ajout local sans changement du canal de lecture. La projection détaillée est opt-in côté Python et utilisée par native_favorites, y compris import. Schéma 1 et API legacy conservés.

Lot 2 (conception uniquement) : [frontière des services et du backend](../docs/contracts/modular-boundaries.md). CLI, propriétés des workers, verrous, transport et secrets restent inchangés ; aucune nouvelle couche RPC ou collecte.

## Extension OBS WebSocket v5 (0.6.9)

- `obs_config.py` : gestion de la configuration privée `~/.config/edge-deck/obs.json` (`chmod 600`, écriture atomique, mot de passe optionnel jamais réexposé en clair, `auto_reconnect` booléen et `reconnect_attempts` `0..99`) et CLI Studio (`status`, `save`, `clear`, `test`).
- `obs_stream.py` : client persistant unique JSON-lines OBS WebSocket v5 (handshake op 0/1/2 + SHA-256, `GetStreamStatus`, `GetStats`, `GetSceneList` et `GetSceneItemList` toutes les 2 s sur la même socket, lecture des commandes `set_scene`, `set_scene_item`, `toggle_scene_item` (`SetSceneItemEnabled`) et `reconnect` sur `stdin` sans jamais ouvrir de seconde connexion). Maintenu connecté tant qu'un compte OBS est configuré ; politique de reconnexion configurable (switch auto-reconnexion + nombre de tentatives). Tests unitaires offline dans `tests/test_obs_stream.py`.
