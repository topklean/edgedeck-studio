.pragma library

var CREATION_GROUPS = [
    { id: "Twitch", label: "Twitch", groups: ["Twitch"] },
    { id: "Streaming", label: "Streaming", groups: ["Streaming"] },
    { id: "OBS", label: "OBS", groups: ["OBS"] },
    { id: "Caméra", label: "Caméra", groups: ["Caméra"] },
    { id: "Audio", label: "Audio", groups: ["Audio"] },
    { id: "Multimédia", label: "Multimédia", groups: ["Multimédia"] },
    { id: "Utilitaires", label: "Utilitaires", groups: ["Utilitaires"] }
];

var MONITORING_GROUPS = [
    { id: "summary", label: "Synthèse", groups: ["Système", "Monitoring"] },
    { id: "CPU", label: "CPU", groups: ["CPU"] },
    { id: "RAM", label: "RAM", groups: ["RAM"] },
    { id: "GPU", label: "GPU", groups: ["GPU"] },
    { id: "Stockage", label: "Stockage", groups: ["Stockage"] },
    { id: "Réseau", label: "Réseau", groups: ["Réseau"] },
    { id: "Matériel", label: "Matériel", groups: ["Matériel"] },
    { id: "Linux", label: "Linux", groups: ["Linux"] }
];

var STYLE_LABELS = {
    line: "Courbe",
    area: "Aire",
    bar: "Barre",
    bars: "Barres",
    ring: "Anneau",
    gauge: "Jauge",
    number: "Valeur",
    table: "Tableau",
    status: "État"
};

var OBS_SUBGROUPS = [
    { id: "obs_scenes",    labelKey: "catalog.obsSub.scenes",    label: "Scènes & Mode Studio",     icon: "icons/pages/obs.svg" },
    { id: "obs_sources",   labelKey: "catalog.obsSub.sources",   label: "Sources & Filtres",        icon: "icons/actions/sliders.svg" },
    { id: "obs_broadcast", labelKey: "catalog.obsSub.broadcast", label: "Direct, Capture & Replay", icon: "icons/pages/stream.svg" },
    { id: "obs_audio",     labelKey: "catalog.obsSub.audio",     label: "Audio & Média",            icon: "icons/pages/audio.svg" },
    { id: "obs_tools",     labelKey: "catalog.obsSub.tools",     label: "Configuration & Outils",   icon: "icons/pages/settings.svg" }
];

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
};

function obsSubgroupId(kind) {
    if (!kind) return "obs_tools";
    const raw = String(kind);
    const key = raw.indexOf("plugin_action::") === 0 ? raw.slice("plugin_action::".length) : raw;
    return OBS_SUBGROUP_BY_ID[key] || "obs_tools";
}

function obsSubgroupDef(subId) {
    for (let i = 0; i < OBS_SUBGROUPS.length; ++i) {
        if (OBS_SUBGROUPS[i].id === subId) return OBS_SUBGROUPS[i];
    }
    return OBS_SUBGROUPS[OBS_SUBGROUPS.length - 1];
}

function obsSubgroupLabel(kind, t) {
    const def = obsSubgroupDef(obsSubgroupId(kind));
    return _tr(t, def.labelKey, null, def.label);
}

function normalizeSearch(value) {
    if (!value) return "";
    let s = String(value).trim().toLowerCase();
    if (typeof s.normalize === "function")
        s = s.normalize("NFD").replace(/[\u0300-\u036f]/g, "");
    return s;
}

function brandIcon(kind) {
    if (["favorites", "twitch_favorites", "twitch", "chat", "viewers", "peak", "average", "duration", "streamtitle"].indexOf(kind) >= 0)
        return "icons/brands/twitch.svg";
    if (["obs_scene", "obs_scene_grid", "obs_source", "obs_source_show", "obs_source_hide", "obs_filter_show", "obs_filter_hide", "obs_filter_toggle", "obs_macro", "stream_status"].indexOf(kind) >= 0
        || (typeof kind === "string" && kind.indexOf("plugin_action::obs_actions.") === 0))
        return "icons/brands/obs.svg";
    if (kind === "packages_updates")
        return "icons/brands/archlinux.svg";
    if (["service_state", "services_failed", "journal_errors"].indexOf(kind) >= 0)
        return "icons/brands/systemd.svg";
    return "";
}

function categoryIconInfo(group) {
    switch (group) {
    case "Tout":
    case "":
        return { path: "icons/categories/all.svg", brand: false };
    case "Synthèse":
    case "summary":
    case "Monitoring":
        return { path: "icons/categories/monitoring.svg", brand: false };
    case "CPU": return { path: "icons/categories/cpu.svg", brand: false };
    case "RAM": return { path: "icons/categories/ram.svg", brand: false };
    case "GPU": return { path: "icons/categories/gpu.svg", brand: false };
    case "Stockage": return { path: "icons/categories/storage.svg", brand: false };
    case "Réseau": return { path: "icons/categories/network.svg", brand: false };
    case "Matériel": return { path: "icons/categories/hardware.svg", brand: false };
    case "Linux": return { path: "icons/categories/linux.svg", brand: false };
    case "Système": return { path: "icons/categories/system.svg", brand: false };
    case "Audio": return { path: "icons/categories/audio.svg", brand: false };
    case "Twitch": return { path: "icons/brands/twitch.svg", brand: true };
    case "Streaming": return { path: "icons/categories/streaming.svg", brand: false };
    case "OBS": return { path: "icons/brands/obs.svg", brand: true };
    case "Caméra": return { path: "icons/pages/video.svg", brand: false };
    case "Multimédia": return { path: "icons/categories/media.svg", brand: false };
    case "Utilitaires": return { path: "icons/categories/utilities.svg", brand: false };
    default: return { path: "icons/categories/utilities.svg", brand: false };
    }
}

function isFullPage(spec) {
    return !!spec && Number(spec.w) >= 60 && Number(spec.h) >= 16;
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

function categoryLabel(idOrGroup, fallback, t) {
    const raw = idOrGroup === undefined || idOrGroup === null ? "" : String(idOrGroup);
    const key = (raw === "" || raw === "Tout") ? "catalog.cat.all" : ("catalog.cat." + raw);
    const fb = fallback !== undefined ? String(fallback) : (raw || "Tout");
    return _tr(t, key, null, fb);
}

function widgetName(spec, t) {
    if (!spec) return "";
    const fb = spec.name || spec.kind || "";
    return spec.kind ? _tr(t, "catalog.widget." + spec.kind, null, fb) : fb;
}

function unitLabel(unit, t) {
    if (!unit) return "";
    const u = String(unit);
    if (u === "Gio" || u === "Mio" || u === "Mo/s") return _tr(t, "catalog.unit." + u, null, u);
    return u;
}

function styleLabel(spec, t) {
    if (!spec) return "";
    if (spec.defaultStyle && STYLE_LABELS[spec.defaultStyle])
        return _tr(t, "catalog.style." + spec.defaultStyle, null, STYLE_LABELS[spec.defaultStyle]);
    if (spec.backdrop) return _tr(t, "catalog.style.backdrop", null, "Arrière-plan");
    if (isFullPage(spec)) return _tr(t, "catalog.style.fullPage", null, "Pleine page");
    if (spec.summary) return _tr(t, "catalog.style.summary", null, "Synthèse");
    if (spec.media) return _tr(t, "catalog.style.media", null, "Contrôle média");
    if (spec.group === "OBS") return _tr(t, "catalog.style.obsAction", null, "Action OBS");
    if (spec.kind === "camera_control") return _tr(t, "catalog.style.cameraControl", null, "Caméra PTZ");
    if (spec.kind === "camera_image") return _tr(t, "catalog.style.cameraImage", null, "Image V4L2");
    if (spec.kind === "weather") return _tr(t, "catalog.style.weather", null, "Météo");
    if (spec.kind === "streamdeck_pad") return _tr(t, "catalog.style.streamDeckPad", null, "Stream Deck virtuel");
    if (spec.group === "Caméra") return _tr(t, "catalog.style.cameraAction", null, "Action caméra");
    if (spec.kind === "audio") return _tr(t, "catalog.style.audio", null, "Mixeur");
    if (spec.kind === "audio_waveform") return _tr(t, "catalog.style.audioWaveform", null, "Visualiseur");
    if (spec.kind === "music_player") return _tr(t, "catalog.style.musicPlayer", null, "Lecteur audio");
    if (spec.kind === "twitch_favorites") return _tr(t, "catalog.style.twitchFavorites", null, "Liste favoris");
    if (spec.kind === "stream_status") return _tr(t, "catalog.style.streamStatus", null, "Statut live");
    if (spec.kind === "chat") return _tr(t, "catalog.style.chat", null, "Chat live");
    return "";
}

function matchesSearch(spec, normalizedQuery, t) {
    if (!normalizedQuery) return true;
    if (!spec) return false;
    const locName = t ? widgetName(spec, t) : "";
    const locGroup = t && spec.group ? categoryLabel(spec.group, spec.group, t) : "";
    const locStyle = t ? styleLabel(spec, t) : "";
    const locUnit = t && spec.unit ? unitLabel(spec.unit, t) : "";
    const haystack = normalizeSearch(
        (spec.name || "") + " " +
        locName + " " +
        (spec.group || "") + " " +
        locGroup + " " +
        (spec.kind || "") + " " +
        styleLabel(spec, null) + " " +
        locStyle + " " +
        (spec.unit || "") + " " +
        locUnit
    );
    const terms = normalizedQuery.split(/\s+/).filter(Boolean);
    for (let i = 0; i < terms.length; ++i) {
        if (haystack.indexOf(terms[i]) < 0) return false;
    }
    return true;
}

function orderedCategoryDefs(catalog) {
    const list = Array.isArray(catalog) ? catalog : [];
    const presentGroups = Object.create(null);
    const groupOrder = [];
    for (let i = 0; i < list.length; ++i) {
        const g = list[i] && list[i].group ? String(list[i].group) : "";
        if (g && !presentGroups[g]) {
            presentGroups[g] = true;
            groupOrder.push(g);
        }
    }

    const claimed = Object.create(null);
    const creation = [];
    for (let i = 0; i < CREATION_GROUPS.length; ++i) {
        const def = CREATION_GROUPS[i];
        const active = def.groups.filter(g => !!presentGroups[g]);
        if (active.length > 0) {
            creation.push({ id: def.id, label: def.label, groups: active, block: "creation" });
            active.forEach(g => { claimed[g] = true; });
        }
    }

    const monitoring = [];
    for (let i = 0; i < MONITORING_GROUPS.length; ++i) {
        const def = MONITORING_GROUPS[i];
        const active = def.groups.filter(g => !!presentGroups[g]);
        if (active.length > 0) {
            monitoring.push({ id: def.id, label: def.label, groups: active, block: "monitoring" });
            active.forEach(g => { claimed[g] = true; });
        }
    }

    // Preserve any future/unlisted catalog group in the Creation block so nothing is ever hidden.
    for (let i = 0; i < groupOrder.length; ++i) {
        const g = groupOrder[i];
        if (!claimed[g])
            creation.push({ id: g, label: g, groups: [g], block: "creation" });
    }

    return { creation: creation, monitoring: monitoring };
}

function buildRailEntries(catalog, searchQuery, t) {
    const list = Array.isArray(catalog) ? catalog : [];
    const query = normalizeSearch(searchQuery);
    const defs = orderedCategoryDefs(list);

    const totalByGroup = Object.create(null);
    const matchByGroup = Object.create(null);
    let totalMatches = 0;

    for (let i = 0; i < list.length; ++i) {
        const item = list[i];
        if (!item || !item.group) continue;
        const g = item.group;
        totalByGroup[g] = (totalByGroup[g] || 0) + 1;
        if (matchesSearch(item, query, t)) {
            matchByGroup[g] = (matchByGroup[g] || 0) + 1;
            totalMatches++;
        }
    }

    const allInfo = categoryIconInfo("Tout");
    const allLabel = categoryLabel("all", "Tout", t);
    const entries = [{
        id: "",
        name: "",
        label: allLabel,
        fullLabel: allLabel + " (" + list.length + ")",
        block: "all",
        groups: null,
        count: list.length,
        matchCount: totalMatches,
        icon: allInfo.path,
        brand: allInfo.brand
    }];

    function pushBlock(defsList) {
        let blockTotal = 0;
        let blockMatches = 0;
        const rows = [];
        for (let i = 0; i < defsList.length; ++i) {
            const def = defsList[i];
            let count = 0;
            let mCount = 0;
            for (let j = 0; j < def.groups.length; ++j) {
                count += totalByGroup[def.groups[j]] || 0;
                mCount += matchByGroup[def.groups[j]] || 0;
            }
            blockTotal += count;
            blockMatches += mCount;
            const info = categoryIconInfo(def.id);
            const locLabel = categoryLabel(def.id, def.label, t);
            rows.push({
                id: def.id,
                name: def.id,
                label: locLabel,
                fullLabel: locLabel + " (" + count + ")",
                block: def.block,
                groups: def.groups,
                count: count,
                matchCount: mCount,
                icon: info.path,
                brand: info.brand
            });
        }
        return { rows: rows, total: blockTotal, matches: blockMatches };
    }

    const creationBlock = pushBlock(defs.creation);
    const monitoringBlock = pushBlock(defs.monitoring);

    return {
        all: entries[0],
        creation: creationBlock.rows,
        creationCount: creationBlock.total,
        creationMatches: creationBlock.matches,
        monitoring: monitoringBlock.rows,
        monitoringCount: monitoringBlock.total,
        monitoringMatches: monitoringBlock.matches,
        flat: entries.concat(creationBlock.rows).concat(monitoringBlock.rows)
    };
}

function buildSections(catalog, selectedCategoryId, searchQuery, t) {
    const list = Array.isArray(catalog) ? catalog : [];
    const query = normalizeSearch(searchQuery);
    const defs = orderedCategoryDefs(list);
    const ordered = defs.creation.concat(defs.monitoring);
    const selected = selectedCategoryId ? String(selectedCategoryId) : "";
    const sections = [];

    for (let i = 0; i < ordered.length; ++i) {
        const def = ordered[i];
        if (selected && def.id !== selected && def.groups.indexOf(selected) < 0)
            continue;
        const items = [];
        // Preserve group ordering inside merged sections (e.g. Système before Monitoring in Synthèse).
        for (let gIdx = 0; gIdx < def.groups.length; ++gIdx) {
            const targetGroup = def.groups[gIdx];
            for (let j = 0; j < list.length; ++j) {
                const item = list[j];
                if (!item || item.group !== targetGroup) continue;
                if (!matchesSearch(item, query, t)) continue;
                items.push(item);
            }
        }
        if (items.length > 0) {
            if (def.id === "OBS") {
                const buckets = Object.create(null);
                for (let b = 0; b < OBS_SUBGROUPS.length; ++b) buckets[OBS_SUBGROUPS[b].id] = [];
                for (let k = 0; k < items.length; ++k) {
                    const subId = obsSubgroupId(items[k].kind);
                    buckets[subId].push(items[k]);
                }
                if (selected === "OBS") {
                    for (let b = 0; b < OBS_SUBGROUPS.length; ++b) {
                        const sub = OBS_SUBGROUPS[b];
                        const subItems = buckets[sub.id];
                        if (!subItems || subItems.length === 0) continue;
                        sections.push({
                            id: sub.id,
                            title: _tr(t, sub.labelKey, null, sub.label),
                            block: def.block,
                            icon: sub.icon,
                            brand: false,
                            isSubgroup: true,
                            count: subItems.length,
                            items: subItems
                        });
                    }
                    continue;
                }
                const orderedObs = [];
                for (let b = 0; b < OBS_SUBGROUPS.length; ++b) {
                    const subItems = buckets[OBS_SUBGROUPS[b].id];
                    for (let k = 0; k < subItems.length; ++k) orderedObs.push(subItems[k]);
                }
                const info = categoryIconInfo(def.id);
                sections.push({
                    id: def.id,
                    title: categoryLabel(def.id, def.label, t),
                    block: def.block,
                    icon: info.path,
                    brand: info.brand,
                    count: orderedObs.length,
                    items: orderedObs
                });
                continue;
            }
            const info = categoryIconInfo(def.id);
            sections.push({
                id: def.id,
                title: categoryLabel(def.id, def.label, t),
                block: def.block,
                icon: info.path,
                brand: info.brand,
                count: items.length,
                items: items
            });
        }
    }
    return sections;
}

function describeWidget(spec, singleCategorySelected, t) {
    if (!spec) {
        return {
            displayName: "",
            iconPath: "",
            isBrand: false,
            subtitle: "",
            sizeText: "",
            tagText: "",
            isFullPage: false,
            isBackdrop: false,
            isSingle: false,
            tooltip: ""
        };
    }
    const displayName = widgetName(spec, t);
    const groupLabel = spec.group ? categoryLabel(spec.group, spec.group, t) : "";
    const brand = brandIcon(spec.kind);
    const catInfo = categoryIconInfo(spec.group);
    const iconPath = brand || catInfo.path;
    const isBrand = brand.length > 0 || catInfo.brand;
    const style = styleLabel(spec, t);
    const unit = spec.unit ? unitLabel(spec.unit, t) : "";
    const full = isFullPage(spec);
    const backdrop = !!spec.backdrop;
    const single = !!spec.single;
    const sizeText = (spec.w || 0) + "×" + (spec.h || 0);
    const tagText = backdrop
        ? _tr(t, "catalog.tag.backdrop", null, "Fond")
        : full
            ? _tr(t, "catalog.tag.full", null, "Plein")
            : sizeText;

    let subtitle = "";
    if (singleCategorySelected) {
        if (style && unit) subtitle = style + " · " + unit;
        else if (style) subtitle = style;
        else if (unit) subtitle = unit;
        else subtitle = groupLabel;
    } else {
        if (style) subtitle = groupLabel + " · " + style;
        else subtitle = groupLabel;
    }

    const parts = [displayName || spec.kind];
    if (groupLabel) parts.push(groupLabel);
    if (style) parts.push(unit ? (style + " (" + unit + ")") : style);
    const minText = spec.mw && spec.mh ? (spec.mw + "×" + spec.mh) : "";
    parts.push(minText
        ? _tr(t, "catalog.tooltip.sizeMin", { size: sizeText, min: minText }, "Taille " + sizeText + " (min " + minText + ")")
        : _tr(t, "catalog.tooltip.size", { size: sizeText }, "Taille " + sizeText));
    if (backdrop) parts.push(_tr(t, "catalog.style.backdrop", null, "Arrière-plan"));
    if (single) parts.push(_tr(t, "catalog.tooltip.single", null, "Instance unique"));

    return {
        displayName: displayName,
        iconPath: iconPath,
        isBrand: isBrand,
        subtitle: subtitle,
        sizeText: sizeText,
        tagText: tagText,
        isFullPage: full,
        isBackdrop: backdrop,
        isSingle: single,
        tooltip: parts.join(" · ")
    };
}

function clampCanvasRatio(value) {
    const num = Number(value);
    if (!isFinite(num)) return 0.43;
    return Math.max(0.22, Math.min(0.75, num));
}

// ---------------------------------------------------------------------------
// Consolidated Widget Gallery (Combinaison C: Essentials + 6 families +
// 7 configurable Monitoring Sensor cards instead of 94 raw probes).
// ---------------------------------------------------------------------------

var MONITOR_SENSOR_FAMILIES = [
    { group: "CPU",      defaultKind: "cpu",         labelKey: "studio.gallery.sensorCpu",      fallback: "Sonde CPU" },
    { group: "GPU",      defaultKind: "gpu",         labelKey: "studio.gallery.sensorGpu",      fallback: "Sonde GPU" },
    { group: "RAM",      defaultKind: "ram",         labelKey: "studio.gallery.sensorRam",      fallback: "Sonde RAM" },
    { group: "Stockage", defaultKind: "disk",        labelKey: "studio.gallery.sensorStorage",  fallback: "Sonde Stockage" },
    { group: "Réseau",   defaultKind: "rx",          labelKey: "studio.gallery.sensorNetwork",  fallback: "Sonde Réseau" },
    { group: "Matériel", defaultKind: "sensor_temp", labelKey: "studio.gallery.sensorHardware", fallback: "Sonde Matériel" },
    { group: "Linux",    defaultKind: "uptime",      labelKey: "studio.gallery.sensorLinux",    fallback: "Sonde Linux" }
];

var ESSENTIAL_WIDGET_KINDS = [
    "clock",
    "weather",
    "music_player",
    "audio",
    "system",
    "cpu",
    "gpu",
    "ram",
    "disk",
    "rx",
    "favorites",
    "chat",
    "obs_scene",
    "camera_control",
    "streamdeck_pad",
    "plugin_action::sys_command"
];

var GALLERY_CATEGORIES = [
    {
        id: "essentials",
        labelKey: "studio.gallery.catEssentials",
        fallback: "Essentiels",
        descKey: "studio.gallery.descEssentials",
        descFallback: "Les widgets les plus utilisés pour démarrer rapidement.",
        icon: "icons/categories/all.svg",
        brand: false
    },
    {
        id: "streaming",
        labelKey: "studio.gallery.catStreaming",
        fallback: "Streaming & OBS",
        descKey: "studio.gallery.descStreaming",
        descFallback: "Contrôle OBS Studio, scènes, sources, chat et statistiques Twitch.",
        icon: "icons/categories/streaming.svg",
        brand: false,
        groups: ["Twitch", "Streaming", "OBS"]
    },
    {
        id: "media",
        labelKey: "studio.gallery.catMedia",
        fallback: "Audio & Média",
        descKey: "studio.gallery.descMedia",
        descFallback: "Mixeur PipeWire, waveform, lecteur de musique et contrôles multimédia.",
        icon: "icons/categories/audio.svg",
        brand: false,
        groups: ["Audio", "Multimédia"]
    },
    {
        id: "monitoring",
        labelKey: "studio.gallery.catMonitoring",
        fallback: "Monitoring PC",
        descKey: "studio.gallery.descMonitoring",
        descFallback: "Posez une sonde puis choisissez sa métrique précise dans l’inspecteur à droite.",
        icon: "icons/categories/monitoring.svg",
        brand: false,
        groups: ["Système", "Monitoring", "CPU", "RAM", "GPU", "Stockage", "Réseau", "Matériel", "Linux"]
    },
    {
        id: "camera",
        labelKey: "studio.gallery.catCamera",
        fallback: "Caméra",
        descKey: "studio.gallery.descCamera",
        descFallback: "Contrôle PTZ, image, suivi IA et préréglages de votre caméra.",
        icon: "icons/categories/camera.svg",
        brand: false,
        groups: ["Caméra"]
    },
    {
        id: "utilities",
        labelKey: "studio.gallery.catUtilities",
        fallback: "Utilitaires & Applis",
        descKey: "studio.gallery.descUtilities",
        descFallback: "Horloge, météo, lancement d’applications, raccourcis et Stream Deck virtuel.",
        icon: "icons/categories/utilities.svg",
        brand: false,
        groups: ["Utilitaires"]
    }
];

var TEXT_MONITOR_KINDS = {
    hostname: true,
    kernel: true,
    distro: true,
    local_ip: true,
    wifi_ssid: true
};

function isKindUnsupportedOnOs(kind, capabilities) {
    if (!kind || !capabilities || typeof capabilities !== "object") return false;
    const map = capabilities.metrics;
    if (!map || typeof map !== "object") return false;
    return map[String(kind)] === "unsupported_os";
}

function filterCatalogByCapabilities(catalog, capabilities) {
    const list = Array.isArray(catalog) ? catalog : [];
    if (!capabilities || !capabilities.metrics) return list;
    return list.filter(s => s && !isKindUnsupportedOnOs(s.kind, capabilities));
}

function monitorValueType(spec) {
    if (!spec) return "numeric";
    if (spec.summary) return "summary";
    if (spec.defaultStyle === "table") return "table";
    if (spec.defaultStyle === "bars") return "bars";
    if (spec.defaultStyle === "status") return "status";
    if (TEXT_MONITOR_KINDS[spec.kind]) return "text";
    return "numeric";
}

function monitorFamilies(catalog, t) {
    const list = Array.isArray(catalog) ? catalog : [];
    const out = [];
    for (let i = 0; i < MONITOR_SENSOR_FAMILIES.length; ++i) {
        const fam = MONITOR_SENSOR_FAMILIES[i];
        let count = 0;
        let fallbackKind = fam.defaultKind;
        let hasDefault = false;
        for (let j = 0; j < list.length; ++j) {
            const s = list[j];
            if (!s || !s.monitor || s.summary || s.group !== fam.group) continue;
            count++;
            if (s.kind === fam.defaultKind) hasDefault = true;
            if (!hasDefault && count === 1) fallbackKind = s.kind;
        }
        if (count > 0) {
            out.push({
                group: fam.group,
                defaultKind: hasDefault ? fam.defaultKind : fallbackKind,
                label: categoryLabel(fam.group, fam.group, t),
                sensorTitle: _tr(t, fam.labelKey, null, fam.fallback),
                count: count
            });
        }
    }
    return out;
}

function monitorMetricsForGroup(catalog, group, t) {
    const list = Array.isArray(catalog) ? catalog : [];
    const out = [];
    for (let i = 0; i < list.length; ++i) {
        const s = list[i];
        if (!s || !s.monitor || s.summary || s.group !== group) continue;
        const name = widgetName(s, t);
        const unit = s.unit ? unitLabel(s.unit, t) : "";
        out.push({
            kind: s.kind,
            name: name,
            unit: unit,
            label: unit ? (name + " (" + unit + ")") : name
        });
    }
    return out;
}

function _buildConsolidatedMonitoringItems(catalog, t) {
    const list = Array.isArray(catalog) ? catalog : [];
    const byKind = Object.create(null);
    const summaries = [];
    for (let i = 0; i < list.length; ++i) {
        const s = list[i];
        if (!s || !s.kind) continue;
        byKind[s.kind] = s;
        if (s.group === "Système" || s.group === "Monitoring") summaries.push(s);
    }
    const fams = monitorFamilies(list, t);
    const sensors = [];
    for (let i = 0; i < fams.length; ++i) {
        const fam = fams[i];
        const rep = byKind[fam.defaultKind];
        if (!rep) continue;
        sensors.push(Object.assign({}, rep, {
            galleryTitle: fam.sensorTitle,
            sensorFamilyGroup: fam.group,
            sensorMetricCount: fam.count
        }));
    }
    return { summaries: summaries, sensors: sensors };
}

function _buildEssentialItems(catalog, t) {
    const list = Array.isArray(catalog) ? catalog : [];
    const byKind = Object.create(null);
    const famCount = Object.create(null);
    for (let i = 0; i < list.length; ++i) {
        const s = list[i];
        if (!s || !s.kind) continue;
        byKind[s.kind] = s;
        if (s.monitor && !s.summary && s.group) {
            famCount[s.group] = (famCount[s.group] || 0) + 1;
        }
    }
    const sensorTitleByKind = Object.create(null);
    for (let i = 0; i < MONITOR_SENSOR_FAMILIES.length; ++i) {
        const f = MONITOR_SENSOR_FAMILIES[i];
        sensorTitleByKind[f.defaultKind] = _tr(t, f.labelKey, null, f.fallback);
    }
    const out = [];
    for (let i = 0; i < ESSENTIAL_WIDGET_KINDS.length; ++i) {
        const k = ESSENTIAL_WIDGET_KINDS[i];
        const s = byKind[k];
        if (!s) continue;
        if (s.monitor && !s.summary && famCount[s.group] > 1) {
            out.push(Object.assign({}, s, {
                galleryTitle: sensorTitleByKind[k] || widgetName(s, t),
                sensorFamilyGroup: s.group,
                sensorMetricCount: famCount[s.group]
            }));
        } else {
            out.push(s);
        }
    }
    return out;
}

function buildGalleryCategories(catalog, searchText, t) {
    const list = Array.isArray(catalog) ? catalog : [];
    const q = normalizeSearch(searchText);
    const essentials = _buildEssentialItems(list, t);
    const mon = _buildConsolidatedMonitoringItems(list, t);
    const out = [];
    for (let i = 0; i < GALLERY_CATEGORIES.length; ++i) {
        const def = GALLERY_CATEGORIES[i];
        let count = 0;
        let matchCount = 0;
        if (def.id === "essentials") {
            count = essentials.length;
            matchCount = q ? essentials.filter(s => matchesSearch(s, q, t)).length : count;
        } else if (def.id === "monitoring") {
            count = mon.summaries.length + mon.sensors.length;
            if (q) {
                for (let j = 0; j < list.length; ++j) {
                    const s = list[j];
                    if (s && def.groups.indexOf(s.group) >= 0 && matchesSearch(s, q, t)) matchCount++;
                }
            } else {
                matchCount = count;
            }
        } else {
            for (let j = 0; j < list.length; ++j) {
                const s = list[j];
                if (!s || def.groups.indexOf(s.group) < 0) continue;
                count++;
                if (!q || matchesSearch(s, q, t)) matchCount++;
            }
        }
        out.push({
            id: def.id,
            label: _tr(t, def.labelKey, null, def.fallback),
            description: _tr(t, def.descKey, null, def.descFallback),
            icon: def.icon,
            brand: def.brand,
            count: count,
            matchCount: matchCount
        });
    }
    return out;
}

function buildGallerySections(catalog, categoryId, searchText, showAllProbes, t) {
    const list = Array.isArray(catalog) ? catalog : [];
    const q = normalizeSearch(searchText);
    const catId = categoryId || "essentials";

    // Active search always searches across ALL widgets (including all 94 probes)
    if (q.length > 0) {
        return buildSections(list, "", q, t);
    }

    if (catId === "essentials") {
        const items = _buildEssentialItems(list, t);
        return [{
            id: "essentials",
            title: _tr(t, "studio.gallery.catEssentials", null, "Essentiels"),
            icon: "icons/categories/all.svg",
            brand: false,
            count: items.length,
            items: items
        }];
    }

    if (catId === "monitoring") {
        if (showAllProbes) {
            const sections = [];
            for (let i = 0; i < MONITORING_GROUPS.length; ++i) {
                const g = MONITORING_GROUPS[i];
                const items = list.filter(s => s && g.groups.indexOf(s.group) >= 0);
                if (items.length === 0) continue;
                const info = categoryIconInfo(g.id);
                sections.push({
                    id: g.id,
                    title: categoryLabel(g.id, g.label, t),
                    icon: info.path,
                    brand: info.brand,
                    count: items.length,
                    items: items
                });
            }
            return sections;
        }
        const mon = _buildConsolidatedMonitoringItems(list, t);
        const sections = [];
        if (mon.sensors.length > 0) {
            sections.push({
                id: "mon_sensors",
                title: _tr(t, "studio.gallery.monSensorsSection", null, "Sondes configurables"),
                icon: "icons/categories/cpu.svg",
                brand: false,
                count: mon.sensors.length,
                items: mon.sensors
            });
        }
        if (mon.summaries.length > 0) {
            sections.push({
                id: "mon_summaries",
                title: _tr(t, "studio.gallery.monSummariesSection", null, "Vues d’ensemble & tableaux"),
                icon: "icons/categories/monitoring.svg",
                brand: false,
                count: mon.summaries.length,
                items: mon.summaries
            });
        }
        return sections;
    }

    const catDef = GALLERY_CATEGORIES.find(c => c.id === catId);
    if (!catDef || !Array.isArray(catDef.groups)) return [];
    const sections = [];
    for (let i = 0; i < catDef.groups.length; ++i) {
        const grp = catDef.groups[i];
        const grpSections = buildSections(list, grp, "", t);
        for (let j = 0; j < grpSections.length; ++j) sections.push(grpSections[j]);
    }
    return sections;
}

var DIRECT_PREVIEW_BY_KIND = {
    system: "previews/system.png",
    monitor_temperatures: "previews/monitor_temperatures.png",
    monitor_network: "previews/monitor_network.png",
    monitor_storage: "previews/monitor_storage.png",
    audio: "previews/audio.png",
    audio_waveform: "previews/audio_waveform.png",
    music_player: "previews/music_player.png",
    video: "previews/video.png",
    media_controls: "previews/media_controls.png",
    media_play: "previews/media_play.png",
    media_previous: "previews/media_previous.png",
    media_next: "previews/media_next.png",
    media_info: "previews/media_info.png",
    favorites: "previews/favorites.png",
    twitch_favorites: "previews/twitch_favorites.png",
    twitch: "previews/twitch.png",
    chat: "previews/chat.png",
    stream_status: "previews/stream_status.png",
    viewers: "previews/stream_stat.png",
    peak: "previews/stream_stat.png",
    average: "previews/stream_stat.png",
    duration: "previews/stream_stat.png",
    streamtitle: "previews/streamtitle.png",
    obs_scene: "previews/obs_scene.png",
    obs_scene_grid: "previews/obs_scene_grid.png",
    obs_source_show: "previews/obs_source.png",
    obs_source_hide: "previews/obs_source.png",
    obs_source: "previews/obs_source.png",
    obs_filter_show: "previews/obs_filter.png",
    obs_filter_hide: "previews/obs_filter.png",
    obs_filter_toggle: "previews/obs_filter.png",
    camera_control: "previews/camera_control.png",
    camera_image: "previews/camera_image.png",
    clock: "previews/clock.png",
    date: "previews/date.png",
    weather: "previews/weather.png",
    text: "previews/text.png",
    group_frame: "previews/group_frame.png",
    image: "previews/image.png",
    streamdeck_pad: "previews/streamdeck_pad.png"
};

var SENSOR_FAMILY_PREVIEW = {
    CPU: "previews/sensor_cpu.png",
    GPU: "previews/sensor_gpu.png",
    RAM: "previews/sensor_ram.png",
    Stockage: "previews/sensor_storage.png",
    "Réseau": "previews/sensor_network.png",
    "Matériel": "previews/sensor_hardware.png",
    Linux: "previews/sensor_linux.png"
};

var STYLE_PREVIEW_BY_NAME = {
    ring: "previews/style_ring.png",
    bar: "previews/style_bar.png",
    bars: "previews/style_bars.png",
    line: "previews/style_line.png",
    area: "previews/style_area.png",
    gauge: "previews/style_gauge.png",
    number: "previews/style_number.png",
    table: "previews/style_table.png",
    status: "previews/style_status.png"
};

function widgetPreviewImage(spec) {
    if (!spec || !spec.kind) return "previews/sd_action.png";
    const k = String(spec.kind);
    if (spec.sensorFamilyGroup && SENSOR_FAMILY_PREVIEW[spec.sensorFamilyGroup])
        return SENSOR_FAMILY_PREVIEW[spec.sensorFamilyGroup];
    if (DIRECT_PREVIEW_BY_KIND[k]) return DIRECT_PREVIEW_BY_KIND[k];
    if (spec.monitor) {
        const st = String(spec.defaultStyle || "number");
        if (STYLE_PREVIEW_BY_NAME[st]) return STYLE_PREVIEW_BY_NAME[st];
        if (spec.group && SENSOR_FAMILY_PREVIEW[spec.group]) return SENSOR_FAMILY_PREVIEW[spec.group];
    }
    if (k.indexOf("plugin_action::") === 0) {
        const actId = k.slice("plugin_action::".length);
        if (actId === "sys_command") return "previews/sys_command.png";
        if (actId === "sys_open") return "previews/sys_open.png";
        if (actId === "sys_url") return "previews/sys_url.png";
        if (actId === "sys_hotkey" || actId === "sys_hotkey_switch") return "previews/sys_hotkey.png";
        if (actId === "sys_text") return "previews/sys_text.png";
        if (actId.indexOf("obs_actions.") === 0) {
            const sub = obsSubgroupId(k);
            if (sub === "obs_scenes") return "previews/obs_scene.png";
            if (sub === "obs_sources") return "previews/obs_source.png";
            if (sub === "obs_broadcast") return "previews/obs_broadcast.png";
            if (sub === "obs_audio") return "previews/obs_audio.png";
            return "previews/obs_tools.png";
        }
        if (actId.indexOf("camera.") === 0 || spec.group === "Caméra") return "previews/camera_action.png";
        return "previews/sd_action.png";
    }
    return "previews/sd_action.png";
}
