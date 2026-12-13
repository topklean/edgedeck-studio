# EdgeDeck Studio v0.2.2 — Low Latency Twitch

Correctif pour une installation Studio v0.2.1 (swipe et lecture en arrière-plan). Qt Multimedia >= 6.10, backend FFmpeg. Pas de nouvelle dépendance. Les options sont des indications au backend et le résultat dépend du flux.

## Installation

Arrêter EdgeDeck. Depuis le répertoire de l'application :

```sh
mkdir -p .backup-v021/{core,pages,widgets,studio}
cp shell.qml .backup-v021/
cp core/{Layout.js,DashboardStore.qml} .backup-v021/core/
cp pages/FavoritesPage.qml .backup-v021/pages/
cp widgets/WidgetHost.qml .backup-v021/widgets/
cp studio/StudioWindow.qml .backup-v021/studio/
cp ~/.config/edge-deck-studio/dashboard.json .backup-v021/  # si le fichier existe
unzip -o ~/Downloads/edgedeck-studio-v0.2.2-latency.zip
./launch.sh
```

La configuration existante est compatible ; le champ latencyProfile absent ou inconnu est normalisé à low. Les favoris et autorisations restent inchangés.

## Profils

Studio > sélectionner le widget Twitch favoris > Propriétés > LATENCE TWITCH. Le profil est mémorisé par widget. Il prend effet au prochain chargement de source : démarrage, changement de chaîne, de qualité ou reconnexion. Pour l'appliquer à un live en cours, arrêter puis relancer le lecteur. Une modification dans Studio ne coupe pas un stream à elle seule.

- Stable : Playback, probeSize = -1 (automatique).
- Low Latency (défaut) : LowLatencyStreaming, probeSize = -1.
- Ultra Low Latency : LowLatencyStreaming, probeSize = 524288 (512 Kio). En cas de coupure ou d'échec, revenir sur Low ou Stable.

Aucun changement au transport HLS direct, ni au décodage matériel. Les options Streamlink de faible latence ne sont pas utilisées, car Streamlink ne sert ici qu'à résoudre l'URL. La qualité Auto reste la meilleure qualité disponible au démarrage.

## Mesure

```sh
./launch.sh 2>&1 | grep --line-buffered -F '[EdgeDeck latency]'
```

Étapes : resolve_start, resolve_done, source_set, media_ready, playing_state, first_video_frame, retry_or_failure. total_ms = temps depuis le début de la tentative de résolution ; source_ms = temps depuis l'affectation imminente de la source. Une première trame signalée par le video sink n'est pas une preuve d'affichage physique, ni une mesure de la distance au direct Twitch. Les URL signées et les tokens ne sont pas inclus dans les nouvelles traces. Ne pas partager les URL HLS des logs FFmpeg. Le watchdog attend une trame (45 s maximum à partir du chargement), et non le simple état Playing.

## Validation

41 contrôles JS de validation du nouveau champ, aller-retour JSON et câblage statique ; 9652 assertions de layout ; 34852 assertions de swipe ; 32 tests Python sur l'arbre assemblé. Aucun test QML/Wayland/lecture Twitch réel dans l'environnement de préparation. Le gain de latence n'a donc pas été mesuré.

## Retour arrière

Arrêter EdgeDeck et restaurer les six fichiers sauvegardés :

```sh
cp .backup-v021/shell.qml .
cp .backup-v021/core/* core/
cp .backup-v021/pages/* pages/
cp .backup-v021/widgets/* widgets/
cp .backup-v021/studio/* studio/
./launch.sh
```

Le champ latencyProfile est ignoré par l'ancien validateur. La sauvegarde du dashboard est disponible si nécessaire (la restaurer uniquement si l'on souhaite aussi annuler les modifications de configuration).

Références : https://doc.qt.io/qt-6/qml-qtmultimedia-playbackoptions.html ; https://doc.qt.io/qt-6/qml-qtmultimedia-videooutput.html ; https://doc.qt.io/qt-6/qvideosink.html
