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

// Target row index (0..count-1) corresponding to the dragged card's vertical center.
function targetIndexForCenterY(centerY, count, stride) {
    if (!Number.isInteger(count) || count <= 0 || !Number.isFinite(stride) || stride <= 0) return 0
    const y = Number.isFinite(centerY) ? centerY : 0
    return Math.max(0, Math.min(count - 1, Math.floor(y / stride)))
}

// Vertical shift applied to sibling rows to open the target slot during a drag.
function rowShiftY(index, fromIndex, targetIndex, stride) {
    if (!Number.isInteger(index) || !Number.isInteger(fromIndex) || !Number.isInteger(targetIndex)) return 0
    if (!Number.isFinite(stride) || stride <= 0) return 0
    if (fromIndex < 0 || targetIndex < 0 || fromIndex === targetIndex || index === fromIndex) return 0
    if (fromIndex < targetIndex && index > fromIndex && index <= targetIndex) return -stride
    if (targetIndex < fromIndex && index >= targetIndex && index < fromIndex) return stride
    return 0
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
