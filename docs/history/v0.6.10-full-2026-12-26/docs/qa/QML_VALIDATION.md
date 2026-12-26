# Validation Qt / Quickshell — v0.5.14.1

## Objectif et limites

Outillage QA opt-in ; en v0.5.13.1 le test de composants vérifie aussi la persistance des préférences Studio. La fixture INI est créée dans le HOME privé par le lanceur ; il vérifie les valeurs écrites sur disque après qmltestrunner. Utiliser le lanceur et non qmltestrunner directement pour ce test. Le smoke charge le nouveau service audio mais ne teste pas le graphe PipeWire réel. Il ne prouve pas le rendu tactile ni l'audio réel. Le smoke lance le vrai shell (pas une copie instrumentée), avec une page vide et Studio ouvert, deux sorties Wayland virtuelles ; aucun widget actif et aucun vrai jeton. L'instanciation des types au chargement ne garantit pas celle des Loaders différés. Ne pas considérer le lot audio suivant validé avant un démarrage réel sur Arch et la recette manuelle ciblée.

## Prérequis facultatifs de QA

Utiliser un utilisateur non-root et un ensemble Qt 6 / Quickshell compatibles (même version Qt que celle du runtime). Les exécutables `qmllint` et `qmltestrunner` sont normalement fournis par les outils Qt Declarative ; `quickshell`, `sway`, `swaymsg`, `dbus-daemon` et Python 3 sont nécessaires au smoke. `sway` est un compositeur de test headless, pas un remplacement de Niri. Il doit supporter le backend headless et le renderer pixman. Aucun paquet n'est installé par le script. Node.js et Sway sont facultatifs sur le poste : les étapes qui les nécessitent renvoient SKIP (77). Sur Arch, vérifier les paquets disponibles et la présence des exécutables (notamment `/usr/lib/qt6/bin` ou `/usr/lib/qt6`). Ne pas modifier le système ni installer une autre version de Qt simplement pour faire passer le test.

## Commandes depuis la racine

```bash
./scripts/test.sh
python3 scripts/test-qml.py lint
python3 scripts/test-qml.py components
python3 scripts/test-qml.py smoke
./scripts/test-release.sh
```

Le gate tente la suite hors interface et les trois contrôles Qt même si une étape précédente échoue ou est indisponible. Il affiche un bilan final. Les scripts déterminent la racine à partir de leur propre chemin. Pour un emplacement non standard des imports Quickshell, ajouter `-I /chemin/vers/imports` à `lint` ou `test-release.sh` (répétable). Un import manquant ou un avertissement bloquant de qmllint doit être analysé, pas désactivé globalement. Le lanceur privilégie les répertoires Qt 6 usuels et les exécutables suffixés Qt 6 avant le PATH générique. Il exige une version qmllint 6.x et détecte `--ignore-settings` via `--help` ; si absent, il signale que les réglages locaux peuvent s’appliquer. La sortie de qmltestrunner doit identifier QtTest 6.x pour être acceptée. Aucun avertissement n’est masqué.

| Code | Sens |
|---|---|
| 0 | Tous les contrôles demandés réussis |
| 1 | Échec d'un contrôle, erreur d'exécution ou timeout |
| 77 | Au moins un contrôle indisponible ; aucun succès global déclaré |

Un lien `qmltestrunner` vers `qtchooser` n'est pas une preuve d'installation : si le lanceur échoue uniquement avec son diagnostic de cible absente (`could not exec … No such file or directory`), les composants et la vérification INI restent SKIP (77). Une autre erreur de lancement, une exécution Qt 6 en échec ou un résultat non identifié reste FAIL ; aucune assertion runtime n'est supprimée.

Un échec prime sur un SKIP ; `all` tente les trois contrôles. Une absence d'outil n'est pas assimilée à une erreur QML. Un échec du compositeur ou d'import peut relever de l'environnement : conserver les journaux et diagnostiquer avant de changer le code.

## Ce que vérifie chaque étape

- `lint` : qmllint sur tous les fichiers QML présents, y compris le test Qt ; analyse syntaxique et sémantique selon les métadonnées des modules réellement installés. Aucun rendu.
- `components` : qmltestrunner en offscreen avec style Basic, vrai `studio/AccountSettings.qml` et compte fictif local. Vérifie que le composant peut être instancié, le changement de catégorie et le rafraîchissement sans opération OAuth. Un contrôle négatif utilise `Qt.createQmlObject` avec l’affectation historique invalide et exige son rejet ; les deux cas de v0.5.12 ont réussi sur Arch. En v0.5.12.1 le test échoue si une boucle de binding survient et ouvre puis annule le vrai dialogue (compte fictif). Ces assertions renforcées ont réussi sur Arch en v0.5.12.1. Le nouveau test `tst_StudioPreferences.qml` lit les valeurs préexistantes, modifie les deux clés, détruit et recrée le vrai composant ; le lanceur Python exige les nouvelles valeurs dans le fichier INI. Ce nouveau test reste à exécuter sur Arch. Le test `tst_AudioRouting.qml` instancie le service et trois lecteurs sans source (dont deux vidéos), vérifie les sorties par défaut, la résolution par instance, le rejet des requêtes invalides/ambiguës, la suppression d’une instance et l’indépendance volume/mute volontaire ou de protection ; le cas de deux sorties Qt est SKIP si moins de deux sorties sont disponibles. Aucun son n’est joué : même si ce cas passe, le routage physique reste à tester. Ne valide pas les gestes ni le catalogue complet.
- `smoke` : lance D-Bus et Sway headless privés, vérifie deux sorties actives via swaymsg, lance Quickshell au chemin réel, attend l'IPC `studio`, observe trois secondes de stabilité, appelle `hide`, `studio`, `overview` deux fois puis `quit`. Vérifie le code de sortie, les erreurs QML ciblées et la sauvegarde de la fixture avec globalSettings. Les appels IPC ne constituent pas une preuve de rendu ou de visibilité effective de toutes les vues. Pas de widgets actifs, donc pas de flux Twitch, de lecture ou de surveillance système. Aucun serveur PipeWire réel n'est lancé ; avertissements audio/tray possibles, distincts des erreurs QML.

## Isolation et arrêt

HOME, XDG config/data/cache/state/runtime, vidéos et configuration dashboard sont temporaires. Pas d'héritage des sockets Wayland, PipeWire, PulseAudio, D-Bus ou des variables EDGE ; réseau et système de fichiers ne sont pas sandboxés au niveau OS. L'environnement ne contient aucun jeton et le layout est vide ; le worker de statut trouve une configuration Twitch absente. Aucun appel de modification audio, aucune autorisation. Ne pas lancer sur une machine non fiable ou avec des exécutables non fiables dans PATH. Les processus créés ont des groupes privés, arrêtés en fin de test ; aucun `killall`/`pkill`. Les journaux sont affichés puis les répertoires temporaires supprimés. En cas d'interruption brutale (SIGKILL), inspecter les PID et dossiers de test restants, sans tuer les instances utilisateur. Ne pas partager de logs issus d'une session réelle sans les expurger.

Pour enregistrer un rapport sans perdre le code retour :

```bash
./scripts/test-release.sh > /tmp/edgedeck-qa-05121.txt 2>&1
rc=$?
printf 'Code QA : %s\n' "$rc"
```

Ensuite, effectuer la [recette réelle Niri](../QA.md), après sauvegarde et arrêt de la version précédente. Le smoke n'est pas cette recette. Sans Sway ni Node.js, le gate reste partiel ; ne pas installer ces outils uniquement pour obtenir 0. Documenter séparément les résultats disponibles et le démarrage Niri réel, vérifier le dialogue, le mixeur et le tiroir selon QA.md avant la création de bus (v0.5.15). Ne jamais présenter la recette manuelle comme un smoke automatisé réussi.

## Références officielles

- Qt : https://doc.qt.io/qt-6/qtqml-tooling-qmllint.html
- Qt Quick Test : https://doc.qt.io/qt-6/qtquicktest-index.html
- Quickshell : https://quickshell.org/docs/v0.3.2/guide/advanced/ et https://quickshell.org/docs/v0.3.0/guide/introduction/
- IPC : https://quickshell.org/docs/v0.3.0/types/Quickshell.Io/IpcHandler/
- Sway headless : https://wiki.archlinux.org/title/Sway

La v0.5.14.1 étend `tst_AudioRouting.qml` : conversion de vrais ArrayBuffer dans QML, contrôle des IDs catalogue et sélection si sorties accessibles. Sans sortie disponible, ce dernier contrôle reste ignoré ; la recette matérielle demeure distincte.
