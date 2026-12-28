.pragma library

var SCHEMA_VERSION = 1

var MODELS = {
    mini: { id: "mini", name: "Stream Deck Mini", cols: 3, rows: 2, keySize: 80, keys: 6 },
    mk2:  { id: "mk2",  name: "Stream Deck MK.2 / Original", cols: 5, rows: 3, keySize: 72, keys: 15 },
    xl:   { id: "xl",   name: "Stream Deck XL", cols: 8, rows: 4, keySize: 96, keys: 32 },
    neo:  { id: "neo",  name: "Stream Deck Neo", cols: 4, rows: 2, keySize: 96, keys: 8 }
}

var MODEL_ORDER = ["mini", "mk2", "xl", "neo"]

var ACTION_TYPES = [
    { id: "none",              group: "general", labelKey: "streamdeck.action.none",             fallback: "Aucune action",            descFallback: "Touche vide",                          defaultIcon: "" },
    { id: "obs_scene",         group: "obs",     labelKey: "streamdeck.action.obsScene",         fallback: "OBS · Changer de scène",   descFallback: "Active une scène OBS (PGM/PRV)",       defaultIcon: "studio/icons/pages/obs.svg" },
    { id: "obs_source_toggle", group: "obs",     labelKey: "streamdeck.action.obsSourceToggle",  fallback: "OBS · Basculer source",    descFallback: "Afficher ou masquer une source",       defaultIcon: "studio/icons/pages/video.svg" },
    { id: "obs_filter_toggle", group: "obs",     labelKey: "streamdeck.action.obsFilterToggle",  fallback: "OBS · Basculer filtre",    descFallback: "Activer ou couper un filtre",          defaultIcon: "studio/icons/actions/sliders.svg" },
    { id: "obs_macro",         group: "obs",     labelKey: "streamdeck.action.obsMacro",         fallback: "OBS · Lancer macro",       descFallback: "Exécuter une séquence OBS",            defaultIcon: "studio/icons/pages/shortcuts.svg" },
    { id: "audio_mute",        group: "audio",   labelKey: "streamdeck.action.audioMute",        fallback: "Audio · Mute / Unmute",    descFallback: "Couper/réactiver un nœud PipeWire",    defaultIcon: "studio/icons/pages/mic.svg" },
    { id: "music_play_pause",  group: "music",   labelKey: "streamdeck.action.musicPlayPause",   fallback: "Musique · Lecture/Pause",  descFallback: "Basculer la lecture en cours",         defaultIcon: "studio/icons/pages/music.svg" },
    { id: "music_next",        group: "music",   labelKey: "streamdeck.action.musicNext",        fallback: "Musique · Piste suivante", descFallback: "Passer au morceau suivant",            defaultIcon: "studio/icons/categories/media.svg" },
    { id: "music_prev",        group: "music",   labelKey: "streamdeck.action.musicPrev",        fallback: "Musique · Piste préc.",    descFallback: "Revenir au morceau précédent",         defaultIcon: "studio/icons/categories/media.svg" },
    { id: "deck_page",         group: "deck",    labelKey: "streamdeck.action.deckPage",         fallback: "Deck · Aller à une page",  descFallback: "Afficher une page du Deck",            defaultIcon: "studio/icons/pages/dashboard.svg" },
    { id: "deck_prev_page",    group: "deck",    labelKey: "streamdeck.action.deckPrevPage",     fallback: "Deck · Page précédente",   descFallback: "Page précédente sur le Deck",          defaultIcon: "studio/icons/actions/arrow-up.svg" },
    { id: "deck_next_page",    group: "deck",    labelKey: "streamdeck.action.deckNextPage",     fallback: "Deck · Page suivante",     descFallback: "Page suivante sur le Deck",            defaultIcon: "studio/icons/actions/arrow-down.svg" },
    { id: "deck_overview",     group: "deck",    labelKey: "streamdeck.action.deckOverview",     fallback: "Deck · Vue d'ensemble",    descFallback: "Ouvrir/fermer la vue globale",         defaultIcon: "studio/icons/actions/grid.svg" },
    { id: "deck_studio",       group: "deck",    labelKey: "streamdeck.action.deckStudio",       fallback: "Deck · Ouvrir Studio",     descFallback: "Afficher/masquer EdgeDeck Studio",     defaultIcon: "studio/icons/pages/settings.svg" },
    { id: "sd_page",           group: "sd",      labelKey: "streamdeck.action.sdPage",           fallback: "Stream Deck · Page",       descFallback: "Aller à un dossier Stream Deck",       defaultIcon: "studio/icons/pages/folder.svg" },
    { id: "sd_prev_page",      group: "sd",      labelKey: "streamdeck.action.sdPrevPage",       fallback: "Stream Deck · Page préc.", descFallback: "Page Stream Deck précédente",          defaultIcon: "studio/icons/actions/arrow-up.svg" },
    { id: "sd_next_page",      group: "sd",      labelKey: "streamdeck.action.sdNextPage",       fallback: "Stream Deck · Page suiv.", descFallback: "Page Stream Deck suivante",            defaultIcon: "studio/icons/actions/arrow-down.svg" }
]

var ACTION_CATEGORIES = [
    { id: "all",     labelKey: "streamdeck.cat.all",     fallback: "Tout",        icon: "studio/icons/categories/all.svg" },
    { id: "obs",     labelKey: "streamdeck.cat.obs",     fallback: "OBS Studio",  icon: "studio/icons/brands/obs.svg", brand: true },
    { id: "audio",   labelKey: "streamdeck.cat.audio",   fallback: "Audio",       icon: "studio/icons/categories/audio.svg" },
    { id: "music",   labelKey: "streamdeck.cat.music",   fallback: "Musique",     icon: "studio/icons/pages/music.svg" },
    { id: "deck",    labelKey: "streamdeck.cat.deck",    fallback: "Deck",        icon: "studio/icons/pages/dashboard.svg" },
    { id: "sd",      labelKey: "streamdeck.cat.sd",      fallback: "Stream Deck", icon: "studio/icons/pages/folder.svg" },
    { id: "plugin",  labelKey: "streamdeck.cat.plugin",  fallback: "Plugins",     icon: "studio/icons/pages/shortcuts.svg" }
]

function describeAction(actionDef, i18n) {
    if (!actionDef) return { title: "", subtitle: "", tooltip: "", iconPath: "", brand: false }
    const title = actionDef.labelKey ? _tr(i18n, actionDef.labelKey, null, actionDef.fallback) : String(actionDef.fallback || actionDef.id || "")
    const subtitle = actionDef.isPlugin
        ? String(actionDef.pluginName || actionDef.category || "Plugin")
        : (actionDef.descKey ? _tr(i18n, actionDef.descKey, null, actionDef.descFallback || "") : String(actionDef.descFallback || ""))
    const tooltip = subtitle ? (title + " — " + subtitle) : title
    return {
        title: title,
        subtitle: subtitle,
        tooltip: tooltip,
        iconPath: actionDef.defaultIcon || "studio/icons/pages/shortcuts.svg",
        brand: false
    }
}

function categoryIdForAction(actionDef) {
    if (!actionDef) return "deck"
    if (!actionDef.isPlugin) return actionDef.group || "deck"
    const cat = String(actionDef.category || "").trim().toLowerCase()
    const svcs = Array.isArray(actionDef.services) ? actionDef.services : []
    if (cat.indexOf("obs") >= 0 || svcs.indexOf("obs") >= 0) return "obs"
    if (cat.indexOf("audio") >= 0 || svcs.indexOf("audio") >= 0) return "audio"
    if (cat.indexOf("musi") >= 0 || svcs.indexOf("music") >= 0) return "music"
    if (cat === "deck") return "deck"
    if (cat === "stream deck" || cat === "sd") return "sd"
    if (cat.indexOf("syst") >= 0) return "system"
    return "plugin"
}

function buildCategoryPills(allActionsList, query, i18n) {
    const list = Array.isArray(allActionsList) ? allActionsList.filter(a => a && a.id !== "none") : []
    const q = typeof query === "string" ? query.trim().toLowerCase() : ""
    const totals = { all: 0 }
    const matches = { all: 0 }
    for (let i = 0; i < list.length; ++i) {
        const a = list[i]
        const catId = categoryIdForAction(a)
        totals.all += 1
        totals[catId] = (totals[catId] || 0) + 1
        let ok = true
        if (q) {
            const lbl = (a.labelKey ? _tr(i18n, a.labelKey, null, a.fallback) : String(a.fallback || "")).toLowerCase()
            const catName = String(a.category || a.group || "").toLowerCase()
            const desc = String(a.descFallback || "").toLowerCase()
            ok = lbl.indexOf(q) >= 0 || catName.indexOf(q) >= 0 || desc.indexOf(q) >= 0 || String(a.id || "").toLowerCase().indexOf(q) >= 0
        }
        if (ok) {
            matches.all += 1
            matches[catId] = (matches[catId] || 0) + 1
        }
    }
    const pills = []
    for (let c = 0; c < ACTION_CATEGORIES.length; ++c) {
        const cat = ACTION_CATEGORIES[c]
        const count = totals[cat.id] || 0
        if (cat.id !== "all" && count === 0) continue
        pills.push({
            id: cat.id,
            label: _tr(i18n, cat.labelKey, null, cat.fallback),
            icon: cat.icon || "",
            brand: !!cat.brand,
            count: count,
            matchCount: matches[cat.id] || 0
        })
    }
    return pills
}

function groupActionsByCategory(actions, i18n) {
    const list = Array.isArray(actions) ? actions : []
    const buckets = {}
    for (let i = 0; i < list.length; ++i) {
        const a = list[i]
        if (!a || a.id === "none") continue
        const catId = categoryIdForAction(a)
        if (!buckets[catId]) buckets[catId] = []
        buckets[catId].push(a)
    }
    const sections = []
    for (let c = 0; c < ACTION_CATEGORIES.length; ++c) {
        const cat = ACTION_CATEGORIES[c]
        if (cat.id === "all") continue
        const items = buckets[cat.id]
        if (!items || items.length === 0) continue
        sections.push({
            id: cat.id,
            title: _tr(i18n, cat.labelKey, null, cat.fallback),
            icon: cat.icon || "",
            brand: !!cat.brand,
            items: items
        })
    }
    return sections
}

var ICON_PRESETS = [
    { id: "",           label: "Auto",       path: "" },
    { id: "obs",        label: "OBS",        path: "studio/icons/pages/obs.svg" },
    { id: "video",      label: "Vidéo",      path: "studio/icons/pages/video.svg" },
    { id: "sliders",    label: "Filtre",     path: "studio/icons/actions/sliders.svg" },
    { id: "shortcuts",  label: "Macro",      path: "studio/icons/pages/shortcuts.svg" },
    { id: "mic",        label: "Micro",      path: "studio/icons/pages/mic.svg" },
    { id: "audio",      label: "Audio",      path: "studio/icons/pages/audio.svg" },
    { id: "headphones", label: "Casque",     path: "studio/icons/pages/headphones.svg" },
    { id: "music",      label: "Musique",    path: "studio/icons/pages/music.svg" },
    { id: "stream",     label: "Stream",     path: "studio/icons/pages/stream.svg" },
    { id: "dashboard",  label: "Deck",       path: "studio/icons/pages/dashboard.svg" },
    { id: "folder",     label: "Dossier",    path: "studio/icons/pages/folder.svg" },
    { id: "settings",   label: "Réglages",   path: "studio/icons/pages/settings.svg" },
    { id: "star",       label: "Favori",     path: "studio/icons/pages/star.svg" },
    { id: "gaming",     label: "Gaming",     path: "studio/icons/pages/gaming.svg" },
    { id: "lights",     label: "Lumières",   path: "studio/icons/pages/lights.svg" },
    { id: "home",       label: "Accueil",    path: "studio/icons/pages/home.svg" }
]

function _tr(i18n, key, params, fallback) {
    if (typeof i18n === "function") return i18n(key, params, fallback)
    if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallback)
    let text = fallback !== undefined ? String(fallback) : String(key)
    if (params && typeof params === "object") {
        for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
    }
    return text
}

function modelInfo(modelId) {
    const id = typeof modelId === "string" ? modelId.trim().toLowerCase() : ""
    return MODELS[id] || MODELS.mk2
}

var PLUGIN_ACTION_RE = /^[a-z][a-z0-9_-]{0,31}\.[a-z][a-z0-9_-]{0,31}$/

function isPluginActionId(id) {
    return typeof id === "string" && PLUGIN_ACTION_RE.test(id.trim())
}

function actionInfo(actionType) {
    const id = typeof actionType === "string" ? actionType.trim() : "none"
    for (let i = 0; i < ACTION_TYPES.length; ++i) {
        if (ACTION_TYPES[i].id === id) return ACTION_TYPES[i]
    }
    if (isPluginActionId(id)) {
        return { id: id, group: "plugin", labelKey: "", fallback: id, defaultIcon: "", isPlugin: true }
    }
    return ACTION_TYPES[0]
}

function mergePluginActions(registry, targetFilter) {
    if (!registry || registry.apiVersion !== 1 || !Array.isArray(registry.plugins)) return []
    const wantTarget = typeof targetFilter === "string" && targetFilter ? targetFilter : ""
    const out = []
    for (let i = 0; i < registry.plugins.length; ++i) {
        const plugin = registry.plugins[i]
        if (!plugin || !Array.isArray(plugin.actions)) continue
        const services = Array.isArray(plugin.services) ? plugin.services : []
        const userRoot = typeof plugin.rootPath === "string" && plugin.rootPath ? plugin.rootPath : ""
        for (let j = 0; j < plugin.actions.length; ++j) {
            const act = plugin.actions[j]
            if (!act || !isPluginActionId(act.id)) continue
            const targets = Array.isArray(act.targets) ? act.targets : ["streamdeck"]
            if (wantTarget && targets.indexOf(wantTarget) < 0) continue
            let iconRel = ""
            if (typeof act.icon === "string" && act.icon) {
                if (act.icon.indexOf("studio/icons/") === 0) iconRel = act.icon
                else if (userRoot) iconRel = "file://" + userRoot + "/" + act.icon
                else iconRel = "plugins/" + plugin.id + "/" + act.icon
            }
            let handlerPath = ""
            if (typeof act.handler === "string" && act.handler) {
                handlerPath = userRoot ? (userRoot + "/" + act.handler) : ("plugins/" + plugin.id + "/" + act.handler)
            }
            out.push({
                id: act.id,
                pluginId: plugin.id,
                pluginName: plugin.name || plugin.id,
                source: plugin.source === "user" ? "user" : "builtin",
                group: "plugin",
                labelKey: "",
                fallback: act.name || act.id,
                category: act.category || plugin.name || plugin.id,
                targets: targets,
                defaultIcon: iconRel,
                serviceCommand: typeof act.serviceCommand === "string" ? act.serviceCommand : "",
                handler: handlerPath,
                services: services,
                params: Array.isArray(act.params) ? act.params : [],
                isPlugin: true
            })
        }
    }
    return out
}

function allActions(pluginActions) {
    const extra = Array.isArray(pluginActions) ? pluginActions : []
    return ACTION_TYPES.concat(extra)
}

function findActionDef(actionId, pluginActions) {
    const all = allActions(pluginActions)
    for (let i = 0; i < all.length; ++i) {
        if (all[i] && all[i].id === actionId) return all[i]
    }
    return ACTION_TYPES[0]
}

function clampBrightness(value) {
    const n = Number(value)
    if (!Number.isFinite(n)) return 75
    return Math.max(0, Math.min(100, Math.round(n)))
}

function defaultKey() {
    return {
        actionType: "none",
        label: "",
        iconPath: "",
        bgColor: "",
        activeColor: "",
        params: {}
    }
}

function normalizeKey(raw) {
    if (!raw || typeof raw !== "object") return defaultKey()
    const info = actionInfo(raw.actionType)
    const params = {}
    if (raw.params && typeof raw.params === "object") {
        const keys = Object.keys(raw.params)
        for (let i = 0; i < keys.length; ++i) {
            const k = keys[i]
            const v = raw.params[k]
            if (typeof v === "string" || typeof v === "number" || typeof v === "boolean")
                params[k] = v
        }
    }
    return {
        actionType: info.id,
        label: typeof raw.label === "string" ? raw.label.slice(0, 32) : "",
        iconPath: typeof raw.iconPath === "string" ? raw.iconPath.slice(0, 240) : "",
        bgColor: typeof raw.bgColor === "string" && /^#[0-9a-fA-F]{6}$/.test(raw.bgColor) ? raw.bgColor : "",
        activeColor: typeof raw.activeColor === "string" && /^#[0-9a-fA-F]{6}$/.test(raw.activeColor) ? raw.activeColor : "",
        params: params
    }
}

function defaultPage(id, name) {
    return {
        id: id || "page-1",
        name: name || "Page 1",
        keys: {}
    }
}

function normalizePage(raw, fallbackIndex) {
    const idx = Number.isInteger(fallbackIndex) && fallbackIndex >= 0 ? fallbackIndex : 0
    const id = raw && typeof raw.id === "string" && /^[a-zA-Z0-9_-]{1,48}$/.test(raw.id)
        ? raw.id : ("page-" + (idx + 1))
    const name = raw && typeof raw.name === "string" && raw.name.trim()
        ? raw.name.trim().slice(0, 48) : ("Page " + (idx + 1))
    const keys = {}
    if (raw && raw.keys && typeof raw.keys === "object") {
        const slots = Object.keys(raw.keys)
        for (let i = 0; i < slots.length; ++i) {
            const slot = String(slots[i])
            if (!/^\d+$/.test(slot)) continue
            const k = normalizeKey(raw.keys[slot])
            if (k.actionType !== "none" || k.label || k.iconPath || k.bgColor || k.activeColor)
                keys[slot] = k
        }
    }
    return { id: id, name: name, keys: keys }
}

function normalizeDevice(serial, raw) {
    const cleanSerial = typeof serial === "string" ? serial.trim() : ""
    const model = modelInfo(raw && raw.model)
    const rawPages = raw && Array.isArray(raw.pages) ? raw.pages : []
    const pages = []
    const seenIds = {}
    for (let i = 0; i < rawPages.length; ++i) {
        const p = normalizePage(rawPages[i], i)
        if (seenIds[p.id]) continue
        seenIds[p.id] = true
        pages.push(p)
    }
    if (pages.length === 0) pages.push(defaultPage("page-1", "Page 1"))
    let activePageId = raw && typeof raw.activePageId === "string" ? raw.activePageId : pages[0].id
    if (!seenIds[activePageId]) activePageId = pages[0].id
    return {
        serial: cleanSerial,
        model: model.id,
        label: raw && typeof raw.label === "string" ? raw.label.trim().slice(0, 48) : "",
        virtual: !!(raw && raw.virtual),
        enabled: raw && typeof raw.enabled === "boolean" ? raw.enabled : true,
        brightness: clampBrightness(raw ? raw.brightness : 75),
        activePageId: activePageId,
        pages: pages
    }
}

function defaultConfig() {
    return {
        schemaVersion: SCHEMA_VERSION,
        devices: {}
    }
}

function normalizeConfig(raw) {
    const out = defaultConfig()
    if (!raw || typeof raw !== "object" || !raw.devices || typeof raw.devices !== "object")
        return out
    const serials = Object.keys(raw.devices)
    for (let i = 0; i < serials.length; ++i) {
        const s = String(serials[i]).trim()
        if (!s || s.length > 64) continue
        out.devices[s] = normalizeDevice(s, raw.devices[s])
    }
    return out
}

function cloneConfig(cfg) {
    return JSON.parse(JSON.stringify(normalizeConfig(cfg)))
}

function ensureDeviceConfig(cfg, serial, modelId, label, isVirtual) {
    const next = cloneConfig(cfg)
    const clean = typeof serial === "string" ? serial.trim() : ""
    if (!clean) return next
    if (!next.devices[clean]) {
        next.devices[clean] = normalizeDevice(clean, {
            model: modelId || "mk2",
            label: label || "",
            virtual: !!isVirtual,
            enabled: true,
            brightness: 75,
            activePageId: "page-1",
            pages: [defaultPage("page-1", "Page 1")]
        })
    } else if (modelId && !next.devices[clean].virtual) {
        next.devices[clean].model = modelInfo(modelId).id
    }
    return next
}

function nextVirtualSerial(cfg) {
    const devices = cfg && cfg.devices ? cfg.devices : {}
    let n = 1
    while (devices["virtual-" + n]) n += 1
    return "virtual-" + n
}

function getDevicePage(devCfg, pageId) {
    if (!devCfg || !Array.isArray(devCfg.pages) || devCfg.pages.length === 0)
        return defaultPage("page-1", "Page 1")
    const target = pageId || devCfg.activePageId
    for (let i = 0; i < devCfg.pages.length; ++i) {
        if (devCfg.pages[i].id === target) return devCfg.pages[i]
    }
    return devCfg.pages[0]
}

function getKeyConfig(devCfg, pageId, keyIndex) {
    const page = getDevicePage(devCfg, pageId)
    const slot = String(keyIndex)
    return page && page.keys && page.keys[slot] ? normalizeKey(page.keys[slot]) : defaultKey()
}

function setKeyConfig(cfg, serial, pageId, keyIndex, keyPatch) {
    const next = cloneConfig(cfg)
    const dev = next.devices[serial]
    if (!dev) return next
    const page = getDevicePage(dev, pageId)
    const slot = String(keyIndex)
    const merged = normalizeKey(keyPatch)
    if (merged.actionType === "none" && !merged.label && !merged.iconPath && !merged.bgColor && !merged.activeColor)
        delete page.keys[slot]
    else
        page.keys[slot] = merged
    return next
}

function setKeysBatch(cfg, serial, pageId, updates) {
    const next = cloneConfig(cfg)
    const dev = next.devices[serial]
    if (!dev || !Array.isArray(updates) || updates.length === 0) return next
    const page = getDevicePage(dev, pageId)
    for (let i = 0; i < updates.length; ++i) {
        const entry = updates[i]
        if (!entry || entry.index === undefined || entry.index === null) continue
        const slot = String(entry.index)
        const merged = normalizeKey(entry.key)
        if (merged.actionType === "none" && !merged.label && !merged.iconPath && !merged.bgColor && !merged.activeColor)
            delete page.keys[slot]
        else
            page.keys[slot] = merged
    }
    return next
}

function clearKeysBatch(cfg, serial, pageId, indices) {
    const next = cloneConfig(cfg)
    const dev = next.devices[serial]
    if (!dev || !Array.isArray(indices) || indices.length === 0) return next
    const page = getDevicePage(dev, pageId)
    for (let i = 0; i < indices.length; ++i) {
        delete page.keys[String(indices[i])]
    }
    return next
}

function swapOrMoveKeys(cfg, serial, pageId, fromIndex, toIndex) {
    const next = cloneConfig(cfg)
    const dev = next.devices[serial]
    if (!dev || fromIndex === toIndex || fromIndex < 0 || toIndex < 0) return next
    const page = getDevicePage(dev, pageId)
    const fromSlot = String(fromIndex)
    const toSlot = String(toIndex)
    const fromVal = page.keys[fromSlot] ? normalizeKey(page.keys[fromSlot]) : null
    const toVal = page.keys[toSlot] ? normalizeKey(page.keys[toSlot]) : null
    if (!fromVal) return next
    page.keys[toSlot] = fromVal
    if (toVal) page.keys[fromSlot] = toVal
    else delete page.keys[fromSlot]
    return next
}

function addDevicePage(cfg, serial, name) {
    const next = cloneConfig(cfg)
    const dev = next.devices[serial]
    if (!dev) return next
    let n = dev.pages.length + 1
    const existing = {}
    for (let i = 0; i < dev.pages.length; ++i) existing[dev.pages[i].id] = true
    while (existing["page-" + n]) n += 1
    const id = "page-" + n
    const title = (typeof name === "string" && name.trim()) ? name.trim().slice(0, 48) : ("Page " + n)
    dev.pages.push(defaultPage(id, title))
    dev.activePageId = id
    return next
}

function removeDevicePage(cfg, serial, pageId) {
    const next = cloneConfig(cfg)
    const dev = next.devices[serial]
    if (!dev || dev.pages.length <= 1) return next
    dev.pages = dev.pages.filter(p => p.id !== pageId)
    if (dev.activePageId === pageId) dev.activePageId = dev.pages[0].id
    return next
}

function renameDevicePage(cfg, serial, pageId, name) {
    const next = cloneConfig(cfg)
    const dev = next.devices[serial]
    if (!dev) return next
    const clean = typeof name === "string" ? name.trim().slice(0, 48) : ""
    if (!clean) return next
    for (let i = 0; i < dev.pages.length; ++i) {
        if (dev.pages[i].id === pageId) {
            dev.pages[i].name = clean
            break
        }
    }
    return next
}

function duplicateDevicePage(cfg, serial, pageId) {
    const next = cloneConfig(cfg)
    const dev = next.devices[serial]
    if (!dev || !Array.isArray(dev.pages) || dev.pages.length === 0) return next
    const srcIdx = dev.pages.findIndex(p => p.id === (pageId || dev.activePageId))
    const idx = srcIdx >= 0 ? srcIdx : 0
    const src = dev.pages[idx]
    let n = dev.pages.length + 1
    const existing = {}
    for (let i = 0; i < dev.pages.length; ++i) existing[dev.pages[i].id] = true
    while (existing["page-" + n]) n += 1
    const id = "page-" + n
    const copyName = (src.name + " (copie)").slice(0, 48)
    const cloned = {
        id: id,
        name: copyName,
        keys: JSON.parse(JSON.stringify(src.keys || {}))
    }
    dev.pages.splice(idx + 1, 0, cloned)
    dev.activePageId = id
    return next
}

function moveDevicePage(cfg, serial, pageId, delta) {
    const next = cloneConfig(cfg)
    const dev = next.devices[serial]
    if (!dev || !Array.isArray(dev.pages) || dev.pages.length <= 1) return next
    const idx = dev.pages.findIndex(p => p.id === (pageId || dev.activePageId))
    if (idx < 0) return next
    const target = Math.max(0, Math.min(dev.pages.length - 1, idx + (delta >= 0 ? 1 : -1)))
    if (target === idx) return next
    const item = dev.pages.splice(idx, 1)[0]
    dev.pages.splice(target, 0, item)
    return next
}

function moveDevicePageTo(cfg, serial, pageId, targetIndex) {
    const next = cloneConfig(cfg)
    const dev = next.devices[serial]
    if (!dev || !Array.isArray(dev.pages) || dev.pages.length <= 1) return next
    const idx = dev.pages.findIndex(p => p.id === pageId)
    if (idx < 0) return next
    const clamped = Math.max(0, Math.min(dev.pages.length - 1, Math.round(targetIndex)))
    if (clamped === idx) return next
    const item = dev.pages.splice(idx, 1)[0]
    dev.pages.splice(clamped, 0, item)
    return next
}

function stepDevicePage(devCfg, delta) {
    if (!devCfg || !Array.isArray(devCfg.pages) || devCfg.pages.length <= 1)
        return devCfg ? devCfg.activePageId : "page-1"
    let idx = 0
    for (let i = 0; i < devCfg.pages.length; ++i) {
        if (devCfg.pages[i].id === devCfg.activePageId) { idx = i; break }
    }
    const len = devCfg.pages.length
    const nextIdx = ((idx + (delta >= 0 ? 1 : -1)) % len + len) % len
    return devCfg.pages[nextIdx].id
}

function configNeedsObs(cfg, pluginActions) {
    const norm = normalizeConfig(cfg)
    const pList = Array.isArray(pluginActions) ? pluginActions : []
    const obsPluginIds = {}
    for (let a = 0; a < pList.length; ++a) {
        const def = pList[a]
        if (!def) continue
        if ((Array.isArray(def.services) && def.services.indexOf("obs") >= 0)
            || (typeof def.serviceCommand === "string" && def.serviceCommand.indexOf("obs.") === 0))
            obsPluginIds[def.id] = true
    }
    const serials = Object.keys(norm.devices)
    for (let i = 0; i < serials.length; ++i) {
        const dev = norm.devices[serials[i]]
        for (let p = 0; p < dev.pages.length; ++p) {
            const keys = dev.pages[p].keys || {}
            const slots = Object.keys(keys)
            for (let k = 0; k < slots.length; ++k) {
                const t = keys[slots[k]].actionType
                if (t === "obs_scene" || t === "obs_source_toggle" || t === "obs_filter_toggle" || t === "obs_macro"
                    || obsPluginIds[t] || t.indexOf("obs_actions.") === 0)
                    return true
            }
        }
    }
    return false
}

function configNeedsMusic(cfg) {
    const norm = normalizeConfig(cfg)
    const serials = Object.keys(norm.devices)
    for (let i = 0; i < serials.length; ++i) {
        const dev = norm.devices[serials[i]]
        for (let p = 0; p < dev.pages.length; ++p) {
            const keys = dev.pages[p].keys || {}
            const slots = Object.keys(keys)
            for (let k = 0; k < slots.length; ++k) {
                const t = keys[slots[k]].actionType
                if (t === "music_play_pause" || t === "music_next" || t === "music_prev")
                    return true
            }
        }
    }
    return false
}

function resolveKeyVisual(keyCfg, live, palette, i18n, pluginActions) {
    const k = normalizeKey(keyCfg)
    const pal = palette || {}
    const baseBg = k.bgColor || pal.surface || "#181b29"
    const baseFg = pal.text || "#f3f5ff"
    const baseAccent = k.activeColor || pal.accent || "#8552f5"
    const mutedFg = pal.muted || "#98a2bd"
    const info = findActionDef(k.actionType, pluginActions)
    const iconPath = k.iconPath || info.defaultIcon || ""
    const st = live || {}

    if (k.actionType === "none") {
        return {
            actionType: "none",
            label: k.label,
            sublabel: "",
            badge: "",
            iconPath: iconPath,
            bg: k.bgColor || "#121520",
            fg: mutedFg,
            accent: baseAccent,
            state: "empty",
            active: false
        }
    }

    let label = k.label
    let sublabel = ""
    let badge = ""
    let bg = baseBg
    let fg = baseFg
    let accent = baseAccent
    let state = "idle"
    let active = false

    if (k.actionType === "obs_scene") {
        const scene = String(k.params.sceneName || "")
        if (!label) label = scene || _tr(i18n, "streamdeck.tile.scene", null, "Scène")
        const obs = st.obs || {}
        if (!obs.obs_connected) {
            badge = "OFF"
            state = "disconnected"
        } else if (scene && obs.current_scene === scene) {
            badge = "PGM"
            accent = "#e5484d"
            bg = k.activeColor || "#3d1620"
            state = "program"
            active = true
        } else if (scene && obs.studio_mode && obs.preview_scene === scene) {
            badge = "PRV"
            accent = "#30a46c"
            bg = "#133022"
            state = "preview"
            active = true
        }
    } else if (k.actionType === "obs_source_toggle") {
        const src = String(k.params.sourceName || "")
        const scene = String(k.params.sceneName || "")
        if (!label) label = src || _tr(i18n, "streamdeck.tile.source", null, "Source")
        const obs = st.obs || {}
        if (!obs.obs_connected) {
            badge = "OFF"
            state = "disconnected"
        } else {
            const items = obs.scene_items && scene && Array.isArray(obs.scene_items[scene]) ? obs.scene_items[scene] : []
            const found = items.find(it => it && it.name === src)
            if (found) {
                active = !!found.enabled
                badge = active ? "ON" : "OFF"
                state = active ? "active" : "idle"
                if (active) { accent = k.activeColor || "#30a46c"; bg = "#133022" }
            }
        }
    } else if (k.actionType === "obs_filter_toggle") {
        const flt = String(k.params.filterName || "")
        const src = String(k.params.sourceName || "")
        if (!label) label = flt || _tr(i18n, "streamdeck.tile.filter", null, "Filtre")
        const obs = st.obs || {}
        if (!obs.obs_connected) {
            badge = "OFF"
            state = "disconnected"
        } else {
            const filters = obs.source_filters && src && Array.isArray(obs.source_filters[src]) ? obs.source_filters[src] : []
            const found = filters.find(f => f && f.name === flt)
            if (found) {
                active = !!found.enabled
                badge = active ? "ON" : "OFF"
                state = active ? "active" : "idle"
                if (active) { accent = k.activeColor || "#30a46c"; bg = "#133022" }
            }
        }
    } else if (k.actionType === "obs_macro") {
        const wid = String(k.params.macroWid || "")
        if (!label) label = k.params.macroName ? String(k.params.macroName) : _tr(i18n, "streamdeck.tile.macro", null, "Macro")
        const macro = st.obsMacro || {}
        if (macro.running && macro.wid && macro.wid === ("sd:" + wid)) {
            active = true
            badge = "RUN"
            accent = "#f59e0b"
            bg = "#332611"
            state = "running"
        }
    } else if (k.actionType === "audio_mute") {
        const nodeKey = String(k.params.nodeKey || "")
        if (!label) label = k.params.nodeLabel ? String(k.params.nodeLabel) : _tr(i18n, "streamdeck.tile.audio", null, "Audio")
        const mutedMap = st.audioMutedByKey || {}
        if (nodeKey && Object.prototype.hasOwnProperty.call(mutedMap, nodeKey)) {
            const muted = !!mutedMap[nodeKey]
            active = muted
            badge = muted ? "MUTE" : "ON"
            state = muted ? "muted" : "active"
            if (muted) {
                accent = "#e5484d"
                bg = "#3d1620"
            } else {
                accent = k.activeColor || "#30a46c"
            }
        }
    } else if (k.actionType === "music_play_pause") {
        if (!label) label = st.musicPlaying
            ? _tr(i18n, "streamdeck.tile.pause", null, "Pause")
            : _tr(i18n, "streamdeck.tile.play", null, "Lecture")
        active = !!st.musicPlaying
        badge = active ? "PLAY" : ""
        sublabel = st.musicTrackTitle ? String(st.musicTrackTitle).slice(0, 18) : ""
        if (active) { accent = k.activeColor || "#8552f5"; bg = "#251c45"; state = "active" }
    } else if (k.actionType === "music_next") {
        if (!label) label = _tr(i18n, "streamdeck.tile.next", null, "Suivant")
    } else if (k.actionType === "music_prev") {
        if (!label) label = _tr(i18n, "streamdeck.tile.prev", null, "Précédent")
    } else if (k.actionType === "deck_page") {
        const pid = String(k.params.pageId || "")
        if (!label) label = k.params.pageName ? String(k.params.pageName) : _tr(i18n, "streamdeck.tile.deckPage", null, "Page")
        if (pid && st.deckCurrentPage === pid) {
            active = true
            badge = "ACTIF"
            bg = "#251c45"
            state = "active"
        }
    } else if (k.actionType === "deck_prev_page") {
        if (!label) label = _tr(i18n, "streamdeck.tile.prevPage", null, "Page préc.")
    } else if (k.actionType === "deck_next_page") {
        if (!label) label = _tr(i18n, "streamdeck.tile.nextPage", null, "Page suiv.")
    } else if (k.actionType === "deck_overview") {
        if (!label) label = _tr(i18n, "streamdeck.tile.overview", null, "Vue monde")
        if (st.overviewOpen) { active = true; bg = "#251c45"; state = "active" }
    } else if (k.actionType === "deck_studio") {
        if (!label) label = "Studio"
        if (st.studioOpen) { active = true; bg = "#251c45"; state = "active" }
    } else if (k.actionType === "sd_page") {
        const target = String(k.params.targetPageId || "")
        if (!label) label = k.params.targetPageName ? String(k.params.targetPageName) : _tr(i18n, "streamdeck.tile.sdPage", null, "Dossier")
        if (target && st.sdCurrentPageId === target) {
            active = true
            badge = "PAGE"
            bg = "#251c45"
            state = "active"
        }
    } else if (k.actionType === "sd_prev_page") {
        if (!label) label = _tr(i18n, "streamdeck.tile.sdPrev", null, "SD préc.")
    } else if (k.actionType === "sd_next_page") {
        if (!label) label = _tr(i18n, "streamdeck.tile.sdNext", null, "SD suiv.")
    } else if (info && info.isPlugin) {
        const cmd = info.serviceCommand || ""
        const obs = st.obs || {}
        if (!label) label = info.fallback || k.actionType
        if (cmd === "obs.reconnect") {
            if (obs.obs_connected) { badge = "OK"; accent = "#30a46c"; active = true; state = "active" }
            else { badge = "OFF"; state = "disconnected" }
        } else if (cmd === "obs.show_source" || cmd === "obs.hide_source") {
            const scene = String(k.params.sceneName || "")
            const src = String(k.params.sourceName || "")
            if (!k.label && src) label = src
            if (!obs.obs_connected) { badge = "OFF"; state = "disconnected" }
            else {
                const items = obs.scene_items && scene && Array.isArray(obs.scene_items[scene]) ? obs.scene_items[scene] : []
                const found = items.find(it => it && it.name === src)
                if (found) {
                    const isShown = !!found.enabled
                    active = (cmd === "obs.show_source") ? isShown : !isShown
                    badge = isShown ? "ON" : "OFF"
                    if (active) { accent = k.activeColor || "#30a46c"; bg = "#133022"; state = "active" }
                }
            }
        } else if (cmd === "obs.enable_filter" || cmd === "obs.disable_filter") {
            const src = String(k.params.sourceName || "")
            const flt = String(k.params.filterName || "")
            if (!k.label && flt) label = flt
            if (!obs.obs_connected) { badge = "OFF"; state = "disconnected" }
            else {
                const filters = obs.source_filters && src && Array.isArray(obs.source_filters[src]) ? obs.source_filters[src] : []
                const found = filters.find(f => f && f.name === flt)
                if (found) {
                    const isOn = !!found.enabled
                    active = (cmd === "obs.enable_filter") ? isOn : !isOn
                    badge = isOn ? "ON" : "OFF"
                    if (active) { accent = k.activeColor || "#30a46c"; bg = "#133022"; state = "active" }
                }
            }
        } else if (cmd === "obs.toggle_stream") {
            if (!obs.obs_connected) { badge = "OFF"; state = "disconnected" }
            else if (obs.streaming) { active = true; badge = "LIVE"; accent = "#e5484d"; bg = "#3d1620"; state = "active" }
        } else if (cmd === "obs.toggle_record") {
            if (!obs.obs_connected) { badge = "OFF"; state = "disconnected" }
            else if (obs.recording) { active = true; badge = "REC"; accent = "#e5484d"; bg = "#3d1620"; state = "active" }
        } else if (cmd === "obs.toggle_record_pause") {
            if (!obs.obs_connected) { badge = "OFF"; state = "disconnected" }
            else if (obs.recording_paused) { active = true; badge = "PAUSE"; accent = "#f59e0b"; bg = "#332611"; state = "active" }
        } else if (cmd === "obs.toggle_replay_buffer") {
            if (!obs.obs_connected) { badge = "OFF"; state = "disconnected" }
            else if (obs.replay_active) { active = true; badge = "ON"; accent = k.activeColor || "#30a46c"; bg = "#133022"; state = "active" }
        } else if (cmd === "obs.toggle_virtualcam") {
            if (!obs.obs_connected) { badge = "OFF"; state = "disconnected" }
            else if (obs.virtualcam_active) { active = true; badge = "ON"; accent = k.activeColor || "#30a46c"; bg = "#133022"; state = "active" }
        } else if (cmd === "obs.toggle_studio_mode") {
            if (!obs.obs_connected) { badge = "OFF"; state = "disconnected" }
            else if (obs.studio_mode) { active = true; badge = "ON"; accent = k.activeColor || "#8552f5"; bg = "#251c45"; state = "active" }
        } else if (cmd === "obs.set_preview_scene") {
            const sc = String(k.params.sceneName || "")
            if (!k.label && sc) label = sc
            if (!obs.obs_connected) { badge = "OFF"; state = "disconnected" }
            else if (sc && obs.preview_scene === sc) { active = true; badge = "PRV"; accent = "#30a46c"; bg = "#133022"; state = "preview" }
        } else if (cmd === "obs.set_scene_collection") {
            const col = String(k.params.collectionName || "")
            if (!k.label && col) label = col
            if (!obs.obs_connected) { badge = "OFF"; state = "disconnected" }
            else if (col && obs.current_collection === col) { active = true; badge = "ACTIF"; bg = "#251c45"; state = "active" }
        } else if (cmd === "obs.set_profile") {
            const prof = String(k.params.profileName || "")
            if (!k.label && prof) label = prof
            if (!obs.obs_connected) { badge = "OFF"; state = "disconnected" }
            else if (prof && obs.current_profile === prof) { active = true; badge = "ACTIF"; bg = "#251c45"; state = "active" }
        } else if (cmd.indexOf("obs.") === 0) {
            if (!obs.obs_connected) { badge = "OFF"; state = "disconnected" }
        }
    }

    return {
        actionType: k.actionType,
        label: label,
        sublabel: sublabel,
        badge: badge,
        iconPath: iconPath,
        bg: bg,
        fg: fg,
        accent: accent,
        state: state,
        active: active
    }
}
