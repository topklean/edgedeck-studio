# Backend — contrat actuel et dette

## v0.6.3.0 · Prototype Twitch faible latence

La commande `native_favorites.py relay CHANNEL QUALITY` émet une ligne JSON avec ok, relay, quality et url locale, puis des lignes event=rate et bps (bits par seconde). Sur erreur initiale, ok=false et message générique. Le flux binaire reste séparé de stdout. Les commandes historiques sont inchangées.

Le QML lance des scripts Python via `Quickshell.Io.Process` ; les consommateurs lisent stdout, notamment des lignes JSON émises par `backend_protocol.emit` (réexporté par `collector.py`). Il n'existe pas de serveur RPC commun ni de schéma universel des événements. Les champs exacts sont ceux de chaque producteur et du parseur QML correspondant ; ne pas inventer d'enveloppe partagée. Les scripts historiques restent invocables avec leurs arguments actuels.

| Producteur | Consommateur / rôle |
|---|---|
| `collector.py`, `monitoring.py` | shell, métriques et données partagées |
| `chat.py`, `chat_icons.py` | shell / FavoritesPage, EventSub et messages |
| `chat_send.py` | composeur Twitch, résultat de l'envoi |
| `twitch_account.py` | `core/TwitchAccount.qml`, statut et actions OAuth |
| `native_favorites.py`, `favorite_profiles.py` | `FavoritesPage`, favoris et URL de lecture / profils |
| `tray.py` | shell, commandes locales de tray |

Ne pas mélanger stdout de protocole et diagnostics. Conserver les protections existantes de validation, verrous, annulation et identité ; les secrets restent côté backend. Les délais et reprises sont propres aux workers. Future formalisation : version du contrat par worker, champs obligatoires, erreurs expurgées, identifiant de requête/génération, limites et comportement à l'arrêt ; uniquement après inventaire des producteurs et consommateurs, avec fixtures de compatibilité. Voir [sécurité](../SECURITY.md).

## Réception des collecteurs depuis v0.6.7

DashboardCollectors rejette les lignes non objet et les valeurs CPU non numériques ou non finies avant publication. CPU absent ou null accepté ; erreurs métier acceptées. Dernier état valide conservé en cas de rejet. Pas de validation exhaustive des champs.

## Frontières depuis v0.6.0

- `twitch_transport.CONFIG` : même `XDG_CONFIG_HOME/edge-deck/twitch.json` (ou `~/.config`), mêmes contrôles de permission et champs. `load_config(path=None)` accepte un chemin explicite pour la façade historique du collecteur.
- `request(url, headers=None, form=None)` : timeout 10 s, formulaire et GET historiques ; `http(url, headers=None, form=None, body=None, timeout=8)` : JSON/formulaire et en-têtes historiques du chat. Aucun retry partagé, exceptions HTTP transmises au worker qui les traite et les ferme.
- `chat_auth` est l’autorité des opérations utilisateur et de `TOKEN_FILE`. Les verrous `.lock`, `.favorite.lock`, `.account.lock`, `.refresh.lock` restent aux mêmes chemins, avec les mêmes responsabilités ; l’ordre d’acquisition existant est conservé. Pas de second cache ni fichier.
- `backend_protocol.emit(data)` produit une ligne JSON UTF-8 sans NaN, flush immédiat. Les autres formats historiques de workers ne changent pas.
- Les scripts `chat.py`, `chat_send.py`, `twitch_account.py`, `collector.py`, `favorite_profiles.py`, `configure_twitch.py` restent invocables directement, y compris depuis un autre répertoire. Les tests de frontière n’effectuent aucun appel Twitch réel.

![Frontières backend](../images/architecture/34-backend-frontieres.svg)
