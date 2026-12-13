# Backend — frontières v0.6.3.0

## v0.6.6 · Consolidation backend

Les collecteurs système historique et Monitoring partagent un module de lecture locale sans effet à l’import, avec leurs politiques de décodage historiques. Monitoring utilise désormais backend_protocol.emit. Les CLI, champs JSON, cadences, processus QML et politiques Twitch restent inchangés. Aucun changement de configuration.


## v0.6.3.0 · Prototype Twitch faible latence

Le processus de résolution existant exécute native_favorites.py relay au lieu de resolve pour Low et Ultra. Il ouvre un seul flux avec le profil Twitch faible latence de Streamlink, une distance de deux segments et la transmission progressive des segments. twitch_relay.py sert les octets MPEG-TS au MediaPlayer existant via HTTP local. Aucun lecteur MPV embarqué.

Le relais écoute uniquement sur 127.0.0.1, port éphémère, chemin aléatoire de 192 bits et en-tête Host vérifié. Une seule requête valide est servie. Sans client le relais expire après environ 15 s. Le chemin local est confidentiel. Ne pas partager les journaux bruts. Le filtre de launch.sh masque les chemins du relais reconnus.

**v0.6.1** · Les deux Process QML résident dans DashboardCollectors. Aucune modification Python. Voir le [contrat des collecteurs](../../../../core/MODULE_CONTEXT.md).

## Autorités

![Frontières backend](../../../images/architecture/34-backend-frontieres.svg)

| Fichier | Responsabilité | Ne doit pas faire |
|---|---|---|
| `backend_protocol.py` | Émission JSON-lines commune | Lancer un worker, introduire une enveloppe |
| `twitch_transport.py` | Configuration privée, transport HTTP (deux conventions historiques) | Refresh implicite, retry, journaliser les secrets |
| `chat_auth.py` | Jeton utilisateur, validation, device flow, refresh, chemins et verrou refresh | Abonnement EventSub, envoi de chat, émission de secrets |
| `chat.py` | EventSub, normalisation des messages, déduplication, reconnexion, CLI historique | Posséder un second jeton |
| `twitch_account.py` | Statut public, verrous compte/chat, autorisation et déconnexion | Charger le worker EventSub |
| `chat_send.py` | Envoi explicite, identité, résultat et erreurs | Retry automatique, écho local, charger EventSub |
| `collector.py` | Collecte système, statistiques Twitch et boucle de reprise | Être une bibliothèque importée par les workers Twitch |
| `favorite_profiles.py`, `configure_twitch.py` | Profils/app token ; configuration initiale | Importer la collecte système |

Le chemin du fichier privé reste dérivé de `XDG_CONFIG_HOME`, les noms de verrous et leur ordre restent inchangés. `collector.load_config()` est une façade compatible ; les imports internes utilisent le module de service. Les timeouts 8 s et 10 s restent distincts, le traitement des exceptions reste côté worker. Les scripts restent lancés par les mêmes `Process` QML.

## Validation

`python3 -m unittest discover -s tests -p test_backend_boundaries.py` ; `./scripts/test-module.sh twitch`, `system`, `monitoring`, puis gate complet. Les tests des imports et CLI utilisent un XDG temporaire et n'appellent pas Twitch ; les tests de rotation simulent les réponses et vérifient le verrou réel. Pas de modification des protocoles ni de la politique OAuth. Voir [contrat](../../../contracts/backend-protocol.md), [sécurité](../../../SECURITY.md) et [QA](../../../QA.md).

Le lot n'extrait pas les boucles de `collector.py` ni la machine EventSub et ne refactorise pas le shell, le store ou les vues. Les travaux suivants sont distincts et nécessitent une qualification.
