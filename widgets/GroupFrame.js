// M04 contract and color normalization for grouping backdrop frames.
var bgSwatches = [
    "#121c2c", "#192437", "#1e2e2a", "#261d33",
    "#2f2219", "#2e1a22", "#162938", "#242933",
    "#63e6e2", "#b7a0ff", "#7de1a2", "#ffbc74", "#ef7777", "#eceff4"
];

function normalizeHex(value) {
    if (typeof value !== "string") return undefined;
    const s = value.trim();
    if (s.length === 0) return "";
    if (!/^#[0-9a-fA-F]{6}$/.test(s)) return undefined;
    return s.toLowerCase();
}

function normalizeOpacity(value) {
    if (typeof value !== "number" || !Number.isFinite(value)) return undefined;
    return Math.max(0, Math.min(100, Math.round(value)));
}

function preferences(value) {
    let p = {};
    try {
        if (typeof value === "string" && value.length <= 4096) p = JSON.parse(value) || {};
    } catch (e) {}
    const bg = normalizeHex(p.bgColor);
    const border = normalizeHex(p.borderColor);
    const text = normalizeHex(p.textColor);
    const op = normalizeOpacity(p.bgOpacity);
    return JSON.stringify({
        bgColor: bg !== undefined ? bg : "",
        bgOpacity: op !== undefined ? op : 45,
        borderColor: border !== undefined ? border : "",
        textColor: text !== undefined ? text : "",
        showTitle: typeof p.showTitle === "boolean" ? p.showTitle : true
    });
}

var contract = {
    kind: "group_frame",
    version: 1,
    rules: {
        bgColor: v => normalizeHex(v),
        bgOpacity: v => normalizeOpacity(v),
        borderColor: v => normalizeHex(v),
        textColor: v => normalizeHex(v),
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
