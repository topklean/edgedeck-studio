.pragma library
// Pure LRC / Enhanced LRC (karaoke word-by-word) / plain lyrics parser and timing helpers.
// Zero Qt dependency: directly testable in Node and usable in QML.

function escapeHtml(text) {
    return String(text || "")
        .replace(/&/g, "&amp;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;")
        .replace(/"/g, "&quot;")
}

function buildEstimatedWords(text, startMs, endMs) {
    const clean = String(text || "").trim()
    if (!clean) return []
    const tokens = clean.split(/(\s+)/)
    const words = []
    let totalWeight = 0
    for (let i = 0; i < tokens.length; ++i) {
        const tk = tokens[i]
        if (!tk) continue
        const isSpace = /^\s+$/.test(tk)
        const weight = isSpace ? 0.35 : Math.max(1.5, tk.length)
        words.push({ text: tk, isSpace: isSpace, weight: weight, timeMs: startMs, endMs: endMs })
        totalWeight += weight
    }
    if (words.length === 0 || totalWeight <= 0) return []
    // Cap instrumental tail so words finish singing naturally
    const sungSpan = Math.max(300, Math.min(endMs - startMs, Math.max(1800, clean.length * 115), 11000))
    let cursor = startMs
    for (let i = 0; i < words.length; ++i) {
        const dur = (words[i].weight / totalWeight) * sungSpan
        words[i].timeMs = Math.round(cursor)
        cursor += dur
        words[i].endMs = Math.round(cursor)
    }
    return words
}

function parseTimestampMs(minStr, secStr, fracStr) {
    const m = parseInt(minStr, 10)
    const s = parseInt(secStr, 10)
    if (!Number.isFinite(m) || !Number.isFinite(s) || m < 0 || s < 0) return -1
    let ms = 0
    if (fracStr && fracStr.length > 0) {
        const clean = fracStr.slice(0, 3)
        if (clean.length === 1) ms = parseInt(clean, 10) * 100
        else if (clean.length === 2) ms = parseInt(clean, 10) * 10
        else ms = parseInt(clean, 10)
        if (!Number.isFinite(ms)) ms = 0
    }
    return m * 60000 + s * 1000 + ms
}

function parseEnhancedWords(body, lineStartMs) {
    const wordRe = /<(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?>([^<]*)/g
    const words = []
    let match = null
    let prefixEnd = -1
    while ((match = wordRe.exec(body)) !== null) {
        if (prefixEnd < 0) prefixEnd = match.index
        const t = parseTimestampMs(match[1], match[2], match[3] || "")
        if (t < 0) continue
        words.push({ timeMs: t, endMs: -1, text: match[4] || "" })
    }
    if (words.length === 0) return { text: body.trim(), words: [] }
    if (prefixEnd > 0) {
        const lead = body.slice(0, prefixEnd)
        if (lead.trim().length > 0) {
            words.unshift({ timeMs: lineStartMs, endMs: words[0].timeMs, text: lead })
        }
    }
    for (let i = 0; i < words.length - 1; ++i) {
        words[i].endMs = Math.max(words[i].timeMs + 60, words[i + 1].timeMs)
    }
    const plain = words.map(w => w.text).join("").replace(/\s+/g, " ").trim()
    return { text: plain, words: words }
}

function parseLyrics(syncedLrc, plainText) {
    const rawSynced = typeof syncedLrc === "string" ? syncedLrc : ""
    const rawPlain = typeof plainText === "string" ? plainText : ""
    let fileOffsetMs = 0
    const entries = []
    let hasWordTiming = false

    if (rawSynced.trim().length > 0) {
        const rawLines = rawSynced.replace(/\r\n/g, "\n").replace(/\r/g, "\n").split("\n")
        const tagRe = /\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]/g
        const offsetRe = /^\[offset:\s*([+-]?\d+)\s*\]$/i
        const metaRe = /^\[(?:ti|ar|al|au|by|re|ve|length):.*\]$/i

        for (let i = 0; i < rawLines.length; ++i) {
            const line = rawLines[i].trim()
            if (!line) continue
            const offMatch = offsetRe.exec(line)
            if (offMatch) {
                const parsedOff = parseInt(offMatch[1], 10)
                if (Number.isFinite(parsedOff)) fileOffsetMs = Math.max(-30000, Math.min(30000, parsedOff))
                continue
            }
            if (metaRe.test(line)) continue

            const timestamps = []
            tagRe.lastIndex = 0
            let m = null
            let lastEnd = 0
            while ((m = tagRe.exec(line)) !== null) {
                const t = parseTimestampMs(m[1], m[2], m[3] || "")
                if (t >= 0) timestamps.push(t)
                lastEnd = m.index + m[0].length
            }
            if (timestamps.length === 0) continue

            const body = line.slice(lastEnd).trim()
            for (let j = 0; j < timestamps.length; ++j) {
                const tMs = timestamps[j]
                const parsed = parseEnhancedWords(body, tMs)
                if (parsed.words.length > 0) hasWordTiming = true
                entries.push({
                    timeMs: tMs,
                    text: parsed.text,
                    words: parsed.words
                })
            }
        }
    }

    if (entries.length > 0) {
        entries.sort((a, b) => a.timeMs - b.timeMs)
        for (let i = 0; i < entries.length; ++i) {
            const nextMs = (i + 1 < entries.length) ? entries[i + 1].timeMs : (entries[i].timeMs + 4500)
            entries[i].endMs = Math.max(entries[i].timeMs + 250, nextMs)
            const w = entries[i].words
            if (w && w.length > 0) {
                if (w[w.length - 1].endMs < 0) {
                    w[w.length - 1].endMs = Math.max(w[w.length - 1].timeMs + 150, entries[i].endMs)
                }
            } else if (entries[i].text.length > 0) {
                entries[i].words = buildEstimatedWords(entries[i].text, entries[i].timeMs, entries[i].endMs)
            }
        }
        return {
            hasLyrics: true,
            synced: true,
            hasWordTiming: hasWordTiming,
            fileOffsetMs: fileOffsetMs,
            lines: entries,
            plainLines: entries.map(e => e.text).filter(s => s.length > 0)
        }
    }

    const fallbackSource = rawPlain.trim().length > 0 ? rawPlain : rawSynced
    const plainLines = fallbackSource
        .replace(/\r\n/g, "\n")
        .replace(/\r/g, "\n")
        .split("\n")
        .map(s => s.trim())
    const hasContent = plainLines.some(s => s.length > 0)
    return {
        hasLyrics: hasContent,
        synced: false,
        hasWordTiming: false,
        fileOffsetMs: 0,
        lines: [],
        plainLines: hasContent ? plainLines : []
    }
}

function activeLineIndex(lines, posMs, offsetMs) {
    if (!Array.isArray(lines) || lines.length === 0) return -1
    const eff = (Number.isFinite(posMs) ? posMs : 0) + (Number.isFinite(offsetMs) ? offsetMs : 0)
    if (eff < lines[0].timeMs) return -1
    let lo = 0
    let hi = lines.length - 1
    let ans = 0
    while (lo <= hi) {
        const mid = (lo + hi) >> 1
        if (lines[mid].timeMs <= eff) {
            ans = mid
            lo = mid + 1
        } else {
            hi = mid - 1
        }
    }
    return ans
}

function lineProgress(lines, index, posMs, offsetMs, durationMs) {
    if (!Array.isArray(lines) || index < 0 || index >= lines.length) return 0
    const cur = lines[index]
    const eff = (Number.isFinite(posMs) ? posMs : 0) + (Number.isFinite(offsetMs) ? offsetMs : 0)
    if (eff <= cur.timeMs) return 0
    let endMs = cur.endMs
    if (!Number.isFinite(endMs) || endMs <= cur.timeMs) {
        if (index + 1 < lines.length) endMs = lines[index + 1].timeMs
        else if (Number.isFinite(durationMs) && durationMs > cur.timeMs) endMs = durationMs
        else endMs = cur.timeMs + 4500
    }
    // Cap long instrumental gaps so the highlight finishes smoothly over sung text
    const span = Math.max(250, Math.min(endMs - cur.timeMs, 12000))
    return Math.max(0, Math.min(1, (eff - cur.timeMs) / span))
}

function wordStateAt(line, posMs, offsetMs) {
    if (!line || !Array.isArray(line.words) || line.words.length === 0) {
        return { activeWordIndex: -1, wordProgress: 0 }
    }
    const eff = (Number.isFinite(posMs) ? posMs : 0) + (Number.isFinite(offsetMs) ? offsetMs : 0)
    const words = line.words
    let idx = -1
    for (let i = 0; i < words.length; ++i) {
        if (words[i].timeMs <= eff) idx = i
        else break
    }
    if (idx < 0) return { activeWordIndex: -1, wordProgress: 0 }
    const w = words[idx]
    const span = Math.max(80, (w.endMs > w.timeMs ? w.endMs : w.timeMs + 350) - w.timeMs)
    const prog = Math.max(0, Math.min(1, (eff - w.timeMs) / span))
    return { activeWordIndex: idx, wordProgress: prog }
}

function toCssColor(col, fallback) {
    const s = String(col || fallback || "#ffffff").trim()
    // Convert Qt QML #AARRGGBB 8-digit hex into standard CSS rgba(r,g,b,a) understood by Qt RichText
    const m = /^#([0-9a-fA-F]{2})([0-9a-fA-F]{2})([0-9a-fA-F]{2})([0-9a-fA-F]{2})$/.exec(s)
    if (m) {
        const a = (parseInt(m[1], 16) / 255).toFixed(3)
        const r = parseInt(m[2], 16)
        const g = parseInt(m[3], 16)
        const b = parseInt(m[4], 16)
        return "rgba(" + r + "," + g + "," + b + "," + a + ")"
    }
    return s
}

function renderKaraokeLineHtml(line, posMs, offsetMs, sungColor, currentColor, upcomingColor, currentBgColor) {
    if (!line || !line.text) return ""
    const words = Array.isArray(line.words) && line.words.length > 0
        ? line.words
        : buildEstimatedWords(line.text, line.timeMs || 0, line.endMs || ((line.timeMs || 0) + 4000))
    if (words.length === 0) return escapeHtml(line.text)

    const eff = (Number.isFinite(posMs) ? posMs : 0) + (Number.isFinite(offsetMs) ? offsetMs : 0)
    const cSung = toCssColor(sungColor, "#63e6e2")
    const cCur = toCssColor(currentColor, "#ffffff")
    const cUp = toCssColor(upcomingColor, "rgba(180,196,218,0.36)")
    const cBg = toCssColor(currentBgColor, "rgba(99,230,226,0.28)")

    let activeIdx = -1
    for (let i = 0; i < words.length; ++i) {
        if (words[i].timeMs <= eff) activeIdx = i
        else break
    }
    // If cursor is on whitespace, keep highlight on the nearest non-space word
    if (activeIdx >= 0 && words[activeIdx].isSpace && activeIdx + 1 < words.length && words[activeIdx + 1].timeMs <= eff + 120) {
        activeIdx = activeIdx + 1
    }

    let html = ""
    for (let i = 0; i < words.length; ++i) {
        const w = words[i]
        const esc = escapeHtml(w.text)
        if (w.isSpace) {
            html += esc
            continue
        }
        if (i < activeIdx) {
            html += '<span style="color:' + cSung + ';font-weight:700;">' + esc + '</span>'
        } else if (i === activeIdx) {
            html += '<span style="color:' + cCur + ';background-color:' + cBg + ';font-weight:800;">&nbsp;' + esc + '&nbsp;</span>'
        } else {
            html += '<span style="color:' + cUp + ';font-weight:500;">' + esc + '</span>'
        }
    }
    return html
}

function formatOffset(offsetMs) {
    const ms = Number.isFinite(offsetMs) ? Math.round(offsetMs) : 0
    if (ms === 0) return "0.0 s"
    const sec = (Math.abs(ms) / 1000).toFixed(1)
    return (ms > 0 ? "+" : "−") + sec + " s"
}
