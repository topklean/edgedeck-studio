# Idée — Enrichissement musical : sources étendues, sélecteur manuel & anonymisation

> Statut : **Idée** (non engagée, hors lot courant).
> Complément direct de `backend/music_enrich.py` (passes souples, repli par piste, Wikipedia/Wikimedia).

## 1. Objectifs
- Augmenter le taux de récupération des jaquettes d’albums rares, indépendants, compilations ou bandes originales sans jamais modifier les fichiers audio locaux.
- Offrir un vrai contrôle de confidentialité sur les requêtes sortantes d’enrichissement (sans impacter le reste du système).

## 2. Pistes fonctionnelles

### A. Sélecteur manuel de jaquette dans Studio (étage 2)
- Depuis la vue Albums / l’inspecteur Studio du lecteur musical : action **« Chercher une jaquette en ligne… »** pour un album précis (inspirée du sélecteur de visuels de périphériques).
- Affiche **6 à 8 jaquettes candidates carrées** issues des sources publiques actives (MusicBrainz / Cover Art Archive, Deezer, iTunes, Wikipedia/Wikimedia, Discogs si configuré).
- Un clic enregistre la jaquette choisie dans le cache local + `enrich_overrides` (SQLite), survivant aux rescans, sans toucher aux fichiers audio.
- Permet aussi de corriger une mauvaise jaquette ou d’importer une image locale dédiée à un album.

### B. Sources complémentaires (et limites connues)
- **Bandcamp** *(piste à évaluer)* : très forte couverture sur les artistes indépendants, synthwave, électro, métal et bandes originales de jeux vidéo absents de Deezer/iTunes.
- **Discogs** *(déjà intégré)* : meilleure base pour les éditions physiques (CD/vinyles, pressages FR, compilations) via token personnel gratuit (`chmod 0600`).
- **Non retenus (Fnac, Amazon, Google Images en scraping auto)** : protections anti-bot strictes (DataDome/CAPTCHA), HTML instable ou API commerciale restrictive (Amazon PA-API).

### C. Anonymisation & confidentialité des requêtes
1. **Proxy réseau dédié à l’enrichissement (Studio)** :
   - Champ optionnel dans `Studio → Lecteur de musique → Enrichissement en ligne` acceptant `http://…`, `https://…` ou `socks5h://127.0.0.1:9050` (Tor / VPN local).
   - Utilisation de `socks5h://` pour faire résoudre le DNS par le proxy (zéro fuite DNS locale).
   - Aucune fuite d’identifiants proxy dans les logs, stdout ou `profiles.json` (si identifiants présents, stockage `chmod 0600` dans `accounts/`).
2. **Décorrélation des requêtes en lot (`enrich_batch`)** :
   - Mélange aléatoire de l’ordre des albums interrogés (au lieu d’un parcours déterministe alphabétique/par taille).
   - Léger délai aléatoire (*jitter*) ajouté aux intervalles par domaine (`DOMAIN_MIN_INTERVAL`).
3. **Préréglage « Sources non commerciales uniquement »** :
   - Bascule rapide activant uniquement **MusicBrainz + Cover Art Archive + Wikipedia/Wikimedia** (et désactivant Deezer / iTunes / Discogs).

## 3. Contraintes techniques & invariants
- Zéro dépendance externe lourde (stdlib Python prioritaire ; pour SOCKS5h pur Python stdlib, petit client tunnel SOCKS5 minimal ou `PySocks` optionnel avec détection propre).
- Localisation complète EN/FR (`i18n/en.js` + `i18n/fr.js`).
- Lecture seule sur les fichiers audio utilisateur (stockage exclusif dans le cache local + SQLite).
