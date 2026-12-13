# Module audio

## Responsabilité
PipeWire, mixeur et routage.

## Points d’entrée
AudioService.qml, AudioRoutingService.qml, widgets/AudioMixer.qml. Rechercher les symboles dans les sources si nécessaire.

## Invariants
Un service partagé ; routes par wid, sorties existantes seulement ; FL/FR indépendants, MONO explicite, AUX/inconnu sans capture ; aperçus passifs.

## Contrat détaillé
[Référence v0.6.6](../../docs/history/v0.6.6/modules/audio/MODULE_CONTEXT.md) : lire les sections pertinentes avant modification ; les repères historiques ne remplacent pas le code courant.

Complément Waveform : arbitre `AudioPeakBroker` et adaptateur `AudioPeakTap`, catalogue existant, un seul grant par nœud, aucune action de routage. Capture uniquement pour consommateur actif ; Studio passif. Enveloppe de crêtes MONO/FL-FR, pas de PCM/FFT. Qualification réelle ouverte.

## Validation
`./scripts/test-module.sh audio` ; suite complète avant livraison. Recette réelle si impact runtime.
