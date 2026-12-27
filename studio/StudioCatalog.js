.pragma library

var CREATION_GROUPS = [
    { id: "Twitch", label: "Twitch", groups: ["Twitch"] },
    { id: "Streaming", label: "Streaming", groups: ["Streaming"] },
    { id: "OBS", label: "OBS", groups: ["OBS"] },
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
    if (["obs_scene", "obs_scene_grid", "obs_source", "obs_source_show", "obs_source_hide", "obs_filter_show", "obs_filter_hide", "obs_filter_toggle", "obs_macro", "stream_status"].indexOf(kind) >= 0)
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
    case "Multimédia": return { path: "icons/categories/media.svg", brand: false };
    case "Utilitaires": return { path: "icons/categories/utilities.svg", brand: false };
    default: return { path: "icons/categories/utilities.svg", brand: false };
    }
}

function isFullPage(spec) {
    return !!spec && Number(spec.w) >= 60 && Number(spec.h) >= 16;
}

function styleLabel(spec) {
    if (!spec) return "";
    if (spec.defaultStyle && STYLE_LABELS[spec.defaultStyle])
        return STYLE_LABELS[spec.defaultStyle];
    if (spec.backdrop) return "Arrière-plan";
    if (isFullPage(spec)) return "Pleine page";
    if (spec.summary) return "Synthèse";
    if (spec.media) return "Contrôle média";
    if (spec.group === "OBS") return "Action OBS";
    if (spec.kind === "audio") return "Mixeur";
    if (spec.kind === "audio_waveform") return "Visualiseur";
    if (spec.kind === "music_player") return "Lecteur audio";
    if (spec.kind === "twitch_favorites") return "Liste favoris";
    if (spec.kind === "stream_status") return "Statut live";
    if (spec.kind === "chat") return "Chat live";
    return "";
}

function matchesSearch(spec, normalizedQuery) {
    if (!normalizedQuery) return true;
    if (!spec) return false;
    const haystack = normalizeSearch(
        (spec.name || "") + " " +
        (spec.group || "") + " " +
        (spec.kind || "") + " " +
        styleLabel(spec) + " " +
        (spec.unit || "")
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

function buildRailEntries(catalog, searchQuery) {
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
        if (matchesSearch(item, query)) {
            matchByGroup[g] = (matchByGroup[g] || 0) + 1;
            totalMatches++;
        }
    }

    const allInfo = categoryIconInfo("Tout");
    const entries = [{
        id: "",
        name: "",
        label: "Tout",
        fullLabel: "Tout (" + list.length + ")",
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
            rows.push({
                id: def.id,
                name: def.id,
                label: def.label,
                fullLabel: def.label + " (" + count + ")",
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

function buildSections(catalog, selectedCategoryId, searchQuery) {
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
                if (!matchesSearch(item, query)) continue;
                items.push(item);
            }
        }
        if (items.length > 0) {
            const info = categoryIconInfo(def.id);
            sections.push({
                id: def.id,
                title: def.label,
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

function describeWidget(spec, singleCategorySelected) {
    if (!spec) {
        return {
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
    const brand = brandIcon(spec.kind);
    const catInfo = categoryIconInfo(spec.group);
    const iconPath = brand || catInfo.path;
    const isBrand = brand.length > 0 || catInfo.brand;
    const style = styleLabel(spec);
    const unit = spec.unit ? String(spec.unit) : "";
    const full = isFullPage(spec);
    const backdrop = !!spec.backdrop;
    const single = !!spec.single;
    const sizeText = (spec.w || 0) + "×" + (spec.h || 0);
    const tagText = backdrop ? "Fond" : full ? "Plein" : sizeText;

    let subtitle = "";
    if (singleCategorySelected) {
        if (style && unit) subtitle = style + " · " + unit;
        else if (style) subtitle = style;
        else if (unit) subtitle = unit;
        else subtitle = spec.group || "";
    } else {
        if (style) subtitle = (spec.group || "") + " · " + style;
        else subtitle = spec.group || "";
    }

    const parts = [spec.name || spec.kind];
    if (spec.group) parts.push(spec.group);
    if (style) parts.push(unit ? (style + " (" + unit + ")") : style);
    parts.push("Taille " + sizeText + (spec.mw && spec.mh ? " (min " + spec.mw + "×" + spec.mh + ")" : ""));
    if (backdrop) parts.push("Arrière-plan");
    if (single) parts.push("Instance unique");

    return {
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
