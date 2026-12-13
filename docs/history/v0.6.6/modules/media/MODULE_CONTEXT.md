# Module Multimédia — état v0.5.17.1

**v0.6.1** · MediaService reste dans le shell et reçoit needsMedia. Voir le [contrat des collecteurs](../../../../../core/MODULE_CONTEXT.md).

**v0.5.17.2** : retrait du popup Lecteurs ; lecteurs et routage individuel inchangés. [Responsabilités](../../../../images/architecture/24-separation-studio-lecteur-mixeur.svg).

**v0.5.17.1** : import QtQml explicite dans `RoutedAudioOutput` pour corriger l’erreur de chargement `Non-existent attached object` signalée sur Arch. Contrats, cycle de vie, lecteurs et commandes inchangés ; démarrage à confirmer.

**v0.5.17** : Commandes Qt logiques par wid dans le mixeur/tiroir via le registre transitoire des véritables AudioOutput. Le writer Twitch préserve ses préférences ; le mute volontaire reste distinct du blocage. Pas de nœud PipeWire artificiel ni de nommage natif garanti. [Architecture](../../../../images/architecture/23-commandes-lecteurs-mixeur.svg). Runtime à qualifier.

**v0.5.16** : Route persistante par wid via le store et inspecteur ; aucune modification des lecteurs, du nom natif ou du contrôle MPRIS/Twitch. [Contrat audio](../../../../contracts/audio-service.md).

**v0.5.15** : Vidéo locale reçoit son widgetId ; chaque instance a une route indépendante, pas de nouveau lecteur. MPRIS externe inchangé. Les futures intégrations pourront réutiliser le contrat sans créer de bus.

**v0.5.14** : le lecteur Qt reçoit explicitement le service de routage et utilise `RoutedAudioOutput` pour le rôle `video`. Aucun nouveau lecteur, changement de volume, de gestes, de MPRIS/OAuth ou de persistance. Voir [prototype](../../../../AUDIO_ROUTING.md).

État documentaire v0.5.11 : implémentation identique à v0.5.10. Les repères de versions ci-dessous décrivent les évolutions historiques, non la version courante.

**v0.4.3** : surface du groupe média suit l’apparence globale hors frameless. Taille des glyphes Canvas et teinte hors pochette, état indisponible atténué ; image et zones de geste inchangées. Épaisseur des traits SVG ne concerne pas les glyphes pleins MPRIS.

Implémentation conservée : `core/MediaService.qml`, `core/Media.js`, `widgets/MediaWidget.qml`, `widgets/MediaButton.qml`, raccordement `shell.qml`/`widgets/WidgetHost.qml`. Options `studio/StudioWidgetProperties.qml`, aperçu `studio/StudioCanvasCatalog.qml`. Vidéo locale : `pages/VideoPage.qml`.

Invariants : un service MPRIS partagé ; préférences de lecteur pour la session, non persistées. Respecter les capacités annoncées ; aperçu sans commande réelle. Widget de page et tiroir réutilisent le service. Vidéo locale pause hors page, contrairement à Twitch. Pas de QtWebEngine, pas d'intégration Netflix/Streaming abandonnée.

Tests : `./scripts/test-module.sh media`, puis tests complets ; lecture réelle et MPRIS sur poste cible.

Depuis 0.4.1 : lire `design/MODULE_CONTEXT.md` (chemin depuis la racine) avant une modification visuelle. Les tokens communs et composants visuels sont utilisés progressivement ; ne pas modifier les variantes locales ni les contrôles/gestes par un changement graphique. La palette reste dans `core/Layout.js`. Exécuter également `./scripts/test-module.sh design`.

Depuis 0.4.2 : `MediaButton` applique la forme et le style globaux aux commandes sans pochette ni icône d’application et hors frameless. Le décor des images reste historique, les actions et gestes restent identiques.
