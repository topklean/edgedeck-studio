// M04 contract and Stream Deck icon catalog for per-scene OBS widgets.
var icons = [
    {id:"live", label:"Live"},
    {id:"game", label:"Jeu"},
    {id:"chat", label:"Discussion"},
    {id:"camera", label:"Caméra"},
    {id:"screen", label:"Écran"},
    {id:"intro", label:"Intro"},
    {id:"pause", label:"Pause"},
    {id:"outro", label:"Fin"},
    {id:"intermission", label:"Multi"},
    {id:"music", label:"Musique"},
    {id:"mic", label:"Micro"},
    {id:"alert", label:"Spécial"},
    {id:"none", label:"Aucune"}
];

function validScene(value) {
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
        scene: validScene(p.scene) ? p.scene : "",
        icon: validIcon(p.icon) ? p.icon : "live",
        imagePath: img !== undefined ? img : "",
        showTitle: typeof p.showTitle === "boolean" ? p.showTitle : true
    });
}

var contract = {
    kind: "obs_scene",
    version: 1,
    rules: {
        scene: v => validScene(v) ? v : undefined,
        icon: v => validIcon(v) ? v : undefined,
        imagePath: v => normalizeImagePath(v),
        showTitle: v => typeof v === "boolean" ? v : undefined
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

function iconFile(iconId) {
    if (!validIcon(iconId) || iconId === "none") return "";
    return "icons/obs/" + iconId + ".svg";
}
