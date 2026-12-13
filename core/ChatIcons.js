// Escape all chatter text. Only generated HTTP(S) anchors and official CDN images are rendered.
function parseList(value) {
    try { var a = JSON.parse(value || '[]'); return Array.isArray(a) ? a : [] }
    catch (_) { return [] }
}
function escapeText(value) {
    return String(value === undefined || value === null ? '' : value)
        .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;').replace(/'/g, '&#39;').replace(/\r\n|\r|\n/g, '<br/>')
}
function emoteUrl(url) {
    return typeof url === 'string' && /^https:\/\/static-cdn\.jtvnw\.net\/emoticons\/v2\/[a-zA-Z0-9_-]{1,128}\/static\/dark\/2\.0$/.test(url)
}
function badgeUrl(url) {
    return typeof url === 'string' && /^https:\/\/static-cdn\.jtvnw\.net\/badges\/v1\/[a-zA-Z0-9_-]{1,128}\/[123]$/.test(url)
}
function emoteUrls(pieces) {
    var result = []
    for (var p of pieces) if (p && emoteUrl(p.url) && result.indexOf(p.url) === -1 && result.length < 40) result.push(p.url)
    return result
}
// No implicit navigation or previews. Reject credentials, control characters,
// backslashes and non-web schemes before handing a link to the desktop.
function webUrl(value) {
    if (typeof value !== 'string' || value.length > 4096 || /[\s\x00-\x1f\x7f\u200b-\u200f\u202a-\u202e\u2066-\u2069\\<>"']/.test(value)) return ''
    var url = /^www\./i.test(value) ? 'https://' + value : value
    var match = /^https?:\/\/([^/?#]+)(?:[/?#].*)?$/i.exec(url)
    if (!match) return ''
    var host = /^(?:\[[0-9a-f:.]+\]|[a-z0-9\u00c0-\uffef](?:[a-z0-9\u00c0-\uffef.-]*[a-z0-9\u00c0-\uffef])?)(?::([0-9]{1,5}))?$/i.exec(match[1])
    if (!host || (host[1] && (Number(host[1]) < 1 || Number(host[1]) > 65535))) return ''
    return url
}
// StyledText does not consistently decode HTML entities in href attributes.
// Store an encoded opaque anchor; only the validated decoded web URL is opened.
function anchorFor(url) {
    try { return 'edgedeck-link:' + encodeURIComponent(url) } catch (_) { return '' }
}
function urlFromAnchor(anchor) {
    if (typeof anchor !== 'string' || anchor.indexOf('edgedeck-link:') !== 0) return ''
    try { return webUrl(decodeURIComponent(anchor.slice(14))) } catch (_) { return '' }
}
function trimLink(value) {
    var end = value.length
    while (end > 0) {
        var c = value.charAt(end - 1)
        if (/[.,!?;:]/.test(c)) { end--; continue }
        var open = c === ')' ? '(' : c === ']' ? '[' : c === '}' ? '{' : ''
        if (!open) break
        var part = value.slice(0, end), balance = 0
        for (var i = 0; i < part.length; i++) {
            if (part.charAt(i) === open) balance++
            else if (part.charAt(i) === c) balance--
        }
        if (balance >= 0) break
        end--
    }
    return value.slice(0, end)
}
function linkify(value) {
    var text = String(value === undefined || value === null ? '' : value)
    var re = /(^|[\s([{<>"'])((?:https?:\/\/|www\.)[^\s<>"']+)/gi
    var result = '', last = 0, m
    while ((m = re.exec(text)) !== null) {
        var start = m.index + m[1].length
        var label = trimLink(m[2]), url = webUrl(label)
        var anchor = url ? anchorFor(url) : ''
        if (!anchor) continue
        result += escapeText(text.slice(last, start))
        result += '<a href="' + anchor + '">' + escapeText(label) + '</a>'
        last = start + label.length
    }
    return result + escapeText(text.slice(last))
}
// A single scale factor keeps the original aspect ratio. Only the final
// integer pixel dimensions are rounded, as required by Qt StyledText.
function emoteDimensions(width, height, size, maxWidth) {
    if (!Number.isFinite(width) || !Number.isFinite(height) || width <= 0 || height <= 0 ||
        !Number.isFinite(size) || !Number.isFinite(maxWidth) || maxWidth < 1) return null
    var px = Math.max(12, Math.min(64, Math.round(size)))
    var limit = Math.floor(maxWidth)
    var scale = Math.min(px / height, limit / width)
    return { width: Math.max(1, Math.min(limit, Math.round(width * scale))),
             height: Math.max(1, Math.min(px, Math.round(height * scale))) }
}
function render(pieces, fallback, loaded, size, maxWidth) {
    if (!pieces.length) return linkify(fallback)
    var output = '', pending = ''
    for (var p of pieces) {
        if (!p || typeof p.text !== 'string') return linkify(fallback)
        var image = emoteUrl(p.url) ? loaded[p.url] : null
        var dimensions = image ? emoteDimensions(image.width, image.height, size, maxWidth) : null
        if (dimensions) {
            output += linkify(pending); pending = ''
            output += '<img src="' + p.url + '" width="' + dimensions.width + '" height="' + dimensions.height + '"/>'
        } else pending += p.text
    }
    return output + linkify(pending)
}
