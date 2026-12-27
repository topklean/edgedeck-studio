// Local projections only. Use the existing DeckTarget resolver supplied by the view.
function describe(screens, resolveDeck) {
    const names = []
    let unnamed = 0
    for (const screen of screens) {
        if (!screen || typeof screen.name !== "string" || !screen.name.trim()) {
            unnamed++
        } else if (!names.includes(screen.name)) {
            names.push(screen.name)
        }
    }
    const rows = names.map(name => ({
        name: name,
        count: screens.filter(s => s && s.name === name).length,
        deck: resolveDeck("primary", name, screens),
        details: screens.filter(s => s && s.name === name).length === 1
                 ? screenDetails(screens.find(s => s && s.name === name)) : null
    }))
    return {rows: rows, unnamed: unnamed}
}

// Estimate the existing Studio placement for a requested Deck output.
// No Qt handles or window actions. See shell.qml for the actual policy.
function studioName(output, preferred, screens) {
    let fallback = null
    for (const screen of screens) {
        if (!screen || screen.name === output) continue
        if (screen.name === preferred) return preferred
        if (!fallback) fallback = screen
    }
    return fallback && typeof fallback.name === "string" && fallback.name.trim()
        ? fallback.name : null
}

function prerequisites(rows, studio, candidate) {
    const usable = rows.filter(row => row.name !== studio && row.deck.status === "resolved")
    const knownGeometry = usable.filter(row => row.deck.target.capabilities.width !== null
                                            && row.deck.target.capabilities.height !== null)
    const studioResolved = rows.some(row => row.name === studio && row.deck.status === "resolved")
    return {
        distinctTargets: usable.length,
        knownGeometry: knownGeometry.length,
        studioResolved: studioResolved,
        candidateResolved: !!candidate && candidate.status === "resolved",
        // Structural checks only. Runtime, touch and service isolation remain unqualified.
        ready: !!candidate && candidate.status === "resolved"
               && knownGeometry.some(row => row.name === candidate.outputName)
               && knownGeometry.length >= 2 && studioResolved
    }
}

function status(deck) {
    if (!deck) return "Nom de sortie invalide"
    if (deck.status === "resolved") return "Correspondance unique"
    if (deck.status === "ambiguous") return "Nom ambigu"
    return "Sortie absente"
}

function dimensions(target) {
    if (!target) return "Dimensions inconnues"
    const caps = target.capabilities
    return (caps.width === null ? "?" : caps.width) + " × "
         + (caps.height === null ? "?" : caps.height) + " (rapportées par Qt)"
}

// Recognise the product from native model metadata, never from connector or geometry.
function metadata(value) {
    if (typeof value !== "string") return null
    const v = value.trim()
    return v && !["unknown", "none", "n/a", "not available", "(none)"].includes(v.toLowerCase()) ? v : null
}

function positiveNumber(value) {
    return Number.isFinite(value) && value > 0 ? value : null
}

function isEdgeModel(model) {
    const name = metadata(model)
    return !!name && /(?:^|[^a-z0-9])xeneon[ _-]*edge(?:$|[^a-z0-9])/i.test(name)
}

function screenDetails(screen) {
    return {
        model: metadata(screen.model),
        serialNumber: metadata(screen.serialNumber),
        serialSource: metadata(screen.serialNumber) ? "Qt" : null,
        scale: positiveNumber(screen.scale),
        density: positiveNumber(screen.density),
        position: Number.isInteger(screen.x) && Number.isInteger(screen.y) ? [screen.x, screen.y] : null,
        isEdge: isEdgeModel(screen.model)
    }
}

function identifyEdge(screens, resolveDeck) {
    const matches = screens.filter(s => s && isEdgeModel(s.model))
    if (!matches.length) return {status: "missing", target: null}
    if (matches.length !== 1) return {status: "ambiguous", target: null}
    const screen = matches[0]
    const deck = resolveDeck("primary", screen.name, screens)
    if (!deck || deck.status !== "resolved") return {status: "ambiguous", target: null}
    return {status: "resolved", target: {name: screen.name, details: screenDetails(screen),
                                          capabilities: deck.target.capabilities}}
}

// Only count snapshots actually supplied by Qt. Missing model metadata is
// distinct from a confirmed different model, and a null entry is unavailable.
function scanStats(screens) {
    const connected = screens.filter(s => !!s)
    return {
        connected: connected.length,
        unknownModels: connected.filter(s => !metadata(s.model)).length,
        unavailable: screens.length - connected.length
    }
}

function scanStatus(stats, edge) {
    if (edge.status === "resolved") return "Edge reconnu : " + edge.target.name
    if (edge.status === "ambiguous") return "Identification ambiguë : plusieurs correspondances ou nom non unique."
    if (!stats.connected && !stats.unavailable) return "Aucun écran détecté par Qt."
    if (stats.unknownModels || stats.unavailable)
        return "Edge non confirmé : certaines informations de modèle sont indisponibles."
    return "Aucun XENEON EDGE détecté parmi les modèles rapportés par Qt."
}

function metric(value, unit) {
    return value === null ? "Inconnu" : Number(value.toFixed(2)) + unit
}

function validRotation(degrees) {
    return [0, 90, -90, 180, -180].includes(degrees)
}

// Model an absolute orientation of the nominal landscape Edge, not a compositor command.
function rotationGeometry(target, degrees) {
    if (!target || !validRotation(degrees)) return null
    const caps = target.capabilities
    if (!positiveNumber(caps.width) || !positiveNumber(caps.height)) return null
    const longSide = Math.max(caps.width, caps.height)
    const shortSide = Math.min(caps.width, caps.height)
    return Math.abs(degrees) === 90 ? {width: shortSide, height: longSide}
                                    : {width: longSide, height: shortSide}
}

// Prefer an exact unique connector; on differing naming schemes only a verified unique model and serial may bridge it.
function scanKey(screens) {
    return JSON.stringify((Array.isArray(screens) ? screens : []).map(s => s ? [s.name, metadata(s.model), metadata(s.serialNumber)] : null))
}

function combinedEdge(screens, resolveDeck, probe) {
    const qt = identifyEdge(screens, resolveDeck)
    if (!probe || probe.schema !== 1 || probe.status === "missing") return qt
    if (probe.status !== "resolved" || !probe.target) return {status: "ambiguous", target: null}
    const native = probe.target
    let name = native.name
    if (!screens.some(s => s && s.name === name) && qt.target && metadata(native.serial)
            && qt.target.details.serialNumber === metadata(native.serial)
            && screens.filter(s => s && metadata(s.serialNumber) === metadata(native.serial)).length === 1)
        name = qt.target.name
    const deck = resolveDeck("primary", name, screens)
    const screen = screens.find(s => s && s.name === name)
    if (!deck || deck.status !== "resolved" || !isEdgeModel(native.model) || qt.status === "ambiguous"
            || (qt.target && qt.target.name !== name)
            || (metadata(screen.model) && !isEdgeModel(screen.model))
            || (metadata(screen.serialNumber) && metadata(native.serial) && metadata(screen.serialNumber) !== metadata(native.serial)))
        return {status: "ambiguous", target: null}
    const details = screenDetails(screen)
    details.model = details.model || native.model
    if (!details.serialNumber && metadata(native.serial)) {
        details.serialNumber = native.serial
        const display = native.display || native.niri
        details.serialSource = display && display.serial === native.serial ? (display.backend || "Niri")
            : native.edid && native.edid.serial === native.serial ? "EDID" : native.ddc && native.ddc.serial === native.serial ? "DDC/CI" : "scan"
    }
    details.isEdge = true
    return {status: "resolved", target: {name: name, probeName: native.name, details: details,
                                          capabilities: deck.target.capabilities}}
}

function sourceLabel(status) {
    return ({ok:"Disponible", partial:"Partiel", unavailable:"Indisponible", missing:"Non trouvé",
             timeout:"Délai dépassé", error:"Erreur", mismatch:"Identité différente", unsupported:"Non disponible pour cette session"})[status] || "Non interrogé"
}

function valueLabel(value) {
    return value === null || value === undefined || value === "" ? "Inconnu" : String(value)
}

function pairLabel(values, unit) {
    return Array.isArray(values) && values.length === 2 ? values.join(" × ") + unit : "Inconnu"
}

function modeLabel(mode) {
    return mode ? mode.width + " × " + mode.height + " @ " + (mode.refreshMilliHz / 1000).toFixed(3) + " Hz" : "Inconnu"
}

function modeById(modes, id) {
    return (modes || []).find(m => m.id === id) || null
}

function preferredMode(modes) {
    return (modes || []).find(m => m && m.preferred === true) || null
}

function modeChoices(modes, currentModeId) {
    return (modes || []).map(m => {
        const tags = []
        if (m.id === currentModeId) tags.push("actuel")
        if (m.preferred === true) tags.push("préféré")
        return {
            value: m.id,
            label: modeLabel(m) + (tags.length ? " · " + tags.join(" · ") : "")
        }
    })
}

function choiceFeatureOptions(feature) {
    if (!feature || feature.kind !== "choice" || !Array.isArray(feature.choices)) return []
    return feature.choices.map(c => ({
        value: c,
        label: "0x" + c + (c === feature.current ? " · actuel" : "")
    }))
}

function nextRotation(currentDegrees) {
    if (currentDegrees === 0) return 90
    if (currentDegrees === 90) return 180
    if (currentDegrees === 180) return -90
    if (currentDegrees === 270) return 0
    return null
}

function sourceTone(status) {
    if (status === "ok") return "accent"
    return "muted"
}

function isNonTouchRow(row) {
    return !!row && (!row.details || row.details.isEdge !== true)
}

function nonTouchRows(rows) {
    return (rows || []).filter(r => r && r.deck && r.deck.status === "resolved" && isNonTouchRow(r))
}

function shortDimensions(target) {
    if (!target || !target.capabilities) return ""
    const w = target.capabilities.width, h = target.capabilities.height
    return w !== null && h !== null ? w + " × " + h : ""
}

function deckTargetChoices(rows, activeOutput, configuredOutput, studioOutput) {
    return (rows || []).filter(r => r && r.deck && r.deck.status === "resolved").map(row => {
        const isEdge = !!(row.details && row.details.isEdge)
        const model = row.details && row.details.model ? row.details.model : ""
        const dims = shortDimensions(row.deck.target)
        const tags = []
        tags.push(isEdge ? "XENEON EDGE" : "non tactile · souris")
        if (row.name === activeOutput) tags.push("cible active")
        if (row.name === configuredOutput && row.name !== activeOutput) tags.push("lancement")
        if (row.name === studioOutput && row.name !== activeOutput) tags.push("Studio")
        const head = row.name + (model ? " · " + model : "") + (dims ? " (" + dims + ")" : "")
        return {
            value: row.name,
            label: head + " · " + tags.join(" · "),
            isEdge: isEdge,
            isNonTouch: !isEdge,
            isActive: row.name === activeOutput,
            isStudio: row.name === studioOutput,
            model: model,
            dimensions: dims
        }
    })
}

var DISPLAY_ZOOM_STEPS = [100, 125, 150, 175, 200]

function normalizeDisplayZoom(zoomPercent, isEdge) {
    const fallback = isEdge ? 100 : 150
    if (!Number.isFinite(zoomPercent)) return fallback
    let best = DISPLAY_ZOOM_STEPS[0]
    let bestDist = Math.abs(zoomPercent - best)
    for (let i = 1; i < DISPLAY_ZOOM_STEPS.length; ++i) {
        const d = Math.abs(zoomPercent - DISPLAY_ZOOM_STEPS[i])
        if (d < bestDist) { best = DISPLAY_ZOOM_STEPS[i]; bestDist = d }
    }
    return best
}

function displayZoomPercent(name, activeDisplays, isEdge) {
    const fallback = isEdge ? 100 : 150
    if (!name || typeof name !== "string") return fallback
    if (activeDisplays && typeof activeDisplays === "object" && Object.prototype.hasOwnProperty.call(activeDisplays, name)) {
        const entry = activeDisplays[name]
        if (entry && typeof entry === "object" && Number.isFinite(entry.zoomPercent))
            return normalizeDisplayZoom(entry.zoomPercent, isEdge)
    }
    return fallback
}

function gridForResolution(width, height, isEdge, zoomPercent) {
    if (!Number.isFinite(width) || !Number.isFinite(height) || width <= 0 || height <= 0)
        return {cols: 64, rows: 18}
    const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, Math.round(v)))
    if (isEdge) {
        if (width >= height)
            return {cols: 64, rows: clamp(64 * height / width, 12, 64)}
        return {cols: clamp(64 * width / height, 12, 64), rows: 64}
    }
    const scale = normalizeDisplayZoom(zoomPercent, false) / 100
    return {cols: clamp((width / scale) / 20, 12, 256), rows: clamp((height / scale) / 20, 12, 256)}
}

function gridForRow(row, zoomPercent) {
    const caps = row && row.deck && row.deck.target ? row.deck.target.capabilities : null
    const isEdge = !!(row && row.details && row.details.isEdge === true)
    return gridForResolution(caps ? caps.width : null, caps ? caps.height : null, isEdge, zoomPercent)
}

function isDisplayDeckEnabled(name, activeDisplays, fallbackActiveOutput) {
    if (!name || typeof name !== "string") return false
    if (activeDisplays && typeof activeDisplays === "object" && Object.prototype.hasOwnProperty.call(activeDisplays, name))
        return !!(activeDisplays[name] && activeDisplays[name].enabled === true)
    return name === fallbackActiveOutput
}

function isDisplayFullscreen(name, activeDisplays, defaultFullscreen) {
    const fallback = defaultFullscreen === undefined ? true : !!defaultFullscreen
    if (!name || typeof name !== "string") return fallback
    if (activeDisplays && typeof activeDisplays === "object" && Object.prototype.hasOwnProperty.call(activeDisplays, name)) {
        const entry = activeDisplays[name]
        if (entry && typeof entry === "object" && typeof entry.fullscreen === "boolean") return entry.fullscreen
    }
    return fallback
}

function displayConfig(name, activeDisplays, fallbackGrid, defaultFullscreen) {
    const defGrid = fallbackGrid || {cols: 64, rows: 18}
    const defFs = defaultFullscreen === undefined ? true : !!defaultFullscreen
    const defZoom = defFs ? 100 : 150
    if (activeDisplays && typeof activeDisplays === "object" && name && Object.prototype.hasOwnProperty.call(activeDisplays, name)) {
        const entry = activeDisplays[name]
        if (entry && typeof entry === "object") {
            return {
                configured: true,
                enabled: entry.enabled === true,
                primary: entry.primary === true,
                fullscreen: typeof entry.fullscreen === "boolean" ? entry.fullscreen : defFs,
                zoomPercent: Number.isFinite(entry.zoomPercent) ? normalizeDisplayZoom(entry.zoomPercent, defFs) : defZoom,
                hasFile: entry.hasFile === true,
                canvasCols: Number.isInteger(entry.canvasCols) ? entry.canvasCols : defGrid.cols,
                canvasRows: Number.isInteger(entry.canvasRows) ? entry.canvasRows : defGrid.rows,
                pageCount: Number.isInteger(entry.pageCount) ? entry.pageCount : 0,
                widgetCount: Number.isInteger(entry.widgetCount) ? entry.widgetCount : 0
            }
        }
    }
    return {
        configured: false,
        enabled: false,
        primary: false,
        fullscreen: defFs,
        zoomPercent: defZoom,
        hasFile: false,
        canvasCols: defGrid.cols,
        canvasRows: defGrid.rows,
        pageCount: 0,
        widgetCount: 0
    }
}

function screenInformationRows(row, recommendedGrid) {
    const identity = [], characteristics = [], missing = []
    if (!row) return {identity, characteristics, missing}
    const details = row.details || {}
    const caps = row.deck && row.deck.target ? row.deck.target.capabilities : {}
    const add = (rows, label, value) => {
        if (value !== null && value !== undefined && value !== "")
            rows.push({label, value: String(value)})
    }
    add(identity, "Connecteur", row.name)
    add(identity, "Modèle (Qt)", details.model || "Non renseigné")
    add(identity, "N° de série (Qt)", details.serialNumber)
    add(identity, "Type d’interaction", details.isEdge ? "Corsair XENEON EDGE" : "Écran standard (non tactile · souris)")
    add(characteristics, "Dimensions (Qt)", caps.width && caps.height ? caps.width + " × " + caps.height + " px" : "Inconnues")
    add(characteristics, "Échelle (Qt)", details.scale != null ? metric(details.scale, "×") : null)
    add(characteristics, "Densité physique (Qt)", details.density != null ? metric(details.density, " px/mm") : null)
    add(characteristics, "Position logique (Qt)", Array.isArray(details.position) ? details.position.join(", ") : null)
    if (recommendedGrid)
        add(characteristics, "Grille Deck adaptée", recommendedGrid.cols + " × " + recommendedGrid.rows + " (" + (recommendedGrid.cols * 20) + " × " + (recommendedGrid.rows * 20) + " px logiques)")
    return {identity, characteristics, missing}
}

function validFeatureValue(feature, value) {
    if (!feature) return false
    if (feature.kind === "continuous") return Number.isInteger(value) && Number.isInteger(feature.maximum)
        && Number.isInteger(feature.current) && feature.maximum > 0 && feature.current >= 0
        && feature.current <= feature.maximum && value >= 0 && value <= feature.maximum
    if (feature.kind === "choice") return typeof value === "string" && typeof feature.current === "string"
        && Array.isArray(feature.choices) && feature.choices.includes(value)
    return false
}

// Present actual values once, with their origin where it affects interpretation.
// Unknown details are grouped after a scan instead of filling the page with placeholders.
function informationRows(target, display, edid, ddc) {
    const identity = [], characteristics = [], missing = []
    const result = {identity, characteristics, missing}
    if (!target) return result
    const details = target.details, caps = target.capabilities
    const backend = display ? (display.backend || "Niri") : "compositeur"
    const add = (rows, label, value, important) => {
        if (value !== null && value !== undefined && value !== "") rows.push({label, value: String(value)})
        else if (important) missing.push(label)
    }
    const pair = (v, suffix) => Array.isArray(v) && v.length === 2 ? v.join(" × ") + suffix : null
    const hex = v => Number.isInteger(v) ? v + " (0x" + v.toString(16).toUpperCase() + ")" : null
    const first = (...values) => values.find(v => v !== null && v !== undefined && v !== "")
    add(identity, "Fabricant déclaré", first(display && display.manufacturer, ddc && ddc.manufacturer), true)
    add(identity, "N° de série" , details.serialNumber ? details.serialNumber + (details.serialSource ? " · " + details.serialSource : "") : null, true)
    add(identity, "ID fabricant EDID", edid && edid.manufacturerId)
    add(identity, "Code produit", hex(first(edid && edid.productCode, ddc && ddc.productCode)), true)
    add(identity, "Série binaire", hex(first(edid && edid.binarySerial, ddc && ddc.binarySerial)))
    add(identity, "Fabrication déclarée", edid ? String(edid.year) + (edid.week ? " · semaine " + edid.week : "") : ddc && ddc.manufactureDate)
    if (edid) {
        add(identity, "EDID", edid.version + " · " + (edid.digital ? "numérique" : "analogique"))
        add(identity, "Extensions EDID valides", edid.validExtensions + " / " + edid.extensionCount)
        add(identity, "Gamma déclaré", edid.gamma)
    }
    if (ddc) {
        add(identity, "Bus DDC/CI", Number.isInteger(ddc.bus) ? "/dev/i2c-" + ddc.bus : null)
        add(identity, "Connecteur DRM", ddc.connector)
        add(identity, "Version MCCS/VCP", ddc.vcpVersion)
    }
    const current = display && modeById(display.modes, display.currentMode)
    const preferred = (display && display.modes.find(m => m.preferred)) || (edid && edid.preferredTiming)
    const sameMode = current && preferred && modeLabel(current) === modeLabel(preferred)
    add(characteristics, sameMode ? "Mode actuel et préféré" : "Mode actuel (" + backend + ")", current ? modeLabel(current) : null, true)
    if (!sameMode) add(characteristics, "Mode préféré", preferred ? modeLabel(preferred) : null, true)
    add(characteristics, "Taille physique", pair(display && display.physicalMm, " mm") || pair(edid && edid.physicalMm, " mm"), true)
    add(characteristics, display && display.logicalSize ? "Taille logique (" + backend + ")" : "Dimensions logiques (Qt)",
        pair(display && display.logicalSize, " px") || (caps.width && caps.height ? caps.width + " × " + caps.height + " px" : null), true)
    const scale = first(display && display.scale, details.scale)
    add(characteristics, display && display.scale != null ? "Échelle réelle (" + backend + ")" : "Échelle (Qt)", scale != null ? metric(scale, "×") : null, true)
    add(characteristics, "Position logique", display && Array.isArray(display.position) ? display.position.join(", ") + " · " + backend : Array.isArray(details.position) ? details.position.join(", ") + " · Qt" : null, true)
    add(characteristics, "Orientation réelle", display && display.transform, true)
    add(characteristics, "Densité physique (Qt)", details.density != null ? metric(details.density, " px/mm") : null)
    add(characteristics, "VRR", display && display.vrrSupported != null ? (display.vrrSupported ? (display.vrrEnabled === true ? "Activé" : display.vrrEnabled === false ? "Supporté · désactivé" : "Supporté") : "Non supporté") : null, true)
    if (edid && Array.isArray(edid.drmModes) && edid.drmModes.length && (!display || !display.modes.length))
        add(characteristics, "Résolutions DRM (sans fréquence)", edid.drmModes.join(", "))
    add(characteristics, "Profondeur maximale", display && display.maxBpc ? display.maxBpc + " bits/canal" : null)
    return result
}

// Live controls are explicitly allowlisted; the Python transaction validates
// the same capability/identity against a fresh snapshot before any mutation.
function orientation(value) {
    const key = typeof value === "string" ? value.toLowerCase() : ""
    const map = {normal:0,"0":0,"90":90,"_90":90,rotate90:90,left:90,"180":180,"_180":180,rotate180:180,inverted:180,
                 "270":270,"_270":270,rotate270:270,right:270}
    return Object.prototype.hasOwnProperty.call(map,key) ? map[key] : null
}
function canApply(target, kind, value, code) {
    if (!target || !metadata(target.serial) || !isEdgeModel(target.model)) return false
    if (kind === "vcp") {
        const ddc = target.ddc
        const f = ddc && ddc.serial === target.serial && ddc.features.find(f => f.code === code)
        return !!f && code !== "60" && ["10","12","13","16","18","1A","6B","87","14"].includes(code)
            && f.declared === true && validFeatureValue(f,value)
            && (f.kind !== "choice" || f.choices.includes(f.current))
    }
    const display = target.display
    if (!display || !["Niri","wlr-randr","XRandR","KScreen"].includes(display.backend)) return false
    if (kind === "rotation") return orientation(display.transform) !== null && validRotation(value)
    if (kind === "mode") {
        const old = modeById(display.modes,display.currentMode), next = modeById(display.modes,value)
        return !!old && !!next && (display.backend !== "KScreen" || [old,next].every(m => /^[A-Za-z0-9_-]{1,64}$/.test(m.nativeId || "")))
    }
    if (kind === "scale") return display.backend !== "XRandR" && Number.isFinite(display.scale) && Number.isFinite(value) && value >= 0.5 && value <= 4
    if (kind === "vrr") return display.backend === "Niri" && display.vrrSupported === true && typeof display.vrrEnabled === "boolean" && typeof value === "boolean"
    return false
}
