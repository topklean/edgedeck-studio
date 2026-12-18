# Contexte local — Devices

## Identité et responsabilité

- Extension interne `devices`, version 1.0.0, API 1, [manifeste](plugin.json), onglet stable `devices` (Devices, ordre 10 après les natifs). Aucun kind.
- Lot 13, F02.10 et F12.09 : écran natif, capacité connue, association en mémoire du Deck logique `primary`, diagnostic des préconditions d'écran multi-Deck. Aucun inventaire généraliste.
- [StudioPage.qml](StudioPage.qml) lit les entrées natives uniquement quand l'onglet est actif ; [DevicesView.qml](DevicesView.qml) reçoit les instantanés et rend la page (testable sans Quickshell) ; [Devices.js](Devices.js) organise les projections locales et les états de diagnostic. Aucun adaptateur futur.

## Dépendances publiques

| Fournisseur | Contrat public | Usage | Limite |
|---|---|---|---|
| Core | [M01](../../docs/contracts/modular-boundaries.md#m01--registre-et-identités) | Manifeste découvert par le registre existant | Aucun nouvel enregistrement manuel |
| Studio | [M03](../../docs/contracts/modular-boundaries.md#m03--core--studio--contributions) | `studioContext` (tabId, colors, active, windowVisible), Loader différé | Aucun service, aucune référence au store ou à la fenêtre |
| Core | [Deck/cible](../../docs/contracts/deck-target.md) | `resolveDeck("primary", outputName, screens)` ; données et résultat en mémoire | Pas de mutation du shell ; nom exact, absent/ambigu conservé |
| Qt/Quickshell | Interfaces natives existantes `Quickshell.screens` et `Quickshell.env` | Lecture des noms, dimensions, modèle, numéro de série, facteur d’échelle et densité physique rapportés par Qt ; EDGE_OUTPUT / EDGE_STUDIO_OUTPUT et défauts historiques | Aucun handle natif transmis à la vue, scan logique de la liste Qt seulement, aucune commande ; tactile inconnu |
| Design / Studio | [M06](../../docs/contracts/modular-boundaries.md#m06--frontière-backend-et-design-commun) | Tokens, EdgeSurface, StudioButton, palette injectée | Pas de palette concurrente ni double zoom |

Aucun service ou dépendance interextension ; `dependencies`, `services`, `widgets` vides. Aucun consommateur autre que l'hôte M03 générique. Il n'existe pas d'API Device injectée : la lecture native passive et bornée est le pilote, sans accès privé au shell. Le Lab hors écran peut présenter des sorties virtuelles ou aucune sortie.

## État, persistance et cycle de vie

- Configuration de lancement lue sans écriture (DP-3 / DP-1 par défaut). Le nom demandé pour le Deck de test est prérempli, puis seulement modifié par un choix explicite valide. Le bouton de retour restaure la valeur de lancement. Perte, ambiguïté et retour de la cible réévalués sans substitution automatique ; les noms en double sont groupés et non associables, géométrie inconnue affichée comme telle.
- Studio attendu est une estimation de la politique native préexistante pour le nom simulé (test de parité avec le binding réel). Aucun déplacement de fenêtre. La sélection historique des écrans, dashboard, INI, schéma 1, thème et préférences restent inchangés. L'association locale survit au changement d'onglet pendant la vie du Loader, pas à une relance.
- Diagnostic conservateur : deux sorties Deck distinctes, identifiées sans ambiguïté et aux dimensions connues (dont la cible principale), plus une sortie Studio distincte et unique. Ce sont des conditions d'écran, **pas** une preuve de multi-Deck ; instances, isolation des ressources, comportement Wayland et tactile non qualifiés. Aucune seconde instance créée, aucun changement de configuration.
- Complément Devices (candidat) : scan automatique à l’ouverture et réactif aux changements natifs ; bouton « Scanner les écrans » force une nouvelle lecture de `Quickshell.screens`, sans timer, commande, collecte USB ni accès EDID direct. Compteurs de sorties, de modèles inconnus et d’entrées indisponibles ; distingue absence de correspondance et identification non confirmée. Refus du scan manuel hors onglet actif, aucune modification de l’association ou de la rotation simulée pour une identité stable. Reconnaissance locale du Corsair XENEON EDGE par le modèle natif (`XENEON EDGE`, sans distinction de casse ; séparateurs espace/tiret/underscore). Aucun rapprochement sur le connecteur, les dimensions ou la sélection de test. Zéro modèle correspondant = non reconnu ; plusieurs modèles ou connecteur non unique = ambigu. Modèle, numéro de série, dimensions Qt, facteur d’échelle et densité physique affichés tels que rapportés, valeurs manquantes indiquées inconnues ; le tactile demeure inconnu. Aucun changement de cible de lancement.
- Aperçu de rotation absolue par rapport au format paysage : 0°, +90°, −90°, +180°, −180° ; dimensions simulées calculées à partir des dimensions Qt, flèche orientée, refus inactif/ambigu/absent/géométrie inconnue. État uniquement local, remis à zéro à la perte ou au changement d’identité (y compris masquage de l’onglet natif). Aucun effet sur Niri, le Deck, la configuration ou le tactile. Le mainteneur a confirmé « pour l’instant simulé » : la rotation physique n’est pas incluse.
- UI : boutons Studio 44 px logiques, cartes EdgeSurface, textes adaptatifs, défilement local. Pas de worker, minuterie, lecture réseau ou collecte de périphériques ; lecture native suspendue au masquage, mutation locale refusée si inactive.

## Développement et qualification

- `node tests/test_devices.js` : registre réel M01 → M03, projection, parité avec le repli historique, perte/ambiguïté, dimensions, préconditions, scan logique et relecture manuelle, reconnaissance native, aperçu de rotation et protections statiques. Intégré aux suites Core et Studio.
- `./scripts/test-plugin devices --static`, `./scripts/test-plugin devices`, `./scripts/dev-plugin tab devices`, `./scripts/test-contracts`, modules core/studio/design, `./scripts/test-release.sh`.
- [Test Qt](../../tests/qml/tst_DevicesView.qml) : sélection UI, disparition/retour, refus inactif, géométrie et palette avec doubles. Qualification native et manuelle selon [QA](../../docs/QA.md#lot-13--qualification-du-pilote-devices). Résultats réels et provenance dans [DEV_STATE](../../DEV_STATE.md) et [VALIDATION](../../docs/VALIDATION.txt). Gate préalable 77 : aucun refactoring QML. Clôture PR #14 sous dérogation limitée : gate 77, lint/composants/INI PASS rapportés sur poste, recette acceptée globalement sans SHA de poste ni détails individuels. Dérogation expirant à la fusion.

## Reprise et rollback

Branche `feature/lot13-devices`, base main `ebfd444`, VERSION 0.6.9. Retour arrière par revert de la fusion PR #14 avec premier parent, sans migration ni modification du dashboard ou des INI. Coexistence et qualification croisée acceptées globalement au lot 15, sans nouvelle dérogation. Reprise ciblée active uniquement pour les changements locaux démontrés ; suivre AGENTS et le guide des extensions. Revalider les sources futures.

Lot 14 — régression propre au pilote dans tests/test_devices.js : deux états locaux simulés sur un instantané natif partagé, choix et perte/rétablissement indépendants, refus inactif et absence de mutation de l’instantané. Aucun nouveau Deck actif ni modification du code applicatif.
