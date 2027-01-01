.pragma library

var SCHEMA_VERSION = 1

var MODELS = {
    mini: { id: "mini", name: "Stream Deck Mini", cols: 3, rows: 2, keySize: 80, keys: 6, dials: 0, touchWidth: 0, touchHeight: 0 },
    mk2:  { id: "mk2",  name: "Stream Deck MK.2 / Original", cols: 5, rows: 3, keySize: 72, keys: 15, dials: 0, touchWidth: 0, touchHeight: 0 },
    xl:   { id: "xl",   name: "Stream Deck XL", cols: 8, rows: 4, keySize: 96, keys: 32, dials: 0, touchWidth: 0, touchHeight: 0 },
    neo:    { id: "neo",    name: "Stream Deck Neo", cols: 4, rows: 2, keySize: 96, keys: 8, dials: 0, touchWidth: 0, touchHeight: 0 },
    plus:   { id: "plus",   name: "Stream Deck +", cols: 4, rows: 2, keySize: 120, keys: 8, dials: 4, touchWidth: 800, touchHeight: 100 },
    custom: { id: "custom", name: "Grille personnalisée (Deck 1:1)", cols: 10, rows: 3, keySize: 96, keys: 30, dials: 0, touchWidth: 0, touchHeight: 0 }
}

var MODEL_ORDER = ["mini", "mk2", "xl", "neo", "plus", "custom"]

var DIAL_ACTION_TYPES = [
    { id: "none",               labelKey: "streamdeck.dial.none",            fallback: "Aucune action",                defaultIcon: "" },
    { id: "audio_volume",       labelKey: "streamdeck.dial.audioVolume",     fallback: "Audio · Volume & Mute",        defaultIcon: "studio/icons/pages/audio.svg" },
    { id: "obs_input_volume",   labelKey: "streamdeck.dial.obsVolume",       fallback: "OBS · Volume & Mute source",   defaultIcon: "studio/icons/pages/obs.svg" },
    { id: "sd_brightness",      labelKey: "streamdeck.dial.brightness",      fallback: "Stream Deck · Luminosité",     defaultIcon: "studio/icons/pages/lights.svg" },
    { id: "sd_page_step",       labelKey: "streamdeck.dial.sdPage",          fallback: "Stream Deck · Pages",          defaultIcon: "studio/icons/actions/page.svg" },
    { id: "deck_page_step",     labelKey: "streamdeck.dial.deckPage",        fallback: "Deck · Pages",                 defaultIcon: "studio/icons/pages/dashboard.svg" },
    { id: "music_volume_track", labelKey: "streamdeck.dial.musicTrack",      fallback: "Musique · Piste & Lecture",    defaultIcon: "studio/icons/pages/music.svg" },
    { id: "camera_pan",         labelKey: "streamdeck.dial.cameraPan",       fallback: "Caméra · Pan (G/D)",           defaultIcon: "studio/icons/pages/video.svg" },
    { id: "camera_tilt",        labelKey: "streamdeck.dial.cameraTilt",      fallback: "Caméra · Tilt (H/B)",          defaultIcon: "studio/icons/pages/video.svg" },
    { id: "camera_zoom",        labelKey: "streamdeck.dial.cameraZoom",      fallback: "Caméra · Zoom",                defaultIcon: "studio/icons/pages/video.svg" }
]

var ACTION_TYPES = [
    { id: "none",              group: "general", labelKey: "streamdeck.action.none",             fallback: "Aucun widget",             descFallback: "Touche vide",                          defaultIcon: "" },
    { id: "obs_scene",         group: "obs",     labelKey: "streamdeck.action.obsScene",         fallback: "Scène",                    descFallback: "Active une scène OBS (PGM/PRV)",       defaultIcon: "studio/icons/pages/obs.svg" },
    { id: "obs_source_toggle", group: "obs",     labelKey: "streamdeck.action.obsSourceToggle",  fallback: "Basculer une source",      descFallback: "Afficher ou masquer une source",       defaultIcon: "studio/icons/pages/video.svg" },
    { id: "obs_filter_toggle", group: "obs",     labelKey: "streamdeck.action.obsFilterToggle",  fallback: "Basculer un filtre",       descFallback: "Activer ou couper un filtre",          defaultIcon: "studio/icons/actions/sliders.svg" },
    { id: "obs_macro",         group: "obs",     legacy: true, labelKey: "streamdeck.action.obsMacro",         fallback: "Macro OBS",                descFallback: "Exécuter une séquence OBS",            defaultIcon: "studio/icons/pages/shortcuts.svg" },
    { id: "audio_mute",        group: "audio",   labelKey: "streamdeck.action.audioMute",        fallback: "Mute / Unmute",            descFallback: "Couper/réactiver un nœud PipeWire",    defaultIcon: "studio/icons/pages/mic.svg" },
    { id: "music_play_pause",  group: "music",   labelKey: "streamdeck.action.musicPlayPause",   fallback: "Lecture / Pause",          descFallback: "Basculer la lecture en cours",         defaultIcon: "studio/icons/pages/music.svg" },
    { id: "music_next",        group: "music",   labelKey: "streamdeck.action.musicNext",        fallback: "Piste suivante",           descFallback: "Passer au morceau suivant",            defaultIcon: "studio/icons/categories/media.svg" },
    { id: "music_prev",        group: "music",   labelKey: "streamdeck.action.musicPrev",        fallback: "Piste précédente",         descFallback: "Revenir au morceau précédent",         defaultIcon: "studio/icons/categories/media.svg" },
    { id: "deck_page",         group: "deck",    labelKey: "streamdeck.action.deckPage",         fallback: "Aller à une page",         descFallback: "Afficher une page du Deck",            defaultIcon: "studio/icons/pages/dashboard.svg" },
    { id: "deck_prev_page",    group: "deck",    labelKey: "streamdeck.action.deckPrevPage",     fallback: "Page précédente",          descFallback: "Page précédente sur le Deck",          defaultIcon: "studio/icons/actions/arrow-left.svg" },
    { id: "deck_next_page",    group: "deck",    labelKey: "streamdeck.action.deckNextPage",     fallback: "Page suivante",            descFallback: "Page suivante sur le Deck",            defaultIcon: "studio/icons/actions/arrow-right.svg" },
    { id: "deck_overview",     group: "deck",    labelKey: "streamdeck.action.deckOverview",     fallback: "Vue d'ensemble",           descFallback: "Ouvrir/fermer la vue globale",         defaultIcon: "studio/icons/actions/grid.svg" },
    { id: "deck_studio",       group: "deck",    labelKey: "streamdeck.action.deckStudio",       fallback: "Ouvrir / Fermer Studio",   descFallback: "Afficher/masquer EdgeDeck Studio",     defaultIcon: "studio/icons/pages/settings.svg" },
    { id: "sd_page",           group: "sd",      labelKey: "streamdeck.action.sdPage",           fallback: "Aller à une page SD",      descFallback: "Aller à une page Stream Deck",         defaultIcon: "studio/icons/actions/page.svg" },
    { id: "sd_prev_page",      group: "sd",      labelKey: "streamdeck.action.sdPrevPage",       fallback: "Page SD précédente",       descFallback: "Page Stream Deck précédente",          defaultIcon: "studio/icons/actions/arrow-left.svg" },
    { id: "sd_next_page",      group: "sd",      labelKey: "streamdeck.action.sdNextPage",       fallback: "Page SD suivante",         descFallback: "Page Stream Deck suivante",            defaultIcon: "studio/icons/actions/arrow-right.svg" },
    { id: "sd_home",           group: "sd",      labelKey: "streamdeck.action.sdHome",           fallback: "Accueil",                  descFallback: "Revenir à la première page",           defaultIcon: "studio/icons/pages/home.svg" },
    { id: "sd_back",           group: "sd",      labelKey: "streamdeck.action.sdBack",           fallback: "Retour",                   descFallback: "Revenir à la page précédente",         defaultIcon: "studio/icons/actions/undo.svg" },
    { id: "sd_folder",         group: "sd",      labelKey: "streamdeck.action.sdFolder",         fallback: "Dossier",                  descFallback: "Ouvrir une sous-page avec Retour",     defaultIcon: "studio/icons/pages/folder.svg" },
    { id: "sd_page_indicator", group: "sd",      labelKey: "streamdeck.action.sdPageIndicator",  fallback: "Numéro de page",           descFallback: "Affiche la page courante (X / N)",     defaultIcon: "studio/icons/actions/grid.svg" },
    { id: "sd_profile",        group: "sd",      labelKey: "streamdeck.action.sdProfile",        fallback: "Changer de profil",        descFallback: "Changer de profil EdgeDeck",           defaultIcon: "studio/icons/actions/profile.svg" },
    { id: "sd_brightness_up",  group: "sd",      labelKey: "streamdeck.action.sdBrightnessUp",   fallback: "Luminosité +",             descFallback: "Augmenter la luminosité LCD",          defaultIcon: "studio/icons/pages/lights.svg" },
    { id: "sd_brightness_down",group: "sd",      labelKey: "streamdeck.action.sdBrightnessDown", fallback: "Luminosité −",             descFallback: "Réduire la luminosité LCD",            defaultIcon: "studio/icons/pages/lights.svg" },
    { id: "sd_brightness_set", group: "sd",      labelKey: "streamdeck.action.sdBrightnessSet",  fallback: "Luminosité (palier)",      descFallback: "Fixer ou cycler la luminosité LCD",    defaultIcon: "studio/icons/pages/lights.svg" },
    { id: "sd_sleep",          group: "sd",      labelKey: "streamdeck.action.sdSleep",          fallback: "Veille écran",             descFallback: "Éteindre les LCD (appui = réveil)",    defaultIcon: "studio/icons/actions/eye.svg" },
    { id: "macro_run",         group: "sd",      labelKey: "streamdeck.action.macroRun",         fallback: "Macro",                    descFallback: "Exécuter une macro partagée du profil", defaultIcon: "studio/icons/pages/shortcuts.svg" },
    { id: "macro_switch",      group: "sd",      labelKey: "streamdeck.action.macroSwitch",      fallback: "Macro bascule",            descFallback: "Alterner une macro A / B partagée",    defaultIcon: "studio/icons/actions/transfer.svg" },
    { id: "sd_multi_action",   group: "sd",      legacy: true, labelKey: "streamdeck.action.sdMultiAction",    fallback: "Multi-action",             descFallback: "Exécuter une séquence d'actions",      defaultIcon: "studio/icons/pages/shortcuts.svg" },
    { id: "sd_multi_switch",   group: "sd",      legacy: true, labelKey: "streamdeck.action.sdMultiSwitch",    fallback: "Multi-action bascule",     descFallback: "Alterner entre séquence A et B",       defaultIcon: "studio/icons/actions/transfer.svg" },
    { id: "sd_timer",          group: "sd",      labelKey: "streamdeck.action.sdTimer",          fallback: "Minuterie",                descFallback: "Compte à rebours en direct",           defaultIcon: "studio/icons/pages/clock.svg" },
    { id: "sd_clock",          group: "sd",      labelKey: "streamdeck.action.sdClock",          fallback: "Horloge / Date",           descFallback: "Heure et date en direct sur LCD",      defaultIcon: "studio/icons/pages/clock.svg" },
    { id: "sd_weather",        group: "sd",      labelKey: "streamdeck.action.sdWeather",        fallback: "Météo en direct",          descFallback: "Température et conditions sur LCD",    defaultIcon: "studio/icons/pages/weather.svg" },
    { id: "sd_separator",      group: "sd",      labelKey: "streamdeck.action.sdSeparator",      fallback: "Séparateur / Étiquette",   descFallback: "Touche visuelle passive",              defaultIcon: "studio/icons/pages/star.svg" },
    { id: "sys_hotkey",        group: "system",  labelKey: "streamdeck.action.sysHotkey",        fallback: "Raccourci clavier",        descFallback: "Envoyer un raccourci clavier",         defaultIcon: "studio/icons/pages/shortcuts.svg" },
    { id: "sys_hotkey_switch", group: "system",  labelKey: "streamdeck.action.sysHotkeySwitch",  fallback: "Bascule raccourci",        descFallback: "Alterner entre deux raccourcis",       defaultIcon: "studio/icons/actions/transfer.svg" },
    { id: "sys_text",          group: "system",  labelKey: "streamdeck.action.sysText",          fallback: "Saisie de texte",          descFallback: "Taper un texte prédéfini",             defaultIcon: "studio/icons/actions/edit.svg" },
    { id: "sys_open",          group: "system",  labelKey: "streamdeck.action.sysOpen",          fallback: "Ouvrir app / fichier",     descFallback: "Ouvrir une application ou fichier",    defaultIcon: "studio/icons/pages/apps.svg" },
    { id: "sys_url",           group: "system",  labelKey: "streamdeck.action.sysUrl",           fallback: "Ouvrir site web",          descFallback: "Ouvrir une URL dans le navigateur",    defaultIcon: "studio/icons/pages/web.svg" },
    { id: "sys_command",       group: "system",  labelKey: "streamdeck.action.sysCommand",       fallback: "Commande / script",        descFallback: "Exécuter une commande ou script",      defaultIcon: "studio/icons/categories/system.svg" }
]

var ACTION_CATEGORIES = [
    { id: "all",     labelKey: "streamdeck.cat.all",     fallback: "Tout",        icon: "studio/icons/categories/all.svg" },
    { id: "obs",     labelKey: "streamdeck.cat.obs",     fallback: "OBS",         icon: "studio/icons/brands/obs.svg", brand: true },
    { id: "camera",  labelKey: "streamdeck.cat.camera",  fallback: "Caméra",      icon: "studio/icons/pages/video.svg" },
    { id: "audio",   labelKey: "streamdeck.cat.audio",   fallback: "Audio",       icon: "studio/icons/categories/audio.svg" },
    { id: "music",   labelKey: "streamdeck.cat.music",   fallback: "Multimédia",  icon: "studio/icons/pages/music.svg" },
    { id: "deck",    labelKey: "streamdeck.cat.deck",    fallback: "Deck",        icon: "studio/icons/pages/dashboard.svg" },
    { id: "sd",      labelKey: "streamdeck.cat.sd",      fallback: "Stream Deck", icon: "studio/icons/pages/folder.svg" },
    { id: "system",  labelKey: "streamdeck.cat.system",  fallback: "Système",     icon: "studio/icons/categories/system.svg" },
    { id: "plugin",  labelKey: "streamdeck.cat.plugin",  fallback: "Utilitaires", icon: "studio/icons/pages/shortcuts.svg" }
]

var NATIVE_PARAM_ACTIONS = {
    obs_scene: true,
    obs_source_toggle: true,
    obs_filter_toggle: true,
    obs_macro: true,
    audio_mute: true,
    deck_page: true,
    sd_page: true,
    sd_folder: true,
    sd_page_indicator: true,
    sd_profile: true,
    sd_brightness_up: true,
    sd_brightness_down: true,
    sd_brightness_set: true,
    sd_sleep: true,
    macro_run: true,
    macro_switch: true,
    sd_timer: true,
    sd_clock: true,
    sd_weather: true,
    sd_multi_action: true,
    sd_multi_switch: true,
    sys_hotkey: true,
    sys_hotkey_switch: true,
    sys_text: true,
    sys_open: true,
    sys_url: true,
    sys_command: true
}

function actionHasParams(actionDef) {
    if (!actionDef || !actionDef.id || actionDef.id === "none") return false
    if (actionDef.isPlugin) return Array.isArray(actionDef.params) && actionDef.params.length > 0
    return !!NATIVE_PARAM_ACTIONS[actionDef.id]
}

var DECK_EXPOSED_NATIVE_ACTIONS = [
    { id: "audio_mute",        deckGroup: "Audio" },
    { id: "deck_page",         deckGroup: "Utilitaires" },
    { id: "deck_prev_page",    deckGroup: "Utilitaires" },
    { id: "deck_next_page",    deckGroup: "Utilitaires" },
    { id: "deck_overview",     deckGroup: "Utilitaires" },
    { id: "deck_studio",       deckGroup: "Utilitaires" },
    { id: "sd_profile",        deckGroup: "Utilitaires" },
    { id: "sd_sleep",          deckGroup: "Utilitaires" },
    { id: "macro_run",         deckGroup: "Utilitaires" },
    { id: "macro_switch",      deckGroup: "Utilitaires" },
    { id: "sd_timer",          deckGroup: "Utilitaires" },
    { id: "sys_hotkey",        deckGroup: "Utilitaires" },
    { id: "sys_hotkey_switch", deckGroup: "Utilitaires" },
    { id: "sys_text",          deckGroup: "Utilitaires" },
    { id: "sys_open",          deckGroup: "Utilitaires" },
    { id: "sys_url",           deckGroup: "Utilitaires" },
    { id: "sys_command",       deckGroup: "Utilitaires" }
]

var DECK_NATIVE_PARAM_SCHEMAS = {
    audio_mute: [
        { key: "nodeKey", labelKey: "nodeLabel", type: "string", i18nLabelKey: "streamdeck.param.audioNode", label: "Périphérique / source PipeWire", source: "audio_nodes", placeholder: "Clé du nœud audio…" }
    ],
    deck_page: [
        { key: "pageId", labelKey: "pageName", type: "string", i18nLabelKey: "streamdeck.param.deckPage", label: "Page EdgeDeck cible", source: "deck_pages", placeholder: "ID de la page…" }
    ],
    sd_profile: [
        { key: "profileId", labelKey: "profileName", type: "string", i18nLabelKey: "streamdeck.param.profile", label: "Profil EdgeDeck cible", source: "profiles", i18nPlaceholderKey: "streamdeck.param.profileNext", placeholder: "Profil suivant (cycle)" }
    ],
    sd_timer: [
        { key: "durationSec", type: "int", i18nLabelKey: "streamdeck.param.timerDuration", label: "Durée (secondes)", default: 60, min: 1, max: 3600 }
    ],
    sys_hotkey: [
        { key: "keys", type: "string", i18nLabelKey: "streamdeck.param.hotkey", label: "Raccourci clavier", placeholder: "ctrl+shift+m" }
    ],
    sys_hotkey_switch: [
        { key: "keysA", type: "string", i18nLabelKey: "streamdeck.param.hotkeyA", label: "Raccourci A", placeholder: "ctrl+shift+1" },
        { key: "keysB", type: "string", i18nLabelKey: "streamdeck.param.hotkeyB", label: "Raccourci B", placeholder: "ctrl+shift+2" }
    ],
    sys_text: [
        { key: "text", type: "string", i18nLabelKey: "streamdeck.param.text", label: "Texte à saisir", i18nPlaceholderKey: "streamdeck.param.textPlaceholder", placeholder: "Texte prédéfini…" },
        { key: "pressEnter", type: "bool", i18nLabelKey: "streamdeck.param.pressEnter", label: "Appuyer sur Entrée après saisie", default: false }
    ],
    sys_open: [
        { key: "target", type: "string", i18nLabelKey: "streamdeck.param.openTarget", label: "Application ou fichier", placeholder: "firefox / ~/Documents/notes.md" }
    ],
    sys_url: [
        { key: "url", type: "string", i18nLabelKey: "streamdeck.param.url", label: "Adresse web (URL)", placeholder: "https://..." }
    ],
    sys_command: [
        { key: "command", type: "string", i18nLabelKey: "streamdeck.param.command", label: "Commande / script", placeholder: "notify-send 'Hello'" }
    ]
}

function paramLabel(paramDef, i18n) {
    if (!paramDef) return ""
    const fb = String(paramDef.label || paramDef.key || "")
    const k = paramDef.i18nLabelKey || (paramDef.key ? ("streamdeck.pluginParam." + paramDef.key) : "")
    return k ? _tr(i18n, k, null, fb) : fb
}

function paramPlaceholder(paramDef, i18n) {
    if (!paramDef) return ""
    const fb = String(paramDef.placeholder || "")
    if (!fb && !paramDef.i18nPlaceholderKey) return ""
    const k = paramDef.i18nPlaceholderKey || (paramDef.key ? ("streamdeck.pluginParamPlaceholder." + paramDef.key) : "")
    return k ? _tr(i18n, k, null, fb) : fb
}

function paramOptionLabel(paramKey, optionValue, i18n) {
    const raw = String(optionValue || "")
    if (!raw) return ""
    const key = paramKey ? ("streamdeck.pluginOption." + String(paramKey) + "." + raw) : ""
    return key ? _tr(i18n, key, null, raw) : raw
}

function iconPresetLabel(preset, i18n) {
    if (!preset) return ""
    const key = "streamdeck.icon." + (preset.id ? preset.id : "auto")
    return _tr(i18n, key, null, preset.label || "")
}

function deckCatalogEntries(i18n) {
    const out = []
    for (let i = 0; i < DECK_EXPOSED_NATIVE_ACTIONS.length; ++i) {
        const entry = DECK_EXPOSED_NATIVE_ACTIONS[i]
        const info = actionInfo(entry.id)
        if (!info || info.id === "none") continue
        const label = info.labelKey ? _tr(i18n, info.labelKey, null, info.fallback) : info.fallback
        out.push({
            kind: "plugin_action::" + info.id,
            name: label,
            group: entry.deckGroup,
            w: 10,
            h: 6,
            mw: 5,
            mh: 4
        })
    }
    return out
}

function deckActionParams(actionDef) {
    if (!actionDef || !actionDef.id || actionDef.id === "none") return []
    if (actionDef.isPlugin) return Array.isArray(actionDef.params) ? actionDef.params : []
    return Array.isArray(DECK_NATIVE_PARAM_SCHEMAS[actionDef.id]) ? DECK_NATIVE_PARAM_SCHEMAS[actionDef.id] : []
}

var EXTRA_STEP_PARAM_SCHEMAS = {
    obs_scene: [
        { key: "sceneName", type: "string", i18nLabelKey: "streamdeck.param.obsScene", label: "Scène OBS", source: "obs_scenes", i18nPlaceholderKey: "streamdeck.param.scenePlaceholder", placeholder: "Nom exact de la scène OBS…" }
    ],
    obs_source_toggle: [
        { key: "sceneName", type: "string", i18nLabelKey: "streamdeck.param.obsScene", label: "Scène OBS", source: "obs_scenes", i18nPlaceholderKey: "streamdeck.param.scenePlaceholder", placeholder: "Nom exact de la scène OBS…" },
        { key: "sourceName", type: "string", i18nLabelKey: "streamdeck.param.obsSource", label: "Source OBS", source: "obs_sources", i18nPlaceholderKey: "streamdeck.param.sourcePlaceholder", placeholder: "Nom de la source OBS…" }
    ],
    obs_filter_toggle: [
        { key: "sourceName", type: "string", i18nLabelKey: "streamdeck.param.obsSource", label: "Source OBS", source: "obs_sources", i18nPlaceholderKey: "streamdeck.param.sourcePlaceholder", placeholder: "Nom de la source OBS…" },
        { key: "filterName", type: "string", i18nLabelKey: "streamdeck.param.obsFilter", label: "Filtre OBS", source: "obs_filters", i18nPlaceholderKey: "streamdeck.param.filterPlaceholder", placeholder: "Nom du filtre OBS…" }
    ]
}

function stepActionParams(actionDef) {
    if (!actionDef || !actionDef.id || actionDef.id === "none") return []
    if (actionDef.isPlugin) return Array.isArray(actionDef.params) ? actionDef.params : []
    if (Array.isArray(EXTRA_STEP_PARAM_SCHEMAS[actionDef.id])) return EXTRA_STEP_PARAM_SCHEMAS[actionDef.id]
    return deckActionParams(actionDef)
}

function categoryLabelForAction(actionDef, i18n) {
    const catId = categoryIdForAction(actionDef)
    for (let i = 0; i < ACTION_CATEGORIES.length; ++i) {
        if (ACTION_CATEGORIES[i].id === catId) {
            return _tr(i18n, ACTION_CATEGORIES[i].labelKey, null, ACTION_CATEGORIES[i].fallback)
        }
    }
    return _tr(i18n, "streamdeck.cat.plugin", null, "Utilitaires")
}

function describeAction(actionDef, i18n) {
    if (!actionDef) return { title: "", subtitle: "", tooltip: "", iconPath: "", brand: false }
    const title = actionDef.labelKey ? _tr(i18n, actionDef.labelKey, null, actionDef.fallback) : String(actionDef.fallback || actionDef.id || "")
    let subtitle = ""
    if (actionDef.isPlugin) {
        const fb = actionDef.description ? String(actionDef.description) : categoryLabelForAction(actionDef, i18n)
        subtitle = actionDef.descKey ? _tr(i18n, actionDef.descKey, null, fb) : fb
    } else {
        const dk = actionDef.descKey || (actionDef.id ? ("streamdeck.actionDesc." + actionDef.id) : "")
        subtitle = dk ? _tr(i18n, dk, null, actionDef.descFallback || "") : String(actionDef.descFallback || "")
    }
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
    if (cat.indexOf("cam") >= 0 || svcs.indexOf("camera") >= 0) return "camera"
    if (cat.indexOf("audio") >= 0 || svcs.indexOf("audio") >= 0) return "audio"
    if (cat.indexOf("musi") >= 0 || svcs.indexOf("music") >= 0) return "music"
    if (cat === "deck") return "deck"
    if (cat === "stream deck" || cat === "sd") return "sd"
    if (cat.indexOf("syst") >= 0) return "system"
    return "plugin"
}

function buildCategoryPills(allActionsList, query, i18n) {
    const list = Array.isArray(allActionsList) ? allActionsList.filter(a => a && a.id !== "none" && !a.legacy) : []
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
            const meta = describeAction(a, i18n)
            const lbl = meta.title.toLowerCase()
            const catName = String(a.category || a.group || "").toLowerCase()
            const desc = meta.subtitle.toLowerCase()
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

var OBS_SUBGROUPS = [
    { id: "obs_scenes",    labelKey: "catalog.obsSub.scenes",    fallback: "Scènes & Mode Studio",     icon: "studio/icons/pages/obs.svg" },
    { id: "obs_sources",   labelKey: "catalog.obsSub.sources",   fallback: "Sources & Filtres",        icon: "studio/icons/actions/sliders.svg" },
    { id: "obs_broadcast", labelKey: "catalog.obsSub.broadcast", fallback: "Direct, Capture & Replay", icon: "studio/icons/pages/stream.svg" },
    { id: "obs_audio",     labelKey: "catalog.obsSub.audio",     fallback: "Audio & Média",            icon: "studio/icons/pages/audio.svg" },
    { id: "obs_tools",     labelKey: "catalog.obsSub.tools",     fallback: "Configuration & Outils",   icon: "studio/icons/pages/settings.svg" }
]

var OBS_SUBGROUP_BY_ID = {
    obs_scene: "obs_scenes",
    obs_scene_grid: "obs_scenes",
    "obs_actions.preview_scene": "obs_scenes",
    "obs_actions.studio_mode_toggle": "obs_scenes",
    "obs_actions.transition_trigger": "obs_scenes",
    obs_source_show: "obs_sources",
    obs_source_hide: "obs_sources",
    obs_source: "obs_sources",
    obs_source_toggle: "obs_sources",
    "obs_actions.source_show": "obs_sources",
    "obs_actions.source_hide": "obs_sources",
    obs_filter_show: "obs_sources",
    obs_filter_hide: "obs_sources",
    obs_filter_toggle: "obs_sources",
    "obs_actions.filter_enable": "obs_sources",
    "obs_actions.filter_disable": "obs_sources",
    "obs_actions.stream_toggle": "obs_broadcast",
    "obs_actions.record_toggle": "obs_broadcast",
    "obs_actions.record_pause": "obs_broadcast",
    "obs_actions.record_chapter": "obs_broadcast",
    "obs_actions.replay_toggle": "obs_broadcast",
    "obs_actions.replay_save": "obs_broadcast",
    "obs_actions.virtualcam_toggle": "obs_broadcast",
    "obs_actions.input_mute_toggle": "obs_audio",
    "obs_actions.input_volume": "obs_audio",
    "obs_actions.media_control": "obs_audio",
    "obs_actions.scene_collection": "obs_tools",
    "obs_actions.profile_set": "obs_tools",
    "obs_actions.screenshot": "obs_tools",
    "obs_actions.reconnect": "obs_tools"
}

function obsSubgroupId(actionOrId) {
    const raw = (actionOrId && typeof actionOrId === "object") ? String(actionOrId.id || "") : String(actionOrId || "")
    const key = raw.indexOf("plugin_action::") === 0 ? raw.slice("plugin_action::".length) : raw
    return OBS_SUBGROUP_BY_ID[key] || "obs_tools"
}

function obsSubgroupLabel(actionOrId, i18n) {
    const subId = obsSubgroupId(actionOrId)
    for (let i = 0; i < OBS_SUBGROUPS.length; ++i) {
        if (OBS_SUBGROUPS[i].id === subId) return _tr(i18n, OBS_SUBGROUPS[i].labelKey, null, OBS_SUBGROUPS[i].fallback)
    }
    return ""
}

function groupActionsByCategory(actions, i18n, selectedCategory) {
    const list = Array.isArray(actions) ? actions : []
    const buckets = {}
    for (let i = 0; i < list.length; ++i) {
        const a = list[i]
        if (!a || a.id === "none") continue
        const catId = categoryIdForAction(a)
        if (!buckets[catId]) buckets[catId] = []
        buckets[catId].push(a)
    }
    const sel = String(selectedCategory || "")
    const sections = []
    for (let c = 0; c < ACTION_CATEGORIES.length; ++c) {
        const cat = ACTION_CATEGORIES[c]
        if (cat.id === "all") continue
        const items = buckets[cat.id]
        if (!items || items.length === 0) continue
        if (cat.id === "obs") {
            const subBuckets = {}
            for (let b = 0; b < OBS_SUBGROUPS.length; ++b) subBuckets[OBS_SUBGROUPS[b].id] = []
            for (let k = 0; k < items.length; ++k) {
                subBuckets[obsSubgroupId(items[k])].push(items[k])
            }
            if (sel === "obs") {
                for (let b = 0; b < OBS_SUBGROUPS.length; ++b) {
                    const sub = OBS_SUBGROUPS[b]
                    const subItems = subBuckets[sub.id]
                    if (!subItems || subItems.length === 0) continue
                    sections.push({
                        id: sub.id,
                        title: _tr(i18n, sub.labelKey, null, sub.fallback),
                        icon: sub.icon,
                        brand: false,
                        isSubgroup: true,
                        items: subItems
                    })
                }
                continue
            }
            const orderedObs = []
            for (let b = 0; b < OBS_SUBGROUPS.length; ++b) {
                const subItems = subBuckets[OBS_SUBGROUPS[b].id]
                for (let k = 0; k < subItems.length; ++k) orderedObs.push(subItems[k])
            }
            sections.push({
                id: cat.id,
                title: _tr(i18n, cat.labelKey, null, cat.fallback),
                icon: cat.icon || "",
                brand: !!cat.brand,
                items: orderedObs
            })
            continue
        }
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

var COLOR_SWATCHES = [
    "", "#181b29", "#1f2937", "#251c45", "#3d1620", "#133022", "#332611", "#162d47"
]

var ACCENT_SWATCHES = [
    "", "#8552f5", "#e5484d", "#30a46c", "#3b82f6", "#f59e0b", "#ec4899", "#06b6d4"
]

var ICON_PRESETS = [
    { id: "",           label: "Auto",       path: "" },
    { id: "none",       label: "Aucune",     path: "none" },
    { id: "arrow_left", label: "Précédent",  path: "studio/icons/actions/arrow-left.svg" },
    { id: "arrow_right",label: "Suivant",    path: "studio/icons/actions/arrow-right.svg" },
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

function clampGridCols(v) {
    const n = Math.round(Number(v))
    return Number.isFinite(n) ? Math.max(1, Math.min(20, n)) : 10
}

function clampGridRows(v) {
    const n = Math.round(Number(v))
    return Number.isFinite(n) ? Math.max(1, Math.min(8, n)) : 3
}

function deviceModelInfo(dev) {
    if (!dev || typeof dev !== "object") return MODELS.mk2
    const base = modelInfo(dev.model)
    if (base.id !== "custom") return base
    const cols = clampGridCols(dev.customCols !== undefined ? dev.customCols : base.cols)
    const rows = clampGridRows(dev.customRows !== undefined ? dev.customRows : base.rows)
    return {
        id: "custom",
        name: base.name,
        cols: cols,
        rows: rows,
        keySize: base.keySize,
        keys: cols * rows,
        dials: 0,
        touchWidth: 0,
        touchHeight: 0
    }
}

function calcMaxSquareCols(pixelW, pixelH, rows) {
    const r = clampGridRows(rows)
    const w = Number(pixelW) > 0 ? Number(pixelW) : 2560
    const h = Number(pixelH) > 0 ? Number(pixelH) : 720
    return clampGridCols(Math.floor((w / h) * r))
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
                labelKey: "streamdeck.pluginAction." + act.id,
                descKey: "streamdeck.pluginActionDesc." + act.id,
                fallback: act.name || act.id,
                description: typeof act.description === "string" ? act.description.trim() : "",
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
        hideLabel: false,
        iconPath: "",
        activeIconPath: "",
        bgColor: "",
        activeColor: "",
        bgImagePath: "",
        activeBgImagePath: "",
        params: {}
    }
}

function isKeyEmpty(k) {
    if (!k) return true
    return k.actionType === "none"
        && !k.label
        && !k.hideLabel
        && !k.iconPath
        && !k.activeIconPath
        && !k.bgColor
        && !k.activeColor
        && !k.bgImagePath
        && !k.activeBgImagePath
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
        hideLabel: !!raw.hideLabel,
        iconPath: typeof raw.iconPath === "string" ? raw.iconPath.slice(0, 512) : "",
        activeIconPath: typeof raw.activeIconPath === "string" ? raw.activeIconPath.slice(0, 512) : "",
        bgColor: typeof raw.bgColor === "string" && /^#[0-9a-fA-F]{6}$/.test(raw.bgColor) ? raw.bgColor : "",
        activeColor: typeof raw.activeColor === "string" && /^#[0-9a-fA-F]{6}$/.test(raw.activeColor) ? raw.activeColor : "",
        bgImagePath: typeof raw.bgImagePath === "string" ? raw.bgImagePath.slice(0, 512) : "",
        activeBgImagePath: typeof raw.activeBgImagePath === "string" ? raw.activeBgImagePath.slice(0, 512) : "",
        params: params
    }
}

function dialActionInfo(actionType) {
    const id = typeof actionType === "string" ? actionType.trim() : "none"
    for (let i = 0; i < DIAL_ACTION_TYPES.length; ++i) {
        if (DIAL_ACTION_TYPES[i].id === id) return DIAL_ACTION_TYPES[i]
    }
    return DIAL_ACTION_TYPES[0]
}

function defaultDial() {
    return {
        actionType: "none",
        label: "",
        accentColor: "",
        params: {}
    }
}

function normalizeDial(raw) {
    if (!raw || typeof raw !== "object") return defaultDial()
    const info = dialActionInfo(raw.actionType)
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
        accentColor: typeof raw.accentColor === "string" && /^#[0-9a-fA-F]{6}$/.test(raw.accentColor) ? raw.accentColor : "",
        params: params
    }
}

function defaultPage(id, name) {
    return {
        id: id || "page-1",
        name: name || "Page 1",
        keys: {},
        dials: {}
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
            if (!isKeyEmpty(k))
                keys[slot] = k
        }
    }
    const dials = {}
    if (raw && raw.dials && typeof raw.dials === "object") {
        const dSlots = Object.keys(raw.dials)
        for (let j = 0; j < dSlots.length; ++j) {
            const ds = String(dSlots[j])
            if (!/^[0-3]$/.test(ds)) continue
            const d = normalizeDial(raw.dials[ds])
            if (d.actionType !== "none" || d.label || d.accentColor)
                dials[ds] = d
        }
    }
    return { id: id, name: name, keys: keys, dials: dials }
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
    const out = {
        serial: cleanSerial,
        model: model.id,
        label: raw && typeof raw.label === "string" ? raw.label.trim().slice(0, 48) : "",
        virtual: !!(raw && raw.virtual),
        enabled: raw && typeof raw.enabled === "boolean" ? raw.enabled : true,
        brightness: clampBrightness(raw ? raw.brightness : 75),
        activePageId: activePageId,
        pages: pages
    }
    if (model.id === "custom" || (raw && (raw.customCols !== undefined || raw.customRows !== undefined))) {
        out.customCols = clampGridCols(raw && raw.customCols !== undefined ? raw.customCols : model.cols)
        out.customRows = clampGridRows(raw && raw.customRows !== undefined ? raw.customRows : model.rows)
    }
    return out
}

function setDeviceGrid(cfg, serial, cols, rows) {
    const next = cloneConfig(cfg)
    const dev = next.devices[serial]
    if (!dev || !dev.virtual) return next
    dev.model = "custom"
    dev.customCols = clampGridCols(cols)
    dev.customRows = clampGridRows(rows)
    return next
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

function isValidHardwareSerial(serial) {
    const s = typeof serial === "string" ? serial.trim() : ""
    return /^[A-Za-z0-9]{6,32}$/.test(s)
}

function isTruncatedSerialMatch(a, b) {
    const sa = typeof a === "string" ? a.trim() : ""
    const sb = typeof b === "string" ? b.trim() : ""
    if (!sa || !sb || sa === sb) return false
    const shorter = sa.length <= sb.length ? sa : sb
    const longer = sa.length <= sb.length ? sb : sa
    if (shorter.length < 6) return false
    return longer.endsWith(shorter) || longer.indexOf(shorter) >= 0
}

function deviceConfigRichness(dev) {
    if (!dev || typeof dev !== "object") return 0
    let score = 0
    const pages = Array.isArray(dev.pages) ? dev.pages : []
    if (pages.length > 1) score += (pages.length - 1) * 10
    for (let i = 0; i < pages.length; ++i) {
        const p = pages[i]
        if (!p) continue
        if (p.keys && typeof p.keys === "object") score += Object.keys(p.keys).length * 5
        if (p.dials && typeof p.dials === "object") score += Object.keys(p.dials).length * 5
    }
    const defaultName = modelInfo(dev.model).name
    if (dev.label && dev.label.trim() && dev.label.trim() !== defaultName) score += 2
    if (Number.isFinite(Number(dev.brightness)) && Number(dev.brightness) !== 75) score += 1
    return score
}

function reconcilePhysicalDevices(cfg, physicalList) {
    let next = cloneConfig(cfg)
    let changed = false
    const list = Array.isArray(physicalList) ? physicalList : []
    const connectedSet = {}
    for (let i = 0; i < list.length; ++i) {
        const d = list[i]
        if (d && d.serial && d.supported !== false) connectedSet[String(d.serial)] = true
    }

    for (let i = 0; i < list.length; ++i) {
        const d = list[i]
        if (!d || !d.serial || d.supported === false) continue
        const ser = String(d.serial).trim()
        const modelId = modelInfo(d.model).id
        if (!ser) continue

        // Collect offline non-virtual entries of the same model that are truncated duplicates or corrupted serials
        const dupMatches = []
        const garbageKeys = []
        const existingKeys = Object.keys(next.devices || {})
        for (let m = 0; m < existingKeys.length; ++m) {
            const oldSer = existingKeys[m]
            const oldDev = next.devices[oldSer]
            if (!oldSer || oldSer === ser || connectedSet[oldSer] || !oldDev || oldDev.virtual || oldDev.model !== modelId) continue
            if (isTruncatedSerialMatch(ser, oldSer)) {
                dupMatches.push(oldSer)
            } else if (!isValidHardwareSerial(oldSer)) {
                garbageKeys.push(oldSer)
            }
        }

        // Pick the richest truncated duplicate if any
        let bestDupSer = ""
        let bestDupScore = -1
        for (let k = 0; k < dupMatches.length; ++k) {
            const sc = deviceConfigRichness(next.devices[dupMatches[k]])
            if (sc > bestDupScore) {
                bestDupScore = sc
                bestDupSer = dupMatches[k]
            }
        }

        if (!next.devices[ser]) {
            if (bestDupSer) {
                next.devices[ser] = normalizeDevice(ser, Object.assign({}, next.devices[bestDupSer], { serial: ser, model: modelId, virtual: false }))
                changed = true
            } else {
                next = ensureDeviceConfig(next, ser, modelId, d.name || modelInfo(modelId).name, false)
                changed = true
            }
        } else if (bestDupSer) {
            // Preserve user's pages/keys/dials if the existing entry under the full serial is poorer/empty
            const curScore = deviceConfigRichness(next.devices[ser])
            if (bestDupScore > curScore) {
                const src = next.devices[bestDupSer]
                const cur = next.devices[ser]
                next.devices[ser] = normalizeDevice(ser, Object.assign({}, src, {
                    serial: ser,
                    model: modelId,
                    virtual: false,
                    enabled: cur.enabled !== false || src.enabled !== false
                }))
                changed = true
            }
        }

        // Remove migrated truncated duplicates and corrupted serials (e.g. "8-5.2:1.0", "S", combining marks)
        for (let k = 0; k < dupMatches.length; ++k) {
            if (next.devices[dupMatches[k]]) {
                delete next.devices[dupMatches[k]]
                changed = true
            }
        }
        for (let g = 0; g < garbageKeys.length; ++g) {
            if (next.devices[garbageKeys[g]]) {
                delete next.devices[garbageKeys[g]]
                changed = true
            }
        }
    }

    return { config: next, changed: changed }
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

function getDialConfig(devCfg, pageId, dialIndex) {
    const page = getDevicePage(devCfg, pageId)
    const slot = String(dialIndex)
    return page && page.dials && page.dials[slot] ? normalizeDial(page.dials[slot]) : defaultDial()
}

function setDialConfig(cfg, serial, pageId, dialIndex, dialPatch) {
    const next = cloneConfig(cfg)
    const dev = next.devices[serial]
    if (!dev || dialIndex < 0 || dialIndex > 3) return next
    const page = getDevicePage(dev, pageId)
    if (!page.dials) page.dials = {}
    const slot = String(dialIndex)
    const merged = normalizeDial(dialPatch)
    if (merged.actionType === "none" && !merged.label && !merged.accentColor)
        delete page.dials[slot]
    else
        page.dials[slot] = merged
    return next
}

function setKeyConfig(cfg, serial, pageId, keyIndex, keyPatch) {
    const next = cloneConfig(cfg)
    const dev = next.devices[serial]
    if (!dev) return next
    const page = getDevicePage(dev, pageId)
    const slot = String(keyIndex)
    const merged = normalizeKey(keyPatch)
    if (isKeyEmpty(merged))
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
        if (isKeyEmpty(merged))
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
        keys: JSON.parse(JSON.stringify(src.keys || {})),
        dials: JSON.parse(JSON.stringify(src.dials || {}))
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
            const dials = dev.pages[p].dials || {}
            const dSlots = Object.keys(dials)
            for (let d = 0; d < dSlots.length; ++d) {
                if (dials[dSlots[d]].actionType === "obs_input_volume") return true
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
            const dials = dev.pages[p].dials || {}
            const dSlots = Object.keys(dials)
            for (let d = 0; d < dSlots.length; ++d) {
                if (dials[dSlots[d]].actionType === "music_volume_track") return true
            }
        }
    }
    return false
}

function parseMultiSteps(rawJson) {
    if (typeof rawJson !== "string" || !rawJson.trim()) return []
    try {
        const arr = JSON.parse(rawJson)
        if (!Array.isArray(arr)) return []
        const out = []
        for (let i = 0; i < arr.length && out.length < 16; ++i) {
            const s = arr[i]
            if (!s || typeof s !== "object") continue
            const act = typeof s.actionType === "string" ? s.actionType.trim() : ""
            if (!act || act === "none" || act === "sd_multi_action" || act === "sd_multi_switch") continue
            const delay = Number.isFinite(Number(s.delayMs)) ? Math.max(0, Math.min(30000, Math.round(Number(s.delayMs)))) : 0
            out.push({
                actionType: act,
                params: (s.params && typeof s.params === "object") ? s.params : {},
                delayMs: delay
            })
        }
        return out
    } catch (_) {
        return []
    }
}

function nextBrightnessLevel(current, params) {
    const p = params && typeof params === "object" ? params : {}
    const rawPresets = typeof p.presets === "string" ? p.presets.trim() : ""
    if (rawPresets) {
        const list = rawPresets.split(",").map(s => Number(s.trim())).filter(n => Number.isFinite(n)).map(clampBrightness)
        if (list.length > 0) {
            const cur = clampBrightness(current)
            for (let i = 0; i < list.length; ++i) {
                if (list[i] > cur) return list[i]
            }
            return list[0]
        }
    }
    return clampBrightness(p.level !== undefined ? p.level : 75)
}

function formatDuration(sec) {
    const s = Math.max(0, Math.round(Number(sec) || 0))
    const h = Math.floor(s / 3600)
    const m = Math.floor((s % 3600) / 60)
    const r = s % 60
    const pad = n => (n < 10 ? "0" + n : String(n))
    return h > 0 ? (h + ":" + pad(m) + ":" + pad(r)) : (pad(m) + ":" + pad(r))
}

function formatClock(nowMs, showSeconds) {
    const d = new Date(Number.isFinite(nowMs) && nowMs > 0 ? nowMs : Date.now())
    const pad = n => (n < 10 ? "0" + n : String(n))
    const hm = pad(d.getHours()) + ":" + pad(d.getMinutes())
    return showSeconds ? (hm + ":" + pad(d.getSeconds())) : hm
}

function formatShortDate(nowMs) {
    const d = new Date(Number.isFinite(nowMs) && nowMs > 0 ? nowMs : Date.now())
    const pad = n => (n < 10 ? "0" + n : String(n))
    return pad(d.getDate()) + "/" + pad(d.getMonth() + 1)
}

function contrastForeground(hex, fallbackFg) {
    if (typeof hex !== "string" || !/^#[0-9a-fA-F]{6}$/.test(hex)) return fallbackFg || "#f3f5ff"
    const r = parseInt(hex.slice(1, 3), 16)
    const g = parseInt(hex.slice(3, 5), 16)
    const b = parseInt(hex.slice(5, 7), 16)
    const lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255
    return lum > 0.58 ? "#0f121b" : "#f3f5ff"
}

function resolveKeyVisual(keyCfg, live, palette, i18n, pluginActions, slotKey) {
    const k = normalizeKey(keyCfg)
    const pal = palette || {}
    const baseBg = k.bgColor || pal.surface || "#181b29"
    const baseFg = pal.text || "#f3f5ff"
    const baseAccent = k.activeColor || pal.accent || "#8552f5"
    const mutedFg = pal.muted || "#98a2bd"
    const info = findActionDef(k.actionType, pluginActions)
    const st = live || {}

    if (k.actionType === "none") {
        const emptyBg = k.bgColor || "#121520"
        const emptyBgImg = k.bgImagePath || ""
        const emptyIcon = k.iconPath === "none" ? "" : (k.iconPath || (emptyBgImg ? "" : (info.defaultIcon || "")))
        return {
            actionType: "none",
            label: k.hideLabel ? "" : k.label,
            sublabel: "",
            badge: "",
            iconPath: emptyIcon,
            bgImagePath: emptyBgImg,
            hideLabel: !!k.hideLabel,
            bg: emptyBg,
            fg: emptyBgImg ? "#f3f5ff" : (k.bgColor ? contrastForeground(emptyBg, mutedFg) : mutedFg),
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
    } else if (k.actionType === "sd_home") {
        if (!label) label = _tr(i18n, "streamdeck.tile.sdHome", null, "Accueil")
        if (st.sdCurrentPageIndex === 0) { active = true; bg = "#251c45"; state = "active" }
    } else if (k.actionType === "sd_back") {
        if (!label) label = _tr(i18n, "streamdeck.tile.sdBack", null, "Retour")
        if (st.sdCanBack) { badge = "←" }
    } else if (k.actionType === "sd_folder") {
        const target = String(k.params.targetPageId || "")
        if (!label) label = k.params.targetPageName ? String(k.params.targetPageName) : _tr(i18n, "streamdeck.tile.sdFolder", null, "Dossier")
        if (target && st.sdCurrentPageId === target) { active = true; badge = "OUVERT"; bg = "#251c45"; state = "active" }
    } else if (k.actionType === "sd_page_indicator") {
        const idx = Number.isInteger(st.sdCurrentPageIndex) ? st.sdCurrentPageIndex : 0
        const total = Number.isInteger(st.sdPageCount) && st.sdPageCount > 0 ? st.sdPageCount : 1
        if (!label) label = (idx + 1) + " / " + total
        sublabel = st.sdCurrentPageName ? String(st.sdCurrentPageName).slice(0, 14) : ""
        badge = "P" + (idx + 1)
    } else if (k.actionType === "sd_profile") {
        const pid = String(k.params.profileId || "")
        if (!label) label = k.params.profileName ? String(k.params.profileName) : _tr(i18n, "streamdeck.tile.sdProfile", null, "Profil")
        if (pid && st.activeProfileId === pid) { active = true; badge = "ACTIF"; bg = "#251c45"; state = "active" }
    } else if (k.actionType === "sd_brightness_up") {
        if (!label) label = _tr(i18n, "streamdeck.tile.brightUp", null, "Lum. +")
        if (Number.isFinite(st.sdBrightness)) badge = Math.round(st.sdBrightness) + "%"
    } else if (k.actionType === "sd_brightness_down") {
        if (!label) label = _tr(i18n, "streamdeck.tile.brightDown", null, "Lum. −")
        if (Number.isFinite(st.sdBrightness)) badge = Math.round(st.sdBrightness) + "%"
    } else if (k.actionType === "sd_brightness_set") {
        const lvl = clampBrightness(k.params.level !== undefined ? k.params.level : 75)
        if (!label) label = k.params.presets ? _tr(i18n, "streamdeck.tile.brightCycle", null, "Luminosité") : (lvl + "%")
        if (Number.isFinite(st.sdBrightness)) {
            badge = Math.round(st.sdBrightness) + "%"
            if (!k.params.presets && Math.round(st.sdBrightness) === lvl) { active = true; bg = "#251c45"; state = "active" }
        }
    } else if (k.actionType === "sd_sleep") {
        const isAll = k.params.allDevices === true
        if (!label) label = isAll
            ? _tr(i18n, "streamdeck.tile.sdSleepAll", null, "Veille tous")
            : _tr(i18n, "streamdeck.tile.sdSleep", null, "Veille")
        if (isAll ? st.sdAllSleeping : st.sdSleeping) { active = true; badge = "ZZZ"; bg = "#0b0d14"; state = "active" }
    } else if (k.actionType === "macro_run") {
        const mid = String(k.params.macroId || "")
        const m = (live.macrosById && mid && live.macrosById[mid]) ? live.macrosById[mid] : null
        const stepsCount = m && Array.isArray(m.steps) ? m.steps.length : 0
        if (!label) label = (m && m.name) ? m.name : String(k.params.macroName || _tr(i18n, "streamdeck.action.macroRun", null, "Macro"))
        if (mid && live.runningMacroId === mid) {
            active = true
            badge = "STOP"
            const cur = Math.max(1, Number(live.runningMacroStep) || 1)
            const tot = Math.max(cur, Number(live.runningMacroTotal) || stepsCount || 1)
            const remMs = Number(live.runningMacroRemainingMs) || 0
            if (remMs > 0) {
                const sec = (remMs / 1000).toFixed(1).replace(".", ",") + " s"
                sublabel = sec + " · " + cur + "/" + tot
            } else {
                sublabel = cur + "/" + tot
            }
        } else {
            sublabel = stepsCount > 0 ? (stepsCount + (stepsCount > 1 ? " étapes" : " étape")) : ""
        }
    } else if (k.actionType === "macro_switch") {
        const mid = String(k.params.macroId || "")
        const m = (live.macrosById && mid && live.macrosById[mid]) ? live.macrosById[mid] : null
        const isB = !!(slotKey && live.switchStates && live.switchStates[slotKey])
        active = isB
        badge = isB ? "ON" : "OFF"
        if (!label) {
            const stateLbl = isB ? (m && m.labelB ? m.labelB : "") : (m && m.labelA ? m.labelA : "")
            label = stateLbl || (m && m.name) || String(k.params.macroName || _tr(i18n, "streamdeck.action.macroSwitch", null, "Macro bascule"))
        }
    } else if (k.actionType === "sd_multi_action") {
        const steps = parseMultiSteps(k.params.stepsJson)
        if (!label) label = _tr(i18n, "streamdeck.tile.multiAction", null, "Multi")
        badge = steps.length > 0 ? (steps.length + "×") : ""
    } else if (k.actionType === "sd_multi_switch") {
        const swMap = st.switchStates || {}
        const isB = !!(slotKey && swMap[slotKey])
        if (!label) label = isB
            ? (k.params.labelB ? String(k.params.labelB) : _tr(i18n, "streamdeck.tile.stateB", null, "État B"))
            : (k.params.labelA ? String(k.params.labelA) : _tr(i18n, "streamdeck.tile.stateA", null, "État A"))
        badge = isB ? "ON" : "OFF"
        if (isB) { active = true; accent = k.activeColor || "#30a46c"; bg = "#133022"; state = "active" }
    } else if (k.actionType === "sd_timer") {
        const timers = st.timers || {}
        const tState = slotKey && timers[slotKey] ? timers[slotKey] : null
        const defSec = Math.max(1, Math.round(Number(k.params.durationSec) || 60))
        const rem = tState ? tState.remaining : defSec
        const running = !!(tState && tState.running)
        const done = !!(tState && tState.done)
        if (!label) label = formatDuration(rem)
        else sublabel = formatDuration(rem)
        if (done) { active = true; badge = "FIN"; accent = "#e5484d"; bg = "#3d1620"; state = "active" }
        else if (running) { active = true; badge = "RUN"; accent = k.activeColor || "#f59e0b"; bg = "#332611"; state = "running" }
        else if (tState && rem < defSec) { badge = "PAUSE" }
    } else if (k.actionType === "sd_clock") {
        const nowMs = st.nowMs || Date.now()
        const timeStr = formatClock(nowMs, !!k.params.showSeconds)
        if (!label) label = timeStr
        else sublabel = timeStr
        if (k.params.showDate) badge = formatShortDate(nowMs)
    } else if (k.actionType === "sd_weather") {
        const rawLat = Number(k.params.lat)
        const rawLon = Number(k.params.lon)
        const lat = Number.isFinite(rawLat) ? Math.round(Math.max(-90, Math.min(90, rawLat)) * 10000) / 10000 : 48.8566
        const lon = Number.isFinite(rawLon) ? Math.round(Math.max(-180, Math.min(180, rawLon)) * 10000) / 10000 : 2.3522
        const units = k.params.units === "imperial" ? "imperial" : "metric"
        const city = String(k.params.cityName || "Paris").trim()
        const wKey = String(lat) + "," + String(lon) + "|" + units
        const forecasts = st.weatherForecasts || {}
        const fc = forecasts[wKey]
        const showCity = k.params.showCity !== false
        const showMinMax = !!k.params.showMinMax
        if (fc && fc.ok && fc.current) {
            const tempNum = Math.round(Number(fc.current.temp))
            const tempStr = Number.isFinite(tempNum) ? (String(tempNum) + (units === "imperial" ? "°F" : "°C")) : "--°"
            if (!label) {
                label = tempStr
                if (showCity && city) sublabel = city.slice(0, 14)
            } else {
                sublabel = tempStr
            }
            if (showMinMax && Array.isArray(fc.daily) && fc.daily.length > 0 && fc.daily[0]) {
                const mn = Math.round(Number(fc.daily[0].min))
                const mx = Math.round(Number(fc.daily[0].max))
                if (Number.isFinite(mn) && Number.isFinite(mx)) badge = String(mn) + "°/" + String(mx) + "°"
            }
            const code = Number(fc.current.code) || 0
            if (!k.activeColor) {
                if (code === 0) accent = "#f59e0b"
                else if (code >= 95) accent = "#a855f7"
                else if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) accent = "#38bdf8"
                else if ((code >= 71 && code <= 77) || code === 85 || code === 86) accent = "#93c5fd"
                else accent = "#38bdf8"
            }
            if (!k.bgColor) {
                if (code === 0) bg = "#2b2110"
                else if (code >= 95) bg = "#261736"
                else if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) bg = "#102436"
                else bg = "#142030"
            }
        } else {
            if (!label) label = "--°"
            if (showCity && city && !sublabel) sublabel = city.slice(0, 14)
        }
    } else if (k.actionType === "sd_separator") {
        if (!label) label = "—"
        bg = k.bgColor || "#121520"
        fg = mutedFg
        state = "idle"
    } else if (k.actionType === "sys_hotkey") {
        if (!label) label = k.params.keys ? String(k.params.keys).slice(0, 14) : _tr(i18n, "streamdeck.tile.hotkey", null, "Raccourci")
    } else if (k.actionType === "sys_hotkey_switch") {
        const swMap = st.switchStates || {}
        const isB = !!(slotKey && swMap[slotKey])
        if (!label) label = isB
            ? (k.params.labelB ? String(k.params.labelB) : (k.params.keysB ? String(k.params.keysB).slice(0, 14) : "B"))
            : (k.params.labelA ? String(k.params.labelA) : (k.params.keysA ? String(k.params.keysA).slice(0, 14) : "A"))
        badge = isB ? "B" : "A"
        if (isB) { active = true; accent = k.activeColor || "#30a46c"; bg = "#133022"; state = "active" }
    } else if (k.actionType === "sys_text") {
        if (!label) label = k.params.text ? String(k.params.text).slice(0, 14) : _tr(i18n, "streamdeck.tile.text", null, "Texte")
    } else if (k.actionType === "sys_open") {
        if (!label) label = k.params.target ? String(k.params.target).split("/").pop().slice(0, 14) : _tr(i18n, "streamdeck.tile.open", null, "Ouvrir")
    } else if (k.actionType === "sys_url") {
        if (!label) {
            const u = String(k.params.url || "").replace(/^https?:\/\//i, "").split("/")[0]
            label = u ? u.slice(0, 14) : _tr(i18n, "streamdeck.tile.url", null, "Web")
        }
    } else if (k.actionType === "sys_command") {
        if (!label) label = k.params.command ? String(k.params.command).split(/\s+/)[0].slice(0, 14) : _tr(i18n, "streamdeck.tile.command", null, "Cmd")
    } else if (info && info.isPlugin) {
        const cmd = info.serviceCommand || ""
        const obs = st.obs || {}
        if (!label) label = info.labelKey ? _tr(i18n, info.labelKey, null, info.fallback || k.actionType) : (info.fallback || k.actionType)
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
        } else if (cmd.indexOf("camera.") === 0) {
            const cams = Array.isArray(st.cameras) ? st.cameras : []
            const reqCid = String(k.params.cameraId || "")
            let cam = null
            for (let ci = 0; ci < cams.length; ++ci) {
                if (cams[ci] && (reqCid ? cams[ci].id === reqCid : cams[ci].online)) { cam = cams[ci]; break }
            }
            if (!cam && cams.length > 0 && !reqCid) cam = cams[0]
            if (!cam || !cam.online) {
                badge = "OFF"
                state = "disconnected"
            } else {
                const cst = cam.state || {}
                if (cmd === "camera.toggle_tracking") {
                    if (cst.tracking) { active = true; badge = "ON"; accent = k.activeColor || "#30a46c"; bg = "#133022"; state = "active" }
                    else { badge = "OFF" }
                } else if (cmd === "camera.toggle_privacy") {
                    if (cst.privacy) { active = true; badge = "PRIV"; accent = "#e5484d"; bg = "#3d1620"; state = "active" }
                    else { badge = "OFF" }
                } else if (cmd === "camera.toggle_gestures") {
                    if (cst.gesturesEnabled) { active = true; badge = "ON"; accent = k.activeColor || "#30a46c"; bg = "#133022"; state = "active" }
                    else { badge = "OFF" }
                } else if (cmd === "camera.cycle_tracking_speed") {
                    const spd = String(cst.trackingSpeed || "normal")
                    const spdLabel = spd === "slow" ? _tr(i18n, "camera.xu.speedSlow", null, "Lent")
                        : spd === "fast" ? _tr(i18n, "camera.xu.speedFast", null, "Rapide")
                        : _tr(i18n, "camera.xu.speedNormal", null, "Normal")
                    if (!k.label) label = spdLabel
                    badge = spd === "slow" ? "1×" : (spd === "fast" ? "3×" : "2×")
                    if (cst.tracking) { active = true; accent = k.activeColor || "#30a46c"; bg = "#133022"; state = "active" }
                } else if (cmd === "camera.cycle_framing") {
                    const fr = String(cst.framing || "half_body")
                    const frLabel = fr === "head" ? _tr(i18n, "camera.framing.head", null, "Tête")
                        : fr === "full_body" ? _tr(i18n, "camera.framing.fullBody", null, "Corps entier")
                        : _tr(i18n, "camera.framing.halfBody", null, "Buste")
                    if (!k.label) label = frLabel
                    badge = fr === "head" ? "HEAD" : (fr === "full_body" ? "FULL" : "HALF")
                    if (cst.tracking) { active = true; accent = k.activeColor || "#30a46c"; bg = "#133022"; state = "active" }
                } else if (cmd === "camera.set_mode") {
                    const targetMode = String(k.params.mode || "cycle").trim().toLowerCase()
                    const curMode = (cst.mode === "tracking" || !cst.mode) ? "normal" : String(cst.mode)
                    const modeTitle = m => m === "deskview" ? _tr(i18n, "camera.mode.deskview", null, "DeskView")
                        : m === "whiteboard" ? _tr(i18n, "camera.mode.whiteboard", null, "Whiteboard")
                        : m === "overhead" ? _tr(i18n, "camera.mode.overhead", null, "Overhead")
                        : _tr(i18n, "camera.mode.normal", null, "Normal")
                    if (!targetMode || targetMode === "cycle") {
                        if (!k.label) label = modeTitle(curMode)
                        badge = curMode === "normal" ? "CYCLE" : curMode.slice(0, 4).toUpperCase()
                        if (curMode !== "normal") { active = true; accent = k.activeColor || "#30a46c"; bg = "#133022"; state = "active" }
                    } else {
                        if (!k.label) label = modeTitle(targetMode)
                        if (curMode === targetMode) { active = true; badge = "ON"; accent = k.activeColor || "#30a46c"; bg = "#133022"; state = "active" }
                    }
                } else if (cmd === "camera.recall_preset" || cmd === "camera.save_preset") {
                    const pid = String(k.params.presetId || "")
                    const ps = Array.isArray(cam.presets) ? cam.presets : []
                    const foundP = ps.find(x => x && (x.id === pid || x.name === pid))
                    if (!k.label && foundP) label = foundP.name
                    if (cmd === "camera.save_preset") badge = "SAVE"
                } else if (cmd === "camera.release_preview") {
                    if (cam.status === "preview") { active = true; badge = "LIVE"; accent = "#f59e0b"; bg = "#332611"; state = "active" }
                    else { badge = cam.status === "busy" ? "OBS" : "OK" }
                }
            }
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

    // Apply user active background color to the entire key when active
    if (active && k.activeColor) {
        bg = k.activeColor
    }

    // Resolve background image (active falls back to idle)
    const resolvedBgImage = active ? (k.activeBgImagePath || k.bgImagePath) : k.bgImagePath

    // Resolve icon: explicit choice wins; "none" hides; default action icon auto-hidden when bgImage is set
    const explicitIcon = active ? (k.activeIconPath || k.iconPath) : k.iconPath
    let resolvedIcon = ""
    if (explicitIcon === "none") {
        resolvedIcon = ""
    } else if (explicitIcon) {
        resolvedIcon = explicitIcon
    } else if (!resolvedBgImage) {
        resolvedIcon = info.defaultIcon || ""
    }

    // Contrast foreground against solid background (or light text over dark bottom scrim on images)
    if (resolvedBgImage) {
        fg = "#f3f5ff"
    } else if (k.bgColor || (active && k.activeColor)) {
        fg = contrastForeground(bg, baseFg)
    }

    if (k.hideLabel) {
        label = ""
        sublabel = ""
    }

    return {
        actionType: k.actionType,
        label: label,
        sublabel: sublabel,
        badge: badge,
        iconPath: resolvedIcon,
        bgImagePath: resolvedBgImage,
        hideLabel: !!k.hideLabel,
        bg: bg,
        fg: fg,
        accent: accent,
        state: state,
        active: active
    }
}

function resolveDialVisual(dialCfg, live, palette, i18n) {
    const d = normalizeDial(dialCfg)
    const pal = palette || {}
    const st = live || {}
    const accent = d.accentColor || pal.accent || "#8552f5"
    const fg = pal.text || "#f3f5ff"
    const muted = pal.muted || "#98a2bd"
    if (d.actionType === "none") {
        return { actionType: "none", title: d.label || "—", valueText: "", badge: "", fraction: -1, accent: accent, fg: muted, active: false, muted: false }
    }
    let title = d.label
    let valueText = ""
    let badge = ""
    let fraction = -1
    let active = false
    let isMuted = false
    let barAccent = accent

    if (d.actionType === "audio_volume") {
        const key = String(d.params.nodeKey || "")
        if (!title) title = d.params.nodeLabel ? String(d.params.nodeLabel).split("·").pop().trim() : _tr(i18n, "streamdeck.tile.audio", null, "Audio")
        const volMap = st.audioVolumeByKey || {}
        const muteMap = st.audioMutedByKey || {}
        const mutedVal = !!(key && muteMap[key])
        isMuted = mutedVal
        if (key && Number.isFinite(volMap[key])) {
            const pct = Math.max(0, Math.min(150, Math.round(volMap[key] * 100)))
            fraction = Math.max(0, Math.min(1, pct / 100))
            valueText = pct + "%"
        }
        if (mutedVal) { badge = "MUTE"; barAccent = "#e5484d"; active = true }
    } else if (d.actionType === "obs_input_volume") {
        const inp = String(d.params.inputName || "")
        if (!title) title = inp || "OBS Audio"
        const obs = st.obs || {}
        if (!obs.obs_connected) { badge = "OFF" }
        else { valueText = "dB"; active = true }
    } else if (d.actionType === "sd_brightness") {
        if (!title) title = _tr(i18n, "streamdeck.brightness", null, "Luminosité")
        const br = Number.isFinite(st.sdBrightness) ? clampBrightness(st.sdBrightness) : 75
        fraction = br / 100
        valueText = br + "%"
        if (st.sdSleeping) { badge = "ZZZ"; active = true }
    } else if (d.actionType === "sd_page_step") {
        const idx = Number.isInteger(st.sdCurrentPageIndex) ? st.sdCurrentPageIndex : 0
        const total = Number.isInteger(st.sdPageCount) && st.sdPageCount > 0 ? st.sdPageCount : 1
        if (!title) title = st.sdCurrentPageName || _tr(i18n, "streamdeck.tile.sdPage", null, "Page")
        valueText = (idx + 1) + " / " + total
        fraction = total > 1 ? idx / (total - 1) : 1
    } else if (d.actionType === "deck_page_step") {
        if (!title) title = "Deck"
        valueText = st.overviewOpen ? "OVERVIEW" : _tr(i18n, "streamdeck.tile.deckPage", null, "Page")
        if (st.overviewOpen) active = true
    } else if (d.actionType === "music_volume_track") {
        if (!title) title = st.musicTrackTitle ? String(st.musicTrackTitle).slice(0, 16) : _tr(i18n, "streamdeck.cat.music", null, "Musique")
        badge = st.musicPlaying ? "PLAY" : "PAUSE"
        active = !!st.musicPlaying
    } else if (d.actionType === "camera_pan" || d.actionType === "camera_tilt" || d.actionType === "camera_zoom") {
        const axis = d.actionType.slice(7) // "pan" | "tilt" | "zoom"
        const cams = Array.isArray(st.cameras) ? st.cameras : []
        const reqCid = String(d.params.cameraId || "")
        let cam = null
        for (let ci = 0; ci < cams.length; ++ci) {
            if (cams[ci] && (reqCid ? cams[ci].id === reqCid : cams[ci].online)) { cam = cams[ci]; break }
        }
        if (!title) title = axis === "pan" ? _tr(i18n, "camera.axis.pan", null, "Pan")
            : (axis === "tilt" ? _tr(i18n, "camera.axis.tilt", null, "Tilt") : _tr(i18n, "widget.cameraControl.zoom", null, "Zoom"))
        if (!cam || !cam.online) {
            badge = "OFF"
        } else {
            const cst = cam.state || {}
            const cinfo = cam.controls && cam.controls[axis] ? cam.controls[axis] : null
            const rawVal = Number(cst[axis] || 0)
            if (cinfo && Number(cinfo.max) > Number(cinfo.min)) {
                const lo = Number(cinfo.min)
                const hi = Number(cinfo.max)
                fraction = Math.max(0, Math.min(1, (rawVal - lo) / (hi - lo)))
                if (lo < 0 && hi > 0) {
                    const pct = Math.round((rawVal / Math.max(Math.abs(lo), Math.abs(hi))) * 100)
                    valueText = (pct > 0 ? "+" : "") + pct + "%"
                } else {
                    valueText = Math.round(fraction * 100) + "%"
                }
            } else {
                valueText = String(Math.round(rawVal))
            }
            if (cst.tracking) { badge = "AI"; active = true }
            else if (cst.privacy) { badge = "PRIV"; barAccent = "#e5484d"; active = true }
        }
    }

    return {
        actionType: d.actionType,
        title: String(title || "").slice(0, 18),
        valueText: valueText,
        badge: badge,
        fraction: fraction,
        accent: barAccent,
        fg: fg,
        active: active,
        muted: isMuted
    }
}
