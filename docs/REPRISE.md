# Fiche de reprise active — EdgeDeck Studio

> **Règle de maintenance** : ce document est la fiche de reprise vivante demandée par le mainteneur. À partir du 2026-12-20, il doit être **mis à jour à chaque session ou avancée** (nouveau SHA, décision, validation poste/conteneur, blocage, recette), en cohérence avec [AGENTS.md](../AGENTS.md), [DEV_STATE.md](../DEV_STATE.md) et [VALIDATION.txt](VALIDATION.txt). Il ne remplace ni les contrats ni le journal de preuves.

## 1. Référence courante

- **Dépôt exclusif** : `https://github.com/topklean/edgedeck-studio` (`git@github.com:topklean/edgedeck-studio.git`)
- **Branche / PR** : `feature/devices-edge-recognition-rotation` · PR #19 (brouillon — **ne pas fusionner sans accord explicite**)
- **Dernier commit de code analysé** : `4e436fedc8c5e446776aad271fa6b01fb965f09ca6f9896ec429209b927c781a`
- **Dernier commit documentaire poussé** : `3153806064a06cd0d63be35ecf4d67b656bc2c9614044f8162115eb1cc4af141` (code identique à `4e436fedc8c5`)
- **Base `origin/main`** : `672ea6c0c3ae33408f71886330083bcad9bdf7e4aeb13c3e947c2a1923e670d0`
- **VERSION** : `0.6.9` (à conserver)
- **Régime de reprise** : reprise ciblée lot 15 active sur le périmètre local [Devices](../plugins/devices/MODULE_CONTEXT.md) (index : [PROJECT_CONTEXT.md](../PROJECT_CONTEXT.md)).

## 2. Analyse de l'existant (`4e436fedc8c5`)

Diff PR #19 inspecté intégralement (23 fichiers entre `origin/main` et `4e436fedc8c5`) :

- **Frontières et contrats préservés** :
  - [shell.qml](../shell.qml) importe `qs.plugins.devices.runtime as DevicePlugin` et appelle `DevicePlugin.DeviceRuntime.instance.startup()` au démarrage (exception ciblée explicitement autorisée et consignée dans [modular-boundaries.md](contracts/modular-boundaries.md)).
  - Isolation stricte entre le module natif [plugins/devices/runtime/qmldir](../plugins/devices/runtime/qmldir) (`qs.plugins.devices.runtime` : singleton `DeviceRuntime` + `DeviceProbe`) et la vue Qt pure [plugins/devices/qmldir](../plugins/devices/qmldir) (`DevicesView` uniquement, testable en `QtTest` sans `Quickshell`).
  - [StudioPage.qml](../plugins/devices/StudioPage.qml) consomme la même instance QObject `DeviceRuntime.instance` que `shell.qml`, annule toute confirmation si la vue devient inactive et reste passif dans le Lab (`EDGE_LAB`).
  - Aucun accès ni écriture sur `DashboardStore`, `FileView`, `studio.ini`, `dashboard.json` ou la configuration Niri ; aucun changement de manifeste [plugin.json](../plugins/devices/plugin.json), de registre M01 ou d'hôte M03.
  - Transactions matérielles dans [device_apply.py](../plugins/devices/device_apply.py) bornées : commandes fixes sans shell ni `sudo`, revérification fraîche de l'identité (connecteur/modèle/série) et des capacités avant écriture, confirmation explicite 20 s, restauration vérifiée sur même identité/état, refus de restauration sur connecteur réutilisé, entrée vidéo `0x60` en lecture seule.
  - Thème et ergonomie : tokens/composants Studio préservés, carte d'association avec hauteur minimale `64 px` (`44 px` action + `2 × 10 px` marges), identifiants QML distincts (`identityRow` / `characteristicsRow`), aucun lien Markdown relatif cassé dans les documents PR #19.
- **Point technique relevé** :
  - Sous Python 3.14.10, [plugins/devices/device_apply.py](../plugins/devices/device_apply.py) (lignes 193–202) émet **5 `SyntaxWarning: 'return' in a 'finally' block`** (PEP 765). C'est le seul fichier `.py` du dépôt concerné. La logique et les 15 tests Devices Python passent (`DeviceRuntime` ignore `stderr`), mais ce warning apparaîtra dans le gate sous Python 3.14. **Décision en attente** : corriger avant ou après le gate global / la recette matérielle (pour éviter d'invalider prématurément `4e436fedc8c5`).

## 3. État des validations par provenance

### Machine cible mainteneur (2026-12-20, suite à `3153806` / code identique à `4e436fedc8c5`)

Extraits transmis par le mainteneur (SHA exact du poste, versions Qt/Quickshell/Python, décompte QtTest et cause exacte du `hors interface=SKIP` non inclus dans l'extrait ; aucun `FAIL` signalé) :

| Commande / étape | Statut | Détail communiqué |
|---|---|---|
| `python3 scripts/test-devices-runtime.py` | **PASS** | `Lab` + `startup et scan manuel` (singleton partagé, Loader réel) |
| `./scripts/test-plugin devices` | **PASS** | `PASS M01 : devices` + `PASS Lab : montage tab devices` |
| `python3 scripts/test-store.py` | **PASS** | `PASS M04: FileView, deux instances, disque et relance` |
| `./scripts/test-release.sh` — `lint` | **PASS** | `lint=PASS` |
| `./scripts/test-release.sh` — `components` & INI | **PASS** | `components=PASS`, `Studio INI: PASS (ecriture sur disque)` |
| `./scripts/test-release.sh` — `smoke` | **SKIP** | `outils absents: sway, swaymsg` |
| `./scripts/test-release.sh` — `hors interface` | **SKIP (77)** | Motif exact non inclus dans l'extrait |
| `./scripts/test-release.sh` — bilan global | **SKIP (77)** | `QA: SKIP (validation partielle)` |

Reste ouvert sur le poste : **recette matérielle XENEON EDGE** (et arbitrage sur les `SKIP` résiduels du gate `77`).

### Environnement isolé de reprise (2026-12-20 sur `4e436fedc8c5`)

Outils présents : `python3` 3.14.10, `bash`, `git`. Outils absents : `node`, `qmllint`, `qmltestrunner`, `quickshell`, `sway`, `swaymsg`, `niri`, `ddcutil`, `wlr-randr`, `xrandr`, matériel XENEON EDGE.

| Commande | Code | Statut | Détail réel |
|---|---|---|---|
| `python3 -m unittest discover -s tests -p 'test_device*.py'` | `0` | **PASS** | 15/15 OK (5 `SyntaxWarning` Python 3.14 sur `device_apply.py`) |
| `./scripts/test-plugin devices --static` | `0` | **PASS** | `PASS M01 : devices` |
| `./scripts/test-contracts` | `77` | **SKIP** | Python PASS (27 tests OK) ; JS SKIP (`node` absent) |
| `./scripts/test-module.sh core` | `77` | **SKIP** | Python PASS (27 tests OK) ; JS SKIP (`node` absent) |
| `./scripts/test-module.sh studio` | `77` | **SKIP** | Python PASS (18 tests OK) ; JS SKIP (`node` absent) |
| `./scripts/test-module.sh design` | `77` | **SKIP** | Python PASS (1 test OK) ; JS SKIP (`node` absent) |
| `python3 scripts/test-devices-runtime.py` | `77` | **SKIP** | `quickshell` absent |
| `./scripts/test-plugin devices` | `77` | **SKIP** | M01 PASS ; Lab `tab devices` SKIP (`quickshell` absent) |
| `python3 scripts/test-store.py` | `77` | **SKIP** | `quickshell` absent |
| `./scripts/test-release.sh` | `77` | **SKIP** | Python PASS (200/200), Bash PASS, AST/JSON/149 SVG PASS ; JS SKIP (`node`), lint/components/smoke SKIP |

## 4. Reste à finaliser (prochaines actions)

1. **Recette matérielle XENEON EDGE** ([QA.md](QA.md#devices--reconnaissance-et-aperçu-de-rotation), écran Studio distinct et sauvegardes préalables, sans publier de numéro de série réel) :
   - [ ] Démarrage shell Studio fermé → un seul scan initial ; ouverture Devices → sources Niri/EDID/DDC/CI cohérentes + clic « Scanner les écrans » sans warning QML.
   - [ ] Rotation réelle (`0°`, `+90°`, `-90°`, `±180°`) : changement physique + relecture, confirmation « Conserver » (< 20 s), puis **Annuler** et **expiration 20 s** avec restauration vérifiée.
   - [ ] Mode vidéo, échelle (slider passif jusqu'à « Appliquer »), VRR (si supporté), et au moins un VCP vérifié (ex. luminosité `0x10`) avec confirmation puis retour ; entrée `0x60` en lecture seule.
   - [ ] Vérification qu'aucune autre sortie, config Niri, `dashboard.json` ou `studio.ini` n'a été altérée.
2. **Décision de qualification sur les `SKIP` résiduels (`gate 77`) et le `SyntaxWarning` Python 3.14** :
   - Confirmer si une **dérogation limitée à la PR #19** est accordée pour `smoke=SKIP` (`sway`/`swaymsg` absents) et `hors interface=SKIP (77)` (ou préciser si les tests JS `node` sont disponibles/rejoués sur le poste).
   - Confirmer si le `SyntaxWarning` Python 3.14 de [plugins/devices/device_apply.py](../plugins/devices/device_apply.py) est laissé tel quel pour la PR #19 (préservation des preuves acquises sur `4e436fedc8c5`/`3153806`) ou traité dans un commit dédié (imposant requalification).
3. **Clôture et fusion PR #19** : reporter le résultat de la recette matérielle dans [DEV_STATE.md](../DEV_STATE.md), [VALIDATION.txt](VALIDATION.txt) et cette fiche ; attendre l'accord explicite du mainteneur avant toute fusion (`VERSION` conservée à `0.6.9`).

## 5. Sujets en cadrage (hors PR #19)

### Widget quota abonnement Google AI Pro / Gemini Pro (hors PR #19 — **en pause / bloqué**)

- **Statut** : **en pause / bloqué faute d'API REST publique officielle** (décision mainteneur du 2026-12-20 ; aucun code ni branche créée).
- **Décisions mainteneur recueillies** :
  - **`agy usage --json` écarté** explicitement par le mainteneur.
  - **Affichage souhaité** : vue détaillée complète (tous les groupes de modèles, fenêtres 5 h et hebdomadaire, solde AI Credits et statut du plan).
  - **Rafraîchissement souhaité** : automatique modéré (5 à 10 min uniquement si au moins un widget actif) + bouton manuel (avec cooldown anti-spam), zéro appel en aperçu Studio.
  - **Séquencement validé** : priorité à la finalisation de la PR #19 (Devices) ; tout futur développement se fera sur branche dédiée depuis `main` en **régime global**.
- **Raison du blocage technique** :
  - Google n'expose **aucune API REST publique officielle** pour les quotas grand public Google AI Pro (fenêtres 5 h / hebdo, AI Credits Google One).
  - Les seules API REST publiques existantes (`cloudquotas.googleapis.com`, `cloudbilling.googleapis.com`) couvrent uniquement un projet Google Cloud / Gemini API (RPM/TPM/RPD, facturation GCP), pas les compteurs grand public 5 h / hebdo.
  - **Exclusions fermes** : aucun endpoint interne non documenté, aucun scraping web (`gemini.google.com` / `one.google.com`), aucune extraction de cookies ou jetons privés.
- **Conditions de réouverture** : apparition d'une API publique officielle Google AI Pro, ou choix explicite du mainteneur de basculer sur un périmètre réduit **Google Cloud / Gemini API** (quotas/billing GCP).

## 6. Journal des mises à jour

| Date | SHA analysé | Résumé de la mise à jour |
|---|---|---|
| 2026-12-20 | `4e436fedc8c5` | Création de la fiche de reprise ; consignation de l'analyse PR #19, des validations communiquées sur le poste mainteneur, des contrôles exécutés en environnement isolé (Python 3.14.10), du point `SyntaxWarning` dans `device_apply.py` et de la checklist de finalisation gate global + recette XENEON EDGE. |
| 2026-12-20 | `4e436fedc8c5` | Ouverture du cadrage hors PR #19 pour un futur widget de quota abonnement Gemini Pro ; retour du blocage PTY (`/dev/ptmx`) sur `run_command` constaté après redémarrage serveur. |
| 2026-12-20 | `4e436fedc8c5` | Finalisation du cadrage widget quota Google AI Pro (vue détaillée complète, rafraîchissement 5–10 min + manuel, exécution après PR #19 sur branche dédiée depuis `main`) et documentation de la contrainte API officielle (`agy usage --json` vs API GCP Cloud Quotas/Billing, aucune API REST publique Google AI Pro grand public). |
| 2026-12-20 | `4e436fedc8c5` | Décision mainteneur : `agy usage --json` écarté (widget quota mis en pause faute d'API REST publique officielle Google AI Pro) et priorité donnée à la finalisation de la PR #19 Devices. Preuves synchronisées dans `docs/VALIDATION.txt`. En attente du retour poste (gate global + recette matérielle XENEON EDGE) et du rétablissement PTY (`/dev/ptmx`) pour toute vérification/opération Git locale. |
| 2026-12-20 | `4e436fedc8c5` | Génération de l'archive locale de transfert `edgedeck-studio-0.6.9-pr19-4e436fe.zip` (587 fichiers, 3,23 Mio, droits exécutables préservés, `.git/` et `__pycache__/` exclus, ignorée par Git via `*.zip`). |
| 2026-12-20 | `4e436fedc8c5` | Accès Git SSH (`git@github.com:topklean/edgedeck-studio.git`) confirmé après ajustement du profil `nono` ; publication documentaire (sans modification de code ni de `VERSION 0.6.9`) sur `feature/devices-edge-recognition-rotation` (`3153806`). |
| 2026-12-20 | `3153806064a0` | Consignation des retours automatisés de la machine cible : `test-devices-runtime.py` PASS (Lab + startup/scan manuel), `test-plugin devices` PASS (M01 + Lab tab), `test-store.py` PASS (M04 FileView), `test-release.sh` SKIP (77 : `lint=PASS`, `components=PASS`, `Studio INI=PASS`, `smoke=SKIP` sans `sway`/`swaymsg`, `hors interface=SKIP 77`). Recette matérielle XENEON EDGE restante. |
