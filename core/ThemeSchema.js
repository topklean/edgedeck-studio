.pragma library
// Pure theme schema, validation, luminance and JSON import/export helpers.
// No Qt dependency: executable in both QML JS and Node regression tests.

var REQUIRED_COLOR_KEYS = ["bg", "panel", "surface", "border", "text", "muted", "accent", "secondary"]
var ALL_COLOR_KEYS = ["bg", "panel", "surface", "border", "text", "muted", "accent", "secondary", "black"]

function isHexColor(value) {
    return typeof value === "string" && /^#[0-9a-fA-F]{6}$/.test(value.trim())
}

function normalizeHex(value) {
    return isHexColor(value) ? value.trim().toLowerCase() : ""
}

function luminance(hex) {
    const clean = normalizeHex(hex)
    if (!clean) return 0
    function linear(i) {
        const v = parseInt(clean.slice(i, i + 2), 16) / 255
        return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear(1) + 0.7152 * linear(3) + 0.0722 * linear(5)
}

function contrastRatio(a, b) {
    const x = luminance(a)
    const y = luminance(b)
    return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05)
}

function isLightColor(hex) {
    return luminance(hex) > 0.45
}

function isLightTheme(theme) {
    if (!theme || typeof theme !== "object") return false
    if (theme.mode === "light") return true
    if (theme.mode === "dark") return false
    return isLightColor(theme.bg)
}

function slugifyThemeId(text) {
    if (typeof text !== "string") return ""
    const stripped = text
        .normalize ? text.normalize("NFD").replace(/[\u0300-\u036f]/g, "") : text
    const slug = stripped
        .toLowerCase()
        .replace(/[^a-z0-9_-]+/g, "-")
        .replace(/^-+|-+$/g, "")
        .replace(/-{2,}/g, "-")
        .slice(0, 64)
    return /^[a-z0-9][a-z0-9_-]{0,63}$/.test(slug) ? slug : ""
}

function validThemeId(value) {
    if (typeof value !== "string") return ""
    const clean = value.trim().toLowerCase()
    return /^[a-z0-9][a-z0-9_-]{0,63}$/.test(clean) ? clean : ""
}

function uniqueThemeId(baseId, existingIds) {
    const taken = Object.create(null)
    if (Array.isArray(existingIds)) {
        for (let i = 0; i < existingIds.length; ++i) {
            if (typeof existingIds[i] === "string") taken[existingIds[i].toLowerCase()] = true
        }
    }
    const seed = validThemeId(baseId) || "custom-theme"
    if (!taken[seed]) return seed
    for (let n = 2; n < 1000; ++n) {
        const suffix = "-" + n
        const candidate = seed.slice(0, 64 - suffix.length) + suffix
        if (!taken[candidate]) return candidate
    }
    return seed.slice(0, 52) + "-" + Date.now().toString(36)
}

// Accepts both flat theme objects ({ id, name, bg, panel, ... })
// and declarative JSON theme files ({ schemaVersion: 1, id, name, author, mode, colors: { ... } }).
function normalizeTheme(raw, options) {
    const opts = (options && typeof options === "object") ? options : {}
    if (!raw || typeof raw !== "object" || Array.isArray(raw)) {
        return { ok: false, errorKey: "invalidObject", error: "Format de thème JSON invalide." }
    }
    const rawName = typeof raw.name === "string" ? raw.name.trim().slice(0, 64) : ""
    if (!rawName) {
        return { ok: false, errorKey: "missingName", error: "Le nom du thème est obligatoire." }
    }
    const colorSource = (raw.colors && typeof raw.colors === "object" && !Array.isArray(raw.colors))
        ? raw.colors
        : raw

    const colors = {}
    for (let i = 0; i < REQUIRED_COLOR_KEYS.length; ++i) {
        const key = REQUIRED_COLOR_KEYS[i]
        const hex = normalizeHex(colorSource[key])
        if (!hex) {
            return {
                ok: false,
                errorKey: "invalidColor",
                field: key,
                error: "Couleur invalide ou manquante : " + key + " (format #rrggbb attendu)."
            }
        }
        colors[key] = hex
    }
    const explicitBlack = normalizeHex(colorSource.black)
    colors.black = explicitBlack || (isLightColor(colors.bg) ? "#090e18" : colors.bg)

    let id = validThemeId(raw.id) || slugifyThemeId(rawName) || "custom-theme"
    if (id === "studio-minimal" && opts.custom !== false) {
        id = "custom-studio-minimal"
    }
    const rawMode = typeof raw.mode === "string" ? raw.mode.trim().toLowerCase() : ""
    const mode = (rawMode === "light" || rawMode === "dark")
        ? rawMode
        : (isLightColor(colors.bg) ? "light" : "dark")
    const author = typeof raw.author === "string" ? raw.author.trim().slice(0, 64) : ""

    const theme = {
        id: id,
        name: rawName,
        mode: mode,
        author: author,
        custom: opts.custom !== undefined ? !!opts.custom : !!raw.custom,
        bg: colors.bg,
        panel: colors.panel,
        surface: colors.surface,
        border: colors.border,
        text: colors.text,
        muted: colors.muted,
        accent: colors.accent,
        secondary: colors.secondary,
        black: colors.black
    }
    return { ok: true, theme: theme }
}

function serializeTheme(theme) {
    const res = normalizeTheme(theme, { custom: !!(theme && theme.custom) })
    if (!res.ok) return null
    const t = res.theme
    const doc = {
        schemaVersion: 1,
        id: t.id,
        name: t.name,
        mode: t.mode
    }
    if (t.author) doc.author = t.author
    doc.colors = {
        bg: t.bg,
        panel: t.panel,
        surface: t.surface,
        border: t.border,
        text: t.text,
        muted: t.muted,
        accent: t.accent,
        secondary: t.secondary,
        black: t.black
    }
    return JSON.stringify(doc, null, 2) + "\n"
}

function parseThemesFile(jsonText) {
    if (typeof jsonText !== "string" || !jsonText.trim()) {
        return { ok: true, themes: [], errors: [] }
    }
    let parsed = null
    try {
        parsed = JSON.parse(jsonText)
    } catch (err) {
        return { ok: false, themes: [], errors: ["JSON invalide : " + String(err)] }
    }
    let list = []
    if (Array.isArray(parsed)) {
        list = parsed
    } else if (parsed && typeof parsed === "object" && Array.isArray(parsed.themes)) {
        list = parsed.themes
    } else if (parsed && typeof parsed === "object" && typeof parsed.name === "string") {
        list = [parsed]
    } else {
        return { ok: false, themes: [], errors: ["Structure de fichier de thèmes non reconnue."] }
    }
    const out = []
    const seen = Object.create(null)
    const errors = []
    for (let i = 0; i < list.length; ++i) {
        const res = normalizeTheme(list[i], { custom: true })
        if (!res.ok) {
            errors.push(res.error)
            continue
        }
        const t = res.theme
        if (seen[t.id]) {
            t.id = uniqueThemeId(t.id, Object.keys(seen))
        }
        seen[t.id] = true
        out.push(t)
    }
    return { ok: true, themes: out, errors: errors }
}

function serializeThemesFile(customThemes) {
    const list = []
    if (Array.isArray(customThemes)) {
        for (let i = 0; i < customThemes.length; ++i) {
            const res = normalizeTheme(customThemes[i], { custom: true })
            if (!res.ok) continue
            const t = res.theme
            const entry = {
                id: t.id,
                name: t.name,
                mode: t.mode
            }
            if (t.author) entry.author = t.author
            entry.colors = {
                bg: t.bg,
                panel: t.panel,
                surface: t.surface,
                border: t.border,
                text: t.text,
                muted: t.muted,
                accent: t.accent,
                secondary: t.secondary,
                black: t.black
            }
            list.push(entry)
        }
    }
    return JSON.stringify({ schemaVersion: 1, themes: list }, null, 2) + "\n"
}

function mergeThemes(builtinThemes, customThemes) {
    const out = []
    const reserved = Object.create(null)
    if (Array.isArray(builtinThemes)) {
        for (let i = 0; i < builtinThemes.length; ++i) {
            const b = builtinThemes[i]
            if (!b || typeof b !== "object") continue
            const id = validThemeId(b.id) || slugifyThemeId(b.name)
            if (id) reserved[id] = true
            out.push(b)
        }
    }
    if (Array.isArray(customThemes)) {
        for (let i = 0; i < customThemes.length; ++i) {
            const res = normalizeTheme(customThemes[i], { custom: true })
            if (!res.ok) continue
            const t = res.theme
            if (reserved[t.id]) continue
            reserved[t.id] = true
            out.push(t)
        }
    }
    return out
}
