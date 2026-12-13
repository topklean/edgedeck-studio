// Positions are expressed in page widths, independent of display scale.
function position(index, dx, width, count, loop) {
    if (width <= 0 || count <= 1) return index
    const low=loop?index-1:Math.max(0,index-1), high=loop?index+1:Math.min(count-1,index+1)
    return Math.max(low,Math.min(high,index-dx/width))
}
function destination(index, position, count, threshold, loop) {
    if(count<=1)return index
    const t=Number.isFinite(threshold)?Math.max(5,Math.min(90,threshold))/100:0.25
    // Tolerance avoids a floating point miss at e.g. 32 + 0.15.
    if (position - index >= t-1e-10 && (loop||index + 1 < count)) return index + 1
    if (index - position >= t-1e-10 && (loop||index > 0)) return index - 1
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
function duration(distance,percent) {
    return Math.round((140+110*Math.min(1,Math.abs(distance)))*Math.max(0,Math.min(200,percent))/100)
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
