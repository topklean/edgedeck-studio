// Cover geometry in logical viewport units, with the original aspect ratio.
function validGeometry(width, height, sourceWidth, sourceHeight) {
    return [width, height, sourceWidth, sourceHeight].every(v => Number.isFinite(v) && v > 0)
}
function fittedSize(width, height, sourceWidth, sourceHeight) {
    if (!validGeometry(width, height, sourceWidth, sourceHeight)) return null
    const fit = sourceWidth * height > sourceHeight * width
        ? { width: width, height: width * sourceHeight / sourceWidth }
        : { width: height * sourceWidth / sourceHeight, height: height }
    return validGeometry(fit.width, fit.height, sourceWidth, sourceHeight) ? fit : null
}
function presetFactor(width, height, sourceWidth, sourceHeight, zoomed) {
    const fit = fittedSize(width, height, sourceWidth, sourceHeight)
    if (!zoomed || !fit) return 1
    return Math.max(1, width / fit.width, height / fit.height)
}
function boundedFactor(factor, cover) {
    // Never limit the existing cover preset, even for an extreme aspect ratio.
    return Math.max(1, Math.min(Math.max(4, cover), factor))
}
function geometry(width, height, sourceWidth, sourceHeight, zoomed, manualFactor) {
    const base = { width: Math.max(0, width), height: Math.max(0, height), xLimit: 0, yLimit: 0 }
    if (!validGeometry(width, height, sourceWidth, sourceHeight)) return base
    if (Number.isFinite(manualFactor) && manualFactor > 0) {
        const fit = fittedSize(width, height, sourceWidth, sourceHeight)
        if (!fit) return base
        const factor = boundedFactor(manualFactor, presetFactor(width, height, sourceWidth, sourceHeight, true))
        base.width = fit.width * factor
        base.height = fit.height * factor
        if (!Number.isFinite(base.width) || !Number.isFinite(base.height))
            return { width: width, height: height, xLimit: 0, yLimit: 0 }
        // Avoid microscopic phantom overflow on an exactly fitted axis.
        if (Math.abs(base.width - width) < 1e-8) base.width = width
        if (Math.abs(base.height - height) < 1e-8) base.height = height
        base.xLimit = Math.max(0, (base.width - width) / 2)
        base.yLimit = Math.max(0, (base.height - height) / 2)
        return base
    }
    if (!zoomed) return base
    // At most one axis overflows at the cover preset. Keep the matching dimension exact.
    if (sourceWidth * height > sourceHeight * width) {
        base.width = Math.max(width, height * sourceWidth / sourceHeight)
        base.xLimit = (base.width - width) / 2
    } else {
        base.height = Math.max(height, width * sourceHeight / sourceWidth)
        base.yLimit = (base.height - height) / 2
    }
    if (!Number.isFinite(base.width) || !Number.isFinite(base.height))
        return { width: width, height: height, xLimit: 0, yLimit: 0 }
    return base
}
function clamp(offset, limit) {
    return Number.isFinite(offset) && Number.isFinite(limit) && limit > 0
        ? Math.max(-limit, Math.min(limit, offset)) : 0
}
// Axis follows Swipe.js (1 = horizontal, -1 = vertical). Never hand a pan
// over to navigation at a crop boundary or during the same gesture.
function action(axis, xLimit, yLimit) {
    if (axis === 1) return xLimit > 0 ? "panX" : "swipe"
    if (axis === -1) return yLimit > 0 ? "panY" : "ignore"
    return "pending"
}

// Incremental pinch: keep the image point under the midpoint of the fingers
// stationary where the crop bounds allow it. Never accumulate overshoot.
function pinchStep(width, height, sourceWidth, sourceHeight, factor, delta, offsetX, offsetY, pointX, pointY) {
    if (!fittedSize(width, height, sourceWidth, sourceHeight)
            || ![factor, delta, pointX, pointY].every(Number.isFinite)
            || factor <= 0 || delta <= 0 || delta === 1) return null
    const cover = presetFactor(width, height, sourceWidth, sourceHeight, true)
    const old = boundedFactor(factor, cover)
    const next = boundedFactor(old * delta, cover)
    const previousGeometry = geometry(width, height, sourceWidth, sourceHeight, true, old)
    const nextGeometry = geometry(width, height, sourceWidth, sourceHeight, true, next)
    const ratio = next / old
    return {
        factor: next,
        offsetX: clamp(clamp(offsetX, previousGeometry.xLimit) * ratio + (1 - ratio) * (pointX - width / 2), nextGeometry.xLimit),
        offsetY: clamp(clamp(offsetY, previousGeometry.yLimit) * ratio + (1 - ratio) * (pointY - height / 2), nextGeometry.yLimit)
    }
}
