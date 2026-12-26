# Contrat Service Audio (PipeWire)

> Version compacte. Version longue archivée : [backup intégral](../history/v0.6.10-full-2026-12-26/docs/contracts/audio-service.md).

## Propriétaires uniques (`shell.qml`)
- **`modules/audio/AudioService.qml`** : unique `PwObjectTracker` ; expose `audioNodes`, `audioKey(node)` (`out:`, `in:`, `app:`, `capture:`) et `peakBroker` (vumètres réels).
- **`modules/audio/AudioRoutingService.qml`** : unique `MediaDevices` ; expose le catalogue des sorties pour `StudioAudioRoute`, `RoutedAudioOutput`, `MusicPlayerEngine` et l’IPC.

## Invariants
- **Aucune duplication** : ni les widgets, ni le tiroir, ni les aperçus Studio ne créent de `PwObjectTracker` ou `MediaDevices`.
- **Jauges & volume** : `core/Audio.js` (`scalePeaks(values, volume)`, `peakValues(..., volume)`) indexe tous les vumètres (mixeur Deck, tiroir, Waveform, `StudioAudioPreview`) sur le réglage de volume de la piste.
- **Ordre & sélection** : `audioOrderJson` (widget) et `drawerAudioOrder` (tiroir) sont indépendants ; les clés absentes restent mémorisées.
- **Confidentialité** : mesure de crêtes uniquement, aucun enregistrement audio.
