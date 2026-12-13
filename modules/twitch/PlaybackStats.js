// QMediaMetaData::Key values (Qt 6). No source URL or free-form metadata.
function size(s) {
    return s && s.width > 0 && s.height > 0 ? Math.round(s.width) + " × " + Math.round(s.height) : "n/d"
}
function seconds(ms) {
    return Number.isFinite(ms) && ms >= 0 ? (ms / 1000).toFixed(2) + " s" : "n/d"
}
function read(page, video, pane, now, fps, windowSize) {
    const player = page.mediaController
    const active = page.wantPlayback && page.sourceStarted > 0
    const ready = active && page.frameStarted > 0
    const loaded = active && (page.loggedLoaded || ready)
    const meta = loaded ? player.metaData : null
    const unavailable = "n/d"
    const nominal = meta ? Number(meta.value(17)) : 0
    const codecs = meta ? [meta.stringValue(16), meta.stringValue(14)].filter(Boolean).join(" / ") : ""
    const bitrate = meta ? Number(meta.value(15)) : 0
    const buf = player.bufferProgress
    const start = page.attemptStarted
    const source = page.sourceStarted
    const frame = page.frameStarted
    const profile = {stable:"Stable", low:"Low Latency", ultra:"Ultra Low Latency"}
    const measuring = start && page.wantPlayback && (source || page.resolving)
    return [
        ["Mode latence", profile[page.appliedLatencyProfile]],
        ["Transport", page.relayActive ? "Streamlink · 2 segments" : page.directFallback ? "HLS direct · repli" : "HLS direct"],
        ["Débit vers Qt", active && page.relayActive && page.relayBps > 0 ? (page.relayBps / 1000000).toFixed(2) + " Mbit/s" : unavailable],
        ["Recherche du flux", measuring ? seconds((source || now)-start) : unavailable],
        ["Connexion → première image", active ? seconds((frame || now)-source) : unavailable],
        ["Lecture Qt → première image", active && page.playingStarted ? seconds((frame || now)-page.playingStarted) : unavailable],
        ["Démarrage total · essai " + (page.retryCount+1), measuring ? seconds((frame || now)-start) + (ready ? "" : " …") : unavailable],
        ["Mémoire tampon", active && Number.isFinite(buf) && buf >= 0 && buf <= 1 ? Math.round(buf*100) + " %" : unavailable],
        ["Résolution de téléchargement", meta && size(meta.value(27)) !== unavailable ? size(meta.value(27)) : ready ? size(video.videoSink.videoSize) : unavailable],
        ["Résolution de rendu", ready ? size(video.contentRect) : unavailable],
        ["Résolution de la fenêtre", size(windowSize)],
        ["Zone vidéo", size(pane)],
        ["Débit de téléchargement", unavailable],
        ["Estimation de la bande passante", unavailable],
        ["FPS reçues / nominales", (ready && fps >= 0 ? fps.toFixed(1) : unavailable) + " / " + (nominal > 0 ? nominal.toFixed(1) : unavailable)],
        ["Images perdues", unavailable],
        ["Latence diffuseur", unavailable],
        ["Codecs", codecs || unavailable],
        ["Protocole", active ? (page.relayActive ? "HTTPS → HTTP local" : "HTTPS") : unavailable],
        ["HLS", active ? "Oui" : unavailable],
        ["Surface de rendu", "Qt Quick · VideoOutput"],
        ["Version logicielle", "EdgeDeck 0.6.5"],
        ["Identifiant de la session de jeu", unavailable],
        ["ID utilisé (widget)", page.widgetId],
        ["Débit vidéo déclaré", bitrate > 0 ? (bitrate/1000000).toFixed(2) + " Mbit/s" : unavailable],
        ["Qualité demandée", page.quality === "best" ? "Auto" : page.quality]
    ]
}
