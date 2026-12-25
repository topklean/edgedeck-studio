# Fiche de reprise active — EdgeDeck Studio

> **Règle de maintenance** : ce document est la fiche de reprise vivante demandée par le mainteneur. À partir du 2026-12-20, il doit être **mis à jour à chaque session ou avancée** (nouveau SHA, décision, validation poste/conteneur, blocage, recette), en cohérence avec [AGENTS.md](../AGENTS.md), [DEV_STATE.md](../DEV_STATE.md) et [VALIDATION.txt](VALIDATION.txt). Il ne remplace ni les contrats ni le journal de preuves.

## 1. Référence courante

- **Dépôt exclusif** : `https://github.com/topklean/edgedeck-studio` (`git@github.com:topklean/edgedeck-studio.git`)
- **PR clôturées le 2026-12-20** :
  - **PR #19** (`feature/devices-edge-recognition-rotation`) fusionnée dans `main` (`30b926f`, code applicatif `4e436fedc8c5`).
  - **PR #18** (`docs/post-refactor-cleanup`) réconciliée sur `main` (`30b926f`) et clôturée sur accord du mainteneur (archivage `docs/history/modularisation-0.6.9/` + documents actifs compacts intégrant PR #19).
- **Dernières fusions clôturées le 2026-12-23** :
  - **`feature/widget-obs-scenes`** fusionnée dans `main` (`2fe6b25`, candidat applicatif `b9d6b9c`, base `f78a26a`) sur accord explicite du mainteneur.
  - **`feature/widget-obs-source`** fusionnée dans `main` (`c60cb42`, candidat applicatif `346f9d9`, base `2fe6b25`) sur accord explicite du mainteneur : widgets OBS `obs_source` (« Afficher / masquer source ») et `obs_macro` (« Macro OBS » + timers `0,5 / 2 / 5 / 7 / 10 s`, pas `0,1 s`, action `source_pulse`), image personnalisée `.jpg`/`.jpeg`/`.png` + bascule titre sur les widgets OBS, état visuel OBS déconnecté sur le Deck (désaturation `saturation: -1.0`, grisement et badge neutre `ObsDisconnectedBadge` sur `obs_scene`, `obs_source`, `obs_macro` et `stream_status`), sélection multiple (`Ctrl+clic` toggle, `Shift+clic` plage, rectangle translucide à bords lumineux) et actions groupées / déplacement unifié hors bornes / copier-coller de widgets dans Studio (clonage M04 inclus).
  - **`feature/studio-pages-widgets`** fusionnée dans `main` (`daebc5b`, candidat applicatif `d73c0f2`, base `c60cb42`) sur accord explicite du mainteneur (« fusionne tous les changements dans main ») : barre d'icônes d'actions rapides pages (`Nouvelle`, `Dupliquer` M04, `Monter`, `Descendre`, `Supprimer`), édition inline dans la liste et en haut du canvas, overlay d'actions au survol (`hoverActionsDelayMs` caché dans `studio.ini`), réordonnancement animé par poignée (seuil 50 %, emplacements ombrés, ghost transparent sans bordure), colonne Pages rétractable en rail `38 px` (surbrillance/clic/volet flottant, séparateur figé), déplacement fluide gauche/droite de l'inspecteur, barre de raccourcis au-dessus de l'aperçu (Annuler/Refaire 10 étapes réconcilié sur place + `Ctrl+Z` / `Ctrl+Shift+Z`, suppression, aimant de grille, taille de grille `÷2` défaut / `1×` / `×2`), drag & drop libre sur le canvas (poussée automatique en cascade, ombre cible sans contour, transparence 50 %, animations linéaires) et clipping arrondi/capsule `design/EdgeRoundedClip.qml` sur tous les widgets/images concernés. Dérogation locale au gate préalable `0` expirée à la fusion.
- **Livraison `0.6.10` clôturée le 2026-12-24** :
  - **`feature/obs-filters-sources`** fusionnée dans `main` (`87341b6`, candidat applicatif `bfa522b`, base `daebc5b`) sur accord explicite du mainteneur, avec passage de `VERSION` de `0.6.9` à `0.6.10` : widgets OBS filtres et déclinaisons d'objets (`obs_source_show`, `obs_source_hide`, `obs_source`, `obs_filter_show`, `obs_filter_hide`, `obs_filter_toggle` sur connexion WebSocket v5 persistante unique), correctifs QtTest composants (`StudioSelectionFocus`, `hoverDelayTimer`), cadre de regroupement (`group_frame`, couche arrière-plan bicouche `backdrop: true`, M04), alignement vertical du texte (`titleVAlign` : `top`/`center`/`bottom`) et remontée du switch « Afficher le titre » dans `Général`. Aucun tag créé ; branche distante `feature/obs-filters-sources` conservée intacte.
  - Validation réelle sur `0.6.10` (environnement isolé) : `./scripts/test.sh` SKIP (`77` : 220/220 Python PASS, Bash PASS, AST/JSON/204 SVG PASS ; JS SKIP `node` absent). Aucun journal `node`/`qmllint`/`qmltestrunner`/`./launch.sh` de machine cible communiqué à cette livraison — à exécuter sur poste cible pour qualification complète.
- **Correctifs et évolutions Studio/Monitoring fusionnés le 2026-12-25** :
  - **`fix/page-drag-skip-origin`** fusionnée dans `main` (`7130c78`, candidat applicatif `74a00a2`, base `7f09180`, VERSION `0.6.10` conservée) sur accord explicite et dérogation du mainteneur : drag des pages gardant l’ombre source vide sans marqueur vertical, jauge semi-circulaire non tronquée, simulation éphémère directe sur le Deck et transitions couleurs 3 zones (**0–70 %**, **70–90 %**, **90–100 %**) avec configuration Studio (`monitorColor`, `monitorWarnColor`, `monitorCriticalColor`). Validation isolée : `./scripts/test.sh` SKIP (`77` : 223/223 Python PASS, Bash PASS, AST/JSON/204 SVG PASS ; JS SKIP `node` absent).
  - **`style/inspector-fold-option-b`** fusionnée dans `main` (candidat applicatif `9de11b4`, base `7130c78`, VERSION `0.6.10` conservée) sur accord explicite du mainteneur : sections d’inspecteur Option B (pilule + barre d’accent gauche + guide vertical continu `2 px`), barre d’icônes unifiée (`Copier`, `Coller`, `Tout déplier`, `Tout replier`, `Repli automatique` persisté `inspectorAutoCollapse` dans `studio.ini`, `Supprimer` destructif en fin de barre) et restauration du focus clavier après ajout/copie/collage d’un widget. Validation isolée : `./scripts/test.sh` SKIP (`77` : 224/224 Python PASS, Bash PASS, AST/JSON/209 SVG PASS ; JS SKIP `node` absent). Dérogation locale expirée à la fusion ; aucune dérogation active.
- **VERSION** : `0.6.10` (tag repère antérieur `v0.6.9-modularisation.1` `672ea6c` intact ; aucun tag `0.6.10` créé sans accord)
- **Régime de reprise** : reprise ciblée lot 15 active uniquement sur périmètre local démontré ; **régime global obligatoire** pour le prochain chantier (widget quota GCP Option A). Aucune dérogation active.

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

1. **Suite fonctionnelle** : ouverture d'une branche dédiée depuis `main` pour le widget quota Google Cloud / Gemini API (Option A, § 5 ci-dessous), en **régime global**, dès feu vert du mainteneur.
2. **Point technique mineur conservé** : 5 `SyntaxWarning` Python 3.14 (PEP 765) dans [plugins/devices/device_apply.py](../plugins/devices/device_apply.py) (lignes 193–202), non bloquants, à nettoyer dans un futur lot de maintenance si souhaité.

## 5. Sujets en cadrage (hors PR #19)

### Widget quota Google Cloud / Gemini API (hors PR #19 — **cadrage verrouillé, en attente de clôture PR #19**)

- **Statut** : **cadrage complet verrouillé le 2026-12-20** (aucun code ni branche créée ; **séquencement reconfirmé** : attendre la clôture finale de la PR #19 Devices avant d'ouvrir une branche dédiée depuis `main`).
- **Source officielle retenue (Option A)** :
  - **API REST officielles Google Cloud** sur un projet GCP dédié : `cloudquotas.googleapis.com` (quotas/limites du projet) et `cloudbilling.googleapis.com` (facturation/budget/crédits GCP si accessibles selon IAM).
  - **Services GCP suivis au choix** : `generativelanguage.googleapis.com` (Gemini API / AI Studio) et `aiplatform.googleapis.com` (Vertex AI).
  - **Authentification** : **Application Default Credentials (`gcloud auth application-default`)** sur le poste — **aucun nouveau flux OAuth** dans EdgeDeck, aucun secret ni jeton persisté dans `dashboard.json`, `studio.ini`, les logs ou les commits.
  - **`agy usage --json` écarté** ; exclusions fermes conservées (aucun endpoint interne non documenté, aucun scraping web, aucune extraction de cookies/jetons privés).
- **Périmètre de données exact (sans promesse fictive)** :
  - Quotas et limites du projet GCP / Gemini API & Vertex AI (RPM/TPM/RPD, limites actives, état de facturation/crédits du projet si exposé).
  - **Limite assumée** : ces API GCP ne remontent pas les compteurs grand public Google AI Pro (fenêtres 5 h / hebdo ni AI Credits Google One).
- **Architecture et règles EdgeDeck prévues (régime global obligatoire)** :
  - Nouveau `kind` natif dans [core/LayoutCatalog.js](../core/LayoutCatalog.js) (M02 ne persiste pas de widgets d'extension dans `dashboard.json`), service/collecteur unique M05 + worker Python borné dans `backend/`, préférences individuelles additives par `wid` dans `DashboardStore` (schéma 1 : choix service Gemini API / Vertex AI / les deux, affichage compact/détaillé), aperçu Studio 100 % passif.
  - Rafraîchissement : automatique modéré (5 à 10 min uniquement si au moins un widget actif) + bouton manuel anti-spam.
  - UI : vue détaillée complète adaptée au canvas `1280 × 360`, 8 thèmes Design System, cibles tactiles ≥ 44 px, états explicites (OK + horodatage, proche limite/épuisé, ADC/projet non configuré, erreur/timeout).
  - Sécurité & QA : confirmation explicite avant toute lecture du compte GCP réel sur poste ; tests Python/JS/Qt sur fixtures JSON synthétiques uniquement.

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
| 2026-12-20 | `9623502a9857` | Push des retours automatisés (`9623502`). Cadrage complet verrouillé pour le futur widget quota GCP (Option A : `cloudquotas`/`cloudbilling`, ADC `gcloud auth application-default` sans nouvel OAuth, Gemini API + Vertex AI au choix) ; démarrage confirmé **après clôture finale de la PR #19 Devices** sur branche dédiée depuis `main`. |
| 2026-12-20 | `4e436fedc8c5` | Mainteneur : « recette ok, go cloturer la pr ». Clôture documentaire et fusion de la PR #19 dans `main` (`30b926f`, `VERSION 0.6.9` inchangée, code identique à `4e436fedc8c5`). Audit des 23 branches distantes : PR #18 (`docs/post-refactor-cleanup`) encore ouverte à arbitrer, 20 branches historiques/fusionnées candidates au nettoyage sur accord explicite. |
| 2026-12-20 | `30b926fa186c` | Mainteneur : réconciliation et clôture de la PR #18 (`docs/post-refactor-cleanup`) sur `main` (préservation intégrale PR #19 + archives `docs/history/modularisation-0.6.9/`), et nettoyage des branches distantes déjà intégrées dans `main` (conservation de `main` et `release/v0.6.9-modularisation.1`). |
| 2026-12-22 | `2639893` → `71602e9` | Bascule en régime global autorisée (avec dérogation locale au gate préalable `0` sans Qt6/Node) : libellé `favorites` renommé en `Twitch` (`kind` conservé), suppression du mode/bouton d'immersion (chat et vidéo toujours en état agrandi sans `chatHeader`/cadre, 5 commandes dans `Tokens.twitchToolbarLayout`), `ChatComposer` pleine largeur bord à bord dans `chatPane` (`ChatComposerBar` : `radius: 0`, seul trait de séparation haut 1 px, ligne basse « Réactions… » + compteur `/500` retirée). Validation isolée : `test_chat_ui.py` PASS (6/6), `./scripts/test.sh` et `./scripts/test-release.sh` SKIP (77 : 201 Python, Bash, AST/JSON/149 SVG PASS ; JS/Qt6/Quickshell/Sway SKIP). |
| 2026-12-22 | `71602e9` → `main` | Mainteneur : « très [bien] clotûre la PR ». Clôture documentaire et fusion `--no-ff` de `feature/widget-twitch` dans `main` (`VERSION 0.6.9` conservée, code identique à `71602e9`, dérogation locale expirée, aucun PASS JS/Qt individuel non communiqué déduit). |
| 2026-12-22 | `cec862b` → `9243919` → `main` | Séparation des catégories du catalogue Studio (`twitch`, `chat`, `viewers`, `peak`, `average`, `duration`, `streamtitle` dans `Streaming` ; `favorites` et `twitch_favorites` dans `Twitch`) clôturée et fusionnée dans `main` sur accord du mainteneur (`VERSION 0.6.9`). Validation isolée : `test_chat_ui.py` PASS (6/6), `./scripts/test.sh` SKIP (77 : 201 Python, Bash, AST/JSON/149 SVG PASS ; JS SKIP `node` absent). |
| 2026-12-22 | `ac55edd` → `9a0a107` → `main` | Nouveau widget « État du stream » (`stream_status`, catégorie `Streaming`) via OBS WebSocket v5 local (`backend/obs_config.py`, `backend/obs_stream.py`, `core/ObsAccount.qml`, `widgets/StreamStatusWidget.qml`, `Studio → Comptes → OBS Studio`) clôturé et fusionné dans `main` sur accord du mainteneur (`VERSION 0.6.9`, dérogation locale expirée, 209 Python/Bash/AST/SVG PASS, JS/Qt SKIP). |
| 2026-12-23 | `f78a26a` → `b9d6b9c` → `main` | Clôture et fusion dans `main` de `feature/widget-obs-scenes` sur accord du mainteneur (`VERSION 0.6.9`, dérogation locale expirée) : catégorie `OBS`, widget unitaire `Scène OBS` (`obs_scene`) + 12 icônes Stream Deck + inspecteur M04, connexion OBS persistante unique + switch reconnexion auto & tentatives `0–99`, icônes officielles + filigranes + compteurs catalogue Studio, `StudioComboBox` thématisé sur l'inspecteur widgets, et héritage par défaut de l'apparence globale sur tout nouveau widget. Validation isolée : 211/211 Python, Bash, AST/JSON/179 SVG PASS ; JS/Qt SKIP. |
| 2026-12-23 | `2fe6b25` → `346f9d9` → `main` | Clôture et fusion dans `main` de `feature/widget-obs-source` sur accord explicite du mainteneur (`VERSION 0.6.9`, dérogation locale expirée) : widgets OBS `obs_source` et `obs_macro` (`ObsMacroRunner`, `source_pulse`, timers `0,5–10 s` pas `0,1 s`), image personnalisée `.jpg`/`.jpeg`/`.png` (`pick_image.py`) + bascule titre OBS, état OBS déconnecté grisé/désaturé + `ObsDisconnectedBadge` sur les 4 widgets OBS du Deck, sélection multiple (`Ctrl+clic`, `Shift+clic`, marquee) + déplacement unifié + actions groupées + copier/coller Studio (clonage M04). Validation isolée : 213/213 Python, Bash, AST/JSON/184 SVG PASS ; JS/Qt SKIP. |
| 2026-12-23 | `c60cb42` → `d73c0f2` → `daebc5b` | Clôture et fusion dans `main` de `feature/studio-pages-widgets` sur accord explicite du mainteneur (`VERSION 0.6.9`, dérogation locale expirée) : refonte liste des pages Studio, rail rétractable `38 px`, inspecteur gauche/droite, barre raccourcis Undo/Redo 10 étapes + grille `÷2`/`1×`/`×2` + aimant, drag & drop libre avec poussée en cascade et clipping arrondi/capsule `EdgeRoundedClip`. Validation isolée : 215/215 Python, Bash, AST/JSON/199 SVG PASS ; JS/Qt SKIP. |
| 2026-12-24 | `daebc5b` → `bfa522b` → `87341b6` (`0.6.10`) | Fusion `--no-ff` de `feature/obs-filters-sources` dans `main` (`87341b6`) et livraison `VERSION 0.6.10` sur accord explicite du mainteneur : widgets OBS filtres/objets (`obs_source_show`, `obs_source_hide`, `obs_source`, `obs_filter_show`, `obs_filter_hide`, `obs_filter_toggle`), correctifs QtTest (`StudioSelectionFocus`, `hoverDelayTimer`), cadre de regroupement (`group_frame`, couche arrière-plan bicouche), `titleVAlign` et remontée du switch « Afficher le titre » dans `Général`. Validation isolée sur `0.6.10` : `./scripts/test.sh` SKIP (`77` : 220/220 Python PASS, Bash PASS, AST/JSON/204 SVG PASS ; JS SKIP `node` absent) ; aucun résultat machine cible (`node`, `qmllint`, `qmltestrunner`, `./launch.sh`) communiqué à cette livraison. Aucun tag créé ; branche distante `feature/obs-filters-sources` conservée. |
| 2026-12-25 | `7f09180` → `74a00a2` → `7130c78` (`0.6.10`) | Clôture et fusion `--no-ff` de `fix/page-drag-skip-origin` dans `main` sur accord et dérogation explicites du mainteneur (`VERSION 0.6.10` conservée) : drag des pages sautant l’ombre source sans marqueur vertical, jauge semi-circulaire non tronquée, simulation éphémère directe sur le Deck et couleurs/transitions 3 zones (0–70 / 70–90 / 90–100 %) avec configuration Studio. Validation isolée : `./scripts/test.sh` SKIP (`77` : 223/223 Python PASS, Bash PASS, AST/JSON/204 SVG PASS ; JS SKIP `node` absent). |
| 2026-12-25 | `7130c78` → `9de11b4` → `main` (`0.6.10`) | Clôture et fusion `--no-ff` de `style/inspector-fold-option-b` dans `main` sur accord explicite du mainteneur (`VERSION 0.6.10` conservée, dérogation locale expirée) : sections d’inspecteur Option B (`StudioFold`), barre d’icônes unifiée (`Copier`, `Coller`, `Tout déplier`, `Tout replier`, `Repli automatique` `inspectorAutoCollapse`, `Supprimer` destructif en fin de barre) et restauration du focus clavier après ajout/copie/collage d’un widget. Validation isolée : `./scripts/test.sh` SKIP (`77` : 224/224 Python PASS, Bash PASS, AST/JSON/209 SVG PASS ; JS SKIP `node` absent). |
