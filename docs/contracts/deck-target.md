# Deck logique et écran natif — lot 8

[DeckTarget.js](../../core/DeckTarget.js) définit une projection en mémoire pour F12.09. Le shell continue de sélectionner les objets natifs. Aucune découverte, activation, association persistante ou modification des sorties ne découle de cet appel.

## Entrées et résultat

`resolveDeck(deckId, outputName, screens)` reçoit deux chaînes non blanches et un tableau de descriptions d’écrans. Une entrée invalide à ce niveau renvoie null. Les noms sont comparés exactement, sans normalisation. Le compositeur fournit le nom effectif après application de ses défauts. Les entrées sans nom correspondant sont ignorées.

| Champ | Sens et limites |
|---|---|
| id | Identité logique donnée par l’appelant, indépendante du connecteur. Aucune clé ajoutée au dashboard. |
| canvas | Largeur 1280 et hauteur 360 en unités logiques, soit 64 × 18 cellules de 20. Ne varie pas avec l’écran. |
| outputName | Sortie demandée, conservée même en l’absence de correspondance. Un nom de sortie peut être réutilisé par un autre écran. |
| status | missing si aucun nom ne correspond, ambiguous si plusieurs correspondent, resolved pour un seul. |
| target | null si la résolution échoue. Sinon objet de type screen (champ kind), avec name et capabilities. Aucun objet Qt, modèle, numéro de série ou commande transmis. |
| capabilities.width et height | Dimensions rapportées par l’écran natif, chacune entière positive ou null si inconnue. Aucune inférence de résolution physique, de facteur d’échelle ou d’orientation matérielle. |
| capabilities.touch | null, capacité inconnue. Les événements tactiles restent gérés par Qt et Wayland. Aucune déduction depuis la marque, le nom ou la géométrie. |

Chaque appel produit un instantané indépendant. Recalculer sur changement de liste, de nom ou de dimensions. Une géométrie transitoire ne fait pas perdre une correspondance unique. La résolution indique une correspondance de nom, sans garantir le rendu, la présence du tactile ou la continuité d’un lecteur en cas de déconnexion.

## Compatibilité et qualification

Dans [shell.qml](../../shell.qml), EDGE_OUTPUT vaut DP-3 par défaut. Le modèle de Variants contient zéro ou un objet natif. Au démarrage, une sortie absente ou ambiguë ouvre Studio. Studio exclut le nom demandé pour le Deck, choisit EDGE_STUDIO_OUTPUT (DP-1 par défaut), puis le premier autre écran, ou null. Cette politique de fenêtre reste hors du contrat. Le canvas est mis à l’échelle par le panneau existant.

Le [test Node](../../tests/test_deck_target.js) compare les cas simulés aux deux bindings du shell et à la grille Layout. Le [test Qt](../../tests/qml/tst_DeckTarget.qml) exerce la réactivité sur un QObject de test. Voir la [recette](../QA.md). Aucun changement du nombre de Decks actifs, aucune interface Devices au lot 8, aucun adaptateur matériel ou réseau.

## Consommateur du lot 13

Le [pilote Devices](../../plugins/devices/MODULE_CONTEXT.md) consomme cette projection sans modifier la signature ni la politique native. Son association est un choix de test en mémoire, non appliqué au shell. Les dimensions et le tactile conservent leurs limites ; le diagnostic multi-Deck porte uniquement sur les préconditions d’écran. Aucune persistance ni activation d’un second Deck. Lot 13 clos sous dérogation limitée (gate 77, recette acceptée globalement) ; aucune qualification du multi-Deck effectif.
