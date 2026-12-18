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
    return typeof value === "string" && value.trim() ? value.trim() : null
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
        scale: positiveNumber(screen.scale),
        density: positiveNumber(screen.density),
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
