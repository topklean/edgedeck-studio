# Contrat Protocole Backend Python (M06)

> Version compacte. Version longue archivée : [backup intégral](../history/v0.6.10-full-2026-12-26/docs/contracts/backend-protocol.md).

## Règles de protocole
- **Émission JSON-lines** : utiliser `backend/backend_protocol.py` (`emit(obj)`), qui refuse strictement `NaN` / `±Inf` et garantit 1 objet JSON par ligne sur `stdout`.
- **Isolation** : chaque worker (`monitoring.py`, `collector.py`, `chat.py`, `obs_stream.py`, `profiles.py`, `icon_themes.py`, `music_library.py`…) est un exécutable CLI autonome ; aucun import croisé entre workers.
- **Profil actif** : tous les chemins de configuration et comptes passent par `backend/profile_paths.py` (lecture seule à l’import, repli historique si `profiles.json` absent).
- **Sécurité & permissions** : dossiers privés `0700`, fichiers de secrets (`twitch-accounts.json`, `twitch.json`, `chat-token.json`, `obs.json`) en `0600`, écritures atomiques (`mkstemp` + `fsync` + `os.replace`). Jamais de secret/token/mot de passe sur `stdout`, `stderr`, logs ou `dashboard.json`.
- **Robustesse QML `Process`** : pour les workers one-shot JSON, consommer dès `SplitParser.onRead` + fallback `Qt.callLater` dans `onExited` ; pour les payloads `stdin`, lire avec `sys.stdin.readline()`.
