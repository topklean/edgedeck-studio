// M04 contract and pure helpers for the automatic OBS scene matrix widget.
var layoutModes = [
    { id: "grid", label: "Grille" },
    { id: "list", label: "Liste" }
];

var columnChoices = [
    { value: 0, label: "Automatique" },
    { value: 1, label: "1 colonne" },
    { value: 2, label: "2 colonnes" },
    { value: 3, label: "3 colonnes" },
    { value: 4, label: "4 colonnes" },
    { value: 5, label: "5 colonnes" },
    { value: 6, label: "6 colonnes" }
];

function validSceneName(value) {
    return typeof value === "string" && value.length > 0 && value.length <= 256 && !/[\x00-\x1f\x7f]/.test(value);
}

function normalizeLayoutMode(value) {
    if (value === "grid" || value === "list") return value;
    return undefined;
}

function normalizeColumns(value) {
    if (typeof value !== "number" || !isFinite(value)) return undefined;
    const n = Math.round(value);
    if (n < 0 || n > 6) return undefined;
    return n;
}

function parseHiddenScenes(value) {
    let raw = [];
    if (Array.isArray(value)) {
        raw = value;
    } else if (typeof value === "string" && value.length > 0 && value.length <= 8192) {
        try {
            const parsed = JSON.parse(value);
            if (Array.isArray(parsed)) raw = parsed;
        } catch (e) {
            return [];
        }
    } else {
        return [];
    }
    const out = [];
    const seen = Object.create(null);
    for (let i = 0; i < raw.length && out.length < 100; i++) {
        const s = raw[i];
        if (!validSceneName(s) || seen[s]) continue;
        seen[s] = true;
        out.push(s);
    }
    return out;
}

function normalizeHiddenScenesJson(value) {
    if (typeof value !== "string" || value.length > 8192) return undefined;
    try {
        const parsed = JSON.parse(value);
        if (!Array.isArray(parsed)) return undefined;
        const clean = parseHiddenScenes(parsed);
        const encoded = JSON.stringify(clean);
        return encoded.length <= 8192 ? encoded : undefined;
    } catch (e) {
        return undefined;
    }
}

function toggleHiddenScene(hiddenJson, sceneName) {
    if (!validSceneName(sceneName)) return normalizeHiddenScenesJson(hiddenJson) || "[]";
    const list = parseHiddenScenes(hiddenJson);
    const idx = list.indexOf(sceneName);
    if (idx >= 0) list.splice(idx, 1);
    else if (list.length < 100) list.push(sceneName);
    return JSON.stringify(list);
}

function filterVisibleScenes(scenes, hiddenJson) {
    if (!Array.isArray(scenes) || scenes.length === 0) return [];
    const hidden = parseHiddenScenes(hiddenJson);
    const hiddenSet = Object.create(null);
    for (let i = 0; i < hidden.length; i++) hiddenSet[hidden[i]] = true;
    const out = [];
    const seen = Object.create(null);
    for (let i = 0; i < scenes.length && out.length < 100; i++) {
        const s = scenes[i];
        if (!validSceneName(s) || seen[s] || hiddenSet[s]) continue;
        seen[s] = true;
        out.push(s);
    }
    return out;
}

function computeColumns(width, configuredColumns, itemCount, compact) {
    const fixed = normalizeColumns(configuredColumns);
    if (fixed !== undefined && fixed > 0) return fixed;
    const w = typeof width === "number" && isFinite(width) ? Math.max(1, width) : 240;
    const count = typeof itemCount === "number" && isFinite(itemCount) ? Math.max(1, Math.floor(itemCount)) : 1;
    const gap = compact ? 5 : 7;
    const minTile = compact ? 88 : 112;
    const fit = Math.max(1, Math.min(6, Math.floor((w + gap) / (minTile + gap))));
    return Math.max(1, Math.min(fit, count));
}

function _tr(t, key, fallback) {
    if (typeof t === "function") return t(key, null, fallback);
    if (t && typeof t.t === "function") return t.t(key, null, fallback);
    return fallback;
}

function demoSnapshot(t) {
    const intro = _tr(t, "obs.sceneGrid.demo.intro", "Intro");
    const game = _tr(t, "obs.sceneGrid.demo.game", "Jeu");
    const chat = _tr(t, "obs.sceneGrid.demo.chat", "Discussion");
    const cam = _tr(t, "obs.sceneGrid.demo.camera", "Caméra");
    const brb = _tr(t, "obs.sceneGrid.demo.brb", "Pause");
    const end = _tr(t, "obs.sceneGrid.demo.end", "Fin");
    return {
        obs_connected: true,
        scenes: [intro, game, chat, cam, brb, end],
        current_scene: game,
        preview_scene: chat
    };
}

function preferences(value) {
    let p = {};
    try {
        if (typeof value === "string" && value.length <= 12288) p = JSON.parse(value) || {};
    } catch (e) {}
    const mode = normalizeLayoutMode(p.layoutMode);
    const cols = normalizeColumns(p.columns);
    const hidden = normalizeHiddenScenesJson(p.hiddenScenesJson);
    return JSON.stringify({
        layoutMode: mode !== undefined ? mode : "grid",
        columns: cols !== undefined ? cols : 0,
        showHeader: typeof p.showHeader === "boolean" ? p.showHeader : true,
        showStatusBadges: typeof p.showStatusBadges === "boolean" ? p.showStatusBadges : true,
        compact: typeof p.compact === "boolean" ? p.compact : false,
        hiddenScenesJson: hidden !== undefined ? hidden : "[]"
    });
}

var contract = {
    kind: "obs_scene_grid",
    version: 1,
    rules: {
        layoutMode: v => normalizeLayoutMode(v),
        columns: v => normalizeColumns(v),
        showHeader: v => typeof v === "boolean" ? v : undefined,
        showStatusBadges: v => typeof v === "boolean" ? v : undefined,
        compact: v => typeof v === "boolean" ? v : undefined,
        hiddenScenesJson: v => normalizeHiddenScenesJson(v)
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
