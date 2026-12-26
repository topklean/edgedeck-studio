# Lab de contributions

Depuis la racine du dépôt, en utilisateur non privilégié avec Quickshell et Qt 6, lancer une seule vue. Les trois exemples utilisent les [fixtures internes](../tests/fixtures/plugins). Aucun compte ni périphérique n’est requis.

```bash
python3 scripts/lab.py widget demo_meter --fixtures
python3 scripts/lab.py preview demo_meter --fixtures --theme 7
python3 scripts/lab.py tab sample --fixtures
```

Par défaut le montage se fait hors écran et se ferme automatiquement. Ajouter `--show` pour ouvrir une fenêtre dans la session Wayland locale et la fermer avec le gestionnaire de fenêtres. Attendre « CPU 42 % » pour les deux premières commandes et « Exemple M03 · sample » pour la troisième. Le résultat du lanceur porte sur le montage, pas sur la qualité du rendu.

Pour une extension interne du [registre](../plugins/README.md), omettre `--fixtures` et passer le kind du widget ou l’ID de l’onglet. Aucun chemin QML libre. Le [lanceur](../scripts/lab.py) applique la découverte M01 sur une seule racine. Il ne transmet que la déclaration sélectionnée à [lab.qml](../lab.qml), placé à la racine pour les imports Quickshell. Ne pas lancer ce fichier directement.

| Mode | Contrat |
|---|---|
| widget | ContributionHost M02, taille initiale w × h en cellules de 20, wid lab-1, réglages vides et navigation refusée. |
| preview | Même hôte avec vue preview explicitement déclarée, inactive et sans interaction. |
| tab | StudioTabHost M03, fenêtre initiale de 900 × 600, palette Studio Minimal et aucun service. |

[LabSurface](LabSurface.qml) utilise les thèmes du catalogue et StudioPalette. `--theme` accepte les indices 0 à 7, par exemple 0 pour EdgeDeck Original, 2 pour Nord et 7 pour Arctic Light. Les seules projections simulées disponibles pour les widgets sont metrics (CPU 42, RAM 61) et stream (chaîne lab, titre Simulation, 17 spectateurs). Seules les demandes déclarées sont transmises. Un service incompatible, un aperçu absent ou un ID rejeté interdit le lancement.

Le processus reçoit un HOME et des répertoires XDG temporaires. Il ne reçoit ni les variables de compte ni les sockets audio ou D-Bus de la session. Seul le mode fenêtre transmet le chemin du socket Wayland. Les doubles restent dans le Lab, sans lancement du dashboard, de ses workers ou de ses lecteurs. Utiliser uniquement des contributions internes de confiance. Le système de fichiers et le réseau ne sont pas cloisonnés par le système d’exploitation.

Codes du lanceur : 0 pour montage signalé sans erreur détectée, 1 pour refus, échec ou dépassement du délai hors écran de 15 secondes, 2 pour syntaxe invalide, 77 si prérequis indisponible. Voir [recette](../docs/QA.md).

La [procédure de reprise des extensions](../docs/EXTENSION_DEVELOPMENT.md) précise les frontières publiques et le contexte local à maintenir. Un montage isolé ne qualifie ni l’intégration réelle du shell ni les pilotes ; la reprise ciblée est active depuis le lot 15 uniquement sur périmètre local démontré.
