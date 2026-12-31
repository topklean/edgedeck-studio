import QtQuick
import Quickshell
import Quickshell.Io
import "Weather.js" as WeatherLogic

// Profile-shared singleton service (M05) backed by the native Tenor worker (`modules/weather/bin/weather_worker`).
Item {
    id: svc
    property string profileDir: ""
    property var coreDaemon: null
    property int revision: 0
    property bool ready: false
    property bool workerMissing: false
    property string lastError: ""

    readonly property string workerBinary: Quickshell.shellDir + "/modules/weather/bin/weather_worker"
    property var _forecasts: ({})
    property var _fetchedAtMs: ({})
    property var _pending: ({})
    property int _nextId: 1
    property var _queue: []

    function forecastFor(lat, lon, units) {
        void revision
        const key = WeatherLogic.locationKey(lat, lon, units)
        return _forecasts[key] || null
    }

    function _cachePathFor(key) {
        if (!profileDir) return ""
        const safe = String(key).replace(/[^a-zA-Z0-9._-]/g, "_")
        return profileDir + "/weather-cache-" + safe + ".json"
    }

    function ensureWorker() {
        if (workerProc.running) return true
        if (workerMissing) return false
        workerProc.running = true
        return true
    }

    function _sendRpc(payload, callback) {
        if (coreDaemon && coreDaemon.ready && typeof coreDaemon.rpcCall === "function") {
            const cmd = String(payload.cmd || "")
            const method = cmd === "search-city" ? "weather.search" : (cmd === "fetch" ? "weather.fetch" : "")
            if (method) {
                coreDaemon.rpcCall(method, payload, function(resp) {
                    if (!callback) return
                    if (resp && resp.ok && resp.result) {
                        const r = resp.result
                        if (method === "weather.fetch" && r.data) {
                            callback(Object.assign({ ok: true, cached: !!r.cached }, r.data))
                        } else {
                            callback(Object.assign({ ok: true }, r))
                        }
                    } else {
                        callback({ ok: false, error: (resp && resp.error) ? resp.error : "core_error" })
                    }
                })
                return
            }
        }
        const id = _nextId++
        const req = Object.assign({}, payload, { id: id })
        _pending[id] = callback || null
        const line = JSON.stringify(req) + "\n"
        if (!ensureWorker()) {
            delete _pending[id]
            if (callback) callback({ ok: false, error: "worker_missing" })
            return
        }
        if (svc.ready && workerProc.running) {
            try {
                workerProc.write(line)
            } catch (e) {
                _queue.push(line)
            }
        } else {
            _queue.push(line)
        }
    }

    function fetchWeather(lat, lon, units, refreshMinutes, forceRefresh) {
        const key = WeatherLogic.locationKey(lat, lon, units)
        const ttlMs = Math.max(5, Number(refreshMinutes) || 15) * 60 * 1000
        const now = Date.now()
        if (!forceRefresh && _forecasts[key] && _fetchedAtMs[key] && (now - _fetchedAtMs[key]) < ttlMs) {
            return
        }
        const req = {
            cmd: "fetch",
            lat: WeatherLogic.normalizeLat(lat) !== undefined ? WeatherLogic.normalizeLat(lat) : 48.8566,
            lon: WeatherLogic.normalizeLon(lon) !== undefined ? WeatherLogic.normalizeLon(lon) : 2.3522,
            units: WeatherLogic.normalizeUnits(units) || "metric",
            cachePath: _cachePathFor(key)
        }
        _sendRpc(req, function(resp) {
            if (resp && resp.ok) {
                const next = Object.assign({}, svc._forecasts)
                next[key] = resp
                svc._forecasts = next
                svc._fetchedAtMs[key] = Date.now()
                svc.lastError = ""
                svc.revision++
            } else if (resp && resp.error) {
                svc.lastError = String(resp.error)
                svc.revision++
            }
        })
    }

    function searchCity(query, lang, callback) {
        const q = String(query || "").trim()
        if (q.length < 2) {
            if (callback) callback([])
            return
        }
        _sendRpc({ cmd: "search-city", query: q, lang: lang === "fr" ? "fr" : "en" }, function(resp) {
            if (callback) callback((resp && resp.ok && Array.isArray(resp.results)) ? resp.results : [])
        })
    }

    Process {
        id: workerProc
        command: [svc.workerBinary]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                const raw = String(line || "").trim()
                if (!raw.startsWith("{")) return
                try {
                    const data = JSON.parse(raw)
                    const id = data.id
                    if (id !== undefined && svc._pending[id]) {
                        const cb = svc._pending[id]
                        delete svc._pending[id]
                        if (cb) cb(data)
                    }
                } catch (e) {}
            }
        }
        onRunningChanged: {
            if (running) {
                svc.ready = true
                svc.workerMissing = false
                while (svc._queue.length > 0) {
                    const nextLine = svc._queue.shift()
                    try { workerProc.write(nextLine) } catch (e) { break }
                }
            } else {
                svc.ready = false
            }
        }
        onExited: (code) => {
            if (code === 127 || code === 255) {
                svc.workerMissing = true
                svc.lastError = "weather_worker_not_built"
                svc.revision++
            }
            const keys = Object.keys(svc._pending)
            for (let i = 0; i < keys.length; i++) {
                const cb = svc._pending[keys[i]]
                delete svc._pending[keys[i]]
                if (cb) cb({ ok: false, error: svc.lastError || "worker_exited" })
            }
        }
    }
}
