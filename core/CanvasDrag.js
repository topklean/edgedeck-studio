.pragma library

var COLS = 64
var ROWS = 18

function roundGrid(v, step) {
    const s = Number.isFinite(step) && step > 0 ? step : 0.05
    return Math.round(Math.round(v / s) * s * 1000) / 1000
}

function clamp(v, lo, hi) {
    return Math.min(hi, Math.max(lo, v))
}

function overlaps(a, b) {
    const eps = 1e-6
    return a.gx < b.gx + b.gw - eps && a.gx + a.gw > b.gx + eps &&
           a.gy < b.gy + b.gh - eps && a.gy + a.gh > b.gy + eps
}

function inBounds(r, cols, rows) {
    const c = Number.isInteger(cols) && cols >= 12 ? cols : COLS
    const h = Number.isInteger(rows) && rows >= 12 ? rows : ROWS
    const eps = 1e-6
    return !!r && r.gx >= -eps && r.gy >= -eps && r.gx + r.gw <= c + eps && r.gy + r.gh <= h + eps
}

function isBackdrop(r) {
    return !!(r && (r.backdrop === true || r.kind === "group_frame"))
}

function sameLayer(a, b) {
    return isBackdrop(a) === isBackdrop(b)
}

function cloneRect(r) {
    return {wid: r.wid, kind: r.kind || "", gx: r.gx, gy: r.gy, gw: r.gw, gh: r.gh}
}

function stripRect(r) {
    return {wid: r.wid, gx: r.gx, gy: r.gy, gw: r.gw, gh: r.gh}
}

// Try pushing overlapping stationary widgets out of the way in cascade along a preferred axis order.
function tryPushPlan(placedMoving, others, axisOrder, snapStep, cols, rows) {
    const fixedIds = Object.create(null)
    const map = Object.create(null)
    const list = []
    for (let i = 0; i < placedMoving.length; ++i) {
        const m = cloneRect(placedMoving[i])
        if (!inBounds(m)) return null
        fixedIds[m.wid] = true
        map[m.wid] = m
        list.push(m)
    }
    for (let i = 0; i < others.length; ++i) {
        const o = cloneRect(others[i])
        map[o.wid] = o
        list.push(o)
    }

    const step = Number.isFinite(snapStep) && snapStep > 0 ? snapStep : 0.5
    const maxPasses = Math.max(16, others.length * 4)

    for (let pass = 0; pass < maxPasses; ++pass) {
        let conflictOther = null
        let blocker = null
        for (let i = 0; i < list.length && !conflictOther; ++i) {
            const a = list[i]
            for (let j = i + 1; j < list.length; ++j) {
                const b = list[j]
                if (!sameLayer(a, b) || !overlaps(a, b)) continue
                if (fixedIds[a.wid] && fixedIds[b.wid]) return null
                if (fixedIds[a.wid]) { blocker = a; conflictOther = b; break }
                if (fixedIds[b.wid]) { blocker = b; conflictOther = a; break }
                // Both are pushable: push the second one away from the first.
                blocker = a; conflictOther = b; break
            }
        }
        if (!conflictOther) {
            // All valid and non-overlapping. Compute total displacement cost of pushed widgets.
            let cost = 0
            const pushed = []
            for (let i = 0; i < others.length; ++i) {
                const orig = others[i]
                const cur = map[orig.wid]
                const dist = Math.abs(cur.gx - orig.gx) + Math.abs(cur.gy - orig.gy)
                cost += dist
                if (dist > 1e-6) pushed.push(stripRect(cur))
            }
            return {moving: placedMoving.map(stripRect), pushed: pushed, cost: cost}
        }

        // Generate candidate positions pushing conflictOther just outside blocker along each axis.
        let chosen = null
        let bestScore = Infinity
        for (let aIdx = 0; aIdx < axisOrder.length; ++aIdx) {
            const dir = axisOrder[aIdx]
            let nx = conflictOther.gx
            let ny = conflictOther.gy
            if (dir === "right") nx = roundGrid(blocker.gx + blocker.gw, Math.min(step, 0.5))
            else if (dir === "left") nx = roundGrid(blocker.gx - conflictOther.gw, Math.min(step, 0.5))
            else if (dir === "down") ny = roundGrid(blocker.gy + blocker.gh, Math.min(step, 0.5))
            else if (dir === "up") ny = roundGrid(blocker.gy - conflictOther.gh, Math.min(step, 0.5))
            const cand = {wid: conflictOther.wid, kind: conflictOther.kind, gx: nx, gy: ny, gw: conflictOther.gw, gh: conflictOther.gh}
            if (!inBounds(cand, cols, rows)) continue
            // Never push onto an already fixed (moving) widget on the same layer.
            let hitsFixed = false
            for (let k = 0; k < placedMoving.length; ++k) {
                if (sameLayer(cand, placedMoving[k]) && overlaps(cand, placedMoving[k])) { hitsFixed = true; break }
            }
            if (hitsFixed) continue
            const orig = others.find(o => o.wid === conflictOther.wid)
            const dist = orig ? (Math.abs(nx - orig.gx) + Math.abs(ny - orig.gy)) : (Math.abs(nx - conflictOther.gx) + Math.abs(ny - conflictOther.gy))
            const score = dist + aIdx * 0.25
            if (score < bestScore) {
                bestScore = score
                chosen = cand
            }
        }
        if (!chosen) return null
        conflictOther.gx = chosen.gx
        conflictOther.gy = chosen.gy
    }
    return null
}

function buildMovingAt(origins, rawDx, rawDy, step, cols, rows) {
    const c = Number.isInteger(cols) && cols >= 12 ? cols : COLS
    const h = Number.isInteger(rows) && rows >= 12 ? rows : ROWS
    let minX = c, minY = h, maxX = 0, maxY = 0
    for (let i = 0; i < origins.length; ++i) {
        const o = origins[i]
        minX = Math.min(minX, o.gx)
        minY = Math.min(minY, o.gy)
        maxX = Math.max(maxX, o.gx + o.gw)
        maxY = Math.max(maxY, o.gy + o.gh)
    }
    const targetMinX = clamp(roundGrid(minX + rawDx, step), 0, c - (maxX - minX))
    const targetMinY = clamp(roundGrid(minY + rawDy, step), 0, h - (maxY - minY))
    const cdx = roundGrid(targetMinX - minX, 0.05)
    const cdy = roundGrid(targetMinY - minY, 0.05)
    return {
        cdx: cdx,
        cdy: cdy,
        rects: origins.map(o => ({
            wid: o.wid,
            kind: o.kind || "",
            gx: roundGrid(o.gx + cdx, 0.05),
            gy: roundGrid(o.gy + cdy, 0.05),
            gw: o.gw,
            gh: o.gh
        }))
    }
}

function tryAtDelta(origins, others, dx, dy, step, cols, rows) {
    const built = buildMovingAt(origins, dx, dy, step, cols, rows)
    // Fast path: no overlap with any other widget on the same layer.
    let anyOverlap = false
    for (let i = 0; i < built.rects.length && !anyOverlap; ++i) {
        for (let j = 0; j < others.length; ++j) {
            if (sameLayer(built.rects[i], others[j]) && overlaps(built.rects[i], others[j])) { anyOverlap = true; break }
        }
    }
    if (!anyOverlap) {
        return {moving: built.rects.map(stripRect), pushed: [], cdx: built.cdx, cdy: built.cdy, cost: 0}
    }

    // Try 4 directional push strategies (including swapping back toward vacated space) and pick lowest displacement.
    const orders = [
        dx >= 0 ? ["left", "right", "down", "up"] : ["right", "left", "down", "up"],
        dx >= 0 ? ["right", "down", "up", "left"] : ["left", "down", "up", "right"],
        dy >= 0 ? ["up", "down", "right", "left"] : ["down", "up", "right", "left"],
        dy >= 0 ? ["down", "right", "left", "up"] : ["up", "right", "left", "down"]
    ]
    let best = null
    for (let i = 0; i < orders.length; ++i) {
        const res = tryPushPlan(built.rects, others, orders[i], step, cols, rows)
        if (res && (!best || res.cost < best.cost)) {
            best = res
        }
    }
    if (!best) return null
    return {moving: best.moving, pushed: best.pushed, cdx: built.cdx, cdy: built.cdy, cost: best.cost}
}

// Resolve the closest valid target placement for dragged widget(s), pushing siblings out of the way when needed.
function resolveDrag(origins, allPageItems, rawDx, rawDy, snapStep, bounds) {
    if (!Array.isArray(origins) || origins.length === 0) return null
    const c = bounds && Number.isInteger(bounds.cols) && bounds.cols >= 12 ? bounds.cols : COLS
    const h = bounds && Number.isInteger(bounds.rows) && bounds.rows >= 12 ? bounds.rows : ROWS
    const step = Number.isFinite(snapStep) && snapStep > 0 ? snapStep : 0.5
    const movingIds = Object.create(null)
    for (let i = 0; i < origins.length; ++i) movingIds[origins[i].wid] = true
    const others = []
    for (let i = 0; i < allPageItems.length; ++i) {
        const it = allPageItems[i]
        if (it && !movingIds[it.wid]) others.push(cloneRect(it))
    }

    // 1. Direct desired position (with automatic sibling push if overlapping).
    const direct = tryAtDelta(origins, others, rawDx, rawDy, step, c, h)
    if (direct) return direct

    // 2. Fallback: search nearest valid position around desired delta in expanding rings.
    const searchStep = Math.max(0.5, step)
    const maxRadius = 12
    let bestFallback = null
    let bestDist = Infinity
    for (let r = 1; r <= maxRadius; ++r) {
        const offset = r * searchStep
        for (let ix = -r; ix <= r; ++ix) {
            for (let iy = -r; iy <= r; ++iy) {
                if (Math.abs(ix) !== r && Math.abs(iy) !== r) continue
                const cx = rawDx + ix * searchStep
                const cy = rawDy + iy * searchStep
                const dist = Math.hypot(ix * searchStep, iy * searchStep)
                if (dist >= bestDist) continue
                const res = tryAtDelta(origins, others, cx, cy, step, c, h)
                if (res) {
                    bestFallback = res
                    bestDist = dist
                }
            }
        }
        if (bestFallback) return bestFallback
    }

    // 3. Ultimate fallback: return to original positions safely.
    return {moving: origins.map(stripRect), pushed: [], cdx: 0, cdy: 0, cost: 0}
}
