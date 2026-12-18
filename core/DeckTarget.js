// One logical Deck, one requested native output. No screen handle escapes.
function resolveDeck(deckId, outputName, screens) {
    if (typeof deckId !== "string" || !deckId.trim() ||
        typeof outputName !== "string" || !outputName.trim() || !Array.isArray(screens))
        return null

    const deck = {
        id: deckId,
        canvas: {width: 1280, height: 360},
        outputName: outputName,
        status: "missing",
        target: null
    }
    let match = null
    for (const screen of screens) {
        if (!screen || screen.name !== outputName) continue
        if (match) {
            deck.status = "ambiguous"
            return deck
        }
        match = screen
    }
    if (!match) return deck

    // Name resolution is independent of geometry, which may be transient.
    function dimension(value) {
        return Number.isInteger(value) && value > 0 ? value : null
    }
    deck.status = "resolved"
    deck.target = {
        kind: "screen",
        name: outputName,
        capabilities: {
            width: dimension(match.width),
            height: dimension(match.height),
            // A Wayland output name does not identify a touch device.
            touch: null
        }
    }
    return deck
}
