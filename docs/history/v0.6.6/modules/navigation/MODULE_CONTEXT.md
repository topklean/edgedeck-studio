# Module Navigation — état v0.6.2

**v0.6.2** · En Overview, un appui long immobile sélectionne une page ou un widget selon le mode. Le relâchement après déplacement garde le chemin de déplacement. Toute sélection doit être explicite avant Suppr ou le bouton central. Un changement de mode, de révision ou de page invalide la sélection. Aucun raccourci sur une page en lecture seule.

État documentaire v0.5.11 : implémentation identique à v0.5.10. Les repères de versions ci-dessous décrivent les évolutions historiques, non la version courante.

`core/Swipe.js`, `core/SwipeSurface.qml`, `core/Overview.js`, `shell.qml`, surfaces spécialisées `core/DrawerGesture.qml`, `ChatGesture.qml`, `VideoPanGesture.qml`, mixeur. Configuration : `core/Layout.js`, `core/DashboardStore.qml`, `studio/GlobalSettings.qml`.

Invariants : seuil configurable, axe dominant, mouvement suivant le doigt, wrap circulaire sans duplication de widgets, trois doigts Overview, maintien des lecteurs. Les gestes de volume/chat/split/pinch et du tiroir ne doivent pas naviguer involontairement. Le swipe d'une vidéo zoomée dépend du débordement horizontal. Toute modification d'une surface partagée requiert la recette des autres.

Tests : `./scripts/test-module.sh navigation`, puis tests complets ; gestes Qt/Wayland sur le XENEON.
