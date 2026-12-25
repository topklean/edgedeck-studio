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
    { id: "bars", label: "Barres" },
    { id: "mirror", label: "Onde miroir" },
    { id: "line", label: "Courbe" }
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
    return (v === "bars" || v === "mirror" || v === "line") ? v : undefined;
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
        waveformStyle: normalizeWaveformStyle(p.waveformStyle) || "bars",
        repeatMode: normalizeRepeatMode(p.repeatMode) || "all",
        shuffle: typeof p.shuffle === "boolean" ? p.shuffle : false,
        volume: normalizeVolume(p.volume) !== undefined ? normalizeVolume(p.volume) : 75,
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

function drawWaveform(ctx, w, h, bars, progress, style, mode, theme, playing, liveLevel, livePhase) {
    if (!ctx || !Number.isFinite(w) || !Number.isFinite(h) || w <= 2 || h <= 2) return;
    ctx.clearRect(0, 0, w, h);

    const accent = (theme && theme.accent) || "#63e6e2";
    const secondary = (theme && theme.secondary) || "#b7a0ff";
    const muted = (theme && theme.muted) || "#9baec8";
    const ink = (theme && theme.text) || "#e2edf9";
    const prog = clampNumber(progress, 0, 1, 0);
    const padX = 4;
    const padY = Math.max(3, Math.min(6, h * 0.08));
    const innerW = Math.max(1, w - 2 * padX);
    const innerH = Math.max(2, h - 2 * padY);
    const midY = h / 2;
    const splitX = padX + prog * innerW;

    const srcBars = (Array.isArray(bars) && bars.length > 0) ? bars : demoWaveform(72);
    const effMode = normalizeWaveformMode(mode) || "both";
    const effStyle = normalizeWaveformStyle(style) || "bars";
    const level = clampNumber(liveLevel, 0, 1, 0);
    const phase = Number.isFinite(livePhase) ? livePhase : 0;

    ctx.save();

    // Subtle baseline
    ctx.beginPath();
    ctx.moveTo(padX, midY);
    ctx.lineTo(w - padX, midY);
    ctx.strokeStyle = muted;
    ctx.globalAlpha = 0.22;
    ctx.lineWidth = 1;
    ctx.stroke();

    // Pure live mode: centered reactive audio wave scaled by liveLevel
    if (effMode === "live") {
        const count = Math.max(28, Math.min(72, Math.floor(innerW / 4)));
        const step = innerW / count;
        const energy = playing ? Math.max(0.08, level) : 0.06;
        if (effStyle === "line") {
            ctx.beginPath();
            for (let i = 0; i < count; i++) {
                const u = i / (count - 1);
                const win = Math.sin(Math.PI * u);
                const v = win * energy * (0.62 * Math.sin(u * 18 + phase) + 0.38 * Math.cos(u * 35 - phase * 1.4));
                const px = padX + (i + 0.5) * step;
                const py = midY + v * innerH * 0.46;
                if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
            }
            ctx.strokeStyle = accent;
            ctx.globalAlpha = playing ? 0.95 : 0.45;
            ctx.lineWidth = 2;
            ctx.stroke();
        } else {
            for (let i = 0; i < count; i++) {
                const u = i / (count - 1);
                const win = Math.pow(Math.sin(Math.PI * u), 0.55);
                const mod = 0.35 + 0.65 * Math.abs(Math.sin(u * 13.5 + phase * 1.1) * Math.cos(u * 8.2 - phase * 0.7));
                const amp = Math.max(0.06, Math.min(1, win * energy * mod * 1.15));
                const bh = Math.max(2, amp * innerH * 0.92);
                const bx = padX + i * step + step * 0.16;
                const bw = Math.max(1.5, step * 0.68);
                const played = (bx + bw * 0.5) <= splitX;
                ctx.fillStyle = played ? accent : secondary;
                ctx.globalAlpha = playing ? (played ? 0.94 : 0.55) : 0.32;
                ctx.fillRect(bx, midY - bh / 2, bw, bh);
            }
        }
        // Progress cursor
        ctx.beginPath();
        ctx.moveTo(splitX, padY);
        ctx.lineTo(splitX, h - padY);
        ctx.strokeStyle = ink;
        ctx.globalAlpha = 0.85;
        ctx.lineWidth = 1.5;
        ctx.stroke();
        ctx.restore();
        return;
    }

    // Track waveform (mode "track" or "both")
    const targetBars = Math.max(24, Math.min(srcBars.length, Math.floor(innerW / (effStyle === "bars" ? 3.5 : 2))));
    const sampled = [];
    for (let i = 0; i < targetBars; i++) {
        const idx = Math.min(srcBars.length - 1, Math.floor(i * srcBars.length / targetBars));
        let amp = clampNumber(srcBars[idx], 0.04, 1, 0.1);
        if (effMode === "both" && playing) {
            const u = i / Math.max(1, targetBars - 1);
            const dist = Math.abs(u - prog);
            if (dist < 0.08) {
                const boost = (1 - dist / 0.08) * (0.12 + 0.24 * level) * (0.7 + 0.3 * Math.sin(phase * 2.2 + i));
                amp = Math.min(1, amp + boost);
            }
        }
        sampled.push(amp);
    }

    if (effStyle === "bars") {
        const step = innerW / sampled.length;
        const bw = Math.max(1.4, step * 0.66);
        for (let i = 0; i < sampled.length; i++) {
            const bx = padX + i * step + (step - bw) / 2;
            const center = bx + bw / 2;
            const bh = Math.max(2, sampled[i] * innerH * 0.94);
            const isPlayed = center <= splitX;
            const isHead = Math.abs(center - splitX) <= step * 1.1;
            ctx.fillStyle = isHead && playing ? secondary : isPlayed ? accent : muted;
            ctx.globalAlpha = isHead && playing ? 1.0 : isPlayed ? 0.92 : 0.36;
            ctx.fillRect(bx, midY - bh / 2, bw, bh);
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
            ctx.lineWidth = 1.2;
            ctx.stroke();
            ctx.restore();
        };
        drawMirrorHalf(padX, splitX, accent, 0.34, 0.95);
        drawMirrorHalf(splitX, w - padX, muted, 0.16, 0.42);
    } else {
        // "line" continuous envelope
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
            ctx.lineWidth = 1.5;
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
        const glowW = Math.max(8, innerW * 0.045);
        const grad = ctx.createLinearGradient(splitX - glowW, 0, splitX + glowW, 0);
        grad.addColorStop(0, "transparent");
        grad.addColorStop(0.5, secondary);
        grad.addColorStop(1, "transparent");
        ctx.fillStyle = grad;
        ctx.globalAlpha = Math.min(0.28, 0.08 + level * 0.22);
        ctx.fillRect(splitX - glowW, padY, glowW * 2, innerH);
    }

    // Playhead cursor
    ctx.beginPath();
    ctx.moveTo(splitX, padY);
    ctx.lineTo(splitX, h - padY);
    ctx.strokeStyle = ink;
    ctx.globalAlpha = 0.9;
    ctx.lineWidth = 1.5;
    ctx.stroke();

    ctx.restore();
}
