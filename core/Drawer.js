// Pure helpers: coordinates in logical canvas pixels, not physical pixels.
function clamp01(value) { return Math.max(0, Math.min(1, value)) }
function fraction(start, dy, height) {
    if (!Number.isFinite(dy) || !Number.isFinite(height) || height <= 0) return clamp01(start)
    return clamp01(start + dy / height)
}
function commit(wasOpen, dy, height) {
    const threshold = Math.min(64, Math.max(32, height * .20))
    if (!Number.isFinite(dy)) return wasOpen
    return wasOpen ? dy > -threshold : dy >= threshold
}
function edgeHeight(configured, available) {
    return available ? Math.max(18, configured) : configured
}

// A docked Twitch toolbar gets pointer priority in its footprint. Keep a
// continuous 3px edge for global gestures, plus the full strip elsewhere.
function topGestureAllows(point, width, height, docks) {
    if (point.x < 0 || point.x >= width || point.y < 0 || point.y >= height) return false
    if (point.y < 3) return true
    return !docks.some(r => point.x >= r.x && point.x < r.x+r.width && point.y >= r.y && point.y < r.y+r.height)
}
// Keep the alternative Overview control outside a docked toolbar.
function overviewButtonX(width, docks) {
    let x = Math.max(0, width-31)
    for (let i=0; i<docks.length; i++) {
        const r=docks.find(r => r.y < 27 && r.y+r.height > 3 && x < r.x+r.width && x+28 > r.x)
        if (!r) break
        x=Math.max(0,r.x-31)
    }
    return x
}
