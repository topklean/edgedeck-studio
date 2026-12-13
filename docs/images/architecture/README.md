# Galerie des illustrations d’architecture

## v0.6.5 · États visuels de Studio

![51 — Contrôles Studio](51-studio-controles.svg)

## v0.6.4 · Fenêtre Studio

![50 — Fenêtre Studio](50-studio.svg)

## v0.6.3.6 · Contrôleur du chat Twitch

![49 — Réception du chat](49-twitch-chat.svg)

## v0.6.3.5 · Contrôleur de lecture Twitch

![48 — Contrôleur de lecture](48-twitch-lecture.svg)

## v0.6.3.4 · Contrôleur des favoris Twitch

![47 — Contrôleur Twitch](47-twitch-favoris.svg)

## v0.6.3.0 · Prototype Twitch faible latence

![46 — Lecture Twitch](46-twitch-relais.svg)

## v0.6.2.1 · Thèmes

43 décrit la référence v0.6.2. Les 44 et 45 décrivent le code livré. SVG autonomes redessinés manuellement à partir des schémas approuvés. Espacements et tracés adaptés, sans garantie pixel à pixel.

![43 — Palette de Studio avant le changement](43-themes-avant.svg)

![44 — Synchronisation et choix indépendant](44-themes-studio.svg)

![45 — Habillage et aperçus](45-themes-apercus.svg)

## v0.6.2 · Implémentation

Adaptations SVG manuelles des deux diagrammes validés. Les libellés, positions et flèches sont ajustés pour la lecture. Il s’agit de schémas techniques.

![41 — Gestion des suppressions](41-suppressions.svg)

![42 — Modèle du dashboard](42-modele.svg)

## Shell · v0.6.1

35 à 37 décrivent la référence v0.6.0. 38 à 40 décrivent le découplage implémenté. Reproductions SVG manuelles des schémas de conception. Les positions, retours à la ligne et tracés sont approximatifs. Le diagramme 39 juxtapose les deux flux pour la comparaison. Aucune capture d’écran.

![35 — v0.6.0 · Architecture observée](35-shell.svg)

![36 — v0.6.0 · Activation des services](36-shell.svg)

![37 — v0.6.0 · Interactions tactiles conservées](37-shell.svg)

![38 — v0.6.1 · Composition et façade](38-shell.svg)

![39 — Flux de collecte · Avant et après](39-shell.svg)

![40 — v0.6.1 · Persistance et données runtime](40-shell.svg)

Les schémas SVG reprennent désormais directement la géométrie, les libellés, les couleurs et les positions des diagrammes du chat sur fond noir opaque (#0d0d0d), sans mise en page Graphviz. Ils sont des reproductions vectorielles, pas des captures pixel à pixel : le thème, les polices et les composants interactifs du client ne sont pas exportables ici. Les maquettes (19–22) sont des reproductions statiques approximatives, signalées comme telles. Les captures QPWGraph privées ne sont pas redistribuées. Les anciens DOT de v0.5.16 sont conservés comme historique, et ne sont plus les sources des SVG. Les schémas historiques n’ont aucune valeur normative.

## Architecture actuelle, étapes encore pertinentes et objectifs

### Extraction du catalogue PipeWire (v0.5.13).

![Extraction du catalogue PipeWire (v0.5.13).](02-extraction-catalogue.svg)

[Ancienne source Graphviz (historique)](02-extraction-catalogue.dot)

### Architecture externe de mixage et écoute ; les captures OBS sont seulement possibles.

![Architecture externe de mixage et écoute ; les captures OBS sont seulement possibles.](09-mixage-ecoute.svg)

[Ancienne source Graphviz (historique)](09-mixage-ecoute.dot)

### Sélection native de medias : objectif du correctif v0.5.14.1.

![Sélection native de medias : objectif du correctif v0.5.14.1.](10-correctif-identifiants.svg)

[Ancienne source Graphviz (historique)](10-correctif-identifiants.dot)

### Objectif utilisateur : destinations existantes exclusivement ; musique et YouTube futurs.

![Objectif utilisateur : destinations existantes exclusivement ; musique et YouTube futurs.](14-routage-individuel-cible.svg)

[Ancienne source Graphviz (historique)](14-routage-individuel-cible.dot)

### Routage par wid livré en v0.5.15 ; destinations multiples illustratives.

![Routage par wid livré en v0.5.15 ; destinations multiples illustratives.](15-routage-par-wid.svg)

[Ancienne source Graphviz (historique)](15-routage-par-wid.dot)

### Perte et retour de cible : protection applicative, pas une garantie matérielle.

![Perte et retour de cible : protection applicative, pas une garantie matérielle.](16-mute-protection.svg)

[Ancienne source Graphviz (historique)](16-mute-protection.dot)

### Liens FL/FR vers medias observés sur Arch ; entrées de mesure probables.

![Liens FL/FR vers medias observés sur Arch ; entrées de mesure probables.](17-routage-natif-confirme.svg)

[Ancienne source Graphviz (historique)](17-routage-natif-confirme.dot)

### Nouvelle architecture v0.5.16 : sélecteur / IPC, store et périphérique Qt.

![Nouvelle architecture v0.5.16 : sélecteur / IPC, store et périphérique Qt.](18-persistence-studio.svg)

[Ancienne source Graphviz (historique)](18-persistence-studio.dot)

### Maquette conceptuelle ; les volumes et mutes restent dans les contrôles historiques.

![Maquette conceptuelle ; les volumes et mutes restent dans les contrôles historiques.](21-maquette-inspecteur.svg)

[Ancienne source Graphviz (historique)](21-maquette-inspecteur.dot)

### Maquette du sélecteur Studio présenté en v0.5.16 (statique, approximative).

![Maquette du sélecteur Studio](22-maquette-selecteur-studio.svg)

### v0.5.17.2 — Studio, lecteurs et mixeur : responsabilités séparées.

![Responsabilités (reproduction du diagramme du chat)](24-separation-studio-lecteur-mixeur.svg)

### Inspecteur audio (maquette statique approximative du chat).

![Inspecteur audio](25-maquette-inspecteur-audio.svg)

### Pied de chat et clavier overlay vidéo (schéma conceptuel, pas une capture QML).

![Disposition clavier](26-chat-clavier-overlay.svg)

### v0.5.17.4 — Comparaison du menu audio Studio (reproduction de la maquette du chat).

![Comparaison du menu audio avant / proposition](27-selecteur-audio-comparaison.svg)

Dessin conceptuel sur fond noir, pictogrammes de substitution et polices approximatives ; pas une capture du QML. Le schéma 26 conserve la disposition historique du clavier : en v0.5.17.4, hauteur et transparence ajustées sans déplacement du champ.

### v0.5.17.4 — Effacement des emojis avant/après (schéma du chat).

![Effacement Unicode du clavier virtuel](28-effacement-unicode.svg)

Le symbole de remplacement et le pouce sont reproduits par des pictogrammes vectoriels ; la correction reste à confirmer dans le moteur Qt réel.

## Historique et propositions remplacées ou abandonnées

### v0.5.17 — Popup Lecteurs (supprimé en v0.5.17.2).

![Ancien popup Lecteurs](23-commandes-lecteurs-mixeur.svg)

Les images ci-dessous illustrent le cheminement ; elles ne prescrivent aucune action. En particulier, **la création et l’administration des null sinks sont exclues** à la demande de l’utilisateur.

### Proposition initiale d’extraction du shell, remplacée par le catalogue réel.

![Proposition initiale d’extraction du shell, remplacée par le catalogue réel.](history/01-extraction-proposition.svg)

[Ancienne source Graphviz (historique)](history/01-extraction-proposition.dot)

### Prototype historique par rôle, remplacé par le routage par wid.

![Prototype historique par rôle, remplacé par le routage par wid.](history/03-prototype-qt.svg)

[Ancienne source Graphviz (historique)](history/03-prototype-qt.dot)

### Tentative de déplacement du flux PulseAudio, échec constaté.

![Tentative de déplacement du flux PulseAudio, échec constaté.](history/04-deplacement-flux.svg)

[Ancienne source Graphviz (historique)](history/04-deplacement-flux.dot)

### Hypothèse historique de mappage AUX vers FL/FR, conditionnelle.

![Hypothèse historique de mappage AUX vers FL/FR, conditionnelle.](history/05-aux-stereo.svg)

[Ancienne source Graphviz (historique)](history/05-aux-stereo.dot)

### Comparaison déplacement externe refusé / choix natif Qt.

![Comparaison déplacement externe refusé / choix natif Qt.](history/06-deplacement-refuse.svg)

[Ancienne source Graphviz (historique)](history/06-deplacement-refuse.dot)

### Avant/après du contournement du bus medias.

![Avant/après du contournement du bus medias.](history/07-contournement-media.svg)

[Ancienne source Graphviz (historique)](history/07-contournement-media.dot)

### Recâblage manuel de diagnostic, pas la solution applicative.

![Recâblage manuel de diagnostic, pas la solution applicative.](history/08-reconnexion-qpwgraph.svg)

[Ancienne source Graphviz (historique)](history/08-reconnexion-qpwgraph.dot)

### PROPOSITION ABANDONNÉE : service de gestion des bus virtuels.

![PROPOSITION ABANDONNÉE : service de gestion des bus virtuels.](history/11-bus-service-abandonne.svg)

[Ancienne source Graphviz (historique)](history/11-bus-service-abandonne.dot)

### PROPOSITION ABANDONNÉE : nouveau null sink et connexions possibles.

![PROPOSITION ABANDONNÉE : nouveau null sink et connexions possibles.](history/12-bus-graphe-abandonne.svg)

[Ancienne source Graphviz (historique)](history/12-bus-graphe-abandonne.dot)

### PROPOSITION ABANDONNÉE : cycle de création des bus.

![PROPOSITION ABANDONNÉE : cycle de création des bus.](history/13-cycle-bus-abandonne.svg)

[Ancienne source Graphviz (historique)](history/13-cycle-bus-abandonne.dot)

### Ancienne maquette centralisée ; pas de nouvel onglet dans la livraison.

![Ancienne maquette centralisée ; pas de nouvel onglet dans la livraison.](history/19-maquette-studio-audio.svg)

[Ancienne source Graphviz (historique)](history/19-maquette-studio-audio.dot)

### PROPOSITION ABANDONNÉE : maquette de création/suppression de bus.

![PROPOSITION ABANDONNÉE : maquette de création/suppression de bus.](history/20-maquette-bus-abandonnee.svg)

[Ancienne source Graphviz (historique)](history/20-maquette-bus-abandonnee.dot)

### Sélection des pistes du tiroir (v0.5.17.5)

![Comparaison conceptuelle, fond noir](29-selection-pistes-tiroir.svg)

Maquette conceptuelle ; les libellés sont simplifiés et ne proviennent pas d’une capture du poste.

## Maintenance

Réutiliser le SVG du chat en développant les boucles et expressions en éléments SVG statiques ; conserver la géométrie, les couleurs et les textes. Le SVG autonome est sa propre source éditable. Si le rendu exact du client est indisponible, signaler la reproduction et ne pas la présenter comme une capture identique. Pour les maquettes interactives, une capture fournie par l’utilisateur est nécessaire pour garantir une fidélité pixel à pixel. Les DOT historiques ne doivent pas régénérer les visuels. Vérifier visuellement le rendu, les liens relatifs et la correspondance avec les sources. Toute nouvelle illustration d’architecture présentée à l’utilisateur doit être intégrée à la documentation concernée au prochain lot, avec son statut réel (implémenté, observé, proposé ou abandonné).

Depuis v0.5.17.1 : le fond noir est une exigence de la documentation, y compris les schémas historiques de cette galerie. Les couleurs de texte sont adaptées pour le contraste ; les blocs, tracés, coordonnées et pictogrammes sont conservés. Les SVG restent autonomes, indépendants du thème du lecteur Markdown.

## Mixeur — spécification visuelle v0.5.17.6

### Designs A corrigé et B (maquette)

![Comparaison A/B](30-mixeur-design-a-b.svg)

### Détail stéréo (maquette)

![Détail L/R](31-vumetre-stereo-detail.svg)

### Prototype et choix Studio (reproduction statique approximative)

![Prototype et choix Studio](32-maquettes-mixeur-studio.svg)

### Planche originale A–F, historique non normatif

![Planche originale générée dans le chat](history/33-comparatif-six-designs.svg)

L’image PNG d’origine est intégrée sans retouche dans un conteneur SVG sombre ; B seulement est retenu en supplément des styles existants.

## Backend — consolidation v0.6.0

![Frontières du backend Python](34-backend-frontieres.svg)

Diagramme des responsabilités implémentées (imports simplifiés) ; les scripts historiques restent les points d’entrée, les services sont des modules Python, pas de nouveaux processus. [Contrat](../../contracts/backend-protocol.md).
