.pragma library

// Pure i18n resolution and formatting helpers (zero Qt/OS side effects).

function normalizeLocaleCode(raw, supportedCodes, fallback) {
    const fb = typeof fallback === "string" && fallback ? fallback : "en"
    const supported = Array.isArray(supportedCodes) && supportedCodes.length > 0 ? supportedCodes : [fb]
    if (typeof raw !== "string") return ""
    const clean = raw.trim().split(".")[0].split("@")[0].toLowerCase()
    if (!clean || clean === "c" || clean === "posix") return ""
    if (supported.indexOf(clean) >= 0) return clean
    const primary = clean.split(/[-_]/)[0]
    if (supported.indexOf(primary) >= 0) return primary
    return ""
}

function detectSystemLocale(candidates, supportedCodes, fallback) {
    const fb = typeof fallback === "string" && fallback ? fallback : "en"
    const list = Array.isArray(candidates) ? candidates : []
    for (let i = 0; i < list.length; ++i) {
        const hit = normalizeLocaleCode(list[i], supportedCodes, fb)
        if (hit) return hit
    }
    return fb
}

function normalizePreference(pref, supportedCodes) {
    if (typeof pref !== "string") return "system"
    const clean = pref.trim().toLowerCase()
    if (!clean || clean === "system" || clean === "auto") return "system"
    const supported = Array.isArray(supportedCodes) ? supportedCodes : []
    return supported.indexOf(clean) >= 0 ? clean : "system"
}

function resolveLocale(preference, systemLocale, supportedCodes, fallback) {
    const fb = typeof fallback === "string" && fallback ? fallback : "en"
    const normPref = normalizePreference(preference, supportedCodes)
    if (normPref === "system") {
        const sys = normalizeLocaleCode(systemLocale, supportedCodes, fb)
        return sys || fb
    }
    return normPref
}

function qtLocaleFor(code, languages, fallbackQtLocale) {
    const fb = typeof fallbackQtLocale === "string" && fallbackQtLocale ? fallbackQtLocale : "en_US"
    if (!Array.isArray(languages)) return fb
    for (let i = 0; i < languages.length; ++i) {
        if (languages[i] && languages[i].code === code && languages[i].qtLocale)
            return languages[i].qtLocale
    }
    return fb
}

function nativeLabelFor(code, languages) {
    if (!Array.isArray(languages)) return String(code || "")
    for (let i = 0; i < languages.length; ++i) {
        if (languages[i] && languages[i].code === code)
            return languages[i].nativeLabel || languages[i].label || code
    }
    return String(code || "")
}

function interpolate(template, params) {
    if (typeof template !== "string") return ""
    if (!params || typeof params !== "object") return template
    return template.replace(/\{([A-Za-z0-9_]+)\}/g, (match, name) => {
        if (Object.prototype.hasOwnProperty.call(params, name) && params[name] !== undefined && params[name] !== null)
            return String(params[name])
        return match
    })
}

function translate(dicts, locale, fallback, key, params, explicitFallback) {
    if (typeof key !== "string" || !key) return typeof explicitFallback === "string" ? explicitFallback : ""
    const d = dicts && typeof dicts === "object" ? dicts : ({})
    const active = d[locale] && typeof d[locale] === "object" ? d[locale] : null
    const fbDict = d[fallback] && typeof d[fallback] === "object" ? d[fallback] : null
    let raw = undefined
    if (active && Object.prototype.hasOwnProperty.call(active, key) && typeof active[key] === "string")
        raw = active[key]
    else if (fbDict && Object.prototype.hasOwnProperty.call(fbDict, key) && typeof fbDict[key] === "string")
        raw = fbDict[key]
    else if (typeof explicitFallback === "string")
        raw = explicitFallback
    else
        raw = key
    return interpolate(raw, params)
}

function translatePlural(dicts, locale, fallback, baseKey, count, params) {
    const suffix = count === 1 ? ".one" : ".other"
    const merged = Object.assign({ count: count }, params && typeof params === "object" ? params : ({}))
    return translate(dicts, locale, fallback, baseKey + suffix, merged, baseKey)
}

function languageChoices(languages, systemLocale, trFn) {
    const langs = Array.isArray(languages) ? languages : []
    const sysName = nativeLabelFor(systemLocale, langs) || systemLocale || "English (US)"
    const sysLabel = typeof trFn === "function"
        ? trFn("i18n.systemOption", { language: sysName }, "System (" + sysName + ")")
        : ("System (" + sysName + ")")
    const out = [{ value: "system", label: sysLabel }]
    for (let i = 0; i < langs.length; ++i) {
        const entry = langs[i]
        if (!entry || !entry.code) continue
        out.push({ value: entry.code, label: entry.nativeLabel || entry.label || entry.code })
    }
    return out
}
