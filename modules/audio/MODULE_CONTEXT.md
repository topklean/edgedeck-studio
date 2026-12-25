# Module audio

## Responsabilité
PipeWire, mixeur et routage.

## Points d’entrée
AudioService.qml, AudioRoutingService.qml, widgets/AudioMixer.qml. Rechercher les symboles dans les sources si nécessaire.

## Invariants
Un service partagé ; routes par wid, sorties existantes seulement ; FL/FR indépendants, MONO explicite, AUX/inconnu sans capture ; jauges de son (`AudioMixer`, `AudioWaveformWidget`, `StudioAudioPreview`) pondérées en temps réel par le réglage de volume (`AudioLogic.peakValues(..., volume)` / `scalePeaks`) ; aperçus passifs.

## Contrat détaillé
[Référence v0.6.6](../../docs/history/v0.6.6/modules/audio/MODULE_CONTEXT.md) : lire les sections pertinentes avant modification ; les repères historiques ne remplacent pas le code courant.

## Validation
`./scripts/test-module.sh audio` ; suite complète avant livraison. Recette réelle si impact runtime.

Lot 2 (conception uniquement) : [frontière des services partagés](../../docs/contracts/modular-boundaries.md#m05--services-partag%C3%A9s-et-ressources). Préserver les deux catalogues distincts, le routage par wid et les propriétaires actuels ; aucune extraction ou modification matérielle.

Lot 12 — [pilote Waveform](waveform/MODULE_CONTEXT.md) clos sous dérogation limitée : broker unique de moniteurs et adaptateurs de consommateurs, revue de cycle de vie à qualifier sur PipeWire.
