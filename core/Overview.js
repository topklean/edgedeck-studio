// Overview geometry in the same logical coordinates as the dashboard.
function layout(count, width, height) {
    count = Math.max(1, Math.min(32, Math.floor(count || 1)))
    const gap = 12, top = 46, bottom = 10, title = 22
    let best = null
    for (let columns = 1; columns <= count; columns++) {
        const rows = Math.ceil(count / columns)
        const cellWidth = Math.min((width-2*gap-(columns-1)*gap)/columns,
            ((height-top-bottom-(rows-1)*gap)/rows-title)*width/height)
        if (cellWidth <= 0) continue
        if (!best || cellWidth > best.w) best = {columns:columns,rows:rows,w:cellWidth,h:cellWidth*height/width,title:title,gap:gap,top:top,bottom:bottom,width:width,height:height,count:count}
    }
    return best
}
function card(g, index) {
    const row = Math.floor(index/g.columns), col = index%g.columns
    const inRow = Math.min(g.columns, g.count-row*g.columns)
    const rowWidth = inRow*g.w+(inRow-1)*g.gap
    const totalHeight = g.rows*(g.h+g.title)+(g.rows-1)*g.gap
    return {x:(g.width-rowWidth)/2+col*(g.w+g.gap), y:g.top+(g.height-g.top-g.bottom-totalHeight)/2+row*(g.h+g.title+g.gap), w:g.w,h:g.h, title:g.title}
}
function hit(g,x,y) {
    for (let i=0;i<g.count;i++) {
        const c=card(g,i)
        if(x>=c.x && x<=c.x+c.w && y>=c.y && y<=c.y+c.h+c.title)return i
    }
    return -1
}
function gesture(dx,dy,opened,threshold) {
    const limit=Number.isFinite(threshold)?Math.max(12,Math.min(120,threshold)):32
    if (!Number.isFinite(dx)||!Number.isFinite(dy)||Math.abs(dy)<limit||Math.abs(dy)<Math.abs(dx)*1.25) return false
    return opened ? dy>0 : dy<0
}
function lerp(a,b,p) { return a+(b-a)*p }
function isDrag(dx,dy) { return Math.hypot(dx,dy)>=8 }
function validMove(from,to,count) {return Number.isInteger(from)&&Number.isInteger(to)&&from>=0&&to>=0&&from<count&&to<count&&from!==to}
// Resolve a drop on the content (not title) of a page, preserving widget size.
function widgetDrop(g, x, y, offsetX, offsetY, gw, gh, cols, rows) {
    const c = Number.isInteger(cols) && cols >= 12 ? cols : 64
    const h = Number.isInteger(rows) && rows >= 12 ? rows : 18
    if (![x,y,offsetX,offsetY,gw,gh].every(Number.isFinite) || gw<1 || gw>c || gh<1 || gh>h) return null
    const index=hit(g,x,y)
    if (index<0) return null
    const r=card(g,index), unit=r.w/c
    if(y<r.y+r.title || unit<=0)return null
    return {index:index,gx:Math.min(c-gw,Math.max(0,Math.round((x-r.x)/unit-offsetX))),gy:Math.min(h-gh,Math.max(0,Math.round((y-r.y-r.title)/unit-offsetY))),gw:gw,gh:gh}
}
