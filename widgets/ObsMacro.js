// M04 contract, step validation and Stream Deck icons for OBS macro widgets.
var MIN_DELAY_MS = 100;
var MAX_DELAY_MS = 600000;
var MAX_STEPS = 30;

var stepTypes = [
    {id:"scene", label:"Changer de scène"},
    {id:"source_show", label:"Afficher un objet"},
    {id:"source_hide", label:"Masquer un objet"},
    {id:"source_toggle", label:"Basculer un objet"},
    {id:"source_pulse", label:"Basculer objet · timer · basculer"},
    {id:"delay", label:"Timer / temporisation"}
];

var delayPresets = [
    {ms:500, label:"0,5 s"},
    {ms:2000, label:"2 s"},
    {ms:5000, label:"5 s"},
    {ms:7000, label:"7 s"},
    {ms:10000, label:"10 s"}
];

var icons = [
    {id:"macro", label:"Macro"},
    {id:"timer", label:"Chrono"},
    {id:"live", label:"Live"},
    {id:"eye", label:"Visibilité"},
    {id:"camera", label:"Caméra"},
    {id:"mic", label:"Micro"},
    {id:"screen", label:"Écran"},
    {id:"game", label:"Jeu"},
    {id:"chat", label:"Discussion"},
    {id:"music", label:"Musique"},
    {id:"alert", label:"Alerte"},
    {id:"intro", label:"Intro"},
    {id:"pause", label:"Pause"},
    {id:"outro", label:"Fin"},
    {id:"intermission", label:"Multi"},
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

function clampDelayMs(value) {
    const n = Number(value);
    if (!Number.isFinite(n)) return 1000;
    const snapped = Math.round(n / 100) * 100;
    return Math.max(MIN_DELAY_MS, Math.min(MAX_DELAY_MS, snapped));
}

function normalizeStep(raw) {
    if (!raw || typeof raw !== "object" || Array.isArray(raw)) return null;
    const type = raw.type;
    if (type === "scene") {
        return {
            type: "scene",
            scene: validName(raw.scene) ? raw.scene : ""
        };
    }
    if (type === "source_show" || type === "source_hide" || type === "source_toggle") {
        return {
            type: type,
            scene: validName(raw.scene) ? raw.scene : "",
            source: validName(raw.source) ? raw.source : ""
        };
    }
    if (type === "source_pulse") {
        return {
            type: "source_pulse",
            scene: validName(raw.scene) ? raw.scene : "",
            source: validName(raw.source) ? raw.source : "",
            ms: clampDelayMs(raw.ms)
        };
    }
    if (type === "delay") {
        return {
            type: "delay",
            ms: clampDelayMs(raw.ms)
        };
    }
    return null;
}

function normalizeSteps(list) {
    if (!Array.isArray(list)) return [];
    const out = [];
    for (let i = 0; i < list.length && out.length < MAX_STEPS; ++i) {
        const clean = normalizeStep(list[i]);
        if (clean) out.push(clean);
    }
    return out;
}

function parseSteps(text) {
    if (typeof text !== "string" || text.length === 0 || text.length > 16384) return [];
    try {
        return normalizeSteps(JSON.parse(text));
    } catch (e) {
        return [];
    }
}

function normalizeStepsJson(value) {
    if (typeof value !== "string" || value.length > 16384) return undefined;
    try {
        const parsed = JSON.parse(value);
        if (!Array.isArray(parsed)) return undefined;
        const encoded = JSON.stringify(normalizeSteps(parsed));
        return encoded.length <= 16384 ? encoded : undefined;
    } catch (e) {
        return undefined;
    }
}

function stepRunnable(step) {
    if (!step || typeof step !== "object") return false;
    if (step.type === "scene") return typeof step.scene === "string" && step.scene.length > 0;
    if (step.type === "source_show" || step.type === "source_hide" || step.type === "source_toggle") {
        return typeof step.scene === "string" && step.scene.length > 0 &&
            typeof step.source === "string" && step.source.length > 0;
    }
    if (step.type === "source_pulse") {
        return typeof step.scene === "string" && step.scene.length > 0 &&
            typeof step.source === "string" && step.source.length > 0 &&
            typeof step.ms === "number" && Number.isFinite(step.ms) &&
            step.ms >= MIN_DELAY_MS && step.ms <= MAX_DELAY_MS;
    }
    if (step.type === "delay") {
        return typeof step.ms === "number" && Number.isFinite(step.ms) &&
            step.ms >= MIN_DELAY_MS && step.ms <= MAX_DELAY_MS;
    }
    return false;
}

function runnableSteps(list) {
    return normalizeSteps(list).filter(stepRunnable);
}

function expandSteps(list) {
    const out = [];
    const ready = runnableSteps(list);
    for (let i = 0; i < ready.length; ++i) {
        const s = ready[i];
        if (s.type === "source_pulse") {
            out.push({type: "source_toggle", scene: s.scene, source: s.source});
            out.push({type: "delay", ms: s.ms});
            out.push({type: "source_toggle", scene: s.scene, source: s.source});
        } else {
            out.push(s);
        }
    }
    return out;
}

function preferences(value) {
    let p = {};
    try {
        if (typeof value === "string" && value.length <= 20480) p = JSON.parse(value) || {};
    } catch (e) {}
    const steps = Array.isArray(p.steps) ? normalizeSteps(p.steps)
        : (typeof p.stepsJson === "string" ? parseSteps(p.stepsJson) : []);
    const img = normalizeImagePath(p.imagePath);
    return JSON.stringify({
        steps: steps,
        icon: validIcon(p.icon) ? p.icon : "macro",
        imagePath: img !== undefined ? img : "",
        showTitle: typeof p.showTitle === "boolean" ? p.showTitle : true
    });
}

var contract = {
    kind: "obs_macro",
    version: 1,
    rules: {
        stepsJson: v => normalizeStepsJson(v),
        icon: v => validIcon(v) ? v : undefined,
        imagePath: v => normalizeImagePath(v),
        showTitle: v => typeof v === "boolean" ? v : undefined
    }
};

function effective(store, wid) {
    const p = JSON.parse(preferences("{}"));
    if (store && wid) {
        const rawSteps = store.pluginSetting(wid, contract, "stepsJson");
        if (rawSteps !== undefined) p.steps = parseSteps(rawSteps);
        const iconVal = store.pluginSetting(wid, contract, "icon");
        if (iconVal !== undefined) p.icon = iconVal;
        const imgVal = store.pluginSetting(wid, contract, "imagePath");
        if (imgVal !== undefined) p.imagePath = imgVal;
        const titleVal = store.pluginSetting(wid, contract, "showTitle");
        if (titleVal !== undefined) p.showTitle = titleVal;
    }
    return JSON.stringify(p);
}

function iconFile(iconId) {
    if (!validIcon(iconId) || iconId === "none") return "";
    return "icons/obs/" + iconId + ".svg";
}

function formatDuration(ms) {
    const n = Math.max(0, Math.round(Number(ms) || 0));
    if (n < 60000) {
        const sec = n / 1000;
        return (n % 1000 === 0 ? String(sec) : sec.toFixed(1).replace(".", ",")) + " s";
    }
    const totalSec = Math.round(n / 1000);
    const min = Math.floor(totalSec / 60);
    const rem = totalSec % 60;
    return min + "m " + String(rem).padStart(2, "0") + "s";
}

function formatSecondsInput(ms) {
    const n = clampDelayMs(ms);
    const sec = n / 1000;
    return n % 1000 === 0 ? String(sec) : sec.toFixed(1).replace(".", ",");
}

function formatCountdown(ms) {
    const n = Math.max(0, Math.round(Number(ms) || 0));
    if (n < 60000) return (n / 1000).toFixed(1).replace(".", ",") + " s";
    const totalSec = Math.ceil(n / 1000);
    const min = Math.floor(totalSec / 60);
    const rem = totalSec % 60;
    return min + "m " + String(rem).padStart(2, "0") + "s";
}

function parseSecondsInput(text) {
    if (typeof text !== "string") return null;
    const cleaned = text.trim().replace(",", ".");
    if (cleaned.length === 0) return null;
    const sec = Number(cleaned);
    if (!Number.isFinite(sec) || sec <= 0) return null;
    return clampDelayMs(sec * 1000);
}

function totalDelayMs(steps) {
    return normalizeSteps(steps).reduce((acc, s) => acc + (s.type === "delay" || s.type === "source_pulse" ? s.ms : 0), 0);
}

function _tr(t, key, params, fallback) {
    if (typeof t === "function") return t(key, params, fallback);
    if (t && typeof t.t === "function") return t.t(key, params, fallback);
    let text = fallback !== undefined ? String(fallback) : String(key);
    if (params && typeof params === "object") {
        for (const k in params) text = text.split("{" + k + "}").join(String(params[k]));
    }
    return text;
}

function stepSummary(step, t) {
    if (!step) return "";
    if (step.type === "scene")
        return step.scene ? _tr(t, "obs.macroSummary.sceneNamed", { name: step.scene }, "Scène : " + step.scene) : _tr(t, "studio.obs.macroStep.scene", null, "Changer de scène");
    if (step.type === "source_show")
        return step.source ? _tr(t, "obs.macroSummary.sourceShowNamed", { name: step.source }, "Afficher : " + step.source) : _tr(t, "studio.obs.macroStep.source_show", null, "Afficher un objet");
    if (step.type === "source_hide")
        return step.source ? _tr(t, "obs.macroSummary.sourceHideNamed", { name: step.source }, "Masquer : " + step.source) : _tr(t, "studio.obs.macroStep.source_hide", null, "Masquer un objet");
    if (step.type === "source_toggle")
        return step.source ? _tr(t, "obs.macroSummary.sourceToggleNamed", { name: step.source }, "Basculer : " + step.source) : _tr(t, "studio.obs.macroStep.source_toggle", null, "Basculer un objet");
    if (step.type === "source_pulse") {
        const dur = formatDuration(step.ms);
        return step.source
            ? _tr(t, "obs.macroSummary.sourcePulseNamed", { name: step.source, duration: dur }, "Aller-retour : " + step.source + " (" + dur + ")")
            : _tr(t, "obs.macroSummary.sourcePulseDefault", { duration: dur }, "Basculer · timer · basculer (" + dur + ")");
    }
    if (step.type === "delay")
        return _tr(t, "obs.macroSummary.delay", { duration: formatDuration(step.ms) }, "Pause " + formatDuration(step.ms));
    return "";
}
