import QtQuick
import Quickshell.Io

// Dedicated streaming Process controller for long background jobs (SQLite index scan & online enrichment).
// Kept separate from MusicBackendClient so long scans with --progress and live Stop never block fast RPC queries.
Item {
    id: jobs
    visible: false

    required property var svc

    function startIndexScan() {
        if (!svc.enabled || scanIndexProc.running) return
        scanIndexProc.command = ["python3", "-u", svc.backendScript, "scan-index", svc.effectiveFolder, "--progress"]
        scanIndexProc.running = true
    }

    function cancelIndexScan() {
        if (!scanIndexProc.running) return
        scanIndexProc.cancelled = true
        scanIndexProc.running = false
        svc.indexing = false
        svc.indexPhase = ""
        svc.indexPercent = -1
        svc.indexCurrentFolder = ""
        svc.showFeedback(svc.tr("musicService.indexingStopped", null, "Indexation interrompue"))
        svc.refreshLibrary()
    }

    function startBatchEnrich(limit, force) {
        if (enrichProc.running || scanIndexProc.running) return
        const lim = (typeof limit === "number" && limit > 0) ? Math.round(limit) : 200
        let cmd = ["python3", "-u", svc.backendScript, "enrich-batch", "--progress", "--limit", String(lim)]
        if (force) cmd.push("--force")
        enrichProc.command = cmd
        enrichProc.running = true
    }

    function cancelEnrich() {
        if (!enrichProc.running) return
        enrichProc.cancelled = true
        enrichProc.running = false
        svc.enriching = false
        svc.enrichPercent = -1
        svc.enrichCurrentItem = ""
        svc.showFeedback(svc.tr("musicService.enrichmentStopped", null, "Enrichissement interrompu"))
        svc.refreshLibrary()
        svc.enrichFinished()
    }

    property var _coverPickCallback: null
    property string _coverPickTrackPath: ""

    function pickLocalCoverFile(startDir, trackPath, onDone) {
        if (coverFilePickerProc.running) return
        const dir = startDir || svc.coverPickerFolderPath || svc.effectiveFolder || ""
        jobs._coverPickCallback = onDone || null
        jobs._coverPickTrackPath = trackPath || svc.coverPickerTrackPath || ""
        let cmd = ["python3", "-u", svc.backendScript, "pick-cover-image"]
        if (dir) cmd.push(dir)
        coverFilePickerProc.command = cmd
        coverFilePickerProc.running = true
    }

    // Dedicated non-blocking Process for native OS image file picker
    Process {
        id: coverFilePickerProc
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim()
                const cb = jobs._coverPickCallback
                const tpath = jobs._coverPickTrackPath
                jobs._coverPickCallback = null
                jobs._coverPickTrackPath = ""
                if (!raw) return
                try {
                    const data = JSON.parse(raw)
                    if (data && data.ok && !data.cancelled && data.path) {
                        svc.applyAlbumCover(tpath || svc.coverPickerTrackPath, "local", data.path, cb)
                    } else if (data && !data.ok && !data.cancelled && data.message) {
                        svc.showFeedback(data.message)
                    }
                } catch (e) {}
            }
        }
    }

    // Background incremental SQLite index scan with streaming --progress (supports 50K+ tracks + Stop)
    Process {
        id: scanIndexProc
        property string buffer: ""
        property bool handled: false
        property bool cancelled: false
        stdout: SplitParser {
            onRead: line => {
                scanIndexProc.buffer += line + "\n"
                scanIndexProc.tryConsume(line)
            }
        }
        onRunningChanged: {
            svc.indexing = running
            if (running) {
                buffer = ""
                handled = false
                cancelled = false
                svc.indexPhase = "discovering"
                svc.indexDiscovered = 0
                svc.indexProcessed = 0
                svc.indexTotal = 0
                svc.indexPercent = -1
                svc.indexCurrentFolder = ""
            }
        }
        function tryConsume(line) {
            if (handled || !line || !line.trim().startsWith("{")) return
            try {
                const data = JSON.parse(line.trim())
                if (!data || typeof data !== "object") return
                if (data.event === "progress") {
                    svc.indexPhase = data.phase || "indexing"
                    svc.indexDiscovered = Number(data.discovered) || 0
                    svc.indexProcessed = Number(data.processed) || 0
                    svc.indexTotal = Number(data.total) || 0
                    svc.indexPercent = (typeof data.percent === "number") ? Math.round(data.percent) : -1
                    svc.indexCurrentFolder = data.currentFolder || ""
                    return
                }
                if ("ok" in data) {
                    handled = true
                    applyResult(data)
                }
            } catch (e) {}
        }
        function resetProgress() {
            svc.indexing = false
            svc.indexPhase = ""
            svc.indexPercent = -1
            svc.indexCurrentFolder = ""
        }
        function applyResult(data) {
            resetProgress()
            if (scanIndexProc.cancelled) return
            if (data.ok) {
                if ((data.added || 0) > 0 || (data.updated || 0) > 0 || (data.removed || 0) > 0) {
                    svc.showFeedback(svc.tr("musicService.libraryIndexed", { total: data.total || 0 }, "Bibliothèque indexée : " + (data.total || 0) + " pistes"))
                }
                svc.refreshLibrary()
                svc.notifySharedLibraryChanged()
            }
        }
        onExited: (code) => Qt.callLater(() => {
            if (scanIndexProc.cancelled) {
                scanIndexProc.cancelled = false
                scanIndexProc.resetProgress()
                return
            }
            if (scanIndexProc.handled) return
            const lines = scanIndexProc.buffer.trim().split("\n")
            for (let i = lines.length - 1; i >= 0; i--) {
                const l = lines[i].trim()
                if (!l.startsWith("{")) continue
                try {
                    const data = JSON.parse(l)
                    if (data && typeof data === "object" && "ok" in data) {
                        scanIndexProc.handled = true
                        scanIndexProc.applyResult(data)
                        return
                    }
                } catch (e) {}
            }
            scanIndexProc.resetProgress()
        })
    }

    // Opt-in background online enrichment (1 request per album, streaming --progress + Stop)
    Process {
        id: enrichProc
        property string buffer: ""
        property bool handled: false
        property bool cancelled: false
        stdout: SplitParser {
            onRead: line => {
                enrichProc.buffer += line + "\n"
                enrichProc.tryConsume(line)
            }
        }
        onRunningChanged: {
            svc.enriching = running
            if (running) {
                buffer = ""
                handled = false
                cancelled = false
                svc.enrichProcessed = 0
                svc.enrichTotal = 0
                svc.enrichPercent = -1
                svc.enrichCoversAdded = 0
                svc.enrichCurrentItem = ""
            }
        }
        function tryConsume(line) {
            if (handled || !line || !line.trim().startsWith("{")) return
            try {
                const data = JSON.parse(line.trim())
                if (!data || typeof data !== "object") return
                if (data.event === "progress") {
                    svc.enrichProcessed = Number(data.processed) || 0
                    svc.enrichTotal = Number(data.total) || 0
                    svc.enrichPercent = (typeof data.percent === "number") ? Math.round(data.percent) : -1
                    svc.enrichCoversAdded = Number(data.coversAdded) || 0
                    svc.enrichCurrentItem = data.currentItem || ""
                    return
                }
                if ("ok" in data) {
                    handled = true
                    applyResult(data)
                }
            } catch (e) {}
        }
        function resetProgress() {
            svc.enriching = false
            svc.enrichPercent = -1
            svc.enrichCurrentItem = ""
        }
        function applyResult(data) {
            resetProgress()
            if (enrichProc.cancelled) return
            if (data.ok) {
                const alb = Number(data.enrichedAlbums) || 0
                const cov = Number(data.coversAdded) || 0
                if (alb > 0)
                    svc.showFeedback(cov > 0
                        ? svc.tr("musicService.enrichedAlbumsCovers", { albums: alb, covers: cov }, "Enrichi : " + alb + " album(s) · " + cov + " jaquette(s)")
                        : svc.tr("musicService.enrichedAlbums", { albums: alb }, "Enrichi : " + alb + " album(s)"))
                else if ((Number(data.total) || 0) === 0)
                    svc.showFeedback(svc.tr("musicService.alreadyEnriched", null, "Bibliothèque déjà enrichie."))
                else
                    svc.showFeedback(svc.tr("musicService.noNewOnlineInfo", null, "Aucune nouvelle info trouvée en ligne."))
                svc.refreshLibrary()
                svc.notifySharedLibraryChanged()
            } else if (data.error === "enrichment-disabled") {
                svc.showFeedback(svc.tr("musicService.enrichmentDisabled", null, "Enrichissement en ligne désactivé (activer dans Studio)."))
            } else if (data.error) {
                svc.showFeedback(svc.tr("musicService.enrichmentError", { error: data.error }, "Enrichissement : " + data.error))
            }
            svc.enrichFinished()
        }
        onExited: (code) => Qt.callLater(() => {
            if (enrichProc.cancelled) {
                enrichProc.cancelled = false
                enrichProc.resetProgress()
                svc.enrichFinished()
                return
            }
            if (enrichProc.handled) return
            const lines = enrichProc.buffer.trim().split("\n")
            for (let i = lines.length - 1; i >= 0; i--) {
                const l = lines[i].trim()
                if (!l.startsWith("{")) continue
                try {
                    const data = JSON.parse(l)
                    if (data && typeof data === "object" && "ok" in data) {
                        enrichProc.handled = true
                        enrichProc.applyResult(data)
                        return
                    }
                } catch (e) {}
            }
            enrichProc.resetProgress()
            svc.enrichFinished()
        })
    }
}
