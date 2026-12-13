# Checklist de release

- [ ] Base cumulative et intégrité ZIP vérifiées ; version précédente conservée.
- [ ] Tests complets avant/après ; tests ciblés pour chaque module changé ; régression adaptée.
- [ ] Gate `./scripts/test-release.sh` exécuté ; 0 = succès automatisé, 1 = échec, 77 = non validé. Conserver les diagnostics ; ne pas masquer les erreurs. Recette matérielle distincte, sans prétendre au succès.
- [ ] Schéma, IDs, choix utilisateur, huit thèmes, compte et lecteur uniques, garde PipeWire et gestes préservés.
- [ ] Documentation actuelle distincte de l'historique et des propositions ; liens locaux contrôlés.
- [ ] ZIP complet sans caches ni secrets ; permissions, contenu et patch aller/retour vérifiés.
- [ ] Rapport réel et procédure de rollback ; aucune nouvelle fonctionnalité non autorisée.

Pour une livraison uniquement documentaire, vérifier que les sources, ressources, tests et scripts sont identiques à la base (hors `VERSION`). Aucun test de logique nouveau n'est requis si aucune logique ne change.

- [ ] Illustrations d’architecture présentes, liens Markdown relatifs résolus, SVG rendus et sources éditables disponibles si possible ; historique et propositions abandonnées identifiés.

Depuis v0.5.17 : vérifier la fidélité des illustrations aux diagrammes du chat et signaler les approximations ; exécuter la recette des commandes des lecteurs (identité logique, volume/mute, destruction et changement de wid, gestes et catalogue PipeWire inchangés).

Depuis v0.5.17.1 : fond noir opaque des SVG documentaires, texte clair et contraste vérifiés ; démarrage réel et `test_registration_lifetime` requis après le correctif d’import QtQml.

Depuis v0.5.17.2 : aucun popup Lecteurs ; contrôler StudioPalette, DeckButton, fond clavier à alpha seul, pied du chat et overlay vidéo, compte/canal, brouillon, envoi volontaire, zoom/split/tactile et huit thèmes ; exécuter les deux tests Qt des vues isolées et la recette réelle. Les anciennes étapes de recette popup sont historiques.

Depuis v0.5.17.4 : vérifier menu audio à plusieurs zooms, clic/tap et défilement, indicateur masqué uniquement pendant le clavier actif, alpha sur fonds, modes actifs, effacement UTF-16 des réactions emoji avec espace, sélection et curseur. Exécuter `test_popup_geometry_and_click` et `test_unicode_erase_real_editor`, puis recette réelle.
