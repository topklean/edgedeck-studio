// QMediaMetaData::Key values (Qt 6). No source URL or free-form metadata.
function _tr(t, key, params, fallback) {
    if (typeof t === "function") return t(key, params, fallback)
    if (t && typeof t.t === "function") return t.t(key, params, fallback)
    let text = fallback !== undefined ? String(fallback) : String(key)
    if (params && typeof params === "object") {
        for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
    }
    return text
}
function size(s, na) {
    return s && s.width > 0 && s.height > 0 ? Math.round(s.width) + " × " + Math.round(s.height) : (na || "n/d")
}
function seconds(ms, na) {
    return Number.isFinite(ms) && ms >= 0 ? (ms / 1000).toFixed(2) + " s" : (na || "n/d")
}
function read(page, video, pane, now, fps, windowSize, t) {
    const player = page.mediaController
    const active = page.wantPlayback && page.sourceStarted > 0
    const ready = active && page.frameStarted > 0
    const loaded = active && (page.loggedLoaded || ready)
    const meta = loaded ? player.metaData : null
    const unavailable = _tr(t, "twitch.stats.na", null, "n/d")
    const nominal = meta ? Number(meta.value(17)) : 0
    const codecs = meta ? [meta.stringValue(16), meta.stringValue(14)].filter(Boolean).join(" / ") : ""
    const bitrate = meta ? Number(meta.value(15)) : 0
    const buf = player.bufferProgress
    const start = page.attemptStarted
    const source = page.sourceStarted
    const frame = page.frameStarted
    const profile = {stable:"Stable", low:"Low Latency", ultra:"Ultra Low Latency"}
    const measuring = start && page.wantPlayback && (source || page.resolving)
    const tr = (key, params, fb) => _tr(t, key, params, fb)
    return [
        [tr("twitch.stats.row.latencyMode", null, "Mode latence"), profile[page.appliedLatencyProfile]],
        [tr("twitch.stats.row.transport", null, "Transport"),
            page.relayActive ? tr("twitch.stats.streamlink", null, "Streamlink · 2 segments")
            : page.directFallback ? tr("twitch.stats.hlsFallback", null, "HLS direct · repli")
            : tr("twitch.stats.hlsDirect", null, "HLS direct")],
        [tr("twitch.stats.row.bitrateToQt", null, "Débit vers Qt"), active && page.relayActive && page.relayBps > 0 ? (page.relayBps / 1000000).toFixed(2) + " Mbit/s" : unavailable],
        [tr("twitch.stats.row.streamLookup", null, "Recherche du flux"), measuring ? seconds((source || now)-start, unavailable) : unavailable],
        [tr("twitch.stats.row.connectToFrame", null, "Connexion → première image"), active ? seconds((frame || now)-source, unavailable) : unavailable],
        [tr("twitch.stats.row.qtPlayToFrame", null, "Lecture Qt → première image"), active && page.playingStarted ? seconds((frame || now)-page.playingStarted, unavailable) : unavailable],
        [tr("twitch.stats.row.totalStartup", { attempt: page.retryCount+1 }, "Démarrage total · essai " + (page.retryCount+1)), measuring ? seconds((frame || now)-start, unavailable) + (ready ? "" : " …") : unavailable],
        [tr("twitch.stats.row.buffer", null, "Mémoire tampon"), active && Number.isFinite(buf) && buf >= 0 && buf <= 1 ? Math.round(buf*100) + " %" : unavailable],
        [tr("twitch.stats.row.downloadResolution", null, "Résolution de téléchargement"), meta && size(meta.value(27), unavailable) !== unavailable ? size(meta.value(27), unavailable) : ready ? size(video.videoSink.videoSize, unavailable) : unavailable],
        [tr("twitch.stats.row.renderResolution", null, "Résolution de rendu"), ready ? size(video.contentRect, unavailable) : unavailable],
        [tr("twitch.stats.row.windowResolution", null, "Résolution de la fenêtre"), size(windowSize, unavailable)],
        [tr("twitch.stats.row.videoArea", null, "Zone vidéo"), size(pane, unavailable)],
        [tr("twitch.stats.row.downloadBitrate", null, "Débit de téléchargement"), unavailable],
        [tr("twitch.stats.row.bandwidthEstimate", null, "Estimation de la bande passante"), unavailable],
        [tr("twitch.stats.row.fps", null, "FPS reçues / nominales"), (ready && fps >= 0 ? fps.toFixed(1) : unavailable) + " / " + (nominal > 0 ? nominal.toFixed(1) : unavailable)],
        [tr("twitch.stats.row.droppedFrames", null, "Images perdues"), unavailable],
        [tr("twitch.stats.row.broadcasterLatency", null, "Latence diffuseur"), unavailable],
        [tr("twitch.stats.row.codecs", null, "Codecs"), codecs || unavailable],
        [tr("twitch.stats.row.protocol", null, "Protocole"), active ? (page.relayActive ? tr("twitch.stats.httpsLocal", null, "HTTPS → HTTP local") : "HTTPS") : unavailable],
        ["HLS", active ? tr("twitch.stats.yes", null, "Oui") : unavailable],
        [tr("twitch.stats.row.renderSurface", null, "Surface de rendu"), "Qt Quick · VideoOutput"],
        [tr("twitch.stats.row.softwareVersion", null, "Version logicielle"), "EdgeDeck 0.6.5"],
        [tr("twitch.stats.row.playSessionId", null, "Identifiant de la session de jeu"), unavailable],
        [tr("twitch.stats.row.widgetId", null, "ID utilisé (widget)"), page.widgetId],
        [tr("twitch.stats.row.reportedBitrate", null, "Débit vidéo déclaré"), bitrate > 0 ? (bitrate/1000000).toFixed(2) + " Mbit/s" : unavailable],
        [tr("twitch.stats.row.requestedQuality", null, "Qualité demandée"), page.quality === "best" ? tr("twitch.stats.auto", null, "Auto") : page.quality]
    ]
}
