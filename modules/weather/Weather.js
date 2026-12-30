.pragma library

// Pure M04 contract and WMO weather helpers for the Tenor-backed `weather` widget.

function _tr(t, key, params, fallback) {
    if (typeof t === "function") return t(key, params, fallback);
    if (t && typeof t.t === "function") return t.t(key, params, fallback);
    let text = fallback !== undefined ? String(fallback) : String(key);
    if (params && typeof params === "object") {
        for (const k in params) text = text.split("{" + k + "}").join(String(params[k]));
    }
    return text;
}

var UNITS = [
    { id: "metric", label: "Métrique (°C, km/h)" },
    { id: "imperial", label: "Impérial (°F, mph)" }
];

var DISPLAY_MODES = [
    { id: "auto", label: "Automatique (adaptatif)" },
    { id: "current", label: "Actuel uniquement" },
    { id: "hourly", label: "Actuel + Heures" },
    { id: "daily", label: "Actuel + Jours" }
];

var HOURLY_STYLES = [
    { id: "bars", label: "Barres graduées" },
    { id: "gradient", label: "Barre dégradée" }
];

var REFRESH_INTERVALS = [10, 15, 30, 60];

function normalizeCityName(v) {
    if (typeof v !== "string") return undefined;
    const s = v.trim();
    if (s.length > 80 || /[\u0000-\u001f\u007f]/.test(s)) return undefined;
    return s;
}

function normalizeLat(v) {
    const n = Number(v);
    if (!Number.isFinite(n)) return undefined;
    return Math.round(Math.max(-90, Math.min(90, n)) * 10000) / 10000;
}

function normalizeLon(v) {
    const n = Number(v);
    if (!Number.isFinite(n)) return undefined;
    return Math.round(Math.max(-180, Math.min(180, n)) * 10000) / 10000;
}

function normalizeUnits(v) {
    return (v === "metric" || v === "imperial") ? v : undefined;
}

function normalizeDisplayMode(v) {
    return ["auto", "current", "hourly", "daily"].indexOf(v) >= 0 ? v : undefined;
}

function normalizeHourlyStyle(v) {
    return (v === "bars" || v === "gradient") ? v : undefined;
}

function normalizeRefreshMinutes(v) {
    const n = Math.round(Number(v));
    if (!Number.isFinite(n)) return undefined;
    if (REFRESH_INTERVALS.indexOf(n) >= 0) return n;
    return Math.max(5, Math.min(120, n));
}

function preferences(value) {
    let p = {};
    try {
        if (typeof value === "string" && value.length <= 16384) p = JSON.parse(value) || {};
        else if (value && typeof value === "object") p = value;
    } catch (e) {}
    return JSON.stringify({
        cityName: normalizeCityName(p.cityName) !== undefined && normalizeCityName(p.cityName).length > 0 ? normalizeCityName(p.cityName) : "Paris",
        lat: normalizeLat(p.lat) !== undefined ? normalizeLat(p.lat) : 48.8566,
        lon: normalizeLon(p.lon) !== undefined ? normalizeLon(p.lon) : 2.3522,
        units: normalizeUnits(p.units) || "metric",
        displayMode: normalizeDisplayMode(p.displayMode) || "auto",
        hourlyStyle: normalizeHourlyStyle(p.hourlyStyle) || "bars",
        refreshMinutes: normalizeRefreshMinutes(p.refreshMinutes) || 15,
        showDetails: typeof p.showDetails === "boolean" ? p.showDetails : true,
        showApparent: typeof p.showApparent === "boolean" ? p.showApparent : true,
        showAmbientTint: typeof p.showAmbientTint === "boolean" ? p.showAmbientTint : true
    });
}

var contract = {
    kind: "weather",
    version: 1,
    rules: {
        cityName: v => normalizeCityName(v),
        lat: v => normalizeLat(v),
        lon: v => normalizeLon(v),
        units: v => normalizeUnits(v),
        displayMode: v => normalizeDisplayMode(v),
        hourlyStyle: v => normalizeHourlyStyle(v),
        refreshMinutes: v => normalizeRefreshMinutes(v),
        showDetails: v => typeof v === "boolean" ? v : undefined,
        showApparent: v => typeof v === "boolean" ? v : undefined,
        showAmbientTint: v => typeof v === "boolean" ? v : undefined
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

function locationKey(lat, lon, units) {
    const la = normalizeLat(lat);
    const lo = normalizeLon(lon);
    const u = normalizeUnits(units) || "metric";
    return String(la !== undefined ? la : 48.8566) + "," + String(lo !== undefined ? lo : 2.3522) + "|" + u;
}

function wmoIcon(code, isDay) {
    const c = Number(code) || 0;
    const day = isDay !== false;
    if (c === 0) return day ? "sun" : "moon";
    if (c === 1 || c === 2) return day ? "partlyCloudyDay" : "partlyCloudyNight";
    if (c === 3) return "cloud";
    if (c === 45 || c === 48) return "fog";
    if (c >= 51 && c <= 57) return "drizzle";
    if ((c >= 61 && c <= 67) || (c >= 80 && c <= 82)) return "rain";
    if ((c >= 71 && c <= 77) || c === 85 || c === 86) return "snow";
    if (c >= 95) return "thunder";
    return day ? "partlyCloudyDay" : "partlyCloudyNight";
}

function wmoTintHex(code, isDay) {
    const icon = wmoIcon(code, isDay);
    if (icon === "sun") return "#f59e0b";
    if (icon === "moon") return "#6366f1";
    if (icon === "partlyCloudyDay") return "#38bdf8";
    if (icon === "partlyCloudyNight") return "#4f46e5";
    if (icon === "rain" || icon === "drizzle") return "#0284c7";
    if (icon === "snow") return "#93c5fd";
    if (icon === "thunder") return "#a855f7";
    if (icon === "fog") return "#94a3b8";
    return "#64748b";
}

function wmoLabel(code, t) {
    const c = Number(code) || 0;
    if (c === 0) return _tr(t, "weather.wmo.clear", null, "Ciel dégagé");
    if (c === 1) return _tr(t, "weather.wmo.mainlyClear", null, "Peu nuageux");
    if (c === 2) return _tr(t, "weather.wmo.partlyCloudy", null, "Partiellement nuageux");
    if (c === 3) return _tr(t, "weather.wmo.overcast", null, "Couvert");
    if (c === 45 || c === 48) return _tr(t, "weather.wmo.fog", null, "Brouillard");
    if (c >= 51 && c <= 57) return _tr(t, "weather.wmo.drizzle", null, "Bruine");
    if (c >= 61 && c <= 67) return _tr(t, "weather.wmo.rain", null, "Pluie");
    if (c >= 71 && c <= 77) return _tr(t, "weather.wmo.snow", null, "Neige");
    if (c >= 80 && c <= 82) return _tr(t, "weather.wmo.showers", null, "Averses");
    if (c === 85 || c === 86) return _tr(t, "weather.wmo.snowShowers", null, "Averses de neige");
    if (c >= 95) return _tr(t, "weather.wmo.thunder", null, "Orage");
    return _tr(t, "weather.wmo.partlyCloudy", null, "Variable");
}

function formatTemp(val, units) {
    if (val === undefined || val === null || !Number.isFinite(Number(val))) return "--°";
    return String(Math.round(Number(val))) + (units === "imperial" ? "°F" : "°C");
}

function formatTempShort(val) {
    if (val === undefined || val === null || !Number.isFinite(Number(val))) return "--°";
    return String(Math.round(Number(val))) + "°";
}

function formatWind(val, units) {
    if (val === undefined || val === null || !Number.isFinite(Number(val))) return "--";
    return String(Math.round(Number(val))) + (units === "imperial" ? " mph" : " km/h");
}

function formatDayShort(isoDate, t) {
    if (typeof isoDate !== "string" || isoDate.length < 10) return "";
    const parts = isoDate.slice(0, 10).split("-");
    if (parts.length !== 3) return isoDate;
    const d = new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]));
    const keys = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"];
    const fallbacks = ["Dim", "Lun", "Mar", "Mer", "Jeu", "Ven", "Sam"];
    const idx = d.getDay();
    if (idx < 0 || idx > 6) return isoDate.slice(5);
    return _tr(t, "weather.day." + keys[idx], null, fallbacks[idx]);
}

function dailyTempBounds(list) {
    if (!Array.isArray(list) || list.length === 0) return { min: 0, max: 1, span: 1 };
    let lo = Infinity;
    let hi = -Infinity;
    for (let i = 0; i < list.length; i++) {
        const d = list[i];
        if (!d) continue;
        const mn = Number(d.min);
        const mx = Number(d.max);
        if (Number.isFinite(mn) && mn < lo) lo = mn;
        if (Number.isFinite(mx) && mx > hi) hi = mx;
    }
    if (!Number.isFinite(lo) || !Number.isFinite(hi)) return { min: 0, max: 1, span: 1 };
    return { min: lo, max: hi, span: Math.max(1, hi - lo) };
}

function dailyBarMetrics(day, bounds) {
    if (!day || !bounds || !Number.isFinite(bounds.span) || bounds.span <= 0) {
        return { startRatio: 0, widthRatio: 1 };
    }
    const mn = Number.isFinite(Number(day.min)) ? Number(day.min) : bounds.min;
    const mx = Number.isFinite(Number(day.max)) ? Number(day.max) : bounds.max;
    const rawStart = Math.max(0, Math.min(1, (mn - bounds.min) / bounds.span));
    const rawEnd = Math.max(rawStart, Math.min(1, (mx - bounds.min) / bounds.span));
    const widthRatio = Math.min(1, Math.max(0.14, rawEnd - rawStart));
    const startRatio = Math.min(rawStart, Math.max(0, 1 - widthRatio));
    return { startRatio: startRatio, widthRatio: widthRatio };
}

function tempColorHex(val, units) {
    const n = Number(val);
    if (!Number.isFinite(n)) return "#38bdf8";
    const c = units === "imperial" ? ((n - 32) * 5 / 9) : n;
    if (c <= 0) return "#60a5fa";
    if (c <= 8) return "#38bdf8";
    if (c <= 15) return "#2dd4bf";
    if (c <= 21) return "#a3e635";
    if (c <= 27) return "#f59e0b";
    return "#ef4444";
}

function hourlyTempBounds(list) {
    if (!Array.isArray(list) || list.length === 0) return { min: 0, max: 1, span: 1 };
    let lo = Infinity;
    let hi = -Infinity;
    for (let i = 0; i < list.length; i++) {
        const h = list[i];
        if (!h) continue;
        const t = Number(h.temp);
        if (Number.isFinite(t)) {
            if (t < lo) lo = t;
            if (t > hi) hi = t;
        }
    }
    if (!Number.isFinite(lo) || !Number.isFinite(hi)) return { min: 0, max: 1, span: 1 };
    return { min: lo, max: hi, span: Math.max(1, hi - lo) };
}

function hourlyHeightRatio(temp, bounds) {
    const t = Number(temp);
    if (!Number.isFinite(t) || !bounds || !Number.isFinite(bounds.span) || bounds.span <= 0) return 0.55;
    const norm = Math.max(0, Math.min(1, (t - bounds.min) / bounds.span));
    return 0.22 + norm * 0.78;
}

function demoForecast(units) {
    const imp = units === "imperial";
    const t = c => imp ? Math.round(c * 9 / 5 + 32) : c;
    return {
        ok: true,
        offline: false,
        demo: true,
        units: imp ? "imperial" : "metric",
        updatedAt: "2026-12-30T14:00",
        current: { temp: t(18), apparent: t(17), humidity: 58, wind: imp ? 8 : 13, code: 2, isDay: true, precip: 0 },
        hourly: [
            { time: "15:00", temp: t(19), code: 1, precipProb: 5, isDay: true },
            { time: "16:00", temp: t(18), code: 2, precipProb: 10, isDay: true },
            { time: "17:00", temp: t(16), code: 3, precipProb: 20, isDay: true },
            { time: "18:00", temp: t(15), code: 61, precipProb: 60, isDay: false },
            { time: "19:00", temp: t(14), code: 2, precipProb: 15, isDay: false },
            { time: "20:00", temp: t(13), code: 0, precipProb: 0, isDay: false }
        ],
        daily: [
            { date: "2026-12-30", code: 2, min: t(11), max: t(19), precipProb: 20, uvMax: 4.0 },
            { date: "2026-12-31", code: 0, min: t(10), max: t(21), precipProb: 5, uvMax: 5.2 },
            { date: "2027-01-01", code: 61, min: t(9), max: t(15), precipProb: 75, uvMax: 2.1 },
            { date: "2027-01-02", code: 3, min: t(8), max: t(14), precipProb: 30, uvMax: 2.8 },
            { date: "2027-01-03", code: 1, min: t(10), max: t(18), precipProb: 10, uvMax: 4.5 }
        ]
    };
}
