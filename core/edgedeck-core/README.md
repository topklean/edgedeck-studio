# `edgedeck-core` — Jalon 0 POC (Go/No-Go)

Embryon du daemon unifié **Tenor** décrit dans [docs/ROADMAP_TENOR.md](../../docs/ROADMAP_TENOR.md) :
- Serveur HTTP + **WebSocket JSON-RPC** (`tenor-web.folio`) : `GET /health`, `WS /ws`.
- Module **Météo Open-Meteo** intégré nativement (`WeatherModule.tenor`).
- Client **OBS WebSocket v5** natif (`ObsWsClient.tenor` : handshake SHA-256/Base64, événements live broadcastés, requêtes RPC).
- Hôte **plugins M07 sandboxé** (`PluginSandbox.tenor` via `tenor-compiler.folio` : cache bytecode disque `CompiledScript.loadSource`, budgets timeout/RAM/opérations stricts) + plugin d'exemple `plugins/hello_counter.tenor`.

## Build & Benchmark (machine cible)
```bash
# Build rapide (développement)
./core/edgedeck-core/build.sh

# Build release optimisé et compressé
./core/edgedeck-core/build.sh --release

# Benchmark complet (RAM VmRSS/RssAnon, 100 pings WS, plugin sandboxé)
./core/edgedeck-core/bench.sh
```
