# Sécurité — état actuel

## v0.6.3.0 · Prototype Twitch faible latence

Le relais écoute uniquement sur 127.0.0.1, port éphémère, chemin aléatoire de 192 bits et en-tête Host vérifié. Une seule requête valide est servie. Sans client le relais expire après environ 15 s. Le chemin local est confidentiel. Ne pas partager les journaux bruts. Le filtre de launch.sh masque les chemins du relais reconnus.

Application locale non privilégiée : ne jamais lancer en root, modifier Niri/Noctalia, les permissions ou les paquets sans autorisation. Ne pas construire de commandes shell avec des données non validées. Les sondes externes sont opt-in ; SMART en lecture seule.

Les secrets Twitch sont hors dépôt (`twitch.json`, `chat-token.json`, chemins dans [CONFIGURATION](CONFIGURATION.md)). Préserver les permissions 0600, écritures atomiques, verrous de compte/chat/refresh, contrôle d'identité avant envoi et scopes minimaux `user:read:chat`, `user:write:chat`. Ne jamais afficher de token au QML, journaliser d'URL HLS signée, embarquer de configuration réelle ou de fixture privée. Utiliser les API Twitch officielles ; aucun envoi automatique. Déconnexion locale sans révocation distante dans cette version.

Routage : sélectionner uniquement une sortie existante pour le lecteur demandé ; aucune création ni administration de bus. Pas de suppression de nœuds tiers, pas de changement du périphérique système par défaut, pas de routage implicite vers OBS. Voir [contrat proposé](contracts/audio-service.md).

Depuis v0.6.0, la configuration et les jetons sont gérés par `twitch_transport.py` et `chat_auth.py` ; les protections et l’ordre des verrous restent identiques. Les tests de rotation utilisent exclusivement des jetons fictifs et une configuration temporaire. Pas d’autorisation ni de révocation réelle dans les tests. [Contrat backend](contracts/backend-protocol.md).
