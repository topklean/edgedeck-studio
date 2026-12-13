// Reject invalid or out-of-range text, rather than silently committing a partial number.
function integer(text, low, high) {
    const raw = String(text).trim()
    if (!/^[+-]?\d+$/.test(raw)) return null
    const n = Number(raw)
    return Number.isSafeInteger(n) && n >= low && n <= high ? n : null
}
