// Pure M04 contract, playback/playlist helpers and Canvas waveform renderer for music_player.

var AUDIO_EXTENSIONS = [
    ".mp3", ".wav", ".flac", ".alac", ".m4a", ".aac", ".ogg", ".oga",
    ".opus", ".aiff", ".aif", ".aifc", ".wv", ".ape", ".wma", ".mpc",
    ".mp2", ".dsf", ".dff", ".caf", ".mka"
];

var LOSSLESS_EXTENSIONS = [
    ".wav", ".flac", ".alac", ".aiff", ".aif", ".aifc", ".wv", ".ape", ".dsf", ".dff", ".caf"
];

var PLAYLIST_EXTENSIONS = [".m3u8", ".m3u", ".pls", ".xspf"];

var WAVEFORM_MODES = [
    { id: "track", label: "Waveform de la piste" },
    { id: "live", label: "Temps réel (lecture)" },
    { id: "both", label: "Piste + temps réel" }
];

var WAVEFORM_STYLES = [
    { id: "capsule", label: "Capsules néon (moderne)" },
    { id: "soundwave", label: "SoundWave · reflet" },
    { id: "aurora", label: "Onde Aurore (lisse)" },
    { id: "spectrum", label: "Spectre LED hi-fi" },
    { id: "bars", label: "Barres symétriques" },
    { id: "mirror", label: "Onde miroir" },
    { id: "line", label: "Courbe oscilloscope" }
];

var REPEAT_MODES = [
    { id: "none", label: "Aucune" },
    { id: "all", label: "Playlist" },
    { id: "one", label: "Piste" }
];

function clampNumber(v, min, max, fallback) {
    if (typeof v !== "number" || !Number.isFinite(v)) return fallback;
    return Math.max(min, Math.min(max, v));
}

function normalizeVolume(v) {
    if (typeof v !== "number" || !Number.isFinite(v)) return undefined;
    return Math.round(Math.max(0, Math.min(100, v)));
}

function normalizeWaveformMode(v) {
    return (v === "track" || v === "live" || v === "both") ? v : undefined;
}

function normalizeWaveformStyle(v) {
    return ["capsule", "soundwave", "aurora", "spectrum", "bars", "mirror", "line"].indexOf(v) >= 0 ? v : undefined;
}

function cycleWaveformStyle(style) {
    const ids = WAVEFORM_STYLES.map(s => s.id);
    const idx = ids.indexOf(style);
    return ids[(idx + 1) % ids.length];
}

function normalizeSplitRatio(v) {
    if (typeof v !== "number" || !Number.isFinite(v)) return undefined;
    return Math.round(Math.max(0.28, Math.min(0.78, v)) * 1000) / 1000;
}

function normalizeRepeatMode(v) {
    return (v === "none" || v === "all" || v === "one") ? v : undefined;
}

function normalizePlaylistId(v) {
    if (typeof v !== "string" || v.length > 512) return undefined;
    if (/[\u0000-\u001f\u007f]/.test(v)) return undefined;
    return v;
}

function preferences(value) {
    let p = {};
    try {
        if (typeof value === "string" && value.length <= 8192) p = JSON.parse(value) || {};
    } catch (e) {}
    return JSON.stringify({
        continueOffPage: typeof p.continueOffPage === "boolean" ? p.continueOffPage : true,
        showPlaylist: typeof p.showPlaylist === "boolean" ? p.showPlaylist : true,
        showFormatBadge: typeof p.showFormatBadge === "boolean" ? p.showFormatBadge : true,
        waveformMode: normalizeWaveformMode(p.waveformMode) || "both",
        waveformStyle: normalizeWaveformStyle(p.waveformStyle) || "capsule",
        repeatMode: normalizeRepeatMode(p.repeatMode) || "all",
        shuffle: typeof p.shuffle === "boolean" ? p.shuffle : false,
        volume: normalizeVolume(p.volume) !== undefined ? normalizeVolume(p.volume) : 75,
        splitRatio: normalizeSplitRatio(p.splitRatio) !== undefined ? normalizeSplitRatio(p.splitRatio) : 0.56,
        activePlaylist: normalizePlaylistId(p.activePlaylist) !== undefined ? normalizePlaylistId(p.activePlaylist) : ""
    });
}

var contract = {
    kind: "music_player",
    version: 1,
    rules: {
        continueOffPage: v => typeof v === "boolean" ? v : undefined,
        showPlaylist: v => typeof v === "boolean" ? v : undefined,
        showFormatBadge: v => typeof v === "boolean" ? v : undefined,
        waveformMode: v => normalizeWaveformMode(v),
        waveformStyle: v => normalizeWaveformStyle(v),
        repeatMode: v => normalizeRepeatMode(v),
        shuffle: v => typeof v === "boolean" ? v : undefined,
        volume: v => normalizeVolume(v),
        splitRatio: v => normalizeSplitRatio(v),
        activePlaylist: v => normalizePlaylistId(v)
    }
};

function effective(store, wid) {
    const p = JSON.parse(preferences("{}"));
    if (store && wid) {
        for (const key of Object.keys(contract.rules)) {
            const value = store.pluginSetting(wid, contract, key);
            if (value !== undefined) p[key] = value;
        }
    }
    return JSON.stringify(p);
}

function formatTime(ms) {
    if (typeof ms !== "number" || !Number.isFinite(ms) || ms < 0) return "0:00";
    const totalSec = Math.floor(ms / 1000);
    const hours = Math.floor(totalSec / 3600);
    const mins = Math.floor((totalSec % 3600) / 60);
    const secs = totalSec % 60;
    const ss = secs < 10 ? ("0" + secs) : String(secs);
    if (hours > 0) {
        const mm = mins < 10 ? ("0" + mins) : String(mins);
        return hours + ":" + mm + ":" + ss;
    }
    return mins + ":" + ss;
}

function normalizeSearch(value) {
    if (!value) return "";
    let s = String(value).trim().toLowerCase();
    if (typeof s.normalize === "function")
        s = s.normalize("NFD").replace(/[\u0300-\u036f]/g, "");
    return s;
}

function filterTracks(tracks, query) {
    if (!Array.isArray(tracks)) return [];
    const q = normalizeSearch(query);
    if (!q) {
        return tracks.map((t, i) => Object.assign({ originalIndex: i }, t));
    }
    const terms = q.split(/\s+/).filter(Boolean);
    const out = [];
    for (let i = 0; i < tracks.length; i++) {
        const t = tracks[i];
        if (!t) continue;
        const hay = normalizeSearch(
            (t.title || "") + " " +
            (t.artist || "") + " " +
            (t.album || "") + " " +
            (t.format || "") + " " +
            (t.fileName || "")
        );
        let ok = true;
        for (let k = 0; k < terms.length; k++) {
            if (hay.indexOf(terms[k]) < 0) { ok = false; break; }
        }
        if (ok) out.push(Object.assign({ originalIndex: i }, t));
    }
    return out;
}

function cycleRepeat(mode) {
    if (mode === "none") return "all";
    if (mode === "all") return "one";
    return "none";
}

function buildShuffleOrder(count, currentIndex, randomFn) {
    if (!Number.isInteger(count) || count <= 0) return [];
    const rnd = typeof randomFn === "function" ? randomFn : Math.random;
    const pool = [];
    for (let i = 0; i < count; i++) {
        if (i !== currentIndex) pool.push(i);
    }
    for (let i = pool.length - 1; i > 0; i--) {
        const j = Math.floor(rnd() * (i + 1));
        const tmp = pool[i];
        pool[i] = pool[j];
        pool[j] = tmp;
    }
    if (Number.isInteger(currentIndex) && currentIndex >= 0 && currentIndex < count) {
        return [currentIndex].concat(pool);
    }
    return pool;
}

function nextTrackIndex(currentIndex, count, repeatMode, shuffle, shuffleOrder, autoEnd) {
    if (!Number.isInteger(count) || count <= 0) return -1;
    if (autoEnd && repeatMode === "one" && currentIndex >= 0 && currentIndex < count) {
        return currentIndex;
    }
    if (shuffle && Array.isArray(shuffleOrder) && shuffleOrder.length === count) {
        const pos = shuffleOrder.indexOf(currentIndex);
        if (pos >= 0 && pos + 1 < count) return shuffleOrder[pos + 1];
        if (repeatMode === "all" || !autoEnd) return shuffleOrder[0];
        return -1;
    }
    if (currentIndex < 0) return 0;
    if (currentIndex + 1 < count) return currentIndex + 1;
    if (repeatMode === "all") return 0;
    return autoEnd ? -1 : 0;
}

function previousTrackAction(currentIndex, positionMs, count, repeatMode, shuffle, shuffleOrder) {
    if (!Number.isInteger(count) || count <= 0) return { index: -1, restart: false };
    if (Number.isFinite(positionMs) && positionMs > 3000 && currentIndex >= 0 && currentIndex < count) {
        return { index: currentIndex, restart: true };
    }
    if (shuffle && Array.isArray(shuffleOrder) && shuffleOrder.length === count) {
        const pos = shuffleOrder.indexOf(currentIndex);
        if (pos > 0) return { index: shuffleOrder[pos - 1], restart: false };
        if (repeatMode === "all") return { index: shuffleOrder[count - 1], restart: false };
        return { index: shuffleOrder[0], restart: true };
    }
    if (currentIndex > 0) return { index: currentIndex - 1, restart: false };
    if (repeatMode === "all") return { index: count - 1, restart: false };
    return { index: 0, restart: true };
}

function computeSeekPosition(clickX, width, durationMs) {
    if (!Number.isFinite(clickX) || !Number.isFinite(width) || width <= 0 || !Number.isFinite(durationMs) || durationMs <= 0)
        return 0;
    const ratio = Math.max(0, Math.min(1, clickX / width));
    return Math.round(ratio * durationMs);
}

function isAudioExtension(name) {
    if (typeof name !== "string") return false;
    const dot = name.lastIndexOf(".");
    if (dot < 0) return false;
    return AUDIO_EXTENSIONS.indexOf(name.slice(dot).toLowerCase()) >= 0;
}

function isLosslessExtension(name) {
    if (typeof name !== "string") return false;
    const dot = name.lastIndexOf(".");
    if (dot < 0) return false;
    return LOSSLESS_EXTENSIONS.indexOf(name.slice(dot).toLowerCase()) >= 0;
}

function isPlaylistExtension(name) {
    if (typeof name !== "string") return false;
    const dot = name.lastIndexOf(".");
    if (dot < 0) return false;
    return PLAYLIST_EXTENSIONS.indexOf(name.slice(dot).toLowerCase()) >= 0;
}

function demoWaveform(barCount) {
    const n = Number.isInteger(barCount) && barCount >= 16 ? barCount : 96;
    const out = [];
    for (let i = 0; i < n; i++) {
        const u = i / (n - 1);
        const env = Math.pow(Math.sin(Math.PI * u), 0.35);
        const phrase = 0.52 + 0.48 * Math.abs(Math.sin(u * 14.5 + 0.4) * Math.cos(u * 7.2 - 0.3));
        const detail = 0.65 + 0.35 * Math.sin(u * 41.0 + 1.2);
        const v = Math.max(0.08, Math.min(0.98, 0.14 + 0.84 * env * phrase * detail));
        out.push(Math.round(v * 1000) / 1000);
    }
    return out;
}

function demoTracks() {
    return [
        { title: "Midnight Pulse", artist: "EdgeDeck Audio", format: "FLAC", lossless: true, duration: 238, bitDepth: 24, sampleRate: 96000 },
        { title: "Warm Tape Loop", artist: "Studio Sessions", format: "WAV", lossless: true, duration: 194, bitDepth: 24, sampleRate: 48000 },
        { title: "Night Drive", artist: "Synthwave Archive", format: "MP3", lossless: false, duration: 261, bitDepth: 0, sampleRate: 44100 },
        { title: "Deep Focus", artist: "Ambient Labs", format: "OPUS", lossless: false, duration: 312, bitDepth: 0, sampleRate: 48000 }
    ];
}

function liveEnvelopeAt(bars, progress, volume, playing, phase) {
    if (!playing) return 0;
    const vol = clampNumber(volume, 0, 1, 0.75);
    if (vol <= 0) return 0;
    let base = 0.45;
    if (Array.isArray(bars) && bars.length > 0) {
        const idx = Math.max(0, Math.min(bars.length - 1, Math.floor(clampNumber(progress, 0, 1, 0) * (bars.length - 1))));
        base = clampNumber(bars[idx], 0.08, 1, 0.45);
    }
    const pulse = 0.82 + 0.18 * Math.sin((phase || 0) * 1.9);
    return Math.max(0.02, Math.min(1, base * vol * pulse));
}

function drawRoundBar(ctx, x, y, w, h, r) {
    const rr = Math.max(0, Math.min(r, w / 2, h / 2));
    if (rr <= 0.3 || typeof ctx.quadraticCurveTo !== "function") {
        ctx.fillRect(x, y, w, h);
        return;
    }
    ctx.beginPath();
    ctx.moveTo(x + rr, y);
    ctx.lineTo(x + w - rr, y);
    ctx.quadraticCurveTo(x + w, y, x + w, y + rr);
    ctx.lineTo(x + w, y + h - rr);
    ctx.quadraticCurveTo(x + w, y + h, x + w - rr, y + h);
    ctx.lineTo(x + rr, y + h);
    ctx.quadraticCurveTo(x, y + h, x, y + h - rr);
    ctx.lineTo(x, y + rr);
    ctx.quadraticCurveTo(x, y, x + rr, y);
    ctx.closePath();
    ctx.fill();
}

function drawPlayhead(ctx, splitX, padY, h, ink, accent, playing) {
    if (playing) {
        ctx.beginPath();
        ctx.moveTo(splitX, padY);
        ctx.lineTo(splitX, h - padY);
        ctx.strokeStyle = accent;
        ctx.globalAlpha = 0.28;
        ctx.lineWidth = 5;
        ctx.stroke();
    }
    ctx.beginPath();
    ctx.moveTo(splitX, padY);
    ctx.lineTo(splitX, h - padY);
    ctx.strokeStyle = ink;
    ctx.globalAlpha = 0.92;
    ctx.lineWidth = 1.6;
    ctx.stroke();
    if (typeof ctx.arc === "function") {
        ctx.beginPath();
        ctx.arc(splitX, padY + 1.5, 2.2, 0, Math.PI * 2);
        ctx.fillStyle = playing ? accent : ink;
        ctx.globalAlpha = 0.95;
        ctx.fill();
    }
}

function drawWaveform(ctx, w, h, bars, progress, style, mode, theme, playing, liveLevel, livePhase) {
    if (!ctx || !Number.isFinite(w) || !Number.isFinite(h) || w <= 2 || h <= 2) return;
    ctx.clearRect(0, 0, w, h);

    const accent = (theme && theme.accent) || "#63e6e2";
    const secondary = (theme && theme.secondary) || "#b7a0ff";
    const muted = (theme && theme.muted) || "#9baec8";
    const ink = (theme && theme.text) || "#e2edf9";
    const prog = clampNumber(progress, 0, 1, 0);
    const padX = 5;
    const padY = Math.max(4, Math.min(7, h * 0.09));
    const innerW = Math.max(1, w - 2 * padX);
    const innerH = Math.max(2, h - 2 * padY);
    const midY = h / 2;
    const splitX = padX + prog * innerW;

    const srcBars = (Array.isArray(bars) && bars.length > 0) ? bars : demoWaveform(96);
    const effMode = normalizeWaveformMode(mode) || "both";
    const effStyle = normalizeWaveformStyle(style) || "capsule";
    const level = clampNumber(liveLevel, 0, 1, 0);
    const phase = Number.isFinite(livePhase) ? livePhase : 0;

    const playedGrad = ctx.createLinearGradient(0, padY, 0, h - padY);
    playedGrad.addColorStop(0, secondary);
    playedGrad.addColorStop(0.5, accent);
    playedGrad.addColorStop(1, secondary);

    ctx.save();

    // Pure live mode: centered reactive modern wave scaled by liveLevel
    if (effMode === "live") {
        const count = Math.max(28, Math.min(68, Math.floor(innerW / 5)));
        const step = innerW / count;
        const energy = playing ? Math.max(0.08, level) : 0.07;
        if (effStyle === "line" || effStyle === "aurora") {
            const pts = [];
            for (let i = 0; i < count; i++) {
                const u = i / (count - 1);
                const win = Math.sin(Math.PI * u);
                const v = win * energy * (0.62 * Math.sin(u * 16 + phase) + 0.38 * Math.cos(u * 31 - phase * 1.35));
                pts.push([padX + (i + 0.5) * step, midY + v * innerH * 0.45]);
            }
            const strokeCurve = (lw, alpha, col) => {
                ctx.beginPath();
                for (let i = 0; i < pts.length; i++) {
                    if (i === 0) ctx.moveTo(pts[i][0], pts[i][1]);
                    else if (typeof ctx.quadraticCurveTo === "function") {
                        const mx = (pts[i - 1][0] + pts[i][0]) / 2;
                        const my = (pts[i - 1][1] + pts[i][1]) / 2;
                        ctx.quadraticCurveTo(pts[i - 1][0], pts[i - 1][1], mx, my);
                    } else ctx.lineTo(pts[i][0], pts[i][1]);
                }
                ctx.strokeStyle = col;
                ctx.globalAlpha = alpha;
                ctx.lineWidth = lw;
                ctx.lineCap = "round";
                ctx.stroke();
            };
            if (playing) strokeCurve(6, 0.16, secondary);
            strokeCurve(2.2, playing ? 0.96 : 0.45, accent);
        } else {
            for (let i = 0; i < count; i++) {
                const u = i / (count - 1);
                const win = Math.pow(Math.sin(Math.PI * u), 0.55);
                const mod = 0.32 + 0.68 * Math.abs(Math.sin(u * 13.5 + phase * 1.1) * Math.cos(u * 8.2 - phase * 0.7));
                const amp = Math.max(0.07, Math.min(1, win * energy * mod * 1.18));
                const bh = Math.max(3, amp * innerH * 0.90);
                const bw = Math.max(2, step * 0.58);
                const bx = padX + i * step + (step - bw) / 2;
                const played = (bx + bw * 0.5) <= splitX;
                ctx.fillStyle = played ? playedGrad : secondary;
                ctx.globalAlpha = playing ? (played ? 0.95 : 0.45) : 0.30;
                drawRoundBar(ctx, bx, midY - bh / 2, bw, bh, bw / 2);
            }
        }
        drawPlayhead(ctx, splitX, padY, h, ink, accent, playing);
        ctx.restore();
        return;
    }

    // Track waveform (mode "track" or "both")
    const pxPerBar = effStyle === "spectrum" ? 6 : (effStyle === "capsule" || effStyle === "soundwave") ? 4.5 : (effStyle === "bars" ? 3.8 : 2.5);
    const targetBars = Math.max(24, Math.min(srcBars.length, Math.floor(innerW / pxPerBar)));
    const sampled = [];
    for (let i = 0; i < targetBars; i++) {
        const idx = Math.min(srcBars.length - 1, Math.floor(i * srcBars.length / targetBars));
        let amp = clampNumber(srcBars[idx], 0.05, 1, 0.12);
        if (effMode === "both" && playing) {
            const u = i / Math.max(1, targetBars - 1);
            const dist = Math.abs(u - prog);
            if (dist < 0.085) {
                const boost = (1 - dist / 0.085) * (0.10 + 0.26 * level) * (0.68 + 0.32 * Math.sin(phase * 2.2 + i * 0.7));
                amp = Math.min(1, amp + boost);
            }
        }
        sampled.push(amp);
    }

    if (effStyle === "capsule") {
        // Modern rounded pill capsules with vertical gradient accent->secondary
        const step = innerW / sampled.length;
        const bw = Math.max(2, Math.min(5, step * 0.60));
        for (let i = 0; i < sampled.length; i++) {
            const bx = padX + i * step + (step - bw) / 2;
            const center = bx + bw / 2;
            const bh = Math.max(3, sampled[i] * innerH * 0.92);
            const isPlayed = center <= splitX;
            const isHead = Math.abs(center - splitX) <= step * 1.1;
            ctx.fillStyle = isHead && playing ? secondary : isPlayed ? playedGrad : muted;
            ctx.globalAlpha = isHead && playing ? 1.0 : isPlayed ? 0.94 : 0.30;
            drawRoundBar(ctx, bx, midY - bh / 2, bw, bh, bw / 2);
        }
    } else if (effStyle === "soundwave") {
        // Modern SoundCloud / DJ Pro: tall upper bars (70%) + subtle mirror reflection below (28%)
        const horizonY = padY + innerH * 0.70;
        const upperH = innerH * 0.68;
        const lowerH = innerH * 0.26;
        const step = innerW / sampled.length;
        const bw = Math.max(1.8, Math.min(4.5, step * 0.66));
        const topGrad = ctx.createLinearGradient(0, padY, 0, horizonY);
        topGrad.addColorStop(0, secondary);
        topGrad.addColorStop(1, accent);

        for (let i = 0; i < sampled.length; i++) {
            const bx = padX + i * step + (step - bw) / 2;
            const center = bx + bw / 2;
            const isPlayed = center <= splitX;
            const isHead = Math.abs(center - splitX) <= step * 1.1;
            const uh = Math.max(2, sampled[i] * upperH);
            const lh = Math.max(1.5, sampled[i] * lowerH);

            ctx.fillStyle = isHead && playing ? ink : isPlayed ? topGrad : muted;
            ctx.globalAlpha = isHead && playing ? 1.0 : isPlayed ? 0.95 : 0.34;
            drawRoundBar(ctx, bx, horizonY - uh - 0.5, bw, uh, bw * 0.45);

            ctx.fillStyle = isPlayed ? accent : muted;
            ctx.globalAlpha = isPlayed ? 0.32 : 0.14;
            drawRoundBar(ctx, bx, horizonY + 1.5, bw, lh, bw * 0.4);
        }
        ctx.beginPath();
        ctx.moveTo(padX, horizonY + 0.5);
        ctx.lineTo(w - padX, horizonY + 0.5);
        ctx.strokeStyle = muted;
        ctx.globalAlpha = 0.22;
        ctx.lineWidth = 1;
        ctx.stroke();
    } else if (effStyle === "aurora") {
        // Smooth Bezier ribbon with luminous gradient fill + double neon edge
        const step = innerW / Math.max(1, sampled.length - 1);
        const drawAuroraPart = (clipLeft, clipRight, isPlayed) => {
            ctx.save();
            ctx.beginPath();
            ctx.rect(clipLeft, 0, Math.max(0, clipRight - clipLeft), h);
            ctx.clip();

            const upper = sampled.map((v, i) => [padX + i * step, midY - v * innerH * 0.44]);
            const lower = sampled.map((v, i) => [padX + i * step, midY + v * innerH * 0.44]);

            // Filled smooth ribbon
            ctx.beginPath();
            ctx.moveTo(upper[0][0], upper[0][1]);
            for (let i = 1; i < upper.length; i++) {
                const mx = (upper[i - 1][0] + upper[i][0]) / 2;
                const my = (upper[i - 1][1] + upper[i][1]) / 2;
                if (typeof ctx.quadraticCurveTo === "function") ctx.quadraticCurveTo(upper[i - 1][0], upper[i - 1][1], mx, my);
                else ctx.lineTo(upper[i][0], upper[i][1]);
            }
            ctx.lineTo(upper[upper.length - 1][0], upper[upper.length - 1][1]);
            for (let i = lower.length - 1; i >= 1; i--) {
                const mx = (lower[i][0] + lower[i - 1][0]) / 2;
                const my = (lower[i][1] + lower[i - 1][1]) / 2;
                if (typeof ctx.quadraticCurveTo === "function") ctx.quadraticCurveTo(lower[i][0], lower[i][1], mx, my);
                else ctx.lineTo(lower[i - 1][0], lower[i - 1][1]);
            }
            ctx.closePath();
            const fillG = ctx.createLinearGradient(0, padY, 0, h - padY);
            fillG.addColorStop(0, isPlayed ? secondary : muted);
            fillG.addColorStop(0.5, isPlayed ? accent : muted);
            fillG.addColorStop(1, isPlayed ? secondary : muted);
            ctx.fillStyle = fillG;
            ctx.globalAlpha = isPlayed ? 0.36 : 0.13;
            ctx.fill();

            // Glowing upper & lower contour
            const trace = (pts, lw, alpha, col) => {
                ctx.beginPath();
                ctx.moveTo(pts[0][0], pts[0][1]);
                for (let i = 1; i < pts.length; i++) {
                    const mx = (pts[i - 1][0] + pts[i][0]) / 2;
                    const my = (pts[i - 1][1] + pts[i][1]) / 2;
                    if (typeof ctx.quadraticCurveTo === "function") ctx.quadraticCurveTo(pts[i - 1][0], pts[i - 1][1], mx, my);
                    else ctx.lineTo(pts[i][0], pts[i][1]);
                }
                ctx.strokeStyle = col;
                ctx.globalAlpha = alpha;
                ctx.lineWidth = lw;
                ctx.lineCap = "round";
                ctx.stroke();
            };
            if (isPlayed) {
                trace(upper, 4.5, 0.16, accent);
                trace(upper, 1.8, 0.96, accent);
                trace(lower, 1.4, 0.72, secondary);
            } else {
                trace(upper, 1.2, 0.36, muted);
                trace(lower, 1.0, 0.26, muted);
            }
            ctx.restore();
        };
        drawAuroraPart(padX, splitX, true);
        drawAuroraPart(splitX, w - padX, false);
    } else if (effStyle === "spectrum") {
        // Segmented Hi-Fi LED analyzer bars
        const step = innerW / sampled.length;
        const bw = Math.max(2.4, step * 0.72);
        const segs = Math.max(5, Math.min(10, Math.floor(innerH / 5)));
        const segH = innerH / segs;
        for (let i = 0; i < sampled.length; i++) {
            const bx = padX + i * step + (step - bw) / 2;
            const center = bx + bw / 2;
            const isPlayed = center <= splitX;
            const lit = Math.max(1, Math.round(sampled[i] * segs));
            for (let s = 0; s < segs; s++) {
                const sy = padY + innerH - (s + 1) * segH + 1;
                const sh = Math.max(1.5, segH - 2);
                const on = s < lit;
                if (!on && !isPlayed) continue;
                ctx.fillStyle = !on ? muted : (s >= segs - 2 ? secondary : accent);
                ctx.globalAlpha = !on ? 0.10 : isPlayed ? 0.94 : 0.34;
                drawRoundBar(ctx, bx, sy, bw, sh, 1.2);
            }
        }
    } else if (effStyle === "bars") {
        const step = innerW / sampled.length;
        const bw = Math.max(1.6, step * 0.66);
        for (let i = 0; i < sampled.length; i++) {
            const bx = padX + i * step + (step - bw) / 2;
            const center = bx + bw / 2;
            const bh = Math.max(2, sampled[i] * innerH * 0.94);
            const isPlayed = center <= splitX;
            const isHead = Math.abs(center - splitX) <= step * 1.1;
            ctx.fillStyle = isHead && playing ? secondary : isPlayed ? playedGrad : muted;
            ctx.globalAlpha = isHead && playing ? 1.0 : isPlayed ? 0.92 : 0.34;
            drawRoundBar(ctx, bx, midY - bh / 2, bw, bh, 1.2);
        }
    } else if (effStyle === "mirror") {
        const step = innerW / Math.max(1, sampled.length - 1);
        const drawMirrorHalf = (clipLeft, clipRight, color, fillAlpha, strokeAlpha) => {
            ctx.save();
            ctx.beginPath();
            ctx.rect(clipLeft, 0, Math.max(0, clipRight - clipLeft), h);
            ctx.clip();
            ctx.beginPath();
            for (let i = 0; i < sampled.length; i++) {
                const px = padX + i * step;
                const py = midY - sampled[i] * innerH * 0.46;
                if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
            }
            for (let i = sampled.length - 1; i >= 0; i--) {
                const px = padX + i * step;
                const py = midY + sampled[i] * innerH * 0.46;
                ctx.lineTo(px, py);
            }
            ctx.closePath();
            ctx.fillStyle = color;
            ctx.globalAlpha = fillAlpha;
            ctx.fill();
            ctx.strokeStyle = color;
            ctx.globalAlpha = strokeAlpha;
            ctx.lineWidth = 1.3;
            ctx.stroke();
            ctx.restore();
        };
        drawMirrorHalf(padX, splitX, accent, 0.34, 0.95);
        drawMirrorHalf(splitX, w - padX, muted, 0.16, 0.42);
    } else {
        // "line" continuous oscilloscope envelope
        const step = innerW / Math.max(1, sampled.length - 1);
        const drawLineRange = (clipLeft, clipRight, color, alpha, fillAlpha) => {
            ctx.save();
            ctx.beginPath();
            ctx.rect(clipLeft, 0, Math.max(0, clipRight - clipLeft), h);
            ctx.clip();
            ctx.beginPath();
            for (let i = 0; i < sampled.length; i++) {
                const px = padX + i * step;
                const sign = (i % 2 === 0 ? -1 : 1);
                const py = midY + sign * sampled[i] * innerH * 0.44;
                if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
            }
            ctx.strokeStyle = color;
            ctx.globalAlpha = alpha;
            ctx.lineWidth = 1.6;
            ctx.lineJoin = "round";
            ctx.stroke();
            if (fillAlpha > 0) {
                ctx.lineTo(w - padX, midY);
                ctx.lineTo(padX, midY);
                ctx.closePath();
                ctx.fillStyle = color;
                ctx.globalAlpha = fillAlpha;
                ctx.fill();
            }
            ctx.restore();
        };
        drawLineRange(padX, splitX, accent, 0.95, 0.14);
        drawLineRange(splitX, w - padX, muted, 0.42, 0);
    }

    // Live accent pulse halo near playhead when mode === "both" and playing
    if (effMode === "both" && playing && level > 0.02) {
        const glowW = Math.max(10, innerW * 0.055);
        const grad = ctx.createLinearGradient(splitX - glowW, 0, splitX + glowW, 0);
        grad.addColorStop(0, "transparent");
        grad.addColorStop(0.5, secondary);
        grad.addColorStop(1, "transparent");
        ctx.fillStyle = grad;
        ctx.globalAlpha = Math.min(0.30, 0.08 + level * 0.24);
        ctx.fillRect(splitX - glowW, padY, glowW * 2, innerH);
    }

    drawPlayhead(ctx, splitX, padY, h, ink, accent, playing);

    ctx.restore();
}
