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
