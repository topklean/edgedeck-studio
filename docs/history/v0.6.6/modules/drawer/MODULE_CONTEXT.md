# Module Tiroir — état v0.5.17.6

**v0.5.17.6** : même fader et mètre L/R que le mixeur de page ; 48 px de zone fader, dimensions compactes du sabot et ordre, sélection, gestes, accès Studio préservés. [Comparaison](../../../../images/architecture/30-mixeur-design-a-b.svg).

**v0.5.17.5** : uniquement la liste de sélection de pistes dans Studio utilise `StudioTrackCheckBox` ; dimension et lisibilité améliorées, zoom existant. Le tiroir à l'écran, le mixeur, les pistes, les gestes et le store restent inchangés.


**v0.5.17.2** : retour de l’en-tête audio sans bouton Lecteurs ni popup, poignée et fermeture historiques. Aucun changement de geste, sélection, ordre ou mesure.

État documentaire v0.5.11 : implémentation identique à v0.5.10. Les repères de versions ci-dessous décrivent les évolutions historiques, non la version courante.

**v0.4.11** : Vumètre de crête segmenté à droite de chaque fader (12 segments, 7 px logiques, vert/jaune/rouge, extinction au silence et en muet). `PwNodePeakMonitor` natif Quickshell 0.3.2 mesure le signal, pas le réglage de volume ; l’échelle visuelle n’est pas calibrée en dBFS. Mesure uniquement pour les pistes affichées, dans la zone défilante visible, sur le widget actif ou le tiroir ouvert ; désactivée en muet. Aucun échantillon stocké ni envoyé. Les flux techniques du moniteur sont exclus du catalogue des pistes, dont le tableau reste stable lorsque seuls ces flux changent. `audioPeakMeter` (true) : interrupteur dans Apparence → Réglettes. Aucun changement de largeur de colonne, de course, de zone de volume, de tri ou de sélection. Schéma 1, aucun nouveau paquet pour Quickshell 0.3.2. Runtime PipeWire et QML à valider.

**v0.4.10** : Largeur Audio ajustée aux pistes réellement visibles après filtrage, largeur globale des colonnes et espacements ; 24 px de marges, minimum 160 px (220 px à vide), maximum 1000 px et marge écran historique. Le scroll horizontal reste actif en débordement. Ordre propre au tiroir, sauvegarde au relâchement, réinitialisation de l’ordre dans Studio ; autres widgets inchangés.

**v0.4.9** : le mixeur embarqué reçoit la largeur globale des colonnes et le bouton Son/Muet graphique. Aucun changement de la sélection, de la coque, des flèches masquées ou de la logique de gestes. Le scroll est borné après redimensionnement.

**v0.4.8** : `drawerAudioSelection` est un réglage indépendant : automatique par défaut ou liste de clés sélectionnées, y compris liste vide. Le store applique le filtre uniquement à la source Audio du tiroir ; les filtres du widget de page ne sont jamais modifiés. Les autres widgets et la géométrie restent inchangés.

**v0.4.7** : Hauteur Audio max 350 px logiques et marge basse de 8 px (hors Audio, dimensions historiques). Rangée de flèches supprimée du mixeur embarqué ; scroll horizontal tactile, vertical volume et fermeture sur en-tête inchangée. Aucun réglage persistant ajouté.

**v0.4.6** : Les nouveaux faders verticaux sont partagés avec le mixeur des pages ; leur hauteur est limitée proportionnellement dans le tiroir, sans modifier la coque ou les gestes.

**v0.4.5** : `drawerFlareRadius` 0–80 (14 par défaut) détermine les épaules ; limite effective par marge/hauteur, aucun changement des gestes ou du contour.
**v0.4.4** : `drawerShowBorder` (true par défaut) masque uniquement le double liseré, dans les deux modes de coque. `DrawerFlare.showBorder` redessine sans stroke ; `CoqueRim` est masqué en mode historique. Aperçu Studio réutilise ces composants ; fond, forme et interactions intacts.


**v0.4.3** : `drawerTopFlare` (false) dans Studio → Tiroir. `DrawerFlare` (Canvas sans entrée) suit la position du panneau, élargit seulement le décor de 14 px max de chaque côté, y=0 en position ouverte, double bordure sans trait supérieur. Mode historique conserve y=4 et CoqueRim. Coins inférieurs, contenu, marques, poignée et croix préservés. Les épaules sont décoratives ; toucher hors du rectangle de contenu conserve la fermeture extérieure.

Implémentation conservée : `core/WidgetDrawer.qml`, `core/DrawerGesture.qml`, `core/Drawer.js`, montage dans `shell.qml`, `components/CoqueRim.qml`, `studio/DrawerSettings.qml`. Sélection via `DashboardStore.overlayChoices/overlaySource` et `globalSettings.overlayWidget` (`audio`, `off`, `widget:<wid>`). Fallback Audio pour widget supprimé/incompatible. Un widget compatible à la fois ; pas de lecteurs ni chats dupliqués.

Invariants : z 120, progression bornée, geste depuis bord supérieur ; bande réservée 18 px minimum si actif, seuil vertical 64 px ; swipe horizontal préservé si bande globale active ; fermeture par poignée, ×, extérieur, Échap et Overview. État de visibilité non persisté ; layout et lecteur arrière-plan inchangés. Coque extérieure seule, sans textes d'en-tête ni contour de widget. `frameless` uniquement dans tiroir, groupe `anchors` sans `;` après accolade. Onglet Studio dédié, réglages globaux de bande/animation inchangés.

Tests : `./scripts/test-module.sh drawer`, puis tests complets. QA sur matériel.

Depuis 0.4.1 : lire `design/MODULE_CONTEXT.md` (chemin depuis la racine) avant une modification visuelle. Les tokens communs et composants visuels sont utilisés progressivement ; ne pas modifier les variantes locales ni les contrôles/gestes par un changement graphique. La palette reste dans `core/Layout.js`. Exécuter également `./scripts/test-module.sh design`.

Depuis 0.4.2 : Seul le bouton × reçoit la forme et le style globaux ; coque, Audio et widgets frameless restent inchangés.
