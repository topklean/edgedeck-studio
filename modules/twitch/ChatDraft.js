// QML cursor/remove offsets are UTF-16 code units. Do not rely on the
// engine's string iterator to find the start of an emoji.
function previousPoint(text, end) {
    var start = end - 1
    var low = text.charCodeAt(start)
    if (start > 0 && low >= 0xDC00 && low <= 0xDFFF) {
        var high = text.charCodeAt(start - 1)
        if (high >= 0xD800 && high <= 0xDBFF)
            return { start: start - 1, code: 0x10000 + (high - 0xD800) * 1024 + low - 0xDC00 }
    }
    return { start: start, code: low }
}
function extension(code) {
    return (code >= 0x0300 && code <= 0x036F) || (code >= 0x1AB0 && code <= 0x1AFF) ||
           (code >= 0x1DC0 && code <= 0x1DFF) || (code >= 0x20D0 && code <= 0x20FF) ||
           (code >= 0xFE20 && code <= 0xFE2F) || (code >= 0xFE00 && code <= 0xFE0F) ||
           (code >= 0xE0100 && code <= 0xE01EF) || (code >= 0x1F3FB && code <= 0x1F3FF) ||
           (code >= 0xE0020 && code <= 0xE007F)
}
function regional(code) { return code >= 0x1F1E6 && code <= 0x1F1FF }
// Common chat graphemes: surrogate pairs, combining accents, emoji selectors,
// skin tones, keycaps, regional flags and ZWJ emoji. This is not a complete
// implementation of UAX #29 for every script.
function previousStart(text, end) {
    var pos = Math.max(0, Math.min(text.length, end))
    if (pos === 0) return 0
    var point = previousPoint(text, pos)
    var start = point.start
    while (start > 0 && extension(point.code)) {
        point = previousPoint(text, start)
        start = point.start
    }
    if (regional(point.code)) {
        var count = 1, scan = start
        while (scan > 0) {
            var candidate = previousPoint(text, scan)
            if (!regional(candidate.code)) break
            count++; scan = candidate.start
        }
        if (count % 2 === 0) start = previousPoint(text, start).start
    }
    while (start > 0 && previousPoint(text, start).code === 0x200D) {
        start = previousPoint(text, start).start
        if (start === 0) break
        point = previousPoint(text, start)
        start = point.start
        while (start > 0 && extension(point.code)) {
            point = previousPoint(text, start)
            start = point.start
        }
    }
    return start
}
function erase(editor) {
    var start = editor.selectionStart, end = editor.selectionEnd
    if (start !== end) editor.remove(start, end)
    else if (editor.cursorPosition > 0) {
        var pos = editor.cursorPosition
        editor.remove(previousStart(editor.text, pos), pos)
    }
}
