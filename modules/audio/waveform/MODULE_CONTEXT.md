# Pilote Audio Waveform — contexte local (lot 12)

## Identité et responsabilité

Kind natif stable `audio_waveform`, F05.09, schéma 1, catalogue 18×9 / minimum 6×4. Le pilote reprend la PR #1 et ses dix formes (huit initiales, Wire Mesh et Neon Dual ajoutées ensuite), sans modifier le système audio. `Waveform.js` contient les règles, les formes stationnaires, l'enveloppe d'animation, les sources et les paramètres ; `AudioWaveformWidget.qml` visualise ; `StudioWaveformProperties.qml` configure. Le test local `test-waveform.js` est appelé par la suite globale.

## Dépendances publiques

- [Audio](../../../docs/contracts/audio-service.md) : catalogue de nœuds partagé et broker unique (AudioPeakBroker / AudioPeakTap dans le module audio). Entrées explicites `audioNodes`, `peakBroker`, thème, texte, préférences et activité ; pas de root, de routage, d'écriture du volume ni de second tracker.
- [M04](../../../docs/contracts/dashboard-schema.md) : règles locales par wid/kind, `pluginSetting` et `setPluginSetting`, aucun nouveau rôle pour un nouveau réglage. Le rôle de lecture `waveformPrefs` est réservé au repli historique de PR #1 ; son contenu original reste opaque au snapshot. Les nouvelles mutations écrivent uniquement `pluginSettings`.
- [Design](../../../docs/DESIGN_SYSTEM.md) : palette de l'hôte et contrôles Studio existants. L'aperçu statique ne reçoit ni nœud ni broker ; aucune minuterie ni capture.
- M01/M02 : intégration native bornée dans catalogue et hôtes existants. Pas de manifeste fictif : M01 rejette un kind natif ; M02 ne permet que metrics/stream et le shell n'injecte pas de registre de widgets. La capacité audio native ne peut être rendue publique sans évolution des contrats. Le pilote n'est pas une extension chargeable générique. Cette limite demeure après qualification du lot 15 ; la reprise ciblée n'est pas automatique pour ce kind natif. Aucun manifeste fictif ni extension de M01/M02.

## Cycle de vie

Sélection automatique = flux applicatifs de lecture, sans micro ni capture technique ; explicite = entrée/sortie/application unique. Absence, ambiguïté, mute ou format non MONO/FL-FR : indisponible, sans substitution. Une permission de moniteur pour chaque objet PwNode ; révocation avant transfert ; pas de commande audio. Les vues hors page, masquées ou désactivées et l'aperçu sont inactifs. La mesure de crêtes (40 ms) et le lissage (20 ms) ne sont ni PCM ni FFT. Dix formes, sensibilité 25–300 %, 32/64 ancres, réactivité, maintien, halo et symétrie selon mode. Valeurs invalides refusées par M04. Le retrait du dernier consommateur libère le moniteur.

## Validation et reprise

`node tests/test_waveform.js`, `./scripts/test-module.sh core`, `./scripts/test-module.sh audio`, `./scripts/test-module.sh studio`, `./scripts/test-release.sh`. Le test local vérifie les dix dessins, les ancrages, l'attaque/release, le silence, l'arbitrage et les préférences isolées, avec doubles. Le [test Qt du broker](../../../tests/qml/tst_AudioPeakBroker.qml) couvre transfert, destruction et remplacement ; les résultats individuels Qt et de [recette](../../../docs/QA.md) restent non communiqués. Lot 12 accepté globalement et clos sous dérogation limitée (gate 77). Voir [DEV_STATE](../../../DEV_STATE.md) pour les preuves et limites. Lot 15 : qualification globale acceptée par le mainteneur ; appliquer le régime global dès qu'un impact natif/partagé ou un doute subsiste. Retour arrière : conserver une copie privée du dashboard compatible sans Waveform avant retour à un catalogue antérieur au lot 12 ; sauvegarder l'original contenant le kind et les nouvelles préférences, ne pas réinitialiser.

Lot 14 — régression locale supplémentaire dans test-waveform.js : mutations M04 entrelacées sur deux wid, relecture du snapshot et indépendance des trames lors de la perte de signal. Aucune modification du code applicatif ni du contrat ; coexistence à qualifier sur la branche intégrée.
