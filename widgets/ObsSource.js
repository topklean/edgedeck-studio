// M04 contract and Stream Deck icon catalog for per-source OBS visibility widgets.
var icons = [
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
        scene: validName(p.scene) ? p.scene : "",
        source: validName(p.source) ? p.source : "",
        icon: validIcon(p.icon) ? p.icon : "eye",
        imagePath: img !== undefined ? img : "",
        showTitle: typeof p.showTitle === "boolean" ? p.showTitle : true
    });
}

var kinds = ["obs_source", "obs_source_show", "obs_source_hide"];

function isSourceKind(kind) {
    return typeof kind === "string" && kinds.indexOf(kind) !== -1;
}

function actionModeFor(kind) {
    if (kind === "obs_source_show") return "show";
    if (kind === "obs_source_hide") return "hide";
    return "toggle";
}

var rules = {
    scene: v => validName(v) ? v : undefined,
    source: v => validName(v) ? v : undefined,
    icon: v => validIcon(v) ? v : undefined,
    imagePath: v => normalizeImagePath(v),
    showTitle: v => typeof v === "boolean" ? v : undefined
};

var contract = {
    kind: "obs_source",
    version: 1,
    rules: rules
};

var contractsByKind = {
    obs_source: contract,
    obs_source_show: { kind: "obs_source_show", version: 1, rules: rules },
    obs_source_hide: { kind: "obs_source_hide", version: 1, rules: rules }
};

function contractFor(kind) {
    return isSourceKind(kind) ? contractsByKind[kind] : null;
}

function effective(store, wid, kind) {
    const p = JSON.parse(preferences("{}"));
    const activeContract = contractFor(kind || "obs_source") || contract;
    if (store && wid) {
        for (const key of Object.keys(activeContract.rules)) {
            const value = store.pluginSetting(wid, activeContract, key);
            if (value !== undefined) p[key] = value;
        }
    }
    return JSON.stringify(p);
}

function iconFile(iconId, hidden) {
    if (!validIcon(iconId) || iconId === "none") return "";
    if (iconId === "eye" && hidden) return "icons/obs/eye-off.svg";
    return "icons/obs/" + iconId + ".svg";
}

function findItem(sceneItems, scene, source) {
    if (!sceneItems || typeof sceneItems !== "object" || Array.isArray(sceneItems)) return null;
    if (!scene || !source) return null;
    const list = sceneItems[scene];
    if (!Array.isArray(list)) return null;
    for (let i = 0; i < list.length; ++i) {
        const entry = list[i];
        if (entry && entry.name === source) return entry;
    }
    return null;
}
