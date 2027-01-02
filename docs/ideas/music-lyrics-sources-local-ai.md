# Paroles & Karaoké — Sources en ligne alternatives, IA locale légère & stratégie `.lrc`

> **Statut** : Analyse exploratoire cadrée pour reprise ultérieure (hors lot actif).  
> **Contexte** : Suite de l'implémentation Paroles & Karaoké (`feat/music-lyrics-karaoke`, LRCLIB opt-in + cache SQLite + option sidecar `.lrc` atomique + réduction vocale `ffmpeg`/`demucs`).

---

## 1. Sources en ligne complémentaires à LRCLIB

| Source | LRC synchronisé | Mot-à-mot | Clé API / Compte | Intérêt & limites |
| --- | --- | --- | --- | --- |
| **LRCLIB** *(implémenté)* | Oui | Rare | Aucune | Source principale : libre, propre, sans clé |
| **NetEase Cloud Music** | Oui (très large catalogue) | Parfois (YRC) | Aucune | Excellent **repli automatique** derrière LRCLIB ; API publique non officielle (risque de rate-limit) |
| **YouTube (`Topic` / sous-titres `json3` via `yt-dlp`)** | Oui | Parfois (`json3`) | Aucune | Pertinent uniquement en **repli manuel ponctuel** avec filtre strict `Topic` + durée à **±3 s** (éviter les clips avec intros/outros et éviter le batch album à cause de l'anti-bot YouTube) |
| **YouTube Music (`youtubei`)** | Rare (surtout texte brut) | Non | Aucune | API interne mouvante, majoritairement non synchronisée |
| **Musixmatch** | Oui (catalogue massif) | Oui (`richsync`) | Payant en officiel | Plan gratuit tronqué à 30 % sans timestamps ; tokens communautaires fragiles |
| **Spotify Lyrics** | Oui (via Musixmatch) | Non | Cookie `sp_dc` | Contraire à une intégration sans compte tiers |
| **Lyrics.ovh / Genius** | Non (texte brut seul) | Non | Aucune / OAuth | Utile uniquement combiné à un **alignement forcé local** |

**Cascade cible recommandée (opt-in)** :  
`.lrc` local → tag audio embarqué (lecture seule) → **LRCLIB** → **NetEase** (repli sync) → **YouTube `Topic`** (action manuelle ponctuelle) → **IA locale** (génération ou alignement forcé).

---

## 2. IA locale légère *open-weight* pour générer du `.lrc` (matériel CPU léger)

Objectif : pouvoir générer un `.lrc` (y compris **Enhanced LRC mot-à-mot `<mm:ss.xx>`**, déjà géré par `modules/music/LyricsParser.js`) sur une machine modeste (CPU seul, sans gros GPU, zéro Python), calculé **une seule fois** par piste puis persisté (SQLite + `.lrc` sidecar).

### Modèles *open-weight* comparés

| Modèle | Licence | Taille (quantisé) | RAM | Vitesse CPU *(piste 3 min 30)* | Français | Usage idéal |
| --- | --- | --- | --- | --- | --- | --- |
| **`whisper-tiny` (`q5_1`)** | MIT | ~32 Mo | ~250 Mo | ~8–15 s | Moyen | Matériel très léger (N100 / ancien CPU) |
| **`whisper-base` (`q5_1`)** | MIT | ~60 Mo | ~400 Mo | ~20–35 s | Bon | **Défaut recommandé** sur CPU léger |
| **`whisper-small` (`q5_1`)** | MIT | ~190 Mo | ~850 Mo | ~1–2 min *(~5 s GPU)* | Très bon | Très bonne qualité FR/EN |
| **`whisper-large-v3-turbo` (`q5_0`)** | MIT | ~574 Mo | ~1,5 Go | ~45–90 s *(~8 s GPU)* | Excellent | Qualité pro (CPU moderne ou GPU Vulkan) |
| **`Parakeet-TDT-0.6B-v3` (int8)** | CC-BY-4.0 | ~640 Mo | ~1,2 Go | ~10–20 s | Très bon | Timestamps mot-à-mot natifs très rapides |
| **`SenseVoice-Small` (int8)** | Apache 2.0 | ~230 Mo | ~450 Mo | ~5–8 s | Limité | Ultra-rapide mais orienté EN/Asie |
| **`MMS / Wav2Vec2 CTC`** | Apache / CC | ~95–120 Mo | ~350 Mo | ~3–6 s | Excellent | **Alignement forcé pur** (cale un texte brut exact sans faute) |
| **`Moonshine-Tiny / Base`** | MIT | ~30–65 Mo | ~250 Mo | ~10–20 s | Anglais seul | Embarqué ultra-léger (pas FR) |

### Moteurs d'inférence C++ (zéro Python)

1. **Choix n° 1 — `whisper.cpp` (`whisper-cli`, C++ pur, MIT)** :
   - Un seul binaire C++ (~2 Mo), paquet natif Linux/Arch (`whisper.cpp` / `whisper.cpp-vulkan`).
   - Accélération **AVX2/FMA** sur CPU + **Vulkan** optionnel (Intel iGPU, AMD, NVIDIA sans CUDA).
   - Option `--dtw` (*Dynamic Time Warping*) → timestamps **mot-à-mot** directs (~50 ms) convertibles en Enhanced LRC.
   - Profils sélectionnables dans Studio (*Ultra-léger* `tiny-q5_1`, *Équilibré* `base-q5_1`, *Qualité* `small-q5_1` / `large-v3-turbo-q5_0`).
   - **Double usage** :
     - Si aucune parole : transcription directe → Enhanced LRC.
     - Si paroles brutes disponibles (`plainText`) : alignement des vraies paroles sur les timestamps DTW en C++ (0 faute d'orthographe).
   - Exécution isolée via `QProcess` (`nice -n 15`, nombre de threads borné `-t`, 1 piste à la fois, annulable).

2. **Évolution n° 2 — `sherpa-onnx` (C++ sur `onnxruntime`, Apache 2.0)** :
   - Permet d'exécuter dans le même runtime **Parakeet-TDT-v3** et un **aligneur forcé CTC** (`Wav2Vec2`/`MMS`) ultra-rapide (~3–6 s/piste), au prix d'un runtime natif un peu plus volumineux (`libonnxruntime` ~25 Mo).

---

## 3. Norme de stockage `.lrc` sidecar vs SQLite

- **Norme universelle** : fichier `<nom_piste>.lrc` UTF-8 dans le **même dossier** que le fichier audio (jamais en sous-répertoire), reconnu par Navidrome, Jellyfin, Plex, Kodi, VLC, foobar2000, MusicBee, Poweramp, Symfonium, etc.
- **Architecture retenue dans EdgeDeck** :
  - **Lecture** : `.lrc` sidecar toujours prioritaire (priorité 1).
  - **Écriture** : cache SQLite WAL (`~/.cache/edge-deck-studio/music-lyrics.sqlite`) toujours actif (tolère les NAS/dossiers en lecture seule + stocke `offset_ms` et `source`) **+** option Studio opt-in `lyricsSaveSidecarLrc` qui écrit atomiquement (`<piste>.lrc.tmp` → `rename`) le fichier `.lrc` standard à côté de la piste.

---

## 4. Prochaines étapes envisagées (lots futurs)

1. **Lot L1 — Multi-sources en ligne** : ajouter NetEase en repli opt-in derrière LRCLIB dans `NativeLyricsKaraoke.cpp` + action manuelle ponctuelle YouTube `Topic` (si `yt-dlp` présent).
2. **Lot L2 — Génération & alignement IA locale (`whisper.cpp`)** : détection automatique `whisper-cli`, gestion du modèle quantisé dans `~/.cache/edge-deck-studio/models/`, action « Générer / Synchroniser (IA locale) » + file d'attente 1 piste à la fois en priorité basse.
3. **Lot L3 (optionnel)** : alignement forcé CTC via `sherpa-onnx` si besoin de synchronisation quasi-instantanée (< 5 s) sur de grandes bibliothèques.
