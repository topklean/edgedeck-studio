// Pure M04 contract, playback/playlist helpers and Canvas waveform renderer for music_player.

function _tr(t, key, params, fallback) {
    if (typeof t === "function") return t(key, params, fallback);
    if (t && typeof t.t === "function") return t.t(key, params, fallback);
    let text = fallback !== undefined ? String(fallback) : String(key);
    if (params && typeof params === "object") {
        for (const k in params) text = text.split("{" + k + "}").join(String(params[k]));
    }
    return text;
}

var WAVEFORM_MODES = [
    { id: "track", label: "Waveform de la piste" },
    { id: "live", label: "Temps réel (lecture)" },
    { id: "both", label: "Piste + temps réel" }
];

function waveformModeLabel(id, t) {
    const found = WAVEFORM_MODES.find(m => m.id === id);
    return found ? _tr(t, "music.waveformMode." + found.id, null, found.label) : String(id || "");
}

var WAVEFORM_STYLES = [
    { id: "capsule", label: "Capsules néon (moderne)", shortLabel: "Capsules" },
    { id: "soundwave", label: "SoundWave · reflet", shortLabel: "SoundWave" },
    { id: "aurora", label: "Onde Aurore (lisse)", shortLabel: "Aurore" },
    { id: "spectrum", label: "Spectre LED hi-fi", shortLabel: "Spectre LED" },
    { id: "bars", label: "Barres symétriques", shortLabel: "Barres" },
    { id: "mirror", label: "Onde miroir", shortLabel: "Miroir" },
    { id: "line", label: "Courbe oscilloscope", shortLabel: "Oscillo" }
];

var PLAYHEAD_STYLES = [
    { id: "needle", label: "Aiguille centrale fondue" },
    { id: "wave_fit", label: "Aiguille collée à l’onde" },
    { id: "full", label: "Barre complète (classique)" }
];

function playheadStyleLabel(id, t) {
    const found = PLAYHEAD_STYLES.find(s => s.id === id);
    return found ? _tr(t, "music.playheadStyle." + found.id, null, found.label) : String(id || "");
}

function normalizePlayheadStyle(v) {
    return ["needle", "wave_fit", "full"].indexOf(v) >= 0 ? v : undefined;
}

function waveformStyleLabel(id, t) {
    const found = WAVEFORM_STYLES.find(s => s.id === id);
    return found ? _tr(t, "music.waveformStyle." + found.id, null, found.label) : String(id || "");
}

function styleShortLabel(style, t) {
    const found = WAVEFORM_STYLES.find(s => s.id === style);
    return found ? _tr(t, "music.waveformStyleShort." + found.id, null, found.shortLabel) : (style || _tr(t, "music.waveformStyleShort.capsule", null, "Capsules"));
}

var REPEAT_MODES = [
    { id: "none", label: "Aucune" },
    { id: "all", label: "Playlist" },
    { id: "one", label: "Piste" }
];

function repeatModeLabel(id, t) {
    const found = REPEAT_MODES.find(r => r.id === id);
    return found ? _tr(t, "music.repeatMode." + found.id, null, found.label) : String(id || "");
}

var SORT_MODES = [
    { id: "custom", label: "Ordre personnalisé", shortLabel: "Ordre" },
    { id: "title", label: "Titre (A → Z)", shortLabel: "Titre" },
    { id: "artist", label: "Artiste (A → Z)", shortLabel: "Artiste" },
    { id: "album", label: "Album (A → Z)", shortLabel: "Album" },
    { id: "duration", label: "Durée", shortLabel: "Durée" },
    { id: "lossless", label: "Lossless d'abord", shortLabel: "Lossless" }
];

function sortModeLabel(id, t) {
    const found = SORT_MODES.find(s => s.id === id);
    return found ? _tr(t, "music.sortMode." + found.id, null, found.label) : String(id || "");
}

var VIEW_MODES = [
    { id: "tracks", label: "Liste des pistes", shortLabel: "Pistes" },
    { id: "albums", label: "Albums (jaquettes)", shortLabel: "Albums" },
    { id: "artists", label: "Artistes (jaquettes)", shortLabel: "Artistes" },
    { id: "folders", label: "Dossiers (jaquettes)", shortLabel: "Dossiers" }
];

function viewModeLabel(id, t) {
    const found = VIEW_MODES.find(m => m.id === id);
    return found ? _tr(t, "music.viewMode." + found.id, null, found.label) : String(id || "");
}

var GROUPS_LAYOUTS = [
    { id: "grid", label: "Grille de jaquettes" },
    { id: "list", label: "Liste détaillée" }
];

var BACKDROP_MODES = [
    { id: "cover_blur", label: "Jaquette floutée (auto)", shortLabel: "Flou" },
    { id: "solid", label: "Couleur unie", shortLabel: "Uni" },
    { id: "gradient", label: "Dégradé", shortLabel: "Dégradé" },
    { id: "image", label: "Image personnelle", shortLabel: "Image" },
    { id: "plasma", label: "Plasma animé", shortLabel: "Plasma" }
];

var BACKDROP_FALLBACK_MODES = [
    { id: "plasma", label: "Plasma animé" },
    { id: "gradient", label: "Dégradé" },
    { id: "solid", label: "Couleur unie" },
    { id: "image", label: "Image personnelle" }
];

var BACKDROP_PLASMA_PALETTES = [
    { id: "theme", label: "Couleurs du thème" },
    { id: "aurora", label: "Aurore boréale" },
    { id: "sunset", label: "Crépuscule" },
    { id: "ocean", label: "Océan profond" },
    { id: "cyberpunk", label: "Cyberpunk (Néon)" },
    { id: "emerald", label: "Forêt émeraude" },
    { id: "amber_gold", label: "Ambre & Or" }
];

var BACKDROP_ANIM_STYLES = [
    { id: "aurora_ribbons", label: "Aurore boréale fluide" },
    { id: "audio_nebula", label: "Nébuleuse réactive" },
    { id: "pulse_rings", label: "Ondes hi-fi (Sonar)" },
    { id: "starfield_bokeh", label: "Bokeh & particules" },
    { id: "plasma", label: "Plasma doux" },
    { id: "synthwave_grid", label: "Grille Synthwave" },
    { id: "liquid_waves", label: "Vagues liquides" },
    { id: "stage_beams", label: "Faisceaux de scène" },
    { id: "flow_contours", label: "Courbes fluides" },
    { id: "neon_rain", label: "Pluie néon (Lo-fi)" },
    { id: "ember_drift", label: "Lucioles & braises" }
];

function backdropAnimStyleLabel(id, t) {
    const found = BACKDROP_ANIM_STYLES.find(s => s.id === id);
    return found ? _tr(t, "music.backdropAnim." + found.id, null, found.label) : String(id || "");
}

function normalizeBackdropAnimStyle(v) {
    return [
        "aurora_ribbons", "audio_nebula", "pulse_rings", "starfield_bokeh", "plasma",
        "synthwave_grid", "liquid_waves", "stage_beams", "flow_contours", "neon_rain", "ember_drift"
    ].indexOf(v) >= 0 ? v : undefined;
}

function backdropModeLabel(id, t) {
    const found = BACKDROP_MODES.find(m => m.id === id);
    return found ? _tr(t, "music.backdropMode." + found.id, null, found.label) : String(id || "");
}

function backdropModeShortLabel(id, t) {
    const found = BACKDROP_MODES.find(m => m.id === id);
    return found ? _tr(t, "music.backdropModeShort." + found.id, null, found.shortLabel) : String(id || "");
}

function backdropFallbackLabel(id, t) {
    const found = BACKDROP_FALLBACK_MODES.find(m => m.id === id);
    return found ? _tr(t, "music.backdropFallback." + found.id, null, found.label) : String(id || "");
}

function backdropPlasmaPaletteLabel(id, t) {
    const found = BACKDROP_PLASMA_PALETTES.find(m => m.id === id);
    return found ? _tr(t, "music.backdropPlasma." + found.id, null, found.label) : String(id || "");
}

function normalizeBackdropMode(v) {
    return ["cover_blur", "solid", "gradient", "image", "plasma"].indexOf(v) >= 0 ? v : undefined;
}

function normalizeBackdropFallback(v) {
    return ["plasma", "gradient", "solid", "image"].indexOf(v) >= 0 ? v : undefined;
}

function normalizeBackdropPlasmaPalette(v) {
    return ["theme", "aurora", "sunset", "ocean", "cyberpunk", "emerald", "amber_gold"].indexOf(v) >= 0 ? v : undefined;
}

function normalizeBackdropBlur(v) {
    if (typeof v !== "number" || !Number.isFinite(v)) return undefined;
    return Math.round(Math.max(0, Math.min(100, v)));
}

function normalizeBackdropDim(v) {
    if (typeof v !== "number" || !Number.isFinite(v)) return undefined;
    return Math.round(Math.max(0, Math.min(85, v)));
}

function normalizeBackdropReactivity(v) {
    if (typeof v !== "number" || !Number.isFinite(v)) return undefined;
    return Math.round(Math.max(0, Math.min(200, v)));
}

function normalizeBackdropAnimSpeed(v) {
    if (typeof v !== "number" || !Number.isFinite(v)) return undefined;
    return Math.round(Math.max(20, Math.min(300, v)));
}

function normalizeHexColor(v) {
    if (typeof v !== "string") return undefined;
    const s = v.trim();
    if (s === "") return "";
    return /^#[0-9a-fA-F]{6}$/.test(s) ? s.toLowerCase() : undefined;
}

function normalizeBackdropImage(v) {
    if (typeof v !== "string" || v.length > 2000) return undefined;
    if (/[\u0000-\u001f\u007f]/.test(v)) return undefined;
    return v.trim();
}

function normalizeDockPos(v) {
    if (typeof v !== "number" || !Number.isFinite(v)) return undefined;
    if (v < 0) return -1;
    return Math.round(Math.max(0, Math.min(1, v)) * 1000) / 1000;
}

function cycleBackdropMode(mode) {
    const ids = BACKDROP_MODES.map(m => m.id);
    const idx = ids.indexOf(mode);
    return ids[(idx + 1) % ids.length];
}

function resolveEffectiveBackdrop(mode, fallback, hasCover, hasImage) {
    const m = normalizeBackdropMode(mode) || "cover_blur";
    const fb = normalizeBackdropFallback(fallback) || "plasma";
    if (m === "cover_blur") {
        if (hasCover) return "cover_blur";
        if (fb === "image" && !hasImage) return "gradient";
        return fb;
    }
    if (m === "image" && !hasImage) return "gradient";
    return m;
}

function groupsLayoutLabel(id, t) {
    const found = GROUPS_LAYOUTS.find(g => g.id === id);
    return found ? _tr(t, "music.groupsLayout." + found.id, null, found.label) : String(id || "");
}

function normalizeGroupsLayout(value) {
    return (value === "grid" || value === "list") ? value : undefined;
}

function normalizeContentZoom(value) {
    if (typeof value !== "number" || !Number.isFinite(value)) return undefined;
    return Math.max(85, Math.min(160, Math.round(value)));
}

function stepContentZoom(current, delta) {
    const base = normalizeContentZoom(current) !== undefined ? normalizeContentZoom(current) : 100;
    const step = Number.isFinite(delta) ? delta : 0;
    return Math.max(85, Math.min(160, Math.round((base + step) / 5) * 5));
}

function normalizeViewMode(v) {
    return (v === "tracks" || v === "albums" || v === "artists" || v === "folders") ? v : undefined;
}

function viewModeShortLabel(mode, t) {
    const found = VIEW_MODES.find(m => m.id === mode);
    return found ? _tr(t, "music.viewModeShort." + found.id, null, found.shortLabel) : _tr(t, "music.viewModeShort.tracks", null, "Pistes");
}

function cycleViewMode(mode) {
    const ids = VIEW_MODES.map(m => m.id);
    const idx = ids.indexOf(mode);
    return ids[(idx + 1) % ids.length];
}

function normalizeSortMode(v) {
    return ["custom", "title", "artist", "album", "duration", "lossless"].indexOf(v) >= 0 ? v : undefined;
}

function sortModeShortLabel(mode, t) {
    const found = SORT_MODES.find(s => s.id === mode);
    return found ? _tr(t, "music.sortModeShort." + found.id, null, found.shortLabel) : _tr(t, "music.sortModeShort.custom", null, "Ordre");
}

function cycleSortMode(mode) {
    const ids = SORT_MODES.map(s => s.id);
    const idx = ids.indexOf(mode);
    return ids[(idx + 1) % ids.length];
}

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

function normalizeFolderList(v, maxItems) {
    const cap = Number.isInteger(maxItems) && maxItems > 0 ? maxItems : 64;
    let arr = v;
    if (typeof arr === "string") {
        try { arr = JSON.parse(arr); } catch (e) { return undefined; }
    }
    if (!Array.isArray(arr)) return undefined;
    const seen = {};
    const out = [];
    for (let i = 0; i < arr.length; i++) {
        const raw = arr[i];
        if (typeof raw !== "string") continue;
        const cleaned = raw.trim().replace(/\/+$/, "") || (raw.trim().startsWith("/") ? "/" : "");
        if (!cleaned || cleaned.length > 2000 || /[\u0000-\u001f\u007f]/.test(cleaned)) continue;
        if (seen[cleaned]) continue;
        seen[cleaned] = true;
        out.push(cleaned);
        if (out.length >= cap) break;
    }
    return out;
}

function normalizeFolderListJson(v, maxItems) {
    if (typeof v !== "string" || v.length > 32768) return undefined;
    const arr = normalizeFolderList(v, maxItems);
    if (arr === undefined) return undefined;
    return JSON.stringify(arr);
}

function normalizeVolumeNormMode(value) {
    if (typeof value !== "string") return undefined;
    const s = value.trim().toLowerCase();
    return (s === "track" || s === "album") ? s : undefined;
}

function normalizeVolumeNormTargetLufs(value) {
    const n = Math.round(Number(value));
    if (!Number.isFinite(n)) return undefined;
    return Math.max(-18, Math.min(-11, n));
}

function computeNormalizationGain(info, enabled, mode, targetLufs) {
    if (!enabled) {
        return { enabled: false, applied: false, gainDb: 0, factor: 1.0, source: "none" };
    }
    const target = normalizeVolumeNormTargetLufs(targetLufs);
    const tgt = target !== undefined ? target : -14;
    const normMode = normalizeVolumeNormMode(mode) || "track";
    const data = info && typeof info === "object" ? info : null;
    if (!data) {
        return { enabled: true, applied: false, gainDb: 0, factor: 1.0, source: "none" };
    }

    let gainDb = null;
    let peakLinear = null;
    let source = "none";

    // Prefer album ReplayGain in album mode if present; otherwise prefer EBU R128 LUFS or track ReplayGain
    if (normMode === "album" && Number.isFinite(Number(data.rgAlbumGain)) && data.rgAlbumGain !== null) {
        gainDb = Number(data.rgAlbumGain) + (tgt - (-18.0));
        if (Number.isFinite(Number(data.rgAlbumPeak)) && Number(data.rgAlbumPeak) > 0)
            peakLinear = Number(data.rgAlbumPeak);
        source = "rg_album";
    } else if (Number.isFinite(Number(data.lufsIntegrated)) && data.lufsIntegrated !== null) {
        gainDb = tgt - Number(data.lufsIntegrated);
        if (Number.isFinite(Number(data.lufsTruePeak)) && data.lufsTruePeak !== null)
            peakLinear = Math.pow(10, Number(data.lufsTruePeak) / 20.0);
        source = "lufs";
    } else if (Number.isFinite(Number(data.rgTrackGain)) && data.rgTrackGain !== null) {
        gainDb = Number(data.rgTrackGain) + (tgt - (-18.0));
        if (Number.isFinite(Number(data.rgTrackPeak)) && Number(data.rgTrackPeak) > 0)
            peakLinear = Number(data.rgTrackPeak);
        source = "rg_track";
    } else if (Number.isFinite(Number(data.rgAlbumGain)) && data.rgAlbumGain !== null) {
        gainDb = Number(data.rgAlbumGain) + (tgt - (-18.0));
        if (Number.isFinite(Number(data.rgAlbumPeak)) && Number(data.rgAlbumPeak) > 0)
            peakLinear = Number(data.rgAlbumPeak);
        source = "rg_album";
    }

    if (gainDb === null || !Number.isFinite(gainDb)) {
        return { enabled: true, applied: false, gainDb: 0, factor: 1.0, source: "none" };
    }

    // Clamp gain to safe [-18 dB, +6 dB] range
    gainDb = Math.max(-18.0, Math.min(6.0, gainDb));
    let factor = Math.pow(10, gainDb / 20.0);

    // Anti-clipping ceiling (-0.5 dBFS = 0.944 linear)
    if (peakLinear !== null && peakLinear > 0) {
        const maxFactor = 0.944 / peakLinear;
        if (factor > maxFactor) {
            factor = Math.max(0.125, maxFactor);
            gainDb = 20.0 * Math.log(factor) / Math.LN10;
        }
    }

    factor = Math.max(0.125, Math.min(2.0, Math.round(factor * 1000) / 1000));
    gainDb = Math.round(gainDb * 10) / 10;
    return { enabled: true, applied: true, gainDb: gainDb, factor: factor, source: source };
}

function preferences(value) {
    let p = {};
    try {
        if (typeof value === "string" && value.length <= 65536) p = JSON.parse(value) || {};
    } catch (e) {}
    return JSON.stringify({
        continueOffPage: typeof p.continueOffPage === "boolean" ? p.continueOffPage : true,
        showPlaylist: typeof p.showPlaylist === "boolean" ? p.showPlaylist : true,
        showFormatBadge: typeof p.showFormatBadge === "boolean" ? p.showFormatBadge : true,
        coverFlip3d: typeof p.coverFlip3d === "boolean" ? p.coverFlip3d : true,
        waveformMode: normalizeWaveformMode(p.waveformMode) || "both",
        waveformStyle: normalizeWaveformStyle(p.waveformStyle) || "capsule",
        playheadStyle: normalizePlayheadStyle(p.playheadStyle) || "needle",
        repeatMode: normalizeRepeatMode(p.repeatMode) || "all",
        shuffle: typeof p.shuffle === "boolean" ? p.shuffle : false,
        volume: normalizeVolume(p.volume) !== undefined ? normalizeVolume(p.volume) : 75,
        splitRatio: normalizeSplitRatio(p.splitRatio) !== undefined ? normalizeSplitRatio(p.splitRatio) : 0.56,
        activePlaylist: normalizePlaylistId(p.activePlaylist) !== undefined ? normalizePlaylistId(p.activePlaylist) : "",
        sortMode: normalizeSortMode(p.sortMode) || "custom",
        viewMode: normalizeViewMode(p.viewMode) || "tracks",
        groupsLayout: normalizeGroupsLayout(p.groupsLayout) || "grid",
        contentZoom: normalizeContentZoom(p.contentZoom) !== undefined ? normalizeContentZoom(p.contentZoom) : 100,
        resumeSession: typeof p.resumeSession === "boolean" ? p.resumeSession : true,
        extraFoldersJson: normalizeFolderListJson(p.extraFoldersJson, 32) || JSON.stringify(normalizeFolderList(p.extraFolders, 32) || []),
        excludedFoldersJson: normalizeFolderListJson(p.excludedFoldersJson, 128) || JSON.stringify(normalizeFolderList(p.excludedFolders, 128) || []),
        extraFolders: normalizeFolderList(p.extraFoldersJson !== undefined ? p.extraFoldersJson : p.extraFolders, 32) || [],
        excludedFolders: normalizeFolderList(p.excludedFoldersJson !== undefined ? p.excludedFoldersJson : p.excludedFolders, 128) || [],
        useDefaultMusicDir: typeof p.useDefaultMusicDir === "boolean" ? p.useDefaultMusicDir : true,
        backdropMode: normalizeBackdropMode(p.backdropMode) || "cover_blur",
        backdropFallback: normalizeBackdropFallback(p.backdropFallback) || "plasma",
        backdropBlur: normalizeBackdropBlur(p.backdropBlur) !== undefined ? normalizeBackdropBlur(p.backdropBlur) : 72,
        backdropDim: normalizeBackdropDim(p.backdropDim) !== undefined ? normalizeBackdropDim(p.backdropDim) : 42,
        backdropColor1: normalizeHexColor(p.backdropColor1) !== undefined ? normalizeHexColor(p.backdropColor1) : "",
        backdropColor2: normalizeHexColor(p.backdropColor2) !== undefined ? normalizeHexColor(p.backdropColor2) : "",
        backdropImage: normalizeBackdropImage(p.backdropImage) !== undefined ? normalizeBackdropImage(p.backdropImage) : "",
        backdropPlasmaPalette: normalizeBackdropPlasmaPalette(p.backdropPlasmaPalette) || "theme",
        backdropAnimStyle: normalizeBackdropAnimStyle(p.backdropAnimStyle) || "aurora_ribbons",
        backdropReactivity: normalizeBackdropReactivity(p.backdropReactivity) !== undefined ? normalizeBackdropReactivity(p.backdropReactivity) : 100,
        backdropAnimSpeed: normalizeBackdropAnimSpeed(p.backdropAnimSpeed) !== undefined ? normalizeBackdropAnimSpeed(p.backdropAnimSpeed) : 100,
        dockPosX: normalizeDockPos(p.dockPosX) !== undefined ? normalizeDockPos(p.dockPosX) : -1,
        dockPosY: normalizeDockPos(p.dockPosY) !== undefined ? normalizeDockPos(p.dockPosY) : -1,
        volumeNormEnabled: typeof p.volumeNormEnabled === "boolean" ? p.volumeNormEnabled : false,
        volumeNormMode: normalizeVolumeNormMode(p.volumeNormMode) || "track",
        volumeNormTargetLufs: normalizeVolumeNormTargetLufs(p.volumeNormTargetLufs) !== undefined ? normalizeVolumeNormTargetLufs(p.volumeNormTargetLufs) : -14,
        lyricsOnlineEnabled: typeof p.lyricsOnlineEnabled === "boolean" ? p.lyricsOnlineEnabled : false,
        lyricsSaveSidecarLrc: typeof p.lyricsSaveSidecarLrc === "boolean" ? p.lyricsSaveSidecarLrc : false,
        lyricsDefaultMode: ["off", "panel", "karaoke"].indexOf(p.lyricsDefaultMode) >= 0 ? p.lyricsDefaultMode : "off",
        karaokeAudioEngine: ["dsp", "demucs"].indexOf(p.karaokeAudioEngine) >= 0 ? p.karaokeAudioEngine : "dsp"
    });
}

var contract = {
    kind: "music_player",
    version: 1,
    rules: {
        continueOffPage: v => typeof v === "boolean" ? v : undefined,
        showPlaylist: v => typeof v === "boolean" ? v : undefined,
        showFormatBadge: v => typeof v === "boolean" ? v : undefined,
        coverFlip3d: v => typeof v === "boolean" ? v : undefined,
        waveformMode: v => normalizeWaveformMode(v),
        waveformStyle: v => normalizeWaveformStyle(v),
        playheadStyle: v => normalizePlayheadStyle(v),
        repeatMode: v => normalizeRepeatMode(v),
        shuffle: v => typeof v === "boolean" ? v : undefined,
        volume: v => normalizeVolume(v),
        splitRatio: v => normalizeSplitRatio(v),
        activePlaylist: v => normalizePlaylistId(v),
        sortMode: v => normalizeSortMode(v),
        viewMode: v => normalizeViewMode(v),
        groupsLayout: v => normalizeGroupsLayout(v),
        contentZoom: v => normalizeContentZoom(v),
        resumeSession: v => typeof v === "boolean" ? v : undefined,
        extraFoldersJson: v => normalizeFolderListJson(v, 32),
        excludedFoldersJson: v => normalizeFolderListJson(v, 128),
        useDefaultMusicDir: v => typeof v === "boolean" ? v : undefined,
        backdropMode: v => normalizeBackdropMode(v),
        backdropFallback: v => normalizeBackdropFallback(v),
        backdropBlur: v => normalizeBackdropBlur(v),
        backdropDim: v => normalizeBackdropDim(v),
        backdropColor1: v => normalizeHexColor(v),
        backdropColor2: v => normalizeHexColor(v),
        backdropImage: v => normalizeBackdropImage(v),
        backdropPlasmaPalette: v => normalizeBackdropPlasmaPalette(v),
        backdropAnimStyle: v => normalizeBackdropAnimStyle(v),
        backdropReactivity: v => normalizeBackdropReactivity(v),
        backdropAnimSpeed: v => normalizeBackdropAnimSpeed(v),
        dockPosX: v => normalizeDockPos(v),
        dockPosY: v => normalizeDockPos(v),
        volumeNormEnabled: v => typeof v === "boolean" ? v : undefined,
        volumeNormMode: v => normalizeVolumeNormMode(v),
        volumeNormTargetLufs: v => normalizeVolumeNormTargetLufs(v),
        lyricsOnlineEnabled: v => typeof v === "boolean" ? v : undefined,
        lyricsSaveSidecarLrc: v => typeof v === "boolean" ? v : undefined,
        lyricsDefaultMode: v => ["off", "panel", "karaoke"].indexOf(v) >= 0 ? v : undefined,
        karaokeAudioEngine: v => ["dsp", "demucs"].indexOf(v) >= 0 ? v : undefined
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
    p.extraFolders = normalizeFolderList(p.extraFoldersJson, 32) || [];
    p.excludedFolders = normalizeFolderList(p.excludedFoldersJson, 128) || [];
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

function filterTracks(tracks, query, hdOnly, genre) {
    if (!Array.isArray(tracks)) return [];
    const q = normalizeSearch(query);
    const wantHd = !!hdOnly;
    const wantGenre = normalizeSearch(genre);
    if (!q && !wantHd && !wantGenre) {
        return tracks.map((t, i) => Object.assign({ originalIndex: i }, t));
    }
    const terms = q ? q.split(/\s+/).filter(Boolean) : [];
    const out = [];
    for (let i = 0; i < tracks.length; i++) {
        const t = tracks[i];
        if (!t) continue;
        if (wantHd && !t.lossless) continue;
        if (wantGenre && normalizeSearch(t.genre || "") !== wantGenre) continue;
        if (terms.length > 0) {
            const hay = normalizeSearch(
                (t.title || "") + " " +
                (t.artist || "") + " " +
                (t.albumArtist || "") + " " +
                (t.album || "") + " " +
                (t.genre || "") + " " +
                (t.year || "") + " " +
                (t.format || "") + " " +
                (t.codec || "") + " " +
                (t.fileName || "")
            );
            let ok = true;
            for (let k = 0; k < terms.length; k++) {
                if (hay.indexOf(terms[k]) < 0) { ok = false; break; }
            }
            if (!ok) continue;
        }
        out.push(Object.assign({ originalIndex: i }, t));
    }
    return out;
}

function formatSampleRate(hz) {
    if (!Number.isFinite(hz) || hz <= 0) return "";
    const khz = hz / 1000;
    return (Math.abs(khz - Math.round(khz)) < 0.05) ? (Math.round(khz) + "k") : (khz.toFixed(1) + "k");
}

function formatTrackBadge(track) {
    if (!track || typeof track !== "object") return "";
    const fmt = String(track.format || track.codec || "").trim();
    if (!fmt) return "";
    const bits = Number(track.bitDepth) || 0;
    const rate = Number(track.sampleRate) || 0;
    const br = Number(track.bitrateKbps) || 0;
    if (bits > 0 && rate > 0) return fmt + " · " + bits + "b/" + formatSampleRate(rate);
    if (rate > 0 && br > 0 && !track.lossless) return fmt + " · " + br + "k";
    if (rate > 0) return fmt + " · " + formatSampleRate(rate);
    if (br > 0) return fmt + " · " + br + "k";
    if (track.lossless) return fmt + " · LOSSLESS";
    return fmt;
}

function formatTotalDuration(totalSeconds) {
    const secs = Math.max(0, Math.round(Number(totalSeconds) || 0));
    if (secs <= 0) return "";
    const h = Math.floor(secs / 3600);
    const m = Math.floor((secs % 3600) / 60);
    const s = secs % 60;
    if (h > 0) return h + "h " + (m < 10 ? "0" : "") + m + "m";
    if (m > 0) return m + "m " + (s < 10 ? "0" : "") + s + "s";
    return s + "s";
}

function formatPlaylistMeta(count, totalDuration, formatLabel) {
    const n = Math.max(0, Math.round(Number(count) || 0));
    const head = n + " piste" + (n > 1 ? "s" : "");
    const dur = formatTotalDuration(totalDuration);
    if (dur) return head + " · " + dur;
    if (formatLabel) return head + " · " + formatLabel;
    return head;
}

function buildFavoritesMap(paths) {
    const map = {};
    if (!Array.isArray(paths)) return map;
    for (let i = 0; i < paths.length; i++) {
        if (typeof paths[i] === "string" && paths[i].length > 0) map[paths[i]] = true;
    }
    return map;
}

function isFavoriteTrack(favoritesMap, track) {
    return !!(favoritesMap && track && typeof track.path === "string" && favoritesMap[track.path]);
}

function formatAddFeedback(playlistName, added, skippedDuplicates, t) {
    const a = Math.max(0, Number(added) || 0);
    const s = Math.max(0, Number(skippedDuplicates) || 0);
    const target = playlistName
        ? _tr(t, "music.addFeedback.namedTarget", { name: playlistName }, "« " + playlistName + " »")
        : _tr(t, "music.addFeedback.defaultTarget", null, "la playlist");
    if (a === 0 && s > 0) {
        return s === 1
            ? _tr(t, "music.addFeedback.alreadyOne", { target: target }, "Déjà présente dans " + target)
            : _tr(t, "music.addFeedback.alreadyMany", { count: s, target: target }, s + " pistes déjà dans " + target);
    }
    if (a === 1 && s === 0) return _tr(t, "music.addFeedback.addedOne", { target: target }, "Ajoutée à " + target);
    if (a > 0 && s > 0) {
        const addedPart = a === 1
            ? _tr(t, "music.addFeedback.addedShortOne", { count: a }, a + " ajoutée")
            : _tr(t, "music.addFeedback.addedShortMany", { count: a }, a + " ajoutées");
        const skippedPart = s === 1
            ? _tr(t, "music.addFeedback.skippedShortOne", { count: s }, s + " doublon ignoré")
            : _tr(t, "music.addFeedback.skippedShortMany", { count: s }, s + " doublons ignorés");
        return addedPart + " · " + skippedPart;
    }
    if (a > 1) return _tr(t, "music.addFeedback.addedMany", { count: a, target: target }, a + " pistes ajoutées à " + target);
    return "";
}

function _cmpText(a, b) {
    const sa = normalizeSearch(a);
    const sb = normalizeSearch(b);
    if (sa < sb) return -1;
    if (sa > sb) return 1;
    return 0;
}

function _trackTitleKey(t) {
    return (t && (t.title || t.fileName)) || "";
}

function _trackNumVal(t) {
    const n = Number(t && t.trackNumber);
    return (Number.isFinite(n) && n > 0) ? n : 999999;
}

function sortTracks(tracks, sortMode) {
    if (!Array.isArray(tracks)) return [];
    const mode = normalizeSortMode(sortMode) || "custom";
    const copy = tracks.map((t, i) => (
        t && t.originalIndex !== undefined
            ? t
            : Object.assign({ originalIndex: i }, t)
    ));
    if (mode === "custom") return copy;

    copy.sort((a, b) => {
        if (mode === "title") {
            return _cmpText(_trackTitleKey(a), _trackTitleKey(b))
                || _cmpText(a.artist, b.artist)
                || (a.originalIndex - b.originalIndex);
        }
        if (mode === "artist") {
            const aa = normalizeSearch(a.artist || a.albumArtist || "");
            const ba = normalizeSearch(b.artist || b.albumArtist || "");
            if (!aa && ba) return 1;
            if (aa && !ba) return -1;
            return _cmpText(aa, ba)
                || _cmpText(a.album, b.album)
                || (_trackNumVal(a) - _trackNumVal(b))
                || _cmpText(_trackTitleKey(a), _trackTitleKey(b))
                || (a.originalIndex - b.originalIndex);
        }
        if (mode === "album") {
            const al = normalizeSearch(a.album || "");
            const bl = normalizeSearch(b.album || "");
            if (!al && bl) return 1;
            if (al && !bl) return -1;
            return _cmpText(al, bl)
                || (_trackNumVal(a) - _trackNumVal(b))
                || _cmpText(_trackTitleKey(a), _trackTitleKey(b))
                || (a.originalIndex - b.originalIndex);
        }
        if (mode === "duration") {
            const da = (Number(a.duration) > 0) ? Number(a.duration) : Number.MAX_SAFE_INTEGER;
            const db = (Number(b.duration) > 0) ? Number(b.duration) : Number.MAX_SAFE_INTEGER;
            if (da !== db) return da - db;
            return _cmpText(_trackTitleKey(a), _trackTitleKey(b)) || (a.originalIndex - b.originalIndex);
        }
        if (mode === "lossless") {
            const la = a.lossless ? 1 : 0;
            const lb = b.lossless ? 1 : 0;
            if (la !== lb) return lb - la;
            const bda = Number(a.bitDepth) || 0;
            const bdb = Number(b.bitDepth) || 0;
            if (bda !== bdb) return bdb - bda;
            const sra = Number(a.sampleRate) || 0;
            const srb = Number(b.sampleRate) || 0;
            if (sra !== srb) return srb - sra;
            const bra = Number(a.bitrateKbps) || 0;
            const brb = Number(b.bitrateKbps) || 0;
            if (bra !== brb) return brb - bra;
            return _cmpText(_trackTitleKey(a), _trackTitleKey(b)) || (a.originalIndex - b.originalIndex);
        }
        return a.originalIndex - b.originalIndex;
    });
    return copy;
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

// --- Wave 3: Play Queue ("À suivre"), Up Next indicator, Smart Views & Session state ---

function isSmartPlaylistId(id) {
    return typeof id === "string" && id.indexOf("smart:") === 0;
}

function smartPlaylistIcon(smartKind) {
    if (smartKind === "recent") return "clock";
    if (smartKind === "most_played") return "spark";
    if (smartKind === "lossless") return "hd";
    return "playlist";
}

function enqueueNext(queue, track) {
    const list = Array.isArray(queue) ? queue.slice() : [];
    if (!track || typeof track !== "object" || !track.path) return list;
    const filtered = list.filter(item => item && item.path !== track.path);
    filtered.unshift(track);
    return filtered;
}

function enqueueLast(queue, track) {
    const list = Array.isArray(queue) ? queue.slice() : [];
    if (!track || typeof track !== "object" || !track.path) return { queue: list, added: false };
    if (list.some(item => item && item.path === track.path)) {
        return { queue: list, added: false };
    }
    list.push(track);
    return { queue: list, added: true };
}

function removeFromQueue(queue, index) {
    if (!Array.isArray(queue) || !Number.isInteger(index) || index < 0 || index >= queue.length)
        return Array.isArray(queue) ? queue.slice() : [];
    const next = queue.slice();
    next.splice(index, 1);
    return next;
}

function moveQueueItem(queue, fromIndex, toIndex) {
    if (!Array.isArray(queue) || queue.length < 2) return Array.isArray(queue) ? queue.slice() : [];
    if (!Number.isInteger(fromIndex) || !Number.isInteger(toIndex)) return queue.slice();
    const last = queue.length - 1;
    const f = Math.max(0, Math.min(last, fromIndex));
    const t = Math.max(0, Math.min(last, toIndex));
    if (f === t) return queue.slice();
    const next = queue.slice();
    const moved = next.splice(f, 1)[0];
    next.splice(t, 0, moved);
    return next;
}

function shiftQueue(queue) {
    if (!Array.isArray(queue) || queue.length === 0) return { track: null, queue: [] };
    return { track: queue[0], queue: queue.slice(1) };
}

function peekNextTrack(tracks, currentIndex, repeatMode, shuffle, shuffleOrder, queue) {
    if (Array.isArray(queue) && queue.length > 0 && queue[0]) {
        return { source: "queue", track: queue[0], index: -1, queueCount: queue.length };
    }
    if (!Array.isArray(tracks) || tracks.length === 0) return null;
    if (repeatMode === "one" && currentIndex >= 0 && currentIndex < tracks.length) {
        return { source: "repeat-one", track: tracks[currentIndex], index: currentIndex, queueCount: 0 };
    }
    const idx = nextTrackIndex(currentIndex, tracks.length, repeatMode, shuffle, shuffleOrder, true);
    if (idx >= 0 && idx < tracks.length && tracks[idx]) {
        return { source: "playlist", track: tracks[idx], index: idx, queueCount: 0 };
    }
    return null;
}

function formatUpNext(peek, t) {
    if (!peek || !peek.track) return "";
    const title = peek.track.title || peek.track.fileName || _tr(t, "music.upNext.trackFallback", null, "Piste");
    const artist = peek.track.artist ? (" — " + peek.track.artist) : "";
    const item = title + artist;
    if (peek.source === "queue") {
        return peek.queueCount > 1
            ? _tr(t, "music.upNext.queueMulti", { count: peek.queueCount, item: item }, "À suivre (file · " + peek.queueCount + ") : " + item)
            : _tr(t, "music.upNext.queueSingle", { item: item }, "À suivre (file) : " + item);
    }
    if (peek.source === "repeat-one") {
        return _tr(t, "music.upNext.repeatOne", { item: item }, "En boucle : " + item);
    }
    return _tr(t, "music.upNext.next", { item: item }, "À suivre : " + item);
}

function normalizeSessionState(raw) {
    const s = (raw && typeof raw === "object") ? raw : {};
    const vol = normalizeVolume(s.volume);
    const pos = (typeof s.positionMs === "number" && Number.isFinite(s.positionMs) && s.positionMs >= 0) ? Math.round(s.positionMs) : 0;
    const gk = (typeof s.selectedGroupKey === "string" && s.selectedGroupKey.length <= 1024 && !/[\u0000-\u001f\u007f]/.test(s.selectedGroupKey))
        ? s.selectedGroupKey : "";
    return {
        playlistId: normalizePlaylistId(s.playlistId) || "",
        trackPath: typeof s.trackPath === "string" ? s.trackPath : "",
        positionMs: pos,
        viewMode: normalizeViewMode(s.viewMode) || "tracks",
        selectedGroupKey: gk,
        sortMode: normalizeSortMode(s.sortMode) || "custom",
        volume: vol !== undefined ? vol : 75,
        muted: typeof s.muted === "boolean" ? s.muted : false,
        shuffle: typeof s.shuffle === "boolean" ? s.shuffle : false,
        repeatMode: normalizeRepeatMode(s.repeatMode) || "all",
        queuePaths: Array.isArray(s.queuePaths) ? s.queuePaths.filter(p => typeof p === "string" && p.length > 0) : [],
        queueTracks: Array.isArray(s.queueTracks) ? s.queueTracks.filter(t => t && typeof t === "object" && t.path) : [],
        dockPosX: normalizeDockPos(s.dockPosX) !== undefined ? normalizeDockPos(s.dockPosX) : -1,
        dockPosY: normalizeDockPos(s.dockPosY) !== undefined ? normalizeDockPos(s.dockPosY) : -1
    };
}

// --- Wave 4: Track technical summary, Album / Folder grouping & batch enqueue ---

function parentFolderPath(trackPath) {
    if (typeof trackPath !== "string" || !trackPath) return "";
    const normalized = trackPath.replace(/\\/g, "/").replace(/\/+$/, "");
    const slash = normalized.lastIndexOf("/");
    return slash > 0 ? normalized.slice(0, slash) : (slash === 0 ? "/" : "");
}

function folderBaseName(dirPath) {
    if (typeof dirPath !== "string" || !dirPath) return "Dossier";
    const normalized = dirPath.replace(/\\/g, "/").replace(/\/+$/, "");
    const slash = normalized.lastIndexOf("/");
    return slash >= 0 ? (normalized.slice(slash + 1) || "/") : normalized;
}

function trackTechnicalSummary(track) {
    if (!track || typeof track !== "object") return "";
    const parts = [];
    const badge = formatTrackBadge(track);
    if (badge) parts.push(badge);
    if (Number(track.channels) === 1) parts.push("Mono");
    else if (Number(track.channels) === 2) parts.push("Stéréo");
    else if (Number(track.channels) > 2) parts.push(track.channels + " ch");
    if (track.year) parts.push(String(track.year));
    if (track.genre) parts.push(String(track.genre));
    if (Number(track.duration) > 0) parts.push(formatTime(Number(track.duration) * 1000));
    return parts.join(" · ");
}

function enqueueManyLast(queue, tracksToAdd) {
    let list = Array.isArray(queue) ? queue.slice() : [];
    let added = 0;
    if (!Array.isArray(tracksToAdd)) return { queue: list, added: 0 };
    const seen = {};
    for (let i = 0; i < list.length; i++) {
        if (list[i] && list[i].path) seen[list[i].path] = true;
    }
    for (let i = 0; i < tracksToAdd.length; i++) {
        const t = tracksToAdd[i];
        if (!t || typeof t !== "object" || !t.path || seen[t.path]) continue;
        seen[t.path] = true;
        list.push(t);
        added++;
    }
    return { queue: list, added: added };
}

function _buildGroups(tracks, mode, query) {
    if (!Array.isArray(tracks) || tracks.length === 0) return [];
    const q = normalizeSearch(query);
    const terms = q ? q.split(/\s+/).filter(Boolean) : [];
    const map = {};
    const order = [];

    for (let i = 0; i < tracks.length; i++) {
        const raw = tracks[i];
        if (!raw) continue;
        const origIdx = raw.originalIndex !== undefined ? raw.originalIndex : i;
        const t = raw.originalIndex !== undefined ? raw : Object.assign({ originalIndex: origIdx }, raw);

        let key = "";
        let title = "";
        let folderPath = parentFolderPath(t.path || "");
        if (mode === "folders") {
            key = "dir:" + (folderPath || "root").toLowerCase();
            title = folderPath ? folderBaseName(folderPath) : "Dossier racine";
        } else if (mode === "artists") {
            const artName = String(t.albumArtist || t.artist || "").trim();
            key = "art:" + normalizeSearch(artName || "artiste inconnu");
            title = artName || "Artiste inconnu";
            folderPath = "";
        } else {
            const albumName = String(t.album || "").trim();
            if (albumName) {
                key = "alb:" + normalizeSearch(albumName);
                title = albumName;
            } else if (folderPath) {
                key = "albdir:" + folderPath.toLowerCase();
                title = folderBaseName(folderPath);
            } else {
                key = "alb:__singles__";
                title = "Singles / Sans album";
            }
        }

        let g = map[key];
        if (!g) {
            g = {
                key: key,
                mode: mode,
                title: title,
                folderPath: folderPath,
                coverUrl: "",
                year: "",
                artists: {},
                artistList: [],
                tracks: [],
                totalDuration: 0,
                losslessCount: 0
            };
            map[key] = g;
            order.push(g);
        }
        g.tracks.push(t);
        if (!g.coverUrl && t.coverUrl) g.coverUrl = t.coverUrl;
        if (!g.year && t.year) g.year = String(t.year);
        if (Number(t.duration) > 0) g.totalDuration += Number(t.duration);
        if (t.lossless) g.losslessCount++;
        const art = String(t.albumArtist || t.artist || "").trim();
        if (art) {
            const ak = normalizeSearch(art);
            if (!g.artists[ak]) {
                g.artists[ak] = art;
                g.artistList.push(art);
            }
        }
    }

    const out = [];
    for (let i = 0; i < order.length; i++) {
        const g = order[i];
        g.tracks.sort((a, b) => (_trackNumVal(a) - _trackNumVal(b))
            || _cmpText(_trackTitleKey(a), _trackTitleKey(b))
            || (a.originalIndex - b.originalIndex));
        let subtitle = "";
        if (mode === "folders") {
            subtitle = g.artistList.length === 1 ? g.artistList[0] : (g.folderPath || "");
        } else if (mode === "artists") {
            const albSet = {};
            let albCount = 0;
            for (let k = 0; k < g.tracks.length; k++) {
                const ak = normalizeSearch(g.tracks[k].album || "");
                if (ak && !albSet[ak]) { albSet[ak] = true; albCount++; }
            }
            if (albCount > 0) subtitle = albCount + " album" + (albCount > 1 ? "s" : "");
        } else if (g.artistList.length === 1) {
            subtitle = g.artistList[0] + (g.year ? (" · " + g.year) : "");
        } else if (g.artistList.length > 1) {
            subtitle = "Divers artistes" + (g.year ? (" · " + g.year) : "");
        } else if (g.year) {
            subtitle = g.year;
        }

        const item = {
            key: g.key,
            mode: mode,
            title: g.title,
            subtitle: subtitle,
            folderPath: g.folderPath,
            coverUrl: g.coverUrl,
            year: g.year,
            count: g.tracks.length,
            totalDuration: Math.round(g.totalDuration * 10) / 10,
            allLossless: g.tracks.length > 0 && g.losslessCount === g.tracks.length,
            hasLossless: g.losslessCount > 0,
            tracks: g.tracks
        };

        if (terms.length > 0) {
            const hay = normalizeSearch(
                item.title + " " + item.subtitle + " " + item.folderPath + " " +
                g.tracks.map(t => (t.title || "") + " " + (t.artist || "") + " " + (t.format || "")).join(" ")
            );
            let matched = true;
            for (let k = 0; k < terms.length; k++) {
                if (hay.indexOf(terms[k]) < 0) { matched = false; break; }
            }
            if (!matched) continue;
        }
        out.push(item);
    }

    out.sort((a, b) => _cmpText(a.title, b.title));
    return out;
}

function groupTracksByAlbum(tracks, query) {
    return _buildGroups(tracks, "albums", query);
}

function groupTracksByArtist(tracks, query) {
    return _buildGroups(tracks, "artists", query);
}

function groupTracksByFolder(tracks, query) {
    return _buildGroups(tracks, "folders", query);
}

function findGroupKeyForTrack(tracks, track, mode) {
    if (!track || !track.path) return "";
    const m = (mode === "folders" || mode === "artists") ? mode : "albums";
    const groups = _buildGroups(tracks, m, "");
    for (let i = 0; i < groups.length; i++) {
        if (groups[i].tracks.some(t => t && t.path === track.path))
            return groups[i].key;
    }
    return "";
}

function computeSeekPosition(clickX, width, durationMs) {
    if (!Number.isFinite(clickX) || !Number.isFinite(width) || width <= 0 || !Number.isFinite(durationMs) || durationMs <= 0)
        return 0;
    const ratio = Math.max(0, Math.min(1, clickX / width));
    return Math.round(ratio * durationMs);
}

function reorderTracks(tracks, fromIndex, toIndex, currentIndex) {
    if (!Array.isArray(tracks) || tracks.length === 0) {
        return { tracks: [], currentIndex: -1, changed: false };
    }
    if (!Number.isInteger(fromIndex) || !Number.isInteger(toIndex)) {
        return { tracks: tracks.slice(), currentIndex: currentIndex, changed: false };
    }
    const last = tracks.length - 1;
    const from = Math.max(0, Math.min(last, fromIndex));
    const to = Math.max(0, Math.min(last, toIndex));
    if (from === to) {
        return { tracks: tracks.slice(), currentIndex: currentIndex, changed: false };
    }
    const next = tracks.slice();
    const moved = next.splice(from, 1)[0];
    next.splice(to, 0, moved);
    let nextCurrent = currentIndex;
    if (Number.isInteger(currentIndex) && currentIndex >= 0 && currentIndex <= last) {
        if (currentIndex === from) nextCurrent = to;
        else if (from < currentIndex && currentIndex <= to) nextCurrent = currentIndex - 1;
        else if (to <= currentIndex && currentIndex < from) nextCurrent = currentIndex + 1;
    }
    return { tracks: next, currentIndex: nextCurrent, changed: true };
}

function dropIndexForY(yInContent, rowStride, count) {
    if (!Number.isInteger(count) || count <= 0 || !Number.isFinite(rowStride) || rowStride <= 0) return -1;
    if (!Number.isFinite(yInContent)) return 0;
    const idx = Math.floor(yInContent / rowStride);
    return Math.max(0, Math.min(count - 1, idx));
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

function drawPlayhead(ctx, splitX, padY, h, ink, accent, playing, playheadAlpha, playheadStyle, localAmp, activeInteraction) {
    const alpha = (typeof playheadAlpha === "number" && Number.isFinite(playheadAlpha))
        ? Math.max(0, Math.min(1, playheadAlpha))
        : 1.0;
    if (alpha <= 0.01) return;
    const style = normalizePlayheadStyle(playheadStyle) || "needle";
    const midY = h * 0.5;
    const innerH = Math.max(12, h - 2 * padY);
    const amp = (typeof localAmp === "number" && Number.isFinite(localAmp)) ? Math.max(0.08, Math.min(1, localAmp)) : 0.45;
    const engaged = !!activeInteraction;

    if (style === "full") {
        // 65% of innerH (-35% height), vertically centered
        const halfH = innerH * 0.325;
        const y0 = midY - halfH;
        const y1 = midY + halfH;
        if (playing) {
            ctx.beginPath();
            ctx.moveTo(splitX, y0);
            ctx.lineTo(splitX, y1);
            ctx.strokeStyle = accent;
            ctx.globalAlpha = 0.28 * alpha;
            ctx.lineWidth = 5;
            ctx.stroke();
        }
        ctx.beginPath();
        ctx.moveTo(splitX, y0);
        ctx.lineTo(splitX, y1);
        ctx.strokeStyle = ink;
        ctx.globalAlpha = 0.92 * alpha;
        ctx.lineWidth = 1.6;
        ctx.stroke();
        if (typeof ctx.arc === "function") {
            ctx.beginPath();
            ctx.arc(splitX, y0 + 1.5, 2.2, 0, Math.PI * 2);
            ctx.fillStyle = playing ? accent : ink;
            ctx.globalAlpha = 0.95 * alpha;
            ctx.fill();
        }
        return;
    }

    if (style === "wave_fit") {
        // Reduced dynamics: calmer amplitude range around the center axis
        const halfH = Math.max(12, Math.min(innerH * 0.32, innerH * (0.14 + amp * 0.14) + (engaged ? 8 : 0)));
        const y0 = midY - halfH;
        const y1 = midY + halfH;
        if (playing || engaged) {
            ctx.beginPath();
            ctx.moveTo(splitX, y0);
            ctx.lineTo(splitX, y1);
            ctx.strokeStyle = accent;
            ctx.globalAlpha = 0.28 * alpha;
            ctx.lineWidth = 5;
            ctx.stroke();
        }
        ctx.beginPath();
        ctx.moveTo(splitX, y0);
        ctx.lineTo(splitX, y1);
        ctx.strokeStyle = ink;
        ctx.globalAlpha = 0.92 * alpha;
        ctx.lineWidth = 1.8;
        ctx.stroke();
        if (typeof ctx.arc === "function") {
            ctx.fillStyle = playing ? accent : ink;
            ctx.globalAlpha = 0.95 * alpha;
            ctx.beginPath();
            ctx.arc(splitX, y0, 2.1, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.arc(splitX, y1, 2.1, 0, Math.PI * 2);
            ctx.fill();
        }
        return;
    }

    // Default: "needle" — centered proportional faded needle (~48% height) + subtle center dot
    const halfH = Math.max(16, Math.min(innerH * 0.26, 78)) + (engaged ? 10 : 0);
    const y0 = midY - halfH;
    const y1 = midY + halfH;
    if (playing || engaged) {
        const glowGrad = ctx.createLinearGradient(0, y0, 0, y1);
        glowGrad.addColorStop(0, "transparent");
        glowGrad.addColorStop(0.5, accent);
        glowGrad.addColorStop(1, "transparent");
        ctx.beginPath();
        ctx.moveTo(splitX, y0);
        ctx.lineTo(splitX, y1);
        ctx.strokeStyle = glowGrad;
        ctx.globalAlpha = (engaged ? 0.36 : 0.28) * alpha;
        ctx.lineWidth = 5;
        ctx.stroke();
    }
    const lineGrad = ctx.createLinearGradient(0, y0, 0, y1);
    lineGrad.addColorStop(0, "transparent");
    lineGrad.addColorStop(0.28, ink);
    lineGrad.addColorStop(0.72, ink);
    lineGrad.addColorStop(1, "transparent");
    ctx.beginPath();
    ctx.moveTo(splitX, y0);
    ctx.lineTo(splitX, y1);
    ctx.strokeStyle = lineGrad;
    ctx.globalAlpha = 0.92 * alpha;
    ctx.lineWidth = engaged ? 2.0 : 1.6;
    ctx.stroke();
    if (typeof ctx.arc === "function") {
        ctx.beginPath();
        ctx.arc(splitX, midY, engaged ? 3.2 : 2.5, 0, Math.PI * 2);
        ctx.fillStyle = playing || engaged ? accent : ink;
        ctx.globalAlpha = 0.96 * alpha;
        ctx.fill();
    }
}

function buildSampledAmplitudes(srcBars, targetBars, effMode, prog, playing, level, phase) {
    const sampled = [];
    if (effMode === "live") {
        const energy = playing ? Math.max(0.10, level) : 0.08;
        for (let i = 0; i < targetBars; i++) {
            const u = i / Math.max(1, targetBars - 1);
            const win = Math.pow(Math.sin(Math.PI * u), 0.45);
            const h1 = Math.abs(Math.sin(u * 12.0 + phase * 1.15));
            const h2 = Math.abs(Math.cos(u * 23.0 - phase * 0.85));
            const h3 = 0.5 + 0.5 * Math.sin(u * 6.0 + phase * 0.45);
            const amp = Math.max(0.05, Math.min(1, win * energy * (0.35 + 0.65 * (0.5 * h1 + 0.3 * h2 + 0.2 * h3)) * 1.25));
            sampled.push(amp);
        }
        return sampled;
    }
    for (let i = 0; i < targetBars; i++) {
        const idx = Math.min(srcBars.length - 1, Math.floor(i * srcBars.length / targetBars));
        let amp = clampNumber(srcBars[idx], 0.05, 1, 0.12);
        if (effMode === "both" && playing) {
            const u = i / Math.max(1, targetBars - 1);
            const dist = Math.abs(u - prog);
            if (dist < 0.09) {
                const boost = (1 - dist / 0.09) * (0.10 + 0.26 * level) * (0.68 + 0.32 * Math.sin(phase * 2.2 + i * 0.7));
                amp = Math.min(1, amp + boost);
            }
        }
        sampled.push(amp);
    }
    return sampled;
}

function drawWaveform(ctx, w, h, bars, progress, style, mode, theme, playing, liveLevel, livePhase, playheadAlpha, playheadStyle, activeInteraction) {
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
    const isLiveOnly = effMode === "live";

    const playedGrad = ctx.createLinearGradient(0, padY, 0, h - padY);
    playedGrad.addColorStop(0, secondary);
    playedGrad.addColorStop(0.5, accent);
    playedGrad.addColorStop(1, secondary);

    // Distinct density per style so every visual signature is immediately recognizable
    const densityMap = {
        capsule: 9.0,
        soundwave: 4.2,
        aurora: 4.0,
        spectrum: 10.5,
        bars: 3.0,
        mirror: 3.5,
        line: 3.2
    };
    const pxPerBar = densityMap[effStyle] || 4.5;
    const maxCount = effStyle === "spectrum" ? 36 : effStyle === "capsule" ? 42 : srcBars.length;
    const targetBars = Math.max(16, Math.min(maxCount, Math.floor(innerW / pxPerBar)));
    const sampled = buildSampledAmplitudes(srcBars, targetBars, effMode, prog, playing, level, phase);

    ctx.save();

    if (effStyle === "capsule") {
        // 1. Wide spaced neon pills with soft vertical glow + bright center core
        const step = innerW / sampled.length;
        const bw = Math.max(3.2, Math.min(7.5, step * 0.56));
        for (let i = 0; i < sampled.length; i++) {
            const bx = padX + i * step + (step - bw) / 2;
            const center = bx + bw / 2;
            const bh = Math.max(bw + 2, sampled[i] * innerH * 0.92);
            const by = midY - bh / 2;
            const isPlayed = isLiveOnly ? true : (center <= splitX);
            const isHead = !isLiveOnly && Math.abs(center - splitX) <= step * 0.9;
            if ((isPlayed || isHead) && playing) {
                ctx.fillStyle = isHead ? secondary : accent;
                ctx.globalAlpha = isHead ? 0.28 : 0.14;
                drawRoundBar(ctx, bx - 1.5, by - 1.5, bw + 3, bh + 3, (bw + 3) / 2);
            }
            ctx.fillStyle = isHead && playing ? ink : isPlayed ? playedGrad : muted;
            ctx.globalAlpha = isHead && playing ? 1.0 : isPlayed ? 0.94 : 0.26;
            drawRoundBar(ctx, bx, by, bw, bh, bw / 2);
        }
    } else if (effStyle === "soundwave") {
        // 2. Asymmetric SoundCloud / DJ Pro: tall upper skyline (72%) + subtle lower reflection (24%)
        const horizonY = padY + innerH * 0.72;
        const upperH = innerH * 0.70;
        const lowerH = innerH * 0.23;
        const step = innerW / sampled.length;
        const bw = Math.max(1.8, Math.min(3.6, step * 0.70));
        const topGrad = ctx.createLinearGradient(0, padY, 0, horizonY);
        topGrad.addColorStop(0, secondary);
        topGrad.addColorStop(0.55, accent);
        topGrad.addColorStop(1, accent);

        for (let i = 0; i < sampled.length; i++) {
            const bx = padX + i * step + (step - bw) / 2;
            const center = bx + bw / 2;
            const isPlayed = isLiveOnly ? (center <= splitX || playing) : (center <= splitX);
            const isHead = !isLiveOnly && Math.abs(center - splitX) <= step * 1.1;
            const uh = Math.max(2, sampled[i] * upperH);
            const lh = Math.max(1.5, sampled[i] * lowerH);

            ctx.fillStyle = isHead && playing ? ink : isPlayed ? topGrad : muted;
            ctx.globalAlpha = isHead && playing ? 1.0 : isPlayed ? 0.95 : 0.34;
            ctx.fillRect(bx, horizonY - uh - 1, bw, uh);

            ctx.fillStyle = isPlayed ? accent : muted;
            ctx.globalAlpha = isPlayed ? 0.28 : 0.12;
            ctx.fillRect(bx, horizonY + 2, bw, lh);
        }
        ctx.beginPath();
        ctx.moveTo(padX, horizonY + 0.5);
        ctx.lineTo(w - padX, horizonY + 0.5);
        ctx.strokeStyle = ink;
        ctx.globalAlpha = 0.22;
        ctx.lineWidth = 1;
        ctx.stroke();
    } else if (effStyle === "aurora") {
        // 3. Dual layered smooth Bezier aurora ribbons (zero bars)
        const step = innerW / Math.max(1, sampled.length - 1);
        const drawAuroraPart = (clipLeft, clipRight, isPlayed) => {
            ctx.save();
            ctx.beginPath();
            ctx.rect(clipLeft, 0, Math.max(0, clipRight - clipLeft), h);
            ctx.clip();

            const upper = sampled.map((v, i) => [padX + i * step, midY - v * innerH * 0.44]);
            const lower = sampled.map((v, i) => [padX + i * step, midY + v * innerH * 0.40]);
            const wave2 = sampled.map((v, i) => {
                const u = i / Math.max(1, sampled.length - 1);
                return [padX + i * step, midY + Math.sin(u * 11 + phase * 0.7) * v * innerH * 0.36];
            });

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
            ctx.globalAlpha = isPlayed ? 0.34 : 0.12;
            ctx.fill();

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
                trace(upper, 5.0, 0.16, accent);
                trace(upper, 1.9, 0.96, accent);
                trace(lower, 1.4, 0.68, secondary);
                trace(wave2, 1.5, 0.78, secondary);
            } else {
                trace(upper, 1.2, 0.36, muted);
                trace(lower, 1.0, 0.24, muted);
            }
            ctx.restore();
        };
        if (isLiveOnly) {
            drawAuroraPart(padX, w - padX, true);
        } else {
            drawAuroraPart(padX, splitX, true);
            drawAuroraPart(splitX, w - padX, false);
        }
    } else if (effStyle === "spectrum") {
        // 4. Bottom-aligned Hi-Fi LED analyzer blocks with peak caps & 3-band coloring
        const step = innerW / sampled.length;
        const bw = Math.max(4, step * 0.72);
        const segs = Math.max(6, Math.min(10, Math.floor(innerH / 5)));
        const segH = innerH / segs;
        for (let i = 0; i < sampled.length; i++) {
            const bx = padX + i * step + (step - bw) / 2;
            const center = bx + bw / 2;
            const isPlayed = isLiveOnly ? true : (center <= splitX);
            const lit = Math.max(1, Math.round(sampled[i] * segs));
            for (let s = 0; s < segs; s++) {
                const sy = padY + innerH - (s + 1) * segH + 1.2;
                const sh = Math.max(2, segH - 2.4);
                const on = s < lit;
                ctx.fillStyle = !on ? muted : (s >= segs - 1 ? "#ff8a65" : s >= segs - 3 ? secondary : accent);
                ctx.globalAlpha = !on ? 0.08 : isPlayed ? 0.95 : 0.28;
                ctx.fillRect(bx, sy, bw, sh);
            }
            // Bright floating peak cap above the top lit LED
            const capY = Math.max(padY, padY + innerH - Math.min(segs, lit + 0.35) * segH);
            ctx.fillStyle = isPlayed ? ink : muted;
            ctx.globalAlpha = isPlayed ? 0.85 : 0.25;
            ctx.fillRect(bx, capY, bw, 1.6);
        }
    } else if (effStyle === "mirror") {
        // 5. Continuous mountain/lake filled polygon silhouette (no discrete bars)
        const step = innerW / Math.max(1, sampled.length - 1);
        const drawMirrorHalf = (clipLeft, clipRight, isPlayed) => {
            ctx.save();
            ctx.beginPath();
            ctx.rect(clipLeft, 0, Math.max(0, clipRight - clipLeft), h);
            ctx.clip();

            // Upper mountain fill
            ctx.beginPath();
            ctx.moveTo(padX, midY);
            for (let i = 0; i < sampled.length; i++) {
                ctx.lineTo(padX + i * step, midY - sampled[i] * innerH * 0.46);
            }
            ctx.lineTo(w - padX, midY);
            ctx.closePath();
            const gTop = ctx.createLinearGradient(0, padY, 0, midY);
            gTop.addColorStop(0, isPlayed ? accent : muted);
            gTop.addColorStop(1, isPlayed ? secondary : muted);
            ctx.fillStyle = gTop;
            ctx.globalAlpha = isPlayed ? 0.65 : 0.20;
            ctx.fill();

            // Lower mirror reflection fill
            ctx.beginPath();
            ctx.moveTo(padX, midY);
            for (let i = 0; i < sampled.length; i++) {
                ctx.lineTo(padX + i * step, midY + sampled[i] * innerH * 0.44);
            }
            ctx.lineTo(w - padX, midY);
            ctx.closePath();
            ctx.fillStyle = isPlayed ? secondary : muted;
            ctx.globalAlpha = isPlayed ? 0.30 : 0.11;
            ctx.fill();

            // Crisp silhouette edges
            ctx.beginPath();
            for (let i = 0; i < sampled.length; i++) {
                const px = padX + i * step;
                const py = midY - sampled[i] * innerH * 0.46;
                if (i === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
            }
            ctx.strokeStyle = isPlayed ? accent : muted;
            ctx.globalAlpha = isPlayed ? 0.98 : 0.42;
            ctx.lineWidth = 1.6;
            ctx.stroke();

            ctx.restore();
        };
        if (isLiveOnly) {
            drawMirrorHalf(padX, w - padX, true);
        } else {
            drawMirrorHalf(padX, splitX, true);
            drawMirrorHalf(splitX, w - padX, false);
        }
        ctx.beginPath();
        ctx.moveTo(padX, midY);
        ctx.lineTo(w - padX, midY);
        ctx.strokeStyle = ink;
        ctx.globalAlpha = 0.25;
        ctx.lineWidth = 1;
        ctx.stroke();
    } else if (effStyle === "bars") {
        // 6. Fine crisp classic symmetrical bars
        const step = innerW / sampled.length;
        const bw = Math.max(1.2, Math.min(2.2, step * 0.58));
        for (let i = 0; i < sampled.length; i++) {
            const bx = padX + i * step + (step - bw) / 2;
            const center = bx + bw / 2;
            const bh = Math.max(2, sampled[i] * innerH * 0.92);
            const isPlayed = isLiveOnly ? true : (center <= splitX);
            ctx.fillStyle = isPlayed ? accent : muted;
            ctx.globalAlpha = isPlayed ? 0.90 : 0.32;
            ctx.fillRect(bx, midY - bh / 2, bw, bh);
        }
    } else {
        // 7. "line": Oscilloscope trace with subtle measurement grid + glowing filament
        ctx.strokeStyle = muted;
        ctx.globalAlpha = 0.14;
        ctx.lineWidth = 1;
        for (let gy of [midY - innerH * 0.28, midY, midY + innerH * 0.28]) {
            ctx.beginPath(); ctx.moveTo(padX, gy); ctx.lineTo(w - padX, gy); ctx.stroke();
        }
        const step = innerW / Math.max(1, sampled.length - 1);
        const drawOsc = (clipLeft, clipRight, isPlayed) => {
            ctx.save();
            ctx.beginPath();
            ctx.rect(clipLeft, 0, Math.max(0, clipRight - clipLeft), h);
            ctx.clip();
            const pts = sampled.map((v, i) => {
                const u = i / Math.max(1, sampled.length - 1);
                const osc = Math.sin(u * 42 + (isLiveOnly ? phase * 1.4 : 0));
                return [padX + i * step, midY + osc * v * innerH * 0.45];
            });
            const strokePts = (lw, alpha, col) => {
                ctx.beginPath();
                for (let i = 0; i < pts.length; i++) {
                    if (i === 0) ctx.moveTo(pts[i][0], pts[i][1]);
                    else ctx.lineTo(pts[i][0], pts[i][1]);
                }
                ctx.strokeStyle = col;
                ctx.globalAlpha = alpha;
                ctx.lineWidth = lw;
                ctx.lineJoin = "round";
                ctx.stroke();
            };
            if (isPlayed) {
                strokePts(4.5, 0.16, secondary);
                strokePts(1.8, 0.96, accent);
            } else {
                strokePts(1.3, 0.38, muted);
            }
            ctx.restore();
        };
        if (isLiveOnly) {
            drawOsc(padX, w - padX, true);
        } else {
            drawOsc(padX, splitX, true);
            drawOsc(splitX, w - padX, false);
        }
    }

    // Live accent pulse halo near playhead when mode === "both" and playing
    if (effMode === "both" && playing && level > 0.02) {
        const glowW = Math.max(10, innerW * 0.055);
        const grad = ctx.createLinearGradient(splitX - glowW, 0, splitX + glowW, 0);
        grad.addColorStop(0, "transparent");
        grad.addColorStop(0.5, secondary);
        grad.addColorStop(1, "transparent");
        ctx.fillStyle = grad;
        ctx.globalAlpha = Math.min(0.28, 0.08 + level * 0.22);
        ctx.fillRect(splitX - glowW, padY, glowW * 2, innerH);
    }

    const localIdx = Math.max(0, Math.min(sampled.length - 1, Math.round(prog * (sampled.length - 1))));
    const localAmp = sampled.length > 0 ? sampled[localIdx] : 0.45;
    drawPlayhead(ctx, splitX, padY, h, ink, accent, playing, playheadAlpha, playheadStyle, localAmp, activeInteraction);

    ctx.restore();
}
