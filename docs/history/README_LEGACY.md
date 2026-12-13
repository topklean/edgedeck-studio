# Archive du README — avant refonte vitrine

Instantané du README au commit `479bfcfcef63380d21e1c2edad77a31ad4a2a9b871823cd2a503e3aaa0b2a42d`. Historique non normatif : les anciennes commandes ZIP et instructions de version sont conservées pour traçabilité. Les liens relatifs sont adaptés à cet emplacement. Voir le [README actuel](../../README.fr.md) et le [guide utilisateur](../USER_GUIDE.md).

---

# EdgeDeck Studio v0.6.8 — développement v0.6.9 partiel

**Favoris Twitch · liste (0.6.9 en qualification)** : Studio → Pages et widgets → catalogue Twitch. Le widget dédié partage les favoris avec le lecteur historique (à conserver). Dans le widget dédié, **⋯** ouvre les préférences : recherche, filtre de statut, tri et liste/grille. **Éditer**, puis **⋯**, permet de créer/renommer/supprimer/réorganiser les groupes, ajouter/importer des favoris, et déplacer/retirer une sélection. Toucher les lignes en édition les sélectionne ; la poignée ↕ est disponible en tri manuel sans recherche. La suppression d'un groupe transfère ses chaînes vers Non classés, sans exclusion. Hors ligne ou statut inconnu : profil minimal, sans lecture automatique.

Le correctif visuel de la 0.6.9 agrandit le panneau ⋯ et reprend le thème actif, y compris les listes déroulantes ; la fermeture reste accessible pendant le défilement. Dans Studio → Pages et widgets, sélectionner la liste et ouvrir **Favoris Twitch — présentation** pour régler police (12–32 px), mode, classement, statut, recherche et replis. Le bouton **Gérer les favoris Twitch** dans la barre Pages et widgets ou l’inspecteur ouvre le gestionnaire commun, sans déclencher le lecteur. Qualification du rendu réel restante.

La 0.6.8 précédente est acceptée par l'utilisateur (qualification OK le 13 décembre 2026). VERSION conserve 0.6.8 en attente de qualification du nouveau lot. Voir [DEV_STATE.md](../../DEV_STATE.md) et [QA](../../docs/QA.md).

v0.6.8-alpha.1 : mutualisation QML et indépendance du lecteur implémentées ; suite hors interface PASS et lint/composants/INI Qt PASS rapportés par l’utilisateur. Smoke Quickshell SKIP accepté par dérogation utilisateur ; recette réelle Twitch/Wayland non effectuée. Voir [DEV_STATE.md](../../DEV_STATE.md).
## v0.6.7 · Robustesse des collecteurs

Rejet des lignes JSON non objet et des valeurs CPU non numériques ou non finies avant publication ; dernière donnée valide conservée. Les messages d’erreur métier restent acceptés. Tests de régression QML simulé et protocole Python. Optimisations CPU, mémoire et cycle de vie reportées ; prochaine cible v0.7.0 après recette.

## v0.6.6.1 · Contexte IA compact

Documentation ciblée, contrats détaillés conservés sous docs/history/v0.6.6. Aucun changement métier. Suite initialement prévue, révisée en v0.6.7.

## v0.6.6 · Consolidation backend

Les collecteurs système historique et Monitoring partagent un module de lecture locale sans effet à l’import, avec leurs politiques de décodage historiques. Monitoring utilise désormais backend_protocol.emit. Les CLI, champs JSON, cadences, processus QML et politiques Twitch restent inchangés. Aucun changement de configuration.


## v0.6.5 · États visuels de Studio

Studio harmonise le survol, la pression, la sélection, le focus et la lisibilité des commandes désactivées. Studio Minimal et les huit thèmes existants restent disponibles sans migration.

## v0.6.4 · Fenêtre Studio

Studio conserve ses quatre onglets, ses raccourcis et les préférences de zoom de 75 à 200 %. Aucune migration de configuration.

## v0.6.3.6 · Contrôleur du chat Twitch

Le chat Twitch Favoris réutilise le chat du compte connecté sur sa propre chaîne. Aucune migration de configuration.

## v0.6.3.5 · Contrôleur de lecture Twitch

Le lecteur Twitch conserve les profils de latence, les commandes et les statistiques existantes. Aucune migration de configuration.

## v0.6.3.4 · Contrôleur des favoris Twitch

La gestion des favoris Twitch est isolée dans un contrôleur par widget. Les gestes, le lecteur, le chat et la configuration restent inchangés.

## v0.6.3.3 · Limites de déplacement des statistiques

Le déplacement des statistiques tient compte du zoom du dashboard et de celui du widget. Le panneau peut atteindre les quatre bords de la zone vidéo.

## v0.6.3.2 · Gestes Twitch

Glisser vers le bas depuis le bord supérieur du chat pour afficher les avatars sur toute la zone de chat. Aucun bouton d’ouverture. La grille se ferme à la sélection ou au toucher extérieur. Le tiroir général reste accessible ailleurs sur le bord supérieur.

Les valeurs passent de 14 à 18 px, le titre de 18 à 23 px, les en-têtes de 15 à 19 px et la note de 13 à 17 px. Faire glisser le titre dans toute direction. Dans le tableau, commencer horizontalement pour déplacer le panneau ou verticalement pour faire défiler les lignes. Le déplacement reste borné à la vidéo.

## v0.6.3.1 · Reprise et tiroir des favoris Twitch

Au lancement, chaque widget Twitch Favoris de la page active reprend son dernier live encore en ligne. Sinon il choisit le premier favori confirmé en direct dans l’ordre enregistré. Sans direct confirmé, il attend une sélection manuelle. Un changement de page ou une action manuelle annule la reprise en attente.

Pour déplacer les statistiques, faire glisser leur titre. Le corps reste défilable. Les gestes extérieurs restent disponibles, y compris le balayage de page. Fermer avec le bouton ou Échap. Les valeurs passent de 12 à 14 pixels logiques.

En haut du chat, tirer la poignée Favoris vers le bas ou la toucher. Toucher un avatar sélectionne la chaîne et referme le tiroir. Les directs ont un point coloré. La grille défile verticalement. Tirer la poignée vers le haut pour la refermer. La position est limitée au chat.

## v0.6.3.0 · Prototype Twitch faible latence

Dans Studio, sélectionner **Low Latency** pour Twitch Favoris, puis relancer le flux. Low et Ultra confient les segments à Streamlink. Stable reprend le chemin HLS direct de la v0.6.2.5. Le lecteur Qt, le routage audio et les gestes sont conservés.

Dans les statistiques vidéo, vérifier « Transport ». Streamlink · 2 segments indique le relais. HLS direct · repli indique un échec du relais. Le débit vers Qt mesure les octets transmis localement sur des intervalles d’au moins deux secondes. Il ne mesure pas la capacité réseau. Les journaux de chronométrage indiquent transport=streamlink, fallback ou direct.

## v0.6.2.5 · Attente de la première image

Twitch Favoris affiche en tête du tableau les durées, le profil et le tampon. Les métadonnées disponibles apparaissent dès le chargement. Les FPS reçues et la taille de rendu attendent une image. Le filtre de launch.sh ignore aussi les ouvertures HTTP et HTTPS ordinaires.

## v0.6.2.4 · Diagnostic Twitch

Dans Twitch Favoris, touche la vidéo pour révéler les commandes. La roue crantée en bas à droite affiche un tableau translucide et défilable. Fermer, Échap ou un appui extérieur le referment. La lecture continue. Les valeurs sont actualisées chaque seconde pendant l’ouverture.

La recherche commence immédiatement si le résolveur est libre. Low Latency demande une analyse initiale de 1 Mio au premier essai et conserve la taille automatique aux reprises. Ultra conserve 512 Kio et Stable les réglages Qt par défaut. Le profil choisi dans Studio s’applique au prochain lancement du flux. Une analyse plus courte peut manquer des informations. En cas de coupures, comparer avec Stable. Aucun gain sur le direct ne peut être garanti.

Avec ./launch.sh et sed compatible -uE, un filtre stderr commun retire les ouvertures HTTP(S) de segments HLS et masque les URL des diagnostics FFmpeg reconnus. Les erreurs et les lignes [EdgeDeck latency] restent visibles. Le lancement direct de Quickshell contourne le filtre. Ne jamais transmettre de journaux bruts ou de liens signés.

## v0.6.2.3 · Suppr après création

Après **+ Nouvelle page** ou **+ Exemple Monitoring**, la liste défile jusqu’à la nouvelle page et Suppr la cible immédiatement. Si la création échoue, le bouton garde le focus. [Recette de 12 contrôles](../../docs/qa/edgedeck-studio-v0.6.2.3-recette.html). Tester sur une copie avec confirmation activée.

## v0.6.2.2 · Focus et touche Suppr

Dans **Pages et widgets**, Suppr cible le widget sélectionné ou, à défaut, la page courante dès l’ouverture de Studio et au retour sur cet onglet. La dernière page reste protégée. Les champs de texte conservent leur comportement habituel.

Décompresser à côté de la v0.6.2.1. Quitter Studio et son dashboard avant de lancer `./launch.sh` dans le nouveau dossier. Pour revenir en arrière, quitter la nouvelle instance et relancer la précédente. [Formulaire de recette](../../docs/qa/edgedeck-studio-v0.6.2.2-recette.html).

## v0.6.2.1 · Thèmes du dashboard et de Studio

Dans **Réglages globaux → Thèmes**, le premier sélecteur pilote le dashboard et les aperçus. Le second propose les huit mêmes thèmes et Studio Minimal. La synchronisation est désactivée par défaut. Active-la pour appliquer les couleurs du dashboard à Studio. Désactive-la pour retrouver le dernier choix indépendant. Les changements sont immédiats.

Décompresser dans un nouveau dossier à côté de la v0.6.2. Quitter l’instance active et lancer `./launch.sh` dans le nouveau dossier. Aucune migration. Conserver une copie de dashboard.json et studio.ini avant la recette. Pour revenir en arrière, quitter la v0.6.2.1 et relancer la v0.6.2. L’ancienne version ne gère pas les deux préférences de couleurs.

[Formulaire de recette à cocher](../../docs/qa/edgedeck-studio-v0.6.2.1-recette.html) · [Configuration](../../docs/CONFIGURATION.md) · [Qualification](../../docs/VALIDATION.txt)

## Historique

**v0.6.2 · Supprimer une page, un widget ou un favori.** La confirmation est active par défaut. Dans Studio, sélectionner une page dans la liste ou un widget dans l’aperçu puis appuyer sur **Suppr**. Dans l’Overview, maintenir la cible immobile puis relâcher et utiliser le bouton central ou Suppr. Dans la liste Twitch, choisir une ligne avec ↑ ou ↓ puis Suppr.

**Studio → Réglages globaux → Interface Studio → Confirmer les suppressions** réactive la confirmation après « Ne plus afficher ». Ce choix est commun aux trois types de contenu. Les confirmations sensibles restent obligatoires.

Le modèle conserve sa [façade publique](../../docs/ARCHITECTURE.md) et le schéma 1. Lire la [recette](../../docs/QA.md) et les [limites de validation](../../docs/VALIDATION.txt). Extraire le ZIP à côté de la v0.6.1 et quitter toute instance avant de lancer `./launch.sh`. Utiliser une copie de configuration pour les essais. Revenir au dossier précédent pour le rollback. Une version antérieure peut ignorer la nouvelle préférence et l’omettre lors d’une sauvegarde. Un retour de version ne restaure aucun contenu supprimé.

**v0.6.1 · Collecte du dashboard.** Les besoins des widgets et les deux collecteurs partagés sont désormais isolés dans [core](../../core/MODULE_CONTEXT.md). Aucune migration, dépendance ou modification graphique prévue. Conserver la v0.6.0 à côté du nouveau dossier. Fermer l’instance active, puis exécuter `./launch.sh` dans le dossier choisi. Pour revenir en arrière, quitter la v0.6.1 puis relancer la v0.6.0. Les deux utilisent le même dashboard. Sauvegarder sa configuration avant la recette.

La [qualification Qt et sur poste](../../docs/QA.md) reste ouverte. Voir les [résultats](../../docs/VALIDATION.txt).

**v0.6.0 — socle de consolidation, lot backend.** La recette v0.5.17.6 a été cochée 15/15 et l’utilisateur a confirmé le passage à v0.6.0 (retour déclaratif, pas de nouveau journal complet). Le transport HTTP et la configuration Twitch sont désormais dans `backend/twitch_transport.py`, les jetons utilisateur dans `backend/chat_auth.py` et la sortie JSON-lines commune dans `backend/backend_protocol.py`. Les workers gardent leurs noms, arguments, formats et délais ; aucun changement QML, JS, schéma 1, thème, routage ou dépendance. Le shell et le store restent à consolider par lots distincts. Candidat v0.6.0 à qualifier, pas encore une référence figée.

![Frontières du backend v0.6.0](../../docs/images/architecture/34-backend-frontieres.svg)

Voir [contrat backend](../../docs/contracts/backend-protocol.md), [contexte backend](../../backend/MODULE_CONTEXT.md) et [recette v0.6.0](../../docs/QA.md#recette-ciblée-v060).
**v0.5.17.6** : Les sept sabots existants conservent leurs identifiants, leurs formes et leur course ; retrait des contours/ombres noirs et rail pro dérivé du thème. Nouveau choix opt-in `soft-b` (Épuré — B), rail 14–18 px et poignée compacte. Le vumètre utilise les mesures individuelles de `PwNodePeakMonitor.peaks` et la carte capturée `channels`, avec un seul moniteur par piste visible. FL/FR : deux colonnes de 14 segments, MONO : une colonne M, AUX/surround/inconnu ou mesure incohérente : indisponible. Aucune duplication ni nouveau flux de capture ; garde de compatibilité historique conservée. Schéma 1, routage, volumes, mute et gestes inchangés. Qt/PipeWire réel à qualifier.

![Comparaison des styles A et B](../../docs/images/architecture/30-mixeur-design-a-b.svg)

**v0.5.17.5** : sélection des pistes de l’onglet Tiroir avec cases et texte agrandis, palette Studio, lignes tactiles 44 px logiques. La sélection et le mixeur sont inchangés. Le test du popup audio tient compte de la fenêtre effective ; qualification Qt encore requise.

![Comparaison conceptuelle de la sélection des pistes](../../docs/images/architecture/29-selection-pistes-tiroir.svg)



**v0.5.17.4** : finitions du menu audio Studio (zoom, largeur, typographie et options tactiles), clavier plus compact/translucide, pagination masquée pendant la saisie et effacement Unicode sûr pour les réactions emoji courantes. La v0.5.17.3 a été qualifiée par Qt Quick Test sur Arch (27 PASS, 2 SKIP, aucun FAIL). La nouvelle recette réelle reste à effectuer.

![Comparaison du menu audio : avant / objectif](../../docs/images/architecture/27-selecteur-audio-comparaison.svg)

Dashboard tactile Linux pour le Corsair XENEON EDGE (2560 × 720), sur Arch Linux, Niri/Wayland, Noctalia et Quickshell. Studio configure les pages depuis un autre écran. La v0.5.13 extrait le catalogue PipeWire dans `modules/audio/AudioService.qml`, avec la même interface pour le mixeur, le tiroir et Studio. Aucun changement visible prévu, aucun routage ajouté, aucun changement de schéma ni de dépendance. Recette audio sur Arch requise. La v0.5.13.1 corrige la localisation INI des préférences Studio et la conversion des indicateurs de catalogue en booléens ; aucune modification du service audio. La v0.5.14 ajoute une sélection expérimentale de sortie Qt par rôle Twitch Favoris / vidéo locale, via IPC local et pour la session. Aucun bus virtuel, aucun changement de configuration ou du mixeur. La v0.5.14.1 encode les identifiants binaires Qt en chaînes IPC et conserve les bus externes ; qualification native sur Arch requise. La v0.5.15 affecte les sorties existantes par instance de widget, sans créer de bus et sans modifier le système. La v0.5.16 ajoute le sélecteur de sortie dans l’inspecteur Twitch Favoris / Vidéo locale et la sauvegarde par widget dans le JSON existant (schéma 1, champ facultatif `audioDeviceId`). IPC et Studio utilisent le même store. Voir [routage et commandes](../../docs/AUDIO_ROUTING.md) et [galerie illustrée](../../docs/images/architecture/README.md).

![Architecture du routage persistant](../../docs/images/architecture/18-persistence-studio.svg)

La v0.5.17 a ajouté le registre Qt individuel ; la v0.5.17.1 a corrigé son import QtQml. La v0.5.17.2 retire le bouton et le popup Lecteurs (mixeur et tiroir). Le registre, le routage, les commandes natives et les préférences existantes sont conservés. Configuration audio dans Studio uniquement ; sélecteur habillé StudioPalette.

![Séparation des responsabilités](../../docs/images/architecture/24-separation-studio-lecteur-mixeur.svg)

Le chat Twitch Favoris dispose d’un champ en pied de chat et d’un clavier AZERTY non modal semi-transparent ancré au bas de la vidéo sur toute sa largeur. Le worker, les scopes, les règles de brouillon et le lecteur restent identiques. [Recette](../../docs/QA.md#recette-ciblée-v05172) réelle requise.

![Disposition conceptuelle du clavier](../../docs/images/architecture/26-chat-clavier-overlay.svg)

## Fonctionnalités disponibles

- Pages personnalisables, widgets redimensionnables, navigation circulaire optionnelle, Overview et tiroir global.
- Studio Minimal : Pages et widgets, Réglages globaux, Tiroir, Comptes ; huit thèmes du dashboard, palette Studio indépendante.
- Mixeur PipeWire : volume/mute, filtres, ordre et sélection indépendants des pages et du tiroir, vumètres compatibles MONO/FL-FR, huit sabots.
- Twitch Favoris : lecteur HLS, qualité, zoom/pan/pinch, barre flottante/ancrable, chat interactif, compte OAuth unique. Les autres chats restent en lecture seule.
- MPRIS : contrôle de lecteurs externes ; vidéo locale Qt Multimedia ; monitoring système partagé.

La création de sorties audio virtuelles est exclue à la demande utilisateur. Les affectations persistantes par widget sont livrées depuis v0.5.16. OBS, YouTube et un lecteur musical intégré restent futurs. Voir [roadmap](../../docs/ROADMAP.md).

## Installation et mise à jour

Voir [installation et retour arrière](../../docs/INSTALLATION.md) pour sauvegarder les réglages, installer les dépendances lors d'une première installation et lancer une version séparée. Ne jamais lancer deux versions simultanément.

Après arrêt de l'ancienne instance et sauvegarde des réglages :

```bash
unzip ~/Downloads/edgedeck-studio-v0.5.17.1.zip
cd edgedeck-studio-v0.5.17.1
EDGE_OUTPUT=DP-3 EDGE_STUDIO_OUTPUT=DP-1 EDGE_STUDIO_OPEN=1 ./launch.sh
```

Adapter les sorties aux écrans réels. `./studio.sh` ouvre Studio, `./overview.sh` bascule l'Overview ; lancer ces scripts depuis l'installation active. Une configuration neuve contient une page vide. Aucun nouveau paquet, scope OAuth ou changement de schéma dans cette version.

## Utilisation

- Pages et widgets : ajouter des widgets, modifier géométrie et options dans l'inspecteur ; Entrée/Tab valide, Échap annule la saisie numérique.
- Réglages globaux : thèmes, boutons, widgets, icônes, audio et réglettes, navigation tactile, Overview, interface Studio. Ctrl + molette par défaut pour le zoom de Studio.
- Tiroir : choisir le contenu ou désactiver le tiroir, régler la coque et les pistes audio. Glisser du haut vers le bas ou toucher la poignée ; fermer par geste inverse, ×, toucher extérieur ou Échap.
- Audio : volume vertical, mute par piste, appui prolongé de 450 ms sur le nom pour réordonner. Horizontal sur page = navigation ; dans le tiroir = défilement des pistes. Largeur Auto ou 70–150 px logiques. Les pistes AUX/multicanales incompatibles restent contrôlables sans capture de crête.
- Twitch : choisir un favori, régler le lecteur et le chat ; barre flottante configurable dans l'inspecteur Twitch. Comptes → Twitch pour gérer l'autorisation. Les messages et réactions exigent une action explicite ; les réactions sont des réponses, pas une API de réactions native.
- Overview : geste trois doigts, bouton si activé ou IPC. La lecture Twitch continue hors page ; la vidéo locale est mise en pause.

## Documentation de référence

| Besoin | Document |
|---|---|
| Fonctionnalités et spécifications | [FUNCTIONALITIES](../../docs/FUNCTIONALITIES.md) — référentiel fonctionnel et catalogue complet |
| Reprise du développement | [PROJECT_CONTEXT](../../PROJECT_CONTEXT.md), [AGENTS](../../AGENTS.md) |
| Architecture réelle | [ARCHITECTURE](../../docs/ARCHITECTURE.md) |
| Installation / configuration | [INSTALLATION](../../docs/INSTALLATION.md), [CONFIGURATION](../../docs/CONFIGURATION.md) |
| Contrats actuels et futurs | [contrats](../../docs/contracts/INDEX.md) |
| Design et invariants | [DESIGN_SYSTEM](../../docs/DESIGN_SYSTEM.md) |
| Sécurité | [SECURITY](../../docs/SECURITY.md) |
| Développement / tests | [DEVELOPMENT](../../docs/DEVELOPMENT.md), [QA](../../docs/QA.md), [VALIDATION](../../docs/VALIDATION.txt) |
| Dépôt source unique | [topklean/edgedeck-studio](https://github.com/topklean/edgedeck-studio) ; Git pour développement et passation, ZIP facultatif de release. |
| Règles agent / livraison | [AGENTS](../../AGENTS.md), [RELEASE](../../docs/RELEASE.md) |
| Maintenance documentaire | [DOCS_GUIDE](../../docs/DOCS_GUIDE.md), [galerie](../../docs/images/architecture/README.md) |
| Routage audio actuel et futur | [AUDIO_ROUTING](../../docs/AUDIO_ROUTING.md), [contrat audio](../../docs/contracts/audio-service.md) |
| Plan de consolidation | [ROADMAP](../../docs/ROADMAP.md) |
| Historique | [CHANGELOG](../../CHANGELOG.md), [archives](../../docs/history/v0.5.10/INDEX.md) |

## Tests et état de validation

```bash
./scripts/test.sh
./scripts/test-module.sh audio
./scripts/test-release.sh  # gate Qt strict, outils optionnels requis
```

Node.js et Sway sont facultatifs sur le poste ; leur absence est signalée par SKIP sans interrompre les autres contrôles. Les tests Python et Node, les analyses statiques et les simulations ne prouvent pas le chargement QML, le rendu ou le toucher. Le gate renvoie 77 si un contrôle est indisponible : ce n’est pas un succès. Voir [validation Qt](../../docs/qa/QML_VALIDATION.md). La recette réelle est dans [QA](../../docs/QA.md). Les résultats de cette livraison sont dans `docs/VALIDATION.txt`.

Alpha.1 : migration locale automatique et clôture technique sur validations cumulées, voir DEV_STATE.md.

Alpha.1 : les identités Twitch disponibles sont persistées lors du rafraîchissement des profils. Recette de flux Twitch réel encore non effectuée.
