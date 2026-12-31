// Positions are expressed in page widths, independent of display scale.
function position(index, dx, width, count, loop) {
    if (width <= 0 || count <= 1) return index
    const low=loop?index-1:Math.max(0,index-1), high=loop?index+1:Math.min(count-1,index+1)
    return Math.max(low,Math.min(high,index-dx/width))
}
// Computes horizontal pointer velocity (px/s) from recent {x, t} samples.
// Negative = swiping left (next page), positive = swiping right (previous page).
function velocity(samples, nowMs) {
    if (!Array.isArray(samples) || samples.length < 2) return 0
    const last = samples[samples.length - 1]
    if (!last || !Number.isFinite(last.x) || !Number.isFinite(last.t)) return 0
    const refT = Number.isFinite(nowMs) ? nowMs : last.t
    // If pointer stopped moving for > 110 ms before release, treat as non-flick.
    if (refT - last.t > 110) return 0
    let first = samples[0]
    for (let i = samples.length - 2; i >= 0; i--) {
        const s = samples[i]
        if (!s || !Number.isFinite(s.x) || !Number.isFinite(s.t)) continue
        first = s
        if (last.t - s.t >= 60) break
    }
    const dt = last.t - first.t
    if (dt < 8) return 0
    return ((last.x - first.x) * 1000) / dt
}
function destination(index, position, count, threshold, loop, velocityPxPerSec, width) {
    if(count<=1)return index
    const rawT=Number.isFinite(threshold)?Math.max(5,Math.min(90,threshold))/100:0.25
    // On ultra-wide screens (e.g. 2560 px), cap slow-drag threshold at 280 px so users
    // don't have to drag across a huge distance, while keeping smaller custom thresholds.
    const t=(Number.isFinite(width)&&width>0)?Math.min(rawT,280/width):rawT
    const delta=position-index
    // Flick gesture: fast velocity (>= 420 px/s) + minimum intentional travel (>= 36 px).
    if (Number.isFinite(velocityPxPerSec) && Math.abs(velocityPxPerSec) >= 420) {
        const minFrac=(Number.isFinite(width)&&width>0)?(36/width):0.02
        if (velocityPxPerSec <= -420 && delta >= minFrac && (loop||index + 1 < count)) return index + 1
        if (velocityPxPerSec >= 420 && -delta >= minFrac && (loop||index > 0)) return index - 1
    }
    // Tolerance avoids a floating point miss at e.g. 32 + 0.15.
    if (delta >= t-1e-10 && (loop||index + 1 < count)) return index + 1
    if (-delta >= t-1e-10 && (loop||index > 0)) return index - 1
    return index
}
function canonical(index,count) {return count>0?((index%count)+count)%count:-1}
function adjacent(index,step,count,loop) {
    if(index<0||index>=count||count<1||(step!==1&&step!==-1))return -1
    const n=index+step
    return loop?canonical(n,count):Math.max(0,Math.min(count-1,n))
}
// Only one instance per page: choose the copy nearest the current scroll position.
function displayIndex(index,position,count,loop) {
    return loop&&count>1?index+Math.round((position-index)/count)*count:index
}
function transitionTarget(previous,next,step,count,loop) {
    if(loop&&count>1&&(step===1||step===-1)&&canonical(previous+step,count)===next)return previous+step
    return next
}
function duration(distance,percent,velocityPxPerSec,width) {
    const scale=Math.max(0,Math.min(200,percent))/100
    if (scale === 0) return 0
    const dist=Math.min(1,Math.abs(distance))
    let base=140+110*dist
    if (Number.isFinite(velocityPxPerSec) && Math.abs(velocityPxPerSec) > 420) {
        const speedNorm=Math.min(1,(Math.abs(velocityPxPerSec)-420)/2000)
        base=Math.max(100,base*(1-0.45*speedNorm))
    }
    return Math.round(base*scale)
}
function axis(dx, dy) {
    if (Math.max(Math.abs(dx), Math.abs(dy)) < 6) return 0
    return Math.abs(dx) > Math.abs(dy) ? 1 : -1
}

// Vertical fader: half the handle height is reserved at each end.
// Default preserves the original two-argument contract for existing callers.
function faderLevel(y, height, handleHeight = 20) {
    if (!Number.isFinite(y) || !Number.isFinite(height) || !Number.isFinite(handleHeight) || handleHeight < 0 || height <= handleHeight) return 0
    return Math.round(Math.max(0, Math.min(1, 1 - (y - handleHeight / 2) / (height - handleHeight))) * 100) / 100
}

// Once a gesture chooses an axis, later diagonal motion cannot switch actions.
function lockedAxis(previous, dx, dy) {
    return previous === 0 ? axis(dx, dy) : previous
}
