.pragma library

function normalizeText(value) {
    return String(value || "")
        .toLowerCase()
        .normalize("NFD")
        .replace(/[\u0300-\u036f]/g, "")
        .trim()
}

function toFileUrl(filePath) {
    const raw = String(filePath || "").trim()
    if (!raw) return ""
    if (raw.startsWith("file://") || raw.startsWith("qrc:/")) return raw
    return "file://" + raw.split("/").map(seg => encodeURIComponent(seg)).join("/")
}

function findTheme(themes, themeId) {
    if (!Array.isArray(themes) || themes.length === 0) return null
    for (let i = 0; i < themes.length; ++i) {
        if (themes[i] && themes[i].id === themeId) return themes[i]
    }
    return null
}

function activeTheme(themes, preferredId) {
    const wanted = findTheme(themes, preferredId)
    if (wanted && wanted.installed) return wanted
    const builtin = findTheme(themes, "builtin")
    if (builtin) return builtin
    if (Array.isArray(themes)) {
        for (let i = 0; i < themes.length; ++i) {
            if (themes[i] && themes[i].installed) return themes[i]
        }
    }
    return null
}

function _findIconInTheme(theme, key) {
    if (!theme || !Array.isArray(theme.icons)) return null
    for (let i = 0; i < theme.icons.length; ++i) {
        const icon = theme.icons[i]
        if (icon && icon.key === key && icon.path) return icon
    }
    return null
}

function resolvePageIcon(themes, activeThemeId, iconKey) {
    const key = String(iconKey || "").trim().toLowerCase()
    if (!key) {
        return { found: false, key: "", source: "", monochrome: true, label: "", fallback: false }
    }
    const active = activeTheme(themes, activeThemeId)
    const direct = _findIconInTheme(active, key)
    if (direct) {
        return {
            found: true,
            key: key,
            source: toFileUrl(direct.path),
            monochrome: !!active.monochrome,
            label: direct.label || key,
            fallback: false
        }
    }
    const builtin = findTheme(themes, "builtin")
    if (builtin && builtin !== active) {
        const fb = _findIconInTheme(builtin, key)
        if (fb) {
            return {
                found: true,
                key: key,
                source: toFileUrl(fb.path),
                monochrome: !!builtin.monochrome,
                label: fb.label || key,
                fallback: true
            }
        }
    }
    return { found: false, key: key, source: "", monochrome: true, label: key, fallback: false }
}

function iconPreviewSource(iconEntry) {
    if (!iconEntry) return ""
    return toFileUrl(iconEntry.path || iconEntry.previewPath || "")
}

function filterIcons(icons, category, query) {
    if (!Array.isArray(icons)) return []
    const cat = String(category || "all")
    const q = normalizeText(query)
    const out = []
    for (let i = 0; i < icons.length; ++i) {
        const item = icons[i]
        if (!item) continue
        if (cat && cat !== "all" && item.category !== cat) continue
        if (q) {
            const haystack = [
                normalizeText(item.key),
                normalizeText(item.label),
                Array.isArray(item.keywords) ? item.keywords.map(normalizeText).join(" ") : ""
            ].join(" ")
            if (haystack.indexOf(q) < 0) continue
        }
        out.push(item)
    }
    return out
}

function activeIconsForPicker(themes, activeThemeId) {
    const active = activeTheme(themes, activeThemeId)
    const builtin = findTheme(themes, "builtin")
    if (!active) return []
    const seen = Object.create(null)
    const out = []
    const addEntry = (item, themeObj, isFallback) => {
        if (!item || !item.key || !item.path || seen[item.key]) return
        seen[item.key] = true
        out.push({
            key: item.key,
            label: item.label || item.key,
            category: item.category || "general",
            keywords: item.keywords || [],
            source: toFileUrl(item.path),
            monochrome: !!(themeObj && themeObj.monochrome),
            fallback: isFallback
        })
    }
    if (Array.isArray(active.icons)) {
        for (let i = 0; i < active.icons.length; ++i) addEntry(active.icons[i], active, false)
    }
    if (builtin && builtin !== active && Array.isArray(builtin.icons)) {
        for (let i = 0; i < builtin.icons.length; ++i) addEntry(builtin.icons[i], builtin, true)
    }
    return out
}
