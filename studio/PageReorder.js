.pragma library

// Pure geometry helpers for vertical drag-and-drop page reordering.
function slotForY(contentY, count, stride) {
    if (!Number.isInteger(count) || count <= 0 || !Number.isFinite(stride) || stride <= 0) return 0
    const y = Number.isFinite(contentY) ? contentY : 0
    return Math.max(0, Math.min(count, Math.round(y / stride)))
}

// Convert an insertion slot (0..count) into the ListModel.move target index,
// or -1 when dropping at this slot would leave the page unchanged.
function targetIndexForSlot(fromIndex, slot, count) {
    if (!Number.isInteger(fromIndex) || !Number.isInteger(slot) || !Number.isInteger(count)) return -1
    if (count < 2 || fromIndex < 0 || fromIndex >= count) return -1
    const clamped = Math.max(0, Math.min(count, slot))
    if (clamped === fromIndex || clamped === fromIndex + 1) return -1
    return clamped > fromIndex ? clamped - 1 : clamped
}

// Vertical center (in ListView content coordinates) of the drop line between
// neighboring rows, or flush at the top/bottom edge for slots 0 and count.
function indicatorCenterY(slot, count, rowHeight, spacing) {
    if (!Number.isInteger(count) || count <= 0) return 0
    const clamped = Math.max(0, Math.min(count, Number.isInteger(slot) ? slot : 0))
    const stride = rowHeight + spacing
    if (clamped === 0) return Math.max(1, spacing / 2)
    if (clamped >= count) return count * stride - spacing / 2
    return clamped * stride - spacing / 2
}
