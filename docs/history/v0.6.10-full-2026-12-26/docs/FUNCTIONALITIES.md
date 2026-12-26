# EdgeDeck Studio — Référentiel fonctionnel et spécifications

**Révision documentaire : 2026-12-16.** Base applicative : dépôt `topklean/edgedeck-studio`. Version de référence acceptée (`VERSION`) : **0.6.9**, recette R01–R10 validée globalement et dérogation QA limitée au lot 1 ; gate 77, voir DEV_STATE.

## 0. Objet, lecture et statut

Ce document inventorie les fonctions accessibles et leurs règles de comportement, indépendamment de la chronologie du changelog. Il sert de référentiel de non-régression et de point de départ à la recette v0.7.0. Les identifiants Fxx sont des repères documentaires stables, pas des identifiants de configuration.

- **S** : fonctionnalité livrée dans la référence 0.6.9 acceptée globalement par l'utilisateur. Cela ne signifie pas que chaque fonction a un PASS matériel individuel ni que le gate strict a réussi.
- **Q** : fonction ou modification implémentée, qualification encore ouverte.
- **P** : planifié ou non implémenté ; ne constitue pas un engagement de livraison hors roadmap.
- Les versions indiquées sont des repères établis par le changelog (introduction ou évolution explicitement documentée) ; « socle » signifie que l'introduction exacte n'a pas été établie.
- Les sources courantes font foi pour l'implémentation, [ROADMAP.md](ROADMAP.md) pour le périmètre futur, [DEV_STATE.md](../DEV_STATE.md) pour les validations réelles. En cas d'écart, documenter et vérifier avant de modifier le code. Les documents historiques servent à éclairer les acquis, non à réintroduire des fonctions supprimées.

**Navigation :** [Dashboard](#1-dashboard-et-catalogue) · [Studio](#2-studio) · [Gestes](#3-navigation-et-gestes) · [Design](#4-design-et-thèmes) · [Audio](#5-audio) · [Tiroir](#6-tiroir-global) · [Monitoring](#7-monitoring-et-système) · [Multimédia](#8-multimédia) · [Twitch lecture](#9-twitch--lecteur-et-statistiques) · [Chat](#10-twitch--chat-et-compte) · [Favoris](#11-twitch--favoris-et-organisation) · [Persistance](#12-persistance-et-robustesse) · [Sécurité](#13-sécurité-et-périmètre) · [Recette](#14-matrice-de-recette) · [Catalogue exhaustif](#annexe-a--catalogue-des-widgets).

## 1. Dashboard et catalogue

Dashboard tactile Linux, cible Corsair XENEON EDGE 2560 × 720, canvas nominal 1280 × 360 (grille 64 × 18, cellules 20 px logiques). Studio sur un autre écran. Socle Qt 6/QML/JS, Quickshell et Python, Arch Linux/Niri/Wayland.

| ID | Fonction et comportement attendu | Accès / réglage | Repère / état |
|---|---|---|---|
| F01.01 | Créer, nommer, sélectionner, organiser et supprimer des pages ; page neuve vide. | Studio → Pages et widgets, Overview pour réorganisation | 0.2.0–0.2.9 · S |
| F01.02 | Ajouter, sélectionner, déplacer, redimensionner et supprimer des widgets. Géométrie en cellules, bornage au canvas, absence de chevauchement et tailles minimales propres au type. | Studio, catalogue et inspecteur ; Overview | 0.2.0 · S |
| F01.03 | Catalogue par familles et types stables (`kind`), aperçu de configuration, widgets indépendants. | Studio → Pages et widgets | 0.2.0 · S ; type dédié 0.6.8 |
| F01.04 | Horloge, date, texte/note, cadre de regroupement (`group_frame`, couche arrière-plan autorisant la superposition des autres widgets, couleur/opacité de fond, bordure et texte via M04), image locale ; alignement vertical du texte (`top` / `center` / `bottom`) et bascule « Afficher le titre » remontés juste au-dessus du champ de saisie dans l’inspecteur Général. | Catalogue Utilitaires ; Inspecteur → Général / Cadre de regroupement | socle · S ; `group_frame` + alignement 0.6.9 · E |
| F01.05 | Preset Monitoring ajoute une page sans écraser les autres. | Studio | 0.2.6 · S |
| F01.06 | Suppression vérifiée par identité et révision de la cible, confirmation ordinaire configurable ; annulation sans mutation. | Studio et Overview, Suppr ou commande de suppression | 0.6.2–0.6.2.3 · S |
| F01.07 | Plusieurs instances selon le type. Lecteur `favorites` et page `twitch` uniques dans le catalogue ; plusieurs listes `twitch_favorites` et vidéos locales possibles. | Catalogue | 0.6.8 · S |

**Limites :** maximum 32 pages, 128 widgets. Identifiants `pid`/`wid` stables ; une suppression ou réorganisation ne doit pas toucher les autres instances. L'annexe A inventorie chaque entrée du catalogue courant.

Sources : [core](../core/MODULE_CONTEXT.md), [contrat dashboard](contracts/dashboard-schema.md), [LayoutCatalog.js](../core/LayoutCatalog.js), [contrat widget](contracts/widget-interface.md).

## 2. Studio

| ID | Fonction et comportement attendu | Accès / réglage | Repère / état |
|---|---|---|---|
| F02.01 | Quatre onglets natifs (Pages et widgets, Réglages globaux, Tiroir, Comptes), en-tête fixe et défilement local. M03 sous dérogation limitée — sélection par ID, contributions internes après Comptes, chargement à la première visite et conservation en mémoire. Voir [recette](QA.md). | Fenêtre Studio | 0.5.0, 0.5.9, 0.6.4 · S |
| F02.02 | Édition de la géométrie et des paramètres selon le type ; sélection et focus cohérents après création ; Entrée/Tab valide une saisie numérique, Échap annule. | Inspecteur | 0.2.4, 0.6.2.2–3 · S |
| F02.03 | Zoom 75–200 %, 125 % par défaut, pas molette 10 points ; raccourci modificateur + molette configurable (Ctrl par défaut). | Réglages globaux → Interface Studio | 0.2.3, 0.2.13–14, 0.6.4 · S |
| F02.04 | Préférences d'apparence, navigation, tiroir, commandes audio et compte Twitch ; rétablissements de familles et réinitialisation globale. | Onglets dédiés | 0.5.0–0.6.2.1 · S |
| F02.05 | Aperçus passifs utilisant le thème dashboard et les données disponibles ; aucun lecteur, capture audio, ordre envoyé au MPRIS, mutation ou appel Twitch implicite. | Canvas Studio | socle ; 0.6.8 · S |
| F02.06 | Survol, pression, sélection, focus et désactivation lisible ; contrôle du contraste. | Toute la fenêtre | 0.6.5 · S |
| F02.07 | Aperçu de la liste de favoris avec cache réel/initiales et préférences du widget ; pas d'avatar distant ni activation du service. | Canvas Studio | 0.6.8 · S ; préférences 0.6.9 · S |
| F02.08 | Inspecteur de la liste Twitch : taille du texte, mode, classement, statut, recherche et dépliage global de cette instance. | Pages et widgets → sélectionner Favoris Twitch → Favoris Twitch — présentation | 0.6.9 · S |
| F02.09 | Gestion explicite des favoris Twitch par compte affilié depuis Studio (F11.23), distincte de l’aperçu passif. | Comptes → Twitch → Gérer les favoris… | 0.6.9 · S ; par compte 0.6.10 · E |
| F02.10 | Devices : liste des sorties natives nommées (ambiguïtés et absences visibles), dimensions rapportées/inconnues, tactile inconnu. Association de test du Deck principal par nom exact, retour au choix de lancement, diagnostic multi-Deck hors Studio. Aucun effet sur fenêtres ni fichiers. Complément PR #19 : scan automatique des sorties Qt et relecture manuelle (« Scanner les écrans »), compteurs et métadonnées inconnues, reconnaissance XENEON EDGE sur modèle natif unique, caractéristiques Qt, scan enrichi automatique au démarrage du shell même sans Devices visible, changement des écrans et manuel, Qt/DRM/EDID/DDC/CI en lecture seule, complément facultatif Niri/wlroots/Hyprland/KScreen/XRandR ; sections Identification, Caractéristiques, Affichage et Réglages matériels, scan en tête, cartes adaptatives et valeurs réelles dédupliquées, indisponibilités regroupées, modes/échelle/VRR/rotation et VCP réels sur capacités et identité vérifiées, confirmation 20 s et tentative de retour ; aucun réglage automatique, pas de persistance applicative. | Studio → Devices | lot 13 · S (dérogation limitée ; gate 77, recette globale acceptée) ; complément PR #19 · S (accord mainteneur, gate 77, recette matérielle globale acceptée) |

**Interaction :** le zoom des menus overlay et du canvas est appliqué une seule fois ; l'aperçu d'opacité Twitch est temporaire, la sauvegarde se fait à la validation. Le thème Studio est indépendant par défaut (voir F04.02). Accès via `./studio.sh` ou démarrage avec `EDGE_STUDIO_OPEN=1`.

Sources : [studio](../studio/MODULE_CONTEXT.md), [CONFIGURATION](CONFIGURATION.md), [QA](QA.md), `studio/StudioWindow.qml`, `studio/StudioCanvasCatalog.qml`.

## 3. Navigation et gestes

| ID | Fonction / contrat | Réglage / interaction | Repère / état |
|---|---|---|---|
| F03.01 | Swipe horizontal suit le doigt ; seuil inclusif, retour si non atteint, axe dominant. | Réglages globaux → navigation ; seuil 25 % par défaut, 5–90 % | 0.2.1, 0.2.10 · S |
| F03.02 | Boucle des pages optionnelle, sans duplication, durée des animations configurable et indicateur de page facultatif. | `wrapPages` false ; animation 100 %, plage 0–200 % ; indicateur false | 0.2.10 · S |
| F03.03 | Overview : trois doigts, bouton optionnel, raccourci tray/IPC, `./overview.sh`. Sélection, réorganisation et navigation ; appui long sélectionne une cible à supprimer. | Geste activé et bouton visible par défaut ; seuil 32 px (12–120) | 0.2.9–10, 0.6.2 · S |
| F03.04 | Bande supérieure globale, tiroir avant Overview ; trois doigts annulent les déplacements en cours. | Bande 18 px (0–40) | socle · S |
| F03.05 | Arbitrage : vidéo zoomée avec débordement horizontal = pan prioritaire, sinon swipe ; pinch 2 doigts ; chat vertical indépendant ; fader vertical, horizontal = swipe sur page ou scroll en tiroir. | Gestes locaux ; verrouillage d'axe après 6 px pour les gestes concernés | 0.2.3–4, 0.3.4–5 · S |
| F03.06 | Continuité du lecteur Twitch hors page ; vidéo locale en pause. Les décors n'interceptent pas les entrées. | Changement de page / Overview | 0.2.1 · S |

Sources : [navigation tactile](contracts/touch-navigation.md), [navigation](../modules/navigation/MODULE_CONTEXT.md). Les tests simulés ne prouvent pas la distribution réelle des événements Qt/Wayland.

## 4. Design et thèmes

| ID | Fonction | Accès / règles | Repère / état |
|---|---|---|---|
| F04.01 | Huit thèmes dashboard : EdgeDeck Original, OLED Midnight, Nord, Catppuccin Mocha, Gruvbox, Cyberpunk, Forest, Arctic Light. | Studio → Réglages globaux ; `themeIndex` | socle · S |
| F04.02 | Studio Minimal par défaut ; choix des huit thèmes ou suivi facultatif du dashboard ; dernier thème local conservé. | Interface Studio ; `themeId`, `followDashboardTheme` | 0.6.2.1 · S |
| F04.03 | Formes original/carré/arrondi/pilule pour boutons, widgets, réglettes ; styles boutons original/outline/filled, widgets original/outline/flat. | Réglages globaux → apparence | 0.4.2–3 · S |
| F04.04 | Opacité widget 0–100 %, échelle des icônes 75–125 %, couleur original/accent/text/muted et traits original/thin/bold ; ne pas recolorer arbitrairement les images. | Réglages globaux | 0.4.3 · S |
| F04.05 | Réglettes : largeur du rail 4–12 px (7 défaut), style original/accent/muted, huit sabots (voir F05.05). | Réglages globaux | 0.4.3–5, 0.5.17.6 · S |
| F04.06 | Tokens communs, surfaces et états accessibles ; priorité aux overrides monitoring et variantes frameless ; aperçus sans effet réel. | Design System | 0.4.1, 0.6.5 · S |
| F04.07 | Panneau favoris harmonisé sur le thème effectif, y compris options déroulantes, confirmations et profil ; centré dans overlay, cible 720 px en consultation et 960 px en organisation (hauteur disponible), bornée à la fenêtre avec marge 16 px ; contrôles/options 56 px, texte 18 px, titre 24 px ; contenu défilant et Fermer accessible. | Widget Favoris → ⋯ | correctif 0.6.9 · S |

**Critère transversal :** aucun contrôle natif blanc imposé sur thème sombre ; vérifier aussi Arctic Light. Les dimensions de F04.07 sont des pixels logiques et des objectifs bornés, pas une promesse de taille physique. Ne pas modifier le thème utilisateur ni les gestes lors d'un correctif visuel.

Sources : [DESIGN_SYSTEM](DESIGN_SYSTEM.md), [design](../design/MODULE_CONTEXT.md), [LayoutOptions.js](../core/LayoutOptions.js), [QA](QA.md).

## 5. Audio

| ID | Fonction / comportement attendu | Accès / paramètres | Repère / état |
|---|---|---|---|
| F05.01 | Mixeur vertical PipeWire : pistes de sortie, entrée, applications/capture, volume et mute par piste ; service partagé entre widgets/tiroir. | Catalogue Audio → Mixeur audio vertical | 0.2.0, 0.4.6, 0.5.13 · S |
| F05.02 | Sélection, filtres et ordre de pistes ; appui prolongé 450 ms sur le nom pour réordonner. Ordres page/tiroir indépendants ; clés absentes conservées. | Inspecteur audio, onglet Tiroir ; manipulation des pistes | 0.4.8–10 · S |
| F05.03 | Largeur Auto ou fixe 70–150 px logiques ; icônes Son/Muet ; horizontal dans tiroir pour défiler, sur page pour naviguer. | Réglages globaux Audio | 0.4.7–9 · S |
| F05.04 | Vumètres temps réel (activés par défaut) : FL/FR indépendants, 2 × 14 segments ; MONO une colonne M ; AUX/surround/inconnu ou incohérent = indisponible. Une capture par piste visible, sans inventer de mesures. | Réglages globaux → vumètres | 0.4.11, 0.5.1, 0.5.17.6 · S |
| F05.05 | Huit sabots : `original`, `console`, `metal`, `rubber`, `studio-pro`, `aluminium-minimal`, `precision`, `soft-b` (Épuré — B). | Réglages globaux → réglettes | 0.4.5, 0.5.17.6 · S |
| F05.06 | Affecter une sortie Qt existante à Twitch Favoris ou à chaque vidéo locale, indépendamment par `wid` ; Défaut système efface la demande ; choix sauvegardé. | Studio → Pages et widgets → inspecteur → Sortie audio | 0.5.14–16 · S |
| F05.07 | Destination explicite disparue : conserver l'ID et appliquer mute de protection ; reconnexion du même ID rétablit la route sans annuler le mute volontaire. | Automatique ; diagnostic IPC | 0.5.16 · S |
| F05.08 | IPC `audioOutputs`, `audioRoute`, `audioReset` ; cible `widget:<wid>` ou rôle non ambigu ; erreurs explicites. | Instance active, voir routage | 0.5.16 · S |
| F05.09 | Waveform audio redimensionnable : dix formes stationnaires animées par enveloppe de crêtes natives MONO/FL-FR, 32/64 points d’ancrage fixes, sensibilité graphique 25–300 %, mesure à 40 ms, interpolation à 20 ms, réactivité, maintien des crêtes, halo et symétrie selon le mode ; automatique = maximum par canal des flux de lecture applicatifs, ou choix explicite d’une entrée, sortie ou application. Source absente/ambiguë : aucune substitution ; silence et mesure indisponible distincts. Pas de PCM/FFT ni d’enregistrement. | Studio → Audio → Waveform audio ; préférences par widget, aperçu statique identifié, aucun contrôle du volume. | Lot 12 accepté sous dérogation · S |

**Limites :** pas de création/administration de bus, de modification de défaut système, de renommage garanti des nœuds natifs ou de carte FL/FR forcée. Le mute de protection n'est pas une garantie de confidentialité sans qualification matérielle. L'ancien popup Lecteurs est retiré depuis 0.5.17.2 ; les commandes logiques internes restent distinctes des pistes PipeWire. La sélection des sorties se fait dans Studio.

Sources : [AUDIO_ROUTING](AUDIO_ROUTING.md), [audio](../modules/audio/MODULE_CONTEXT.md), [contrat audio](contracts/audio-service.md) (distingue existant et proposition), [DESIGN_SYSTEM](DESIGN_SYSTEM.md).

## 6. Tiroir global

| ID | Fonction | Interaction / réglage | Repère / état |
|---|---|---|---|
| F06.01 | Tiroir global : mixeur par défaut, contenu compatible choisi dans Studio ou désactivation. Pas de nouveau lecteur ; liste dédiée Twitch exclue. | Studio → Tiroir ; `overlayWidget` | 0.3.8–11, 0.6.8 · S |
| F06.02 | Ouvrir depuis le bord haut ou poignée, fermer par geste inverse, ×, toucher extérieur ou Échap. | Dashboard | 0.3.8 · S |
| F06.03 | Coque, raccord/flare, contour facultatif, rayon 0–80 (14 défaut), frameless interne. | Studio → Tiroir | 0.3.9, 0.4.3–5 · S |
| F06.04 | Mixeur étiré, défilement horizontal tactile sans flèches ; sélection et ordre indépendants des pages ; sélection explicitement vide ≠ automatique. | Tiroir → pistes ; réglages de largeur et de style partagés | 0.4.7–10, 0.5.17.5 · S |

Sources : [drawer](../modules/drawer/MODULE_CONTEXT.md), [configuration](CONFIGURATION.md), [QA](QA.md). Ouvrir/fermer ne doit ni changer de page ni modifier le volume ou interrompre le live.

## 7. Monitoring et système

| ID | Fonction | Réglage / comportement | Repère / état |
|---|---|---|---|
| F07.01 | Monitoring complet et métriques indépendantes : CPU, RAM, GPU, stockage, réseau, matériel et Linux. | Catalogue, voir annexe A | 0.2.5–6 · S |
| F07.02 | Trois synthèses : températures, RX/TX graphique, stockage ; mêmes collectes partagées. | Catalogue Monitoring | socle · S |
| F07.03 | Styles auto, number, ring, bar, line, area, bars, gauge, table, status ; unité, source, historique, intervalle, min/max et seuils avertissement/critique. | Inspecteur Monitoring ; intervalle 1/2/5/10 s, historique 30/60/300/900/3600 s | 0.2.5 · S |
| F07.04 | Couleur mesure/fond/bordure, rayon 0–40 px, bordure 0–8 px, transparent, design global facultatif, titre masqué, statistiques, légende. | Inspecteur Monitoring | 0.4.3 · S |
| F07.05 | Sondes réseau externes opt-in, SMART lecture seule, valeurs indisponibles explicites ; aucun privilège ni action sur services système. | Source/cible appropriée dans l'inspecteur | socle · S |
| F07.06 | Collecte mutualisée, validation JSON objet et CPU numérique fini, dernière donnée valide conservée ; erreurs métier acceptées. | Automatique | 0.6.6–7 · S |

**Limites :** présence d'une métrique au catalogue ne garantit ni capteur ni pilote ni outil disponible. Les unités, sources et styles sont détaillés dans le catalogue ; les valeurs absentes ne sont pas simulées en production. Les statistiques de trafic « depuis reset » ne sont pas une comptabilité réseau persistante. Preset non destructif (F01.05).

Sources : [monitoring](../modules/monitoring/MODULE_CONTEXT.md), [system](../modules/system/MODULE_CONTEXT.md), [LayoutCatalog.js](../core/LayoutCatalog.js), [LayoutOptions.js](../core/LayoutOptions.js), `backend/monitoring.py`, `backend/monitor_catalog.json`.

## 8. Multimédia

| ID | Fonction | Accès / règles | Repère / état |
|---|---|---|---|
| F08.01 | Cinq widgets MPRIS : précédent, lecture/pause avec pochette, suivant, contrôleur, titre/artiste. | Catalogue Multimédia | 0.2.7 · S |
| F08.02 | Service et choix du lecteur externe communs aux widgets/tiroir ; respecter capacités MPRIS et états indisponibles ; choix de session non persisté. | Contrôleur multimédia | 0.2.7 · S |
| F08.03 | Vidéothèque locale Qt Multimedia : liste de fichiers, sélection, lecture/pause, progression, volume. | Catalogue → Vidéothèque locale ; `EDGE_VIDEOS` ou `$HOME/Videos/EdgeDeck` | socle · S |
| F08.04 | Pause vidéo locale hors page, route audio individuelle persistante ; aperçu passif. | Automatique / inspecteur Sortie audio | 0.5.16 · S |
| F08.05 | Lecteur de musique local (`music_player`) : lecture multi-formats Qt Multimedia (MP3, WAV, FLAC, ALAC/M4A, OGG, OPUS, AIFF, WavPack, APE, AAC, WMA, DSD, CAF, MKA ; saut automatique des pistes vides/corrompues), jaquettes de répertoire (15 formats d’images courants), playlists standard (`.m3u`, `.m3u8`, `.pls`, `.xspf` : tiroir de gestion haut→bas calqué sur Twitch avec arbitrage `ownsPlaylistEdge`, création/import/suppression `.m3u8`, ajout de pistes intégré au Deck, drag & drop avec ordre sauvegardé par playlist dans `.m3u8` / `playlist-orders.json`, synchronisation temps réel Deck ↔ Studio), séparateur de colonnes Twitch ajustable (`splitRatio`), 7 styles de waveforms modernes (`capsule`, `soundwave`, `aurora`, `spectrum`, `bars`, `mirror`, `line`) dans 3 modes (`track`, `live`, `both`) avec scrub tactile/souris (extraction WAV native + FFmpeg avec cache disque), transport + volume unifiés aux icônes vectorielles minimalistes, continuité hors page configurable, route audio individuelle persistante (`audioDeviceId`), préférences par widget M04 (`MusicPlayer.js`) et aperçu Studio strictement passif. | Catalogue Multimédia → Lecteur de musique ; `EDGE_MUSIC` ou `$HOME/Music` ; inspecteur dédié + Sortie audio | 0.6.10 · E |

Pas d'intégration YouTube/Netflix active. MPRIS commande les lecteurs externes, il ne crée pas de lecteur intégré. Voir [media](../modules/media/MODULE_CONTEXT.md), [AUDIO_ROUTING](AUDIO_ROUTING.md), `pages/VideoPage.qml`, `widgets/MusicPlayerWidget.qml`, `backend/music_library.py`.

## 9. Twitch — lecteur et statistiques

| ID | Fonction | Accès / comportement | Repère / état |
|---|---|---|---|
| F09.01 | Lecteur HLS Qt Multimedia/Streamlink, sélection de chaîne favorite, stop, choix de qualité, volume/mute. | Widget historique « Twitch » (`favorites`) | socle · S |
| F09.02 | Profils Stable / Low Latency / Ultra ; Low par défaut. Stable HLS direct, Low/Ultra relais Streamlink avec repli direct ; profil appliqué au prochain lancement. | Inspecteur Twitch | 0.2.2, 0.6.3.0 · S |
| F09.03 | Zoom, pinch 2 doigts, pan borné au débordement sans zone vide, recentrage au changement de chaîne/zoom ; split vidéo/chat ajustable, chat toujours en mode agrandi sans en-tête/cadre et masquable. | Zone vidéo et séparateur | 0.3.4–6, 0.6.9 · S |
| F09.04 | Barre unifiée mobile bornée, ancrable au-dessus du chat, responsive ; automasquage 1500 ms hors ancrage, suspendu pendant interactions ; premier tap ferme les menus. | Tap vidéo, poignée six points | 0.5.2–4 · S |
| F09.05 | Visibilité, contour et opacité fond 0–100 % (90 défaut) par widget ; barre désactivée ne revient pas spontanément. | Inspecteur → Twitch View — Barre flottante | 0.5.6–7 · S |
| F09.06 | Statistiques vidéo déplaçables dans la zone vidéo et tableau défilant ; durées de démarrage, profil, tampon, transport, informations vidéo et mesures disponibles ; attendre première image pour FPS reçues et taille rendue. | Commande statistiques de la barre ; fermer bouton/Échap | 0.6.2.4–0.6.3.3 · S |
| F09.07 | Reprise au lancement sur page active : dernier live confirmé (première image valide mémorisée par wid), sinon premier favori confirmé en direct dans l'ordre enregistré, sinon attendre. Action manuelle/changement de page annule la reprise en attente. | Automatique | 0.6.3.1 · S |
| F09.08 | Le lecteur reste actif hors page et indépendant de l'état sélectionné des favoris ; retrait même du dernier favori ne coupe pas le stream. Qualité, chat et retries suivent `playbackChannel`. | Automatique | 0.6.8-alpha.1 · S |
| F09.09 | Widget Twitch « statistiques + chat » et cinq widgets de métriques : spectateurs instantanés, pic/moyenne observés, durée et titre du live. | Catalogue Streaming | socle · S |
| F09.10 | Route audio persistante du lecteur existant, distincte du volume/mute local. | Inspecteur Sortie audio | 0.5.16 · S |
| F09.11 | Widget « État du stream » (`stream_status`) inspiré du Stream Manager : état Connecté / Reconnexion / Déconnecté, débit réel (kbps) et FPS via OBS WebSocket v5 local ; sur le Deck, surface grisée et désaturée avec icône de déconnexion tant qu'OBS WebSocket est hors ligne ; aperçu Studio passif, collecteur actif uniquement si le widget est placé. | Catalogue Streaming → État du stream ; Studio → Comptes → OBS Studio | 0.6.9 · E |
| F09.12 | Widget « Scène OBS » (`obs_scene`) dans la catégorie `OBS` (instances multiples, un widget par scène) : choix de la scène OBS (liste détectée ou saisie manuelle), image personnalisée `.jpg`/`.jpeg`/`.png` optionnelle, activation/désactivation du titre et choix d'une icône Stream Deck (12 icônes SVG + aucune) dans l'inspecteur Studio via M04 (`ObsScene.js`) ; touche pleine surface habillée, scène active mise en évidence et non réactivée si déjà active, tuile grisée/désaturée + badge « Déconnecté » sur le Deck quand OBS est hors ligne, aperçu Studio passif. | Catalogue OBS → Scène OBS ; Inspecteur → Scène OBS | 0.6.9 · E |
| F09.13 | Widgets d’affichage d’objet OBS dans la catégorie `OBS` (`obs_source_show` « Afficher un objet (source) », `obs_source_hide` « Masquer un objet (source) » et `obs_source` « Basculer l’affichage d’un objet (source) », instances multiples, rétrocompatibilité totale de `obs_source`) : sélection de la scène OBS puis de l'objet/source (menus déroulants thématisés `StudioComboBox` peuplés via `GetSceneItemList`), image personnalisée `.jpg`/`.jpeg`/`.png` optionnelle, activation/désactivation du titre et icône Stream Deck via M04 (`ObsSource.js`) ; commande `SetSceneItemEnabled` sur la connexion OBS persistante unique, distinction visuelle Visible / Masqué (accent + badge œil ouvert/barré), tuile grisée/désaturée + badge « Déconnecté » sur le Deck quand OBS est hors ligne, aperçu Studio passif. | Catalogue OBS → Afficher / Masquer / Basculer un objet (source) ; Inspecteur → Afficher / Masquer / Basculer un objet OBS | 0.6.9 · E |
| F09.14 | Widget « Macro OBS » (`obs_macro`) dans la catégorie `OBS` (instances multiples) : enchaîne une séquence ordonnée d'actions OBS (changer de scène, afficher/masquer/basculer un objet, **basculer objet · timer · basculer** en une étape `source_pulse`) et d'actions **timer / temporisation** (`100 ms` à `10 min`, presets rapides + saisie en secondes) via `ObsMacroRunner` et la connexion OBS persistante unique ; image personnalisée `.jpg`/`.jpeg`/`.png` optionnelle et activation/désactivation du titre, compte à rebours + barre de progression en direct sur la tuile, annulation par second appui, tuile grisée/désaturée + badge « Déconnecté » sur le Deck quand OBS est hors ligne, persistance par `wid` via M04 (`ObsMacro.js`), aperçu Studio passif. | Catalogue OBS → Macro OBS ; Inspecteur → Macro OBS — séquence | 0.6.9 · E |
| F09.15 | Widgets de filtres OBS dans la catégorie `OBS` (`obs_filter_show` « Afficher un filtre d’un objet », `obs_filter_hide` « Masquer un filtre d’un objet » et `obs_filter_toggle` « Basculer l’affichage d’un filtre », instances multiples) : découverte des sources (objets de scènes, inputs `GetInputList`, scènes) et de leurs filtres via `GetSourceFilterList` sur la connexion OBS persistante unique, sélection de l'objet puis du filtre (`StudioComboBox` thématisés + saisie manuelle hors ligne), image personnalisée `.jpg`/`.jpeg`/`.png` optionnelle, activation/désactivation du titre et icône Stream Deck (`filter.svg` / `filter-off.svg` + catalogue OBS) via M04 (`ObsFilter.js`) ; commande `SetSourceFilterEnabled` (`set_source_filter` / `toggle_source_filter`), retour visuel Actif / Masqué, tuile grisée/désaturée + badge « Déconnecté » sur le Deck quand OBS est hors ligne, aperçu Studio passif. | Catalogue OBS → Afficher / Masquer / Basculer un filtre ; Inspecteur → Afficher / Masquer / Basculer un filtre OBS | 0.6.9 · E |

**Limites :** pas de garantie de latence ou d'absence de coupures ; les statistiques du relais mesurent le transfert local, pas la capacité réseau. Pic et moyenne sont des observations de la collecte, pas les statistiques historiques officielles du Creator Dashboard. Le lecteur historique reste unique, pas de nouveau lecteur pour chaque liste de favoris. Voir [twitch](../modules/twitch/MODULE_CONTEXT.md), [CONFIGURATION](CONFIGURATION.md), [QA](QA.md), `modules/twitch/TwitchPlaybackController.qml`, `PlaybackStats.js`.

## 10. Twitch — chat et compte

| ID | Fonction | Accès / comportement | Repère / état |
|---|---|---|---|
| F10.01 | Chat EventSub avec emotes et badges officiels, réponses, liens HTTP/HTTPS/www, copie partielle ou entière ; 100 messages maximum. | Chat Twitch | 0.2.8, 0.2.17–19 · S |
| F10.02 | Défilement vertical, suspension du suivi du bas et compteur de nouveaux messages, retour au direct explicite. | Chat | 0.2.19 · S |
| F10.03 | Envoi interactif uniquement dans le widget Twitch (`favorites`), limite 500 caractères ; bloc de saisie sur toute la largeur du panneau chat ; pseudo vérifié, aucune relance automatique ni écho local. | Champ en pied de chat | 0.5.8, 0.6.9 · S |
| F10.04 | Appui long/clic droit pour répondre, réagir, copier ; réaction = réponse emoji/emote à confirmer, pas API de réaction native. | Menu de message | 0.5.8 · S |
| F10.05 | Clavier AZERTY tactile non modal semi-transparent ancré au bas de la vidéo ; majuscules, chiffres, symboles, emoji/emotes et effacement Unicode sûr ; empreinte isolée des gestes vidéo. | Champ chat ; clavier physique également prévu | 0.5.17.2–4 · S |
| F10.06 | Brouillon conservé en cas de refus, effacé au changement de chaîne/compte ; réponse obsolète ignorée ; aucune action implicite. | Automatique | 0.5.8–9 · S |
| F10.07 | Multi-comptes Twitch : ajout, renouvellement d’autorisations, actualisation et déconnexion locale confirmée par compte (`twitch-accounts.json` mode `600`, reprise non destructive de `chat-token.json`). | Studio → Comptes → Twitch | 0.5.9 · S ; multi-comptes 0.6.10 · E |
| F10.08 | Lecture/écriture chat, lecture des suivis et sélection du compte Twitch affilié sur chaque widget Twitch (`favorites`, `twitch_favorites`, `twitch`, `chat`, `viewers`, `peak`, `average`, `duration`, `streamtitle` via `twitchAccountId` schéma 1) ; sélection automatique par défaut si un seul compte est configuré ; suspension des workers chat lors des mutations de compte, sans arrêt vidéo. | Comptes + Inspecteur → Compte Twitch ; `user:read:chat`, `user:write:chat`, `user:read:follows` | 0.5.9, alpha.2 · S ; multi-comptes 0.6.10 · E |
| F10.09 | Chat de ma chaîne et chat du widget statistiques : lecture seule ; le lecteur Favoris réutilise le chat connecté sur sa propre chaîne. | Catalogue Streaming | 0.5.8, 0.6.3.6 · S |
| F10.10 | Configuration OBS WebSocket v5 local (hôte, port, mot de passe optionnel masqué, switch reconnexion automatique, nombre de tentatives `0–99` avec `0` = illimité) stockée en mode `600` dans `obs.json`, avec connexion persistante unique réutilisée par tous les widgets OBS, bouton Reconnecter, test de connexion explicite et effacement local. | Studio → Comptes → OBS Studio | 0.6.9 · E |

Les panneaux YouTube et Autres outils de Comptes sont informatifs. Pas de modération, révocation distante ni catalogue personnel d'emotes. Sources : [twitch](../modules/twitch/MODULE_CONTEXT.md), [SECURITY](SECURITY.md), `core/TwitchAccount.qml`, `core/ObsAccount.qml`, `backend/obs_config.py`, `backend/obs_stream.py`, `modules/twitch/ChatComposer.qml`, `studio/StudioTwitchAccountProperties.qml`, [CHANGELOG](../CHANGELOG.md).

## 11. Twitch — favoris et organisation

### 11.1 Socle partagé (0.6.8)

| ID | Fonction | Comportement / accès | Repère / état |
|---|---|---|---|
| F11.01 | Ajout manuel par pseudo/URL Twitch, retrait local, sélection et profils avatar/nom. | Menu ⋯ du lecteur historique ; retrait confirmé selon réglage ordinaire | socle · S |
| F11.02 | Direct, hors ligne, inconnu distincts ; hors ligne atténué, erreur non assimilée à hors ligne. | Sélecteur et liste ; service profils partagé | 0.3.1–2 · S |
| F11.03 | Tiroir avatars sur zone chat, glisser vers le bas depuis son bord supérieur ; fermeture à sélection/toucher extérieur. | Chat du lecteur historique | 0.6.3.1–2 · S |
| F11.04 | État, profils, sélection persistée et mutations mutualisés. Worker état unique, worker profils unique, timer 60 s lorsque consommateur actif ; réponses obsolètes écartées. M05 clos sous dérogation, cache conservé et statut inconnu si réponse profils invalide. Une liste libère son abonnement si le service disparaît ou change. | `TwitchFavoritesService`, `TwitchFavoritesState` | alpha.1 · S |
| F11.05 | Migration locale non destructive et idempotente ; identifiants Twitch résolus opportunément, logins non résolus conservés ; fonctionnement local hors réseau. | Automatique, groupe Non classés | alpha.1 · S |
| F11.06 | Import manuel complet des chaînes suivies via compte existant ; compléter autorisations au besoin ; toutes pages récupérées avant fusion atomique. | Studio Comptes puis ⋯ → Importer les chaînes suivies | alpha.2 · S |
| F11.07 | Fusion additive, déduplication par ID, préserve favoris locaux non suivis, groupes, ordre ; aucune modification partielle si erreur. | Import | alpha.2 · S |
| F11.08 | Retrait local crée exclusion persistante (ID ou résolution différée) ; réimport ne recrée pas l'exclu ; ajout manuel lève l'exclusion ; jamais de désabonnement Twitch. | Retrait, ajout, import | alpha.2 · S |
| F11.09 | Widget autonome Favoris Twitch · liste, redimensionnable, plusieurs instances, nom/avatar/statut/catégorie/audience ; métadonnées de la réponse streams existante, sans collecteur de plus. | Studio → catalogue Twitch → Favoris Twitch · liste | 0.6.8 · S |
| F11.10 | Clic sur direct confirmé sélectionne le lecteur historique et navigue vers sa page ; si absent/occupé, message local. M05 clos sous dérogation, aucune navigation sur refus de la demande. Aucun lancement lors de simple consultation, import ou aperçu ; aucune création de lecteur. | Widget dédié | 0.6.8 · S |

**Préconditions :** compte valide et scope pour importer, réseau/API pour rafraîchir. Le stockage local reste utilisable sans réseau. Les profils sont traités par lots de 100 ; cela ne fixe pas une limite de 100 favoris. La sélection persistée n'est pas le canal actif ; seule une demande explicite acceptée déclenche un changement de lecture.

### 11.2 Organisation avancée (0.6.9 acceptée)

Dans Studio, sélectionner un widget Twitch pour choisir son **Compte Twitch** affilié (sélectionné automatiquement par défaut si un seul compte est configuré) et régler sa présentation ; ouvrir **Comptes → Twitch → Gérer les favoris…** sur le compte voulu pour organiser ses favoris affiliés (`favorites-<user_id>.json`, reprise non destructive de `favorites.json` pour le premier compte historique). Dans le widget dédié : **⋯** pour consulter les filtres et préférences ; **Éditer → ⋯** pour les mutations. Les préférences d'affichage restent propres à chaque `wid`.

| ID | Fonction | Comportement attendu | État |
|---|---|---|---|
| F11.11 | Créer, renommer, réorganiser des groupes personnalisés | Un niveau, un groupe par chaîne, groupes vides autorisés. Non classés protégé. | S |
| F11.12 | Supprimer un groupe | Confirmation explicite puis transfert des favoris vers Non classés dans leur ordre relatif, sans retrait ni exclusion. | S |
| F11.13 | Déplacement individuel ou multiple | Sélection des lignes en édition, destination puis Déplacer ici ; transaction unique, ordre relatif conservé. | S |
| F11.14 | Retrait multiple | Une confirmation explicite par opération (dialogue du widget dédié), annulation sans mutation ; exclusions persistantes et lecteur inchangé. | S |
| F11.15 | Ajout local et import dans le widget dédié | Sans changement de canal de lecture ; mêmes services et règles d'import/exclusion que le lecteur. | S |
| F11.16 | Recherche chaîne/groupe et filtre de statut | Tous/direct/hors ligne/inconnu ; aucun changement de données ou du lecteur. | S |
| F11.17 | Tris manuel, alphabétique, audience, direct | Direct prioritaire en consultation ; ordre manuel strict en édition ; pas de réécriture implicite du stockage. | S |
| F11.18 | Glisser-déposer des chaînes/groupes | En édition, tri Manuel et recherche vide uniquement ; poignée ↕ ; cible ligne/en-tête (fin de groupe) ; boutons de réorganisation également disponibles. | S |
| F11.19 | Liste/grille adaptative et sections repliables | Rendu selon espace disponible ; avatar, nom, statut, catégorie/audience si disponibles. Pas de miniature vidéo. | S |
| F11.20 | Profil minimal hors ligne/inconnu | Toucher la chaîne ne lance pas un flux ; état et informations disponibles. | S |
| F11.21 | Préférences persistantes par widget | `favoritePrefs` : mode list/grid (list), sort manual/name/audience/live (live), search (vide, max 120), filter all/live/offline/unknown (all), collapsed (vide), fontSize (14 px, entier 12–32). | S |
| F11.22 | Panneau filtres/édition accessible et thémé | Voir F04.07 ; même pour widget petit ou centaines de favoris, fermer sans défilement. En-têtes et lignes s’adaptent à la police ; les boutons du bandeau restent à 40 px. | S |
| F11.23 | Gestion des favoris affiliés depuis Studio → Comptes | Fenêtre dédiée ouverte par compte Twitch dans `Studio → Comptes → Twitch` (`Gérer les favoris…`), chargement local si nécessaire, sélection multiple et commandes d’organisation/import via l’instance par compte de `TwitchFavoritesService` ; aucun lecteur, collecte de profils ou chargement distant d’avatar propre à Studio. Les préférences du gestionnaire restent locales à la session. | E |
| F11.24 | Taille du texte par widget | 12–32 px, défaut 14, réglable depuis Studio et ⋯ ; texte secondaire, titres, hauteur des lignes et largeur des cellules de grille adaptés. Les autres instances gardent leur réglage. | S |

**Invariants :** aucune action de présentation ne modifie les groupes ou la lecture ; les mutations utilisent le verrou transactionnel existant, sans nouveau schéma ni collecteur. Le correctif UI ne modifie pas le backend. À vérifier sur deux instances, après redémarrage, au tactile et à la souris.

Sources : [ROADMAP](ROADMAP.md), [DEV_STATE](../DEV_STATE.md), [QA](QA.md), [README](../README.md), [twitch](../modules/twitch/MODULE_CONTEXT.md), `widgets/TwitchFavoritesWidget.qml`, `modules/twitch/FavoriteView.js`, `backend/favorites.py`, `backend/native_favorites.py`, `backend/followed_channels.py`, `core/LayoutOptions.js`.

## 12. Persistance et robustesse

| ID | Fonction / donnée | Autorité / emplacement | État |
|---|---|---|---|
| F12.01 | Pages, widgets, géométrie, page active, thème et réglages globaux ; schéma 1, IDs stables. [M04](contracts/dashboard-schema.md) clos sous dérogation limitée — paramètres locaux facultatifs par wid, conservation des champs opaques, refus des mutations incompatibles ou périmées. | DashboardStore ; `$EDGE_STUDIO_CONFIG/dashboard.json` sinon `${XDG_CONFIG_HOME:-$HOME/.config}/edge-deck-studio/dashboard.json` | S |
| F12.02 | Sauvegarde atomique, validation, suspendre autosave si JSON illisible ; préserver original ; aperçu temporaire non sérialisé. | Store unique, aucun inspecteur writer parallèle | S |
| F12.03 | Zoom/raccourci et thème Studio. | `studio.ini` voisin du JSON, section Studio | S |
| F12.04 | Sortie audio exacte `audioDeviceId` par wid ; chaîne vide = défaut, `hex:`/`text:` opaque, max 4096 caractères ; ID indisponible conservé, malformé refusé. | JSON dashboard ; IPC et Studio même mutation | S |
| F12.05 | Volume Twitch et dernière chaîne ayant produit première image ; mute temporaire non persisté. | `audio.ini` config Qt edge-deck, groupes Favorites et TwitchPlayback | S |
| F12.06 | Favoris : `schemaVersion:1`, groupes et favoris avec ID/login/groupId, exclusions et ordre des tableaux ; compatibilité projection historique channels/selected, verrou et migration sans perte. | `${XDG_CONFIG_HOME:-$HOME/.config}/edge-deck/favorites.json` | S |
| F12.07 | Préférences de liste/grille, filtre, recherche, tri, replis et police par wid ; normalisation et sauvegarde sans migration. | `favoritePrefs` dans dashboard.json | S |
| F12.08 | Compte et secrets Twitch séparés du dashboard. | `twitch.json`, `chat-token.json` dans config edge-deck | S |
| F12.09 | Démarrage, choix des écrans (`EDGE_OUTPUT`, `EDGE_STUDIO_OUTPUT`), ouverture Studio, tray et IPC ; [projection du lot 8](contracts/deck-target.md) hors shell, lot clos sous dérogation, sélection inchangée ; F02.10 projette ce choix en mémoire sans écriture ; sauvegarder avant retour arrière, jamais deux versions simultanées. | `launch.sh`, `studio.sh`, `overview.sh` | S |

Les commandes acceptées ne prouvent pas forcément l'écriture physique ni le son reçu. Vérifier les erreurs de sauvegarde. Ancienne version peut ignorer/effacer des options nouvelles ; sauvegarder les réglages avant rollback. Voir [CONFIGURATION](CONFIGURATION.md), [dashboard-schema](contracts/dashboard-schema.md), [INSTALLATION](INSTALLATION.md), [backend](../backend/MODULE_CONTEXT.md).

## 13. Sécurité et périmètre

| ID | Exigence / limite | État |
|---|---|---|
| F13.01 | Application locale non privilégiée, pas de lancement root ni modification Niri/Noctalia, paquets ou permissions sans autorisation. | S |
| F13.02 | Secrets Twitch hors dépôt, permissions 0600, écritures atomiques, verrous compte/chat/refresh ; pas de token dans QML, journaux ou archive. | S |
| F13.03 | API officielles, scopes minimaux, identité vérifiée, pas d'envoi automatique ni retry infini, pas de révocation distante. | S |
| F13.04 | Relais Streamlink sur 127.0.0.1, port éphémère, chemin aléatoire 192 bits, Host vérifié ; une requête valide, expiration sans client ~15 s ; chemin local et URL HLS signée confidentiels. | S |
| F13.05 | Routage vers sorties existantes seulement ; pas de création de bus, pas de changement système ni de redirection implicite vers OBS. | S |
| F13.06 | Collecteurs sans données fictives, sondes externes opt-in, SMART lecture seule ; JSON-lines et erreurs métier contrôlés. | S |
| F13.07 | Pas de cloud, base de données, notifications, multicomptes, framework supplémentaire ou import/export local additionnel dans le lot favoris. | Hors périmètre |

Le [Lab de développement](../lab/README.md) est distinct du dashboard. Ses données simulées ne sont jamais injectées dans les collecteurs de production (F13.06). Le lanceur refuse le mode root (F13.01).

**Évolutions non disponibles :** OBS, YouTube, lecteur musical intégré (panneaux informatifs éventuels, aucune version d'introduction engagée ici) ; stabilisation v0.7.0, tests complets et documentation finale (P). Les anciens popup Lecteurs et intégration QtWebEngine ne sont pas des fonctionnalités à restaurer. Les optimisations CPU/mémoire/cycle de vie restent un chantier reporté selon DEV_STATE. Sources : [SECURITY](SECURITY.md), [ROADMAP](ROADMAP.md), [DEV_STATE](../DEV_STATE.md), [AUDIO_ROUTING](AUDIO_ROUTING.md).

## 14. Matrice de recette

Cette matrice définit les vérifications, **pas** des résultats déjà obtenus. Consigner date, commit Git (ou archive historique), environnement Qt/Quickshell, résultat PASS/FAIL/SKIP/TIMEOUT et preuve dans [QA](QA.md) / [DEV_STATE](../DEV_STATE.md). Ne jamais déduire un PASS matériel d'un test statique.

| Domaine / IDs | Scénario de non-régression et résultat attendu |
|---|---|
| F01–02, F12 | Démarrer sur copie des réglages, tester ajout/édition/suppression/annulation, zoom 75/125/200 %, Entrée/Tab/Échap, relance : IDs et réglages conservés, aucune mutation depuis aperçu. |
| F02.10 / F12.09 | Devices : ouverture différée, même instance QObject du service au démarrage et dans le Loader M03 (test natif), scan au démarrage du shell et manuel enrichi Qt/DRM/EDID/DDC/CI, backend de session facultatif, quatre sections, capacités réelles et réglages physiques vérifiés/confirmés, choix exact/refus ambigu, disparition/retour, préconditions multi-Deck sans activation, thème/zoom/focus, INI et JSON inchangés. Voir [recette lot 13](QA.md#lot-13--qualification-du-pilote-devices) et [complément Devices](QA.md#devices--reconnaissance-et-aperçu-de-rotation). |
| F03 | Swipe seuil, boucle, trois doigts, Overview et retour, gestes en vidéo/chat/mixeur : pas de duplication ni action involontaire. |
| F04 | Huit thèmes, Studio indépendant/suivi, styles et états focus ; panneau favoris en petit/grand widget, thème clair/sombre et grande liste, scroll/fermeture. |
| F05–06 | Volume/mute, réordre, sélection vide, Auto/70/150, huit sabots, MONO/FL-FR/AUX ; ouvrir/fermer tiroir sans modifier page/live ; deux sorties existantes indépendantes, perte/reconnexion hors diffusion. |
| F07 | Preset non destructif, styles, valeurs absentes, capteurs réels disponibles, sondes opt-in ; une collecte partagée, dernier échantillon valide conservé. |
| F08 | Lecteur MPRIS externe, commandes respectant ses capacités, vidéo locale pause hors page et route audio. |
| F09 | Lecture, qualité, profils, split, zoom/pan/pinch, stats et reprise ; continuité hors page, stop même sans favori. |
| F10 | Compte, chat lecture seule/interactif, scroll, brouillon, clavier, réponse/réaction ; aucune émission involontaire, annuler déconnexion. |
| F11.01–10 | Import réel paginé, réimport sans doublon, conserver favoris locaux/ordre, retrait puis réimport/exclusion et réintégration manuelle, erreur sans mutation ; deux listes, cache passif, lecteur existant seul. |
| F11.11–24 | Créer groupe vide, renommer, réordonner, déplacer plusieurs chaînes, supprimer sans perte, vérifier Non classés protégé, tri manuel/recherche/filtre/repli/liste-grille, drag souris/tactile, annuler retrait, deux instances et redémarrage. Vérifier profil hors ligne sans lecture, panneau thémé, réglages par instance depuis Studio et gestion globale sans lecture/collecte additionnelle. |
| F12–13 | Persistance INI/JSON, migration sur copie, retour arrière, secrets exclus, pas de mutation système. |

### État QA à la date du référentiel

- 0.6.8 : qualification globale déclarée OK par l'utilisateur. Aucun détail chiffré Qt/smoke individuel fourni pour ce lot.
- 0.6.9 : recette R01–R10 déclarée validée globalement par l'utilisateur ; hors interface PASS (160 Python, 51 scripts JavaScript, Bash/AST/JSON/149 SVG) dans le conteneur, lint Qt, composants (75 PASS, 0 FAIL, 2 SKIP) et INI disque PASS rapportés sur le poste avant modification de VERSION. Gate 77 : smoke Quickshell SKIP ; validation cumulée et dérogation limitée au lot 1, aucun PASS nouveau runtime ou matériel inféré. Voir DEV_STATE pour la provenance.
- Les dérogations alpha.1 et lot 1 sont expirées à leur clôture ; aucun PASS smoke ni dérogation pour les lots suivants.
- Commandes de recette : `./scripts/test-module.sh <module>`, `./scripts/test.sh`, `python3 scripts/test-qml.py lint`, `python3 scripts/test-qml.py components`, `./scripts/test-release.sh`. Voir les préconditions dans [QA](QA.md) et [DEVELOPMENT](DEVELOPMENT.md).

## 15. Maintenance du référentiel

La maintenance suit [AGENTS.md](../AGENTS.md), le [guide documentaire](DOCS_GUIDE.md) et la [procédure de livraison](RELEASE.md). Les IDs, les exigences et les statuts fonctionnels ne sont pas modifiés par une simple refonte documentaire.

Chaque ajout, modification ou retrait fonctionnel doit mettre à jour ce document dans la même livraison : ID stable, description, accès, paramètres, interactions, version, statut, limitations, sources et scénario de recette. Ajouter un ID sans renuméroter les anciens ; marquer explicitement les retraits. Répercuter toute évolution du catalogue et des défauts de configuration. Ne pas transformer une proposition en fonctionnalité livrée ni une qualification partielle en PASS. Le document reste un index fonctionnel : les contrats détaillés, la roadmap, le code et l'état de validation conservent leurs responsabilités. Les données utilisateur ne doivent jamais être copiées dans ce référentiel.

## Annexe A — Catalogue des widgets

Inventaire extrait de `core/LayoutCatalog.js` de la référence 0.6.9. Les dimensions sont en cellules de grille (20 px logiques nominalement) ; le style affiché est le style de catalogue, distinct d'un override individuel. Les métriques ne garantissent pas la disponibilité matérielle. Les types historiques restent dans le socle S ; `twitch_favorites` est enrichi en 0.6.9 (S), `audio_waveform` est accepté globalement sous dérogation limitée au lot 12 (S, gate 77).

**119 types au catalogue**, dont 94 métriques de monitoring.

### CPU

| Type (kind) | Libellé | Unité | Style défaut | Taille / minimum |
|---|---|---|---|---|
| `cpu` | CPU | % | line | 14×8 / 7×4 |
| `cpu_core` | Charge par cœur | % | ring | 14×8 / 7×4 |
| `cpu_cores` | Tous les cœurs | % | bars | 20×10 / 9×5 |
| `cpu_freq` | Fréquence CPU | GHz | number | 14×8 / 7×4 |
| `cpu_power` | Puissance CPU | W | number | 14×8 / 7×4 |
| `load1` | Load average 1 min | — | number | 14×8 / 7×4 |
| `load5` | Load average 5 min | — | number | 14×8 / 7×4 |
| `load15` | Load average 15 min | — | number | 14×8 / 7×4 |
| `cpu_iowait` | CPU I/O wait | % | line | 14×8 / 7×4 |
| `top_cpu` | Top processus CPU | % | table | 20×10 / 9×5 |
| `temp` | Température CPU | °C | gauge | 14×8 / 8×4 |
| `psi_cpu` | Pression CPU | % | line | 14×8 / 7×4 |

### RAM

| Type (kind) | Libellé | Unité | Style défaut | Taille / minimum |
|---|---|---|---|---|
| `ram` | RAM | % | bar | 14×8 / 7×4 |
| `ram_used` | RAM utilisée | Gio | bar | 14×8 / 7×4 |
| `ram_total` | RAM totale | Gio | number | 14×8 / 7×4 |
| `ram_available` | RAM disponible | Gio | bar | 14×8 / 7×4 |
| `ram_cache` | Cache mémoire | Gio | bar | 14×8 / 7×4 |
| `ram_buffers` | Buffers mémoire | Gio | bar | 14×8 / 7×4 |
| `swap` | Swap | % | bar | 14×8 / 7×4 |
| `swap_used` | Swap utilisée | Gio | bar | 14×8 / 7×4 |
| `swap_total` | Swap totale | Gio | number | 14×8 / 7×4 |
| `zram_used` | ZRAM données originales | Gio | number | 14×8 / 7×4 |
| `zram_ratio` | Ratio compression ZRAM | × | number | 14×8 / 7×4 |
| `psi_memory` | Pression mémoire | % | line | 14×8 / 7×4 |
| `top_ram` | Top processus RAM | Mio | table | 20×10 / 9×5 |

### GPU

| Type (kind) | Libellé | Unité | Style défaut | Taille / minimum |
|---|---|---|---|---|
| `gpu` | GPU | % | ring | 14×8 / 7×4 |
| `vram` | VRAM | Gio | bar | 14×8 / 7×4 |
| `vram_total` | VRAM totale | Gio | number | 14×8 / 7×4 |
| `vram_pct` | VRAM utilisée (%) | % | ring | 14×8 / 7×4 |
| `gpu_temp` | Température GPU | °C | gauge | 14×8 / 7×4 |
| `gpu_hotspot` | GPU hotspot | °C | gauge | 14×8 / 7×4 |
| `gpu_mem_temp` | Température VRAM | °C | gauge | 14×8 / 7×4 |
| `gpu_clock` | Fréquence GPU | MHz | number | 14×8 / 7×4 |
| `gpu_mem_clock` | Fréquence VRAM | MHz | number | 14×8 / 7×4 |
| `gpu_power` | Puissance GPU | W | number | 14×8 / 7×4 |
| `gpu_fan` | Ventilateur GPU | RPM | number | 14×8 / 7×4 |
| `gpu_fan_pct` | Ventilateur GPU (%) | % | bar | 14×8 / 7×4 |
| `gpu_encoder` | Encodeur GPU | % | bar | 14×8 / 7×4 |
| `gpu_decoder` | Décodeur GPU | % | bar | 14×8 / 7×4 |
| `gpu_mem_busy` | Activité mémoire GPU | % | line | 14×8 / 7×4 |

### Stockage

| Type (kind) | Libellé | Unité | Style défaut | Taille / minimum |
|---|---|---|---|---|
| `smart_health` | Santé SMART | — | status | 14×8 / 7×4 |
| `ssd_wear` | Endurance NVMe consommée | % | bar | 14×8 / 7×4 |
| `smart_temp` | Température SMART | °C | gauge | 14×8 / 7×4 |
| `disk` | Espace disque | % | bar | 14×8 / 7×4 |
| `disk_used` | Disque utilisé | Gio | bar | 14×8 / 7×4 |
| `disk_free` | Disque libre | Gio | bar | 14×8 / 7×4 |
| `disk_total` | Capacité disque | Gio | number | 14×8 / 7×4 |
| `disk_read` | Lecture disque | Mo/s | area | 14×8 / 7×4 |
| `disk_write` | Écriture disque | Mo/s | area | 14×8 / 7×4 |
| `disk_iops` | IOPS | op/s | line | 14×8 / 7×4 |
| `disk_latency` | Latence I/O moyenne | ms | line | 14×8 / 7×4 |
| `disk_busy` | Activité disque | % | bar | 14×8 / 7×4 |
| `disk_temp` | Température disque | °C | gauge | 14×8 / 7×4 |
| `psi_io` | Pression I/O | % | line | 14×8 / 7×4 |

### Réseau

| Type (kind) | Libellé | Unité | Style défaut | Taille / minimum |
|---|---|---|---|---|
| `ping` | Ping ICMP | ms | line | 14×8 / 7×4 |
| `jitter` | Jitter ICMP | ms | line | 14×8 / 7×4 |
| `packet_loss` | Pertes ICMP | % | line | 14×8 / 7×4 |
| `dns_latency` | Temps résolution DNS | ms | line | 14×8 / 7×4 |
| `rx` | Réseau réception | Mo/s | area | 14×8 / 8×4 |
| `tx` | Réseau émission | Mo/s | area | 14×8 / 8×4 |
| `net_rx_total` | Trafic reçu depuis reset | Gio | number | 14×8 / 7×4 |
| `net_tx_total` | Trafic émis depuis reset | Gio | number | 14×8 / 7×4 |
| `net_rx_errors` | Erreurs réception | — | number | 14×8 / 7×4 |
| `net_tx_errors` | Erreurs émission | — | number | 14×8 / 7×4 |
| `net_rx_drops` | Paquets RX abandonnés | — | number | 14×8 / 7×4 |
| `net_tx_drops` | Paquets TX abandonnés | — | number | 14×8 / 7×4 |
| `net_state` | État interface | — | status | 14×8 / 7×4 |
| `net_speed` | Vitesse du lien | Mb/s | number | 14×8 / 7×4 |
| `local_ip` | Adresse IP locale | — | number | 14×8 / 7×4 |
| `tcp_connections` | Connexions TCP établies | — | number | 14×8 / 7×4 |
| `wifi_signal` | Signal Wi-Fi | dBm | number | 14×8 / 7×4 |
| `wifi_ssid` | SSID Wi-Fi | — | number | 14×8 / 7×4 |
| `wifi_freq` | Fréquence Wi-Fi | MHz | number | 14×8 / 7×4 |

### Matériel

| Type (kind) | Libellé | Unité | Style défaut | Taille / minimum |
|---|---|---|---|---|
| `sensor_temp` | Température capteur | °C | gauge | 14×8 / 7×4 |
| `fan_rpm` | Ventilateur système | RPM | number | 14×8 / 7×4 |
| `sensor_power` | Puissance capteur | W | number | 14×8 / 7×4 |
| `sensor_voltage` | Tension capteur | V | number | 14×8 / 7×4 |
| `sensor_current` | Courant capteur | A | number | 14×8 / 7×4 |
| `liquid_temp` | Température liquide | °C | gauge | 14×8 / 7×4 |
| `pump_rpm` | Pompe AIO | RPM | number | 14×8 / 7×4 |
| `battery` | Batterie | % | bar | 14×8 / 7×4 |
| `battery_runtime` | Autonomie batterie | h | number | 14×8 / 7×4 |
| `power_profile` | Profil énergétique | — | status | 14×8 / 7×4 |

### Linux

| Type (kind) | Libellé | Unité | Style défaut | Taille / minimum |
|---|---|---|---|---|
| `uptime` | Uptime | s | number | 14×6 / 7×4 |
| `hostname` | Hostname | — | number | 14×8 / 7×4 |
| `kernel` | Noyau | — | number | 14×8 / 7×4 |
| `distro` | Distribution | — | number | 14×8 / 7×4 |
| `process_count` | Processus | — | number | 14×8 / 7×4 |
| `service_state` | Service systemd | — | status | 14×8 / 7×4 |
| `services_failed` | Services en échec | — | table | 20×10 / 9×5 |
| `journal_errors` | Dernières erreurs système | — | table | 20×10 / 9×5 |
| `packages_updates` | Mises à jour locales pacman | — | table | 20×10 / 9×5 |
| `containers` | Conteneurs actifs | — | table | 20×10 / 9×5 |
| `vms` | VM libvirt (inventaire) | — | table | 20×10 / 9×5 |

### Monitoring

| Type (kind) | Libellé | Unité | Style défaut | Taille / minimum |
|---|---|---|---|---|
| `monitor_temperatures` | Tableau des températures | — | — | 13×9 / 9×6 |
| `monitor_network` | Réseau RX / TX (graphique) | — | — | 17×9 / 10×5 |
| `monitor_storage` | Tableau du stockage | — | — | 13×9 / 9×6 |

### Système

| Type (kind) | Libellé | Unité | Style défaut | Taille / minimum |
|---|---|---|---|---|
| `system` | Monitoring complet | — | — | 64×18 / 40×12 |

### Audio

| Type (kind) | Libellé | Unité | Style défaut | Taille / minimum |
|---|---|---|---|---|
| `audio` | Mixeur audio vertical | — | — | 28×18 / 10×8 |
| `audio_waveform` | Waveform audio | — | Modern Mirror | 18×9 / 6×4 |

### Twitch

| Type (kind) | Libellé | Unité | Style défaut | Taille / minimum |
|---|---|---|---|---|
| `favorites` | Twitch | — | — | 64×18 / 44×12 (unique) |
| `twitch_favorites` | Favoris Twitch · liste | — | — | 18×16 / 10×6 |

### Streaming

| Type (kind) | Libellé | Unité | Style défaut | Taille / minimum |
|---|---|---|---|---|
| `twitch` | Twitch · statistiques + chat | — | — | 64×18 / 42×12 (unique) |
| `stream_status` | État du stream | — | — | 20×7 / 10×4 |
| `chat` | Chat de ma chaîne | — | — | 20×18 / 10×7 |
| `viewers` | Spectateurs live | — | — | 14×6 / 7×4 |
| `peak` | Pic observé | — | — | 14×6 / 7×4 |
| `average` | Moyenne observée | — | — | 14×6 / 7×4 |
| `duration` | Durée live | — | — | 14×6 / 7×4 |
| `streamtitle` | Titre du live | — | — | 24×6 / 10×4 |

### OBS

| Type (kind) | Libellé | Unité | Style défaut | Taille / minimum |
|---|---|---|---|---|
| `obs_scene` | Scène OBS | — | — | 8×6 / 4×4 |
| `obs_source_show` | Afficher un objet (source) | — | — | 8×6 / 4×4 |
| `obs_source_hide` | Masquer un objet (source) | — | — | 8×6 / 4×4 |
| `obs_source` | Basculer l’affichage d’un objet (source) | — | — | 8×6 / 4×4 |
| `obs_filter_show` | Afficher un filtre d’un objet | — | — | 8×6 / 4×4 |
| `obs_filter_hide` | Masquer un filtre d’un objet | — | — | 8×6 / 4×4 |
| `obs_filter_toggle` | Basculer l’affichage d’un filtre | — | — | 8×6 / 4×4 |
| `obs_macro` | Macro OBS | — | — | 8×6 / 4×4 |

### Multimédia

| Type (kind) | Libellé | Unité | Style défaut | Taille / minimum |
|---|---|---|---|---|
| `media_previous` | Média précédent | — | — | 5×5 / 2×2 |
| `media_play` | Lecture / pause · pochette | — | — | 6×6 / 2×2 |
| `media_next` | Média suivant | — | — | 5×5 / 2×2 |
| `media_controls` | Contrôleur multimédia | — | — | 20×8 / 8×4 |
| `media_info` | Média en cours · titre / artiste | — | — | 16×4 / 5×3 |
| `video` | Vidéothèque locale | — | — | 64×18 / 32×10 |
| `music_player` | Lecteur de musique | — | — | 32×12 / 14×6 |

### Utilitaires

| Type (kind) | Libellé | Unité | Style défaut | Taille / minimum |
|---|---|---|---|---|
| `clock` | Horloge | — | — | 14×6 / 6×3 |
| `date` | Date | — | — | 18×5 / 8×3 |
| `text` | Texte / note | — | — | 16×6 / 4×3 |
| `group_frame` | Cadre de regroupement | — | — | 24×12 / 6×4 |
| `image` | Image locale | — | — | 20×12 / 4×3 |

## Annexe B — Paramètres de référence

Les valeurs ci-dessous proviennent des normaliseurs actuels ; elles décrivent la configuration persistée, pas nécessairement les libellés de l’interface.

### Options communes des widgets

| Clé | Défaut / contrainte |
|---|---|
| `label`, `path` | chaînes vides ; max. 500 et 2000 caractères |
| `fontSize` | 24 px, borné 10–80 |
| `hiddenJson`, `audioOrderJson` | `[]` ; pistes masquées et ordre audio |
| `showInputs`, `showOutputs`, `showApps` | true |
| `latencyProfile` | low ; stable/low/ultra |
| `twitchToolbarShowBorder`, `twitchToolbarEnabled` | true ; ancien contour global repris si absence de valeur locale |
| `twitchToolbarOpacity` | 90 %, 0–100 |
| `audioDeviceId` | chaîne vide ; uniquement lecteurs intégrés |
| `favoritePrefs` | voir F11.21 |

### Options globales


| Clé | Défaut |
|---|---|
| `swipeThreshold` | `25` |
| `wrapPages` | `false` |
| `showOverviewButton` | `true` |
| `overviewGesture` | `true` |
| `overviewThreshold` | `32` |
| `animationPercent` | `100` |
| `gestureStripHeight` | `18` |
| `showPageIndicator` | `false` |
| `overlayWidget` | `"audio"` |
| `drawerAudioSelection` | `""` |
| `drawerAudioOrder` | `"[]"` |
| `buttonShape` | `"original"` |
| `buttonStyle` | `"original"` |
| `widgetShape` | `"original"` |
| `widgetStyle` | `"original"` |
| `widgetOpacity` | `100` |
| `iconScale` | `100` |
| `iconColor` | `"original"` |
| `iconWeight` | `"original"` |
| `sliderTrackWidth` | `7` |
| `audioStripWidth` | `0` |
| `audioPeakMeter` | `true` |
| `sliderShape` | `"original"` |
| `sliderStyle` | `"original"` |
| `drawerTopFlare` | `false` |
| `drawerShowBorder` | `true` |
| `drawerFlareRadius` | `14` |
| `sliderHandleStyle` | `"original"` |
| `confirmDeletion` | `true` |

### Options monitoring

| Clé | Défaut |
|---|---|
| `monitorSource` | `""` |
| `monitorStyle` | `"auto"` |
| `monitorInterval` | `1000` |
| `monitorHistory` | `60` |
| `monitorMin` | `0` |
| `monitorMax` | `0` |
| `monitorWarn` | `0` |
| `monitorCritical` | `0` |
| `monitorColor` | `""` |
| `monitorBg` | `""` |
| `monitorBorder` | `""` |
| `monitorRadius` | `7` |
| `monitorBorderWidth` | `1` |
| `monitorTransparent` | `false` |
| `monitorUseGlobalDesign` | `true` sur tout nouveau widget ajouté (`false` en repli pour les anciens `dashboard.json` sans cette clé) |
| `monitorHideTitle` | `false` |
| `monitorStats` | `false` |
| `monitorUnit` | `""` |
| `monitorLegend` | `true` |

## Annexe C — Sources

- [README](../README.md) et [CHANGELOG](../CHANGELOG.md) : usage et repères historiques.
- [PROJECT_CONTEXT](../PROJECT_CONTEXT.md) : index des contextes de modules ; [ARCHITECTURE](ARCHITECTURE.md) et [contrats](contracts/INDEX.md) : frontières techniques.
- [CONFIGURATION](CONFIGURATION.md) : fichiers, options et variables d'environnement ; `core/LayoutOptions.js` : défauts et valeurs admises exécutables ; `core/LayoutValidation.js` : validation.
- [ROADMAP](ROADMAP.md), [DEV_STATE](../DEV_STATE.md), [QA](QA.md), [VALIDATION](VALIDATION.txt) : périmètre et preuves réelles, avec dates et limites propres à chaque lot.

Les intitulés des réglages peuvent évoluer sans changement de leur clé persistante. Vérifier l'interface et les sources courantes lors de chaque mise à jour. Ce référentiel n'est pas un audit exhaustif ligne par ligne ni un remplacement des contrats techniques.
