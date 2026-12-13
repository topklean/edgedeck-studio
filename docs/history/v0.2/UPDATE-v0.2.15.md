# EdgeDeck Studio v0.2.15 — Rounded Studio Tabs

Correctif visuel de Studio, basé sur la v0.2.14. Uniquement `studio/StudioWindow.qml` est modifié côté application.

- Barre d’onglets ancrée à 2 pixels logiques du bord supérieur client (hors décoration Niri).
- Rayon fixe de 5 pixels logiques pour les deux coins supérieurs ; coins inférieurs droits.
- Espacement de 4 pixels entre les onglets, fond inactif distinct et soulignement actif conservé.
- Suppression des retraits natifs du style Qt et ancrage au bas de l’en-tête.
- Zoom des onglets et capture molette de la v0.2.14 inchangés.

## Installation du correctif

Arrêter EdgeDeck, depuis le dossier v0.2.14 :

```bash
cp studio/StudioWindow.qml studio/StudioWindow.qml.pre-v0215
unzip -o ~/Downloads/edgedeck-studio-v0.2.15-tabs-style-fix.zip
./launch.sh
```

Retour arrière : arrêter EdgeDeck, restaurer `studio/StudioWindow.qml.pre-v0215` vers `studio/StudioWindow.qml` puis relancer.

## Recette graphique

Vérifier à 75, 125 et 200 % : les onglets restent fixes en haut, leur texte reste centré, le soulignement ne déborde pas ; cliquer les deux onglets puis tester Ctrl+molette (ou le modificateur choisi) et la molette normale. Les marges du compositeur Niri ne sont pas modifiées. Le rendu réel reste à vérifier sous Quickshell.
