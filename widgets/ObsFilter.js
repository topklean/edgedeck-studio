// M04 contract and Stream Deck icon catalog for per-filter OBS widgets.
var kinds = ["obs_filter_show", "obs_filter_hide", "obs_filter_toggle"];

var icons = [
    {id:"filter", label:"Filtre"},
    {id:"eye", label:"Visibilité"},
    {id:"camera", label:"Caméra"},
    {id:"mic", label:"Micro"},
    {id:"screen", label:"Écran"},
    {id:"game", label:"Jeu"},
    {id:"chat", label:"Discussion"},
    {id:"music", label:"Musique"},
    {id:"alert", label:"Alerte"},
    {id:"live", label:"Live"},
    {id:"intermission", label:"Overlay"},
    {id:"intro", label:"Intro"},
    {id:"pause", label:"Pause"},
    {id:"outro", label:"Fin"},
    {id:"none", label:"Aucune"}
];

function isFilterKind(kind) {
    return typeof kind === "string" && kinds.indexOf(kind) !== -1;
}

function actionModeFor(kind) {
    if (kind === "obs_filter_show") return "show";
    if (kind === "obs_filter_hide") return "hide";
    return "toggle";
}

function validName(value) {
    return typeof value === "string" && value.length <= 256 && !/[\x00-\x1f\x7f]/.test(value);
}

function validIcon(value) {
    return typeof value === "string" && icons.some(i => i.id === value);
}

function normalizeImagePath(value) {
    if (typeof value !== "string") return undefined;
    let p = value.trim();
    if (p.length === 0) return "";
    if (p.startsWith("file://")) p = p.slice(7);
    if (!p.startsWith("/") || p.length > 1024 || /[\x00-\x1f\x7f]/.test(p)) return undefined;
    if (!/\.(?:jpe?g|png)$/i.test(p)) return undefined;
    return p;
}

function imageUrl(path) {
    const p = normalizeImagePath(path);
    return p ? "file://" + p : "";
}

function preferences(value) {
    let p = {};
    try {
        if (typeof value === "string" && value.length <= 4096) p = JSON.parse(value) || {};
    } catch (e) {}
    const img = normalizeImagePath(p.imagePath);
    return JSON.stringify({
        source: validName(p.source) ? p.source : "",
        filter: validName(p.filter) ? p.filter : "",
        icon: validIcon(p.icon) ? p.icon : "filter",
        imagePath: img !== undefined ? img : "",
        showTitle: typeof p.showTitle === "boolean" ? p.showTitle : true
    });
}

var rules = {
    source: v => validName(v) ? v : undefined,
    filter: v => validName(v) ? v : undefined,
    icon: v => validIcon(v) ? v : undefined,
    imagePath: v => normalizeImagePath(v),
    showTitle: v => typeof v === "boolean" ? v : undefined
};

var contractsByKind = {
    obs_filter_show: { kind: "obs_filter_show", version: 1, rules: rules },
    obs_filter_hide: { kind: "obs_filter_hide", version: 1, rules: rules },
    obs_filter_toggle: { kind: "obs_filter_toggle", version: 1, rules: rules }
};

function contractFor(kind) {
    return isFilterKind(kind) ? contractsByKind[kind] : null;
}

function effective(store, wid, kind) {
    const p = JSON.parse(preferences("{}"));
    const activeContract = contractFor(kind || "obs_filter_toggle");
    if (store && wid && activeContract) {
        for (const key of Object.keys(activeContract.rules)) {
            const value = store.pluginSetting(wid, activeContract, key);
            if (value !== undefined) p[key] = value;
        }
    }
    return JSON.stringify(p);
}

function iconFile(iconId, off) {
    if (!validIcon(iconId) || iconId === "none") return "";
    if (iconId === "filter" && off) return "icons/obs/filter-off.svg";
    if (iconId === "eye" && off) return "icons/obs/eye-off.svg";
    return "icons/obs/" + iconId + ".svg";
}

function findFilter(sourceFilters, source, filterName) {
    if (!sourceFilters || typeof sourceFilters !== "object" || Array.isArray(sourceFilters)) return null;
    if (!source || !filterName) return null;
    const list = sourceFilters[source];
    if (!Array.isArray(list)) return null;
    for (let i = 0; i < list.length; ++i) {
        const entry = list[i];
        if (entry && entry.name === filterName) return entry;
    }
    return null;
}

function listSources(obsData) {
    const out = [];
    const seen = Object.create(null);
    function add(name, count) {
        if (typeof name !== "string" || name.length === 0 || seen[name]) return;
        seen[name] = true;
        out.push({ name: name, filterCount: count });
    }
    if (!obsData || typeof obsData !== "object") return out;
    const filterMap = obsData.source_filters && typeof obsData.source_filters === "object" && !Array.isArray(obsData.source_filters)
        ? obsData.source_filters : {};
    for (const src of Object.keys(filterMap)) {
        const list = Array.isArray(filterMap[src]) ? filterMap[src] : [];
        if (list.length > 0) add(src, list.length);
    }
    const itemsMap = obsData.scene_items && typeof obsData.scene_items === "object" && !Array.isArray(obsData.scene_items)
        ? obsData.scene_items : {};
    for (const scene of Object.keys(itemsMap)) {
        const list = Array.isArray(itemsMap[scene]) ? itemsMap[scene] : [];
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && typeof list[i].name === "string") add(list[i].name, 0);
        }
    }
    const scenes = Array.isArray(obsData.scenes) ? obsData.scenes : [];
    for (let i = 0; i < scenes.length; ++i) add(scenes[i], 0);
    return out;
}
