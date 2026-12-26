# Roadmap validée — EdgeDeck Studio

> Historique détaillé des lots clos 0–16 et des jalons 0.6.8–0.6.9 archivé dans [docs/history/v0.6.10/docs/ROADMAP.md](history/v0.6.10/docs/ROADMAP.md) et [docs/history/modularisation-0.6.9/docs/ROADMAP.md](history/modularisation-0.6.9/docs/ROADMAP.md).

## Jalons actifs

- **0.6.8 – 0.6.10 (clos sur `main`)** : favoris Twitch partagés, import Helix paginé, groupes/tri/filtre/drag/préférences par `wid`, multi-comptes Twitch et favoris affiliés par compte, suite OBS WebSocket v5 (8 widgets), cadre de regroupement (`group_frame`), refonte Studio « Pages et widgets » + inspecteur Option B + export JSON + barre d’état, modularisation lots 0–16 et complément Devices PR #19.
- **0.7.0 (ouvert)** : tests complets sur machine cible (Node, `qmllint`, `qmltestrunner`, `smoke`/recette fonctionnelle), stabilisation, nettoyage des dettes connues et documentation finale.
- **Lot 17 (reporté)** : Stream Deck, Android Wi-Fi/USB, IPC supplémentaire, renderers alternatifs et plugins tiers restent des études/lots distincts soumis à autorisation. Aucun de ces développements n'est engagé.

## Contrat transversal Twitch validé

- **Comptes & import** : multi-comptes Twitch privés (`twitch-accounts.json` `chmod 600`, reprise non destructive de `chat-token.json`), favoris affiliés par compte (`favorites-<user_id>.json`, reprise non destructive de `favorites.json` pour le compte historique uniquement). Import manuel paginé par compte, identité Twitch unique, aucun doublon, préservation des groupes/ordre/exclusions ; jamais de retrait automatique ni de désabonnement Twitch ; échec sans modification locale.
- **Favoris & groupes** : ajout manuel par login, suppression locale confirmée (une confirmation par opération multiple), exclusion par ID persistante (levée par ajout manuel) ; suppression sans interruption de lecture. Groupes à un niveau, `Non classés` protégé ; suppression de groupe transférant vers `Non classés` dans l'ordre relatif sans perte ni exclusion.
- **Widgets & sélection de compte** : sélection du compte Twitch affilié (`twitchAccountId` schéma 1) sur les 9 widgets Twitch (`favorites`, `twitch_favorites`, `twitch`, `chat`, `viewers`, `peak`, `average`, `duration`, `streamtitle`), sélection automatique par défaut lorsqu’un seul compte est configuré. Gestion des favoris déplacée dans `Studio → Comptes → Twitch` ; préférences d’affichage, tri, filtres et replis persistés par `wid`.
- **Lecture & robustesse** : lecteur historique unique (pas de création de lecteur par liste), clic direct basculant la lecture, hors ligne ouvrant un profil minimal, aucune lecture automatique à l’import ou dans Studio (aperçus passifs sur cache réel). Conservation des données locales sur erreur réseau/API, distinction inconnu/hors ligne, aucune relance infinie.

## Règle de qualification

Aucune dérogation antérieure active. Avant tout refactoring QML : gate préalable compatible `0` ou dérogation explicite strictement applicable ; [recette](QA.md), qualification réelle séparée et rollback requis. Ne pas anticiper les lots non autorisés.
