# Configuration — état actuel v0.6.3.2

## v0.6.3.2 · Gestes Twitch

Glisser vers le bas depuis le bord supérieur du chat pour afficher les avatars sur toute la zone de chat. Aucun bouton d’ouverture. La grille se ferme à la sélection ou au toucher extérieur. Le tiroir général reste accessible ailleurs sur le bord supérieur.

Les valeurs passent de 14 à 18 px, le titre de 18 à 23 px, les en-têtes de 15 à 19 px et la note de 13 à 17 px. Faire glisser le titre dans toute direction. Dans le tableau, commencer horizontalement pour déplacer le panneau ou verticalement pour faire défiler les lignes. Le déplacement reste borné à la vidéo.

## v0.6.3.1 · Reprise et tiroir des favoris Twitch

Au lancement, chaque widget Twitch Favoris de la page active reprend son dernier live encore en ligne. Sinon il choisit le premier favori confirmé en direct dans l’ordre enregistré. Sans direct confirmé, il attend une sélection manuelle. Un changement de page ou une action manuelle annule la reprise en attente.

La première image valide mémorise le login dans audio.ini, groupe TwitchPlayback, clé wid. Le premier lancement utilise la sélection existante si aucune lecture n’a encore été mémorisée. Les états inconnus sont ignorés. Aucun changement de schéma du dashboard ni nouvel accès réseau.

## v0.6.3.0 · Prototype Twitch faible latence

Dans Studio, sélectionner **Low Latency** pour Twitch Favoris, puis relancer le flux. Low et Ultra confient les segments à Streamlink. Stable reprend le chemin HLS direct de la v0.6.2.5. Le lecteur Qt, le routage audio et les gestes sont conservés.

## v0.6.2.4 · Diagnostic Twitch

La recherche commence immédiatement si le résolveur est libre. Low Latency demande une analyse initiale de 1 Mio au premier essai et conserve la taille automatique aux reprises. Ultra conserve 512 Kio et Stable les réglages Qt par défaut. Le profil choisi dans Studio s’applique au prochain lancement du flux. Une analyse plus courte peut manquer des informations. En cas de coupures, comparer avec Stable. Aucun gain sur le direct ne peut être garanti.

## Thèmes · v0.6.2.1

Le thème des pages et widgets est toujours désigné par `themeIndex` dans `dashboard.json` (schéma 1). Studio conserve ses choix dans le fichier voisin `studio.ini`. Les valeurs suivantes s’appliquent en l’absence de clés.

```ini
[Studio]
themeId=studio-minimal
followDashboardTheme=false
```

Les autres identifiants sont edgedeck-original, oled-midnight, nord, catppuccin-mocha, gruvbox, cyberpunk, forest et arctic-light. Un identifiant inconnu donne Studio Minimal. Le suivi remplace uniquement la palette effective. Le dernier choix local reste mémorisé et le sélecteur affiche le thème suivi.

Les deux boutons de rétablissement sont indépendants. Rétablir Studio Minimal désactive le suivi. Rétablir EdgeDeck Original change le dashboard et donc aussi la palette visible si le suivi est actif. Tout réinitialiser rétablit les deux thèmes, le suivi désactivé et les autres valeurs globales. La réinitialisation de la catégorie Interface Studio concerne le zoom, le raccourci et la confirmation de suppression.

## Suppressions · v0.6.2

`globalSettings.confirmDeletion` est un booléen facultatif du schéma 1. La valeur par défaut est true, y compris si la clé manque ou si son type est incorrect. Seul false désactive la confirmation des suppressions ordinaires. Dans Studio, ouvrir Réglages globaux → Interface Studio → Confirmer les suppressions. Le réglage s’applique aux pages, widgets et favoris. Il ne concerne ni la saisie de texte ni les confirmations de sécurité.

`globalSettings.sliderHandleStyle` conserve le défaut `original` et les sept choix existants. Nouveau choix `soft-b` (Épuré — B), sans migration de schéma. `audioPeakMeter` (booléen, true par défaut) active les mesures natives L/R ou MONO compatibles. Pas de nouveau réglage global. En revenant à une version antérieure, B est inconnu et peut être normalisé en `original` ; sauvegarder le JSON.

## Configuration et état persistant

| Élément | Emplacement / convention |
|---|---|
| Dashboard | `$EDGE_STUDIO_CONFIG/dashboard.json` ; sinon `${XDG_CONFIG_HOME:-$HOME/.config}/edge-deck-studio/dashboard.json` |
| Studio | `studio.ini` à côté du JSON, catégorie `Studio`, `zoomPercent` (125), `zoomWheelModifier` (ctrl) ; URL locale encodée par `StudioPreferences.qml` |
| Twitch | `${XDG_CONFIG_HOME:-$HOME/.config}/edge-deck/twitch.json` et `chat-token.json` : secrets, permissions 0600, ne jamais inclure dans les livraisons |
| Favoris | même dossier legacy `favorites.json` |
| Volume Twitch | `audio.ini` dans le dossier config Qt `edge-deck`, catégorie `Favorites` ; mute temporaire non persisté |
| Vidéos locales | `EDGE_VIDEOS` ou `$HOME/Videos/EdgeDeck` |
| Autres env | `EDGE_OUTPUT` (DP-3), `EDGE_STUDIO_OUTPUT` (DP-1), `EDGE_STUDIO_OPEN=1`, `EDGE_STUDIO_WHEEL_DEBUG=1` |

Le JSON utilise `schemaVersion:1`, `themeIndex`, `globalSettings`, `currentPage`, `pages[{pid,name}]`, `widgets[{wid,pid,kind,gx,gy,gw,gh,...}]`. Lire `Layout.js` et `DashboardStore.qml` pour les rôles exacts ; ne pas inventer de format ni remplacer la configuration par le preset. Les coordonnées sont des cellules, pas des pixels. Canvas 20 unités logiques par cellule sur la grille nominale. Configuration neuve : une page vide. Les réglages de navigation sont dans le JSON, le zoom/raccourci dans l'INI.

| Clé globale | Défaut | Plage |
|---|---|---|
| swipeThreshold | 25 | 5–90 % |
| wrapPages | false | booléen |
| showOverviewButton | true | booléen |
| overviewGesture | true | booléen |
| overviewThreshold | 32 | 12–120 px logiques |
| animationPercent | 100 | 0–200 % |
| gestureStripHeight | 18 | 0–40 px logiques |
| showPageIndicator | false | booléen |

Zoom 75–200 %, pas molette 10 points, raccourcis ctrl/shift/alt/meta/ctrlShift/ctrlAlt/disabled. Thèmes : EdgeDeck Original, OLED Midnight, Nord, Catppuccin Mocha, Gruvbox, Cyberpunk, Forest, Arctic Light. Nord a été utilisé par l'utilisateur, mais son thème actuel doit être lu depuis sa configuration, pas imposé.


Voir [contrat du dashboard](contracts/dashboard-schema.md) et [sécurité](SECURITY.md). La création de bus est exclue. Depuis v0.5.16, `widgets[].audioDeviceId` (Twitch Favoris / vidéo locale) contient la destination Qt encodée exacte : `""` ou champ absent = défaut système ; `hex:` suivi de paires hexadécimales minuscules ou `text:` suivi d’une chaîne non vide, maximum 4096 caractères. Un ID valide mais indisponible est conservé et le lecteur est mis en silence. Un ID explicite malformé suspend le chargement/sauvegarde via la validation existante ; aucun retour silencieux vers un autre bus. Aucun nouveau fichier ni version de schéma. Les mutations IPC sont également persistantes ; `audioReset` enregistre le défaut. Une ancienne version ignore ce champ et peut l’effacer à sa prochaine sauvegarde : conserver une copie du JSON avant rollback. Voir [routage](AUDIO_ROUTING.md).
