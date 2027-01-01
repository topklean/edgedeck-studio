// Design values in logical QML pixels. Keep intentional variants separate.
// This file is also read by the Node regression suite (no Qt dependency).
var widgetRadius = 7
var sectionRadius = 8
var cardRadius = 12
var buttonRadius = 8
var compactRadius = 4
var menuRadius = 6
var settingsRadius = 10
var avatarRadius = 5
var borderWidth = 1
var toolbarWidth = 472
var toolbarHeight = 48
var toolbarRadius = 12
var toolbarPadding = 4
var toolbarSpacing = 4
var toolbarOpacity = 0.90
var toolbarBorderOpacity = 0.65
var iconButtonSize = 40
// Optional outline of the entire Twitch bar; independent of button borders.
function twitchToolbarBorderWidth(appearance) {
    return appearance && appearance.twitchToolbarShowBorder === false ? 0 : 1
}
// Background alpha only: never change the opacity of the controls themselves.
function twitchToolbarBackgroundOpacity(appearance) {
    const value = appearance && Number.isFinite(appearance.twitchToolbarPreview) ? appearance.twitchToolbarPreview : appearance && appearance.twitchToolbarOpacity
    return Number.isFinite(value) ? Math.max(0, Math.min(100, value)) / 100 : toolbarOpacity
}
// Dock flush to the chat top. The canvas reserves its own narrow edge and
// routes pointer events outside the dock footprint to global navigation.
function twitchToolbarDockY(stripBottom, padding, maxY) {
    return 0
}
// Toolbar geometry: five commands and a grip, with an optional full selector.
function twitchToolbarLayout(widgetWidth, chatWidth, pinned) {
    const w = Math.max(0, Number.isFinite(widgetWidth) ? widgetWidth : 0)
    const pane = pinned ? Math.min(w, Math.max(0, Number.isFinite(chatWidth) ? chatWidth : 0)) : w
    const margin = Math.min(8, pane / 10)
    const available = Math.min(toolbarWidth, Math.max(0, pane - 2 * margin))
    const grip = 28, commands = 5, selectorMin = 110
    const compactNatural = 2 * toolbarPadding + grip + commands * iconButtonSize + commands * toolbarSpacing
    const fullMin = compactNatural + toolbarSpacing + selectorMin
    const compact = available < fullMin
    const width = compact ? Math.min(available, compactNatural) : available
    const scale = compact ? Math.min(1, width / compactNatural) : 1
    return { width: width, height: toolbarHeight * scale, compact: compact,
        scale: scale, padding: toolbarPadding * scale, spacing: toolbarSpacing * scale,
        grip: grip * scale, button: iconButtonSize * scale,
        selector: compact ? 0 : width - compactNatural - toolbarSpacing }
}
var iconSize = 20
var selectorAvatarSize = 30
var selectorFont = 18
var favoriteRowHeight = 36
var favoriteAvatarSize = 24
var favoriteFont = 16
var favoriteSpacing = 6
var offlineNameOpacity = 0.65
var offlineAvatarOpacity = 0.50
var obsDisconnectedOpacity = 0.46
var obsDisconnectedStatusOpacity = 0.56
var liveColor = "#56d6a0"
var fadeMs = 180
var drawerMs = 220
var drawerRadius = 18
var drawerRim = 3
var drawerCloseRadius = 9
var rimRadius = 12
var rimThickness = 2
var audioCoqueRadius = 14
var audioStripRadius = 5
var audioCoqueStripRadius = 9
var audioHandleRadius = 4
var audioCoqueHandleRadius = 6
var audioHandleWidth = 34
var audioHandleHeight = 20
var audioTrackWidth = 7
var audioTrackRadius = 4
var progressRadius = 3
var studioHeadingFont = 15
var studioSmallFont = 12
var studioTabRadius = 6
var studioTabMinRadius = 5

// Preserve original-theme legacy color overrides exactly. Other themes use
// the shared roles from core/Layout.js; no additional palette or store.
function shade(theme, original, role) {
    return !theme || theme.name === "EdgeDeck Original" ? original : theme[role]
}

// User appearance overrides only the visual face, never the input geometry.
// Keep the exact historical radius for Original, including compact variants.
function buttonRadiusFor(appearance, original, width, height) {
    const shape = appearance ? appearance.buttonShape : "original"
    if (shape === "square") return 0
    if (shape !== "rounded" && shape !== "pill") return original
    const limit = Math.max(0, Math.min(width, height) / 2)
    return shape === "pill" ? limit : Math.min(12, limit)
}
function buttonFill(appearance, original, filled) {
    const style = appearance ? appearance.buttonStyle : "original"
    return style === "outline" ? "transparent" : style === "filled" ? filled : original
}

// Global visual preferences; original preserves the exact local variant.
function familyRadius(theme, key, original, width, height) {
    return buttonRadiusFor({buttonShape:theme ? theme[key] : "original"}, original, width, height)
}
function widgetBorder(theme, original, frameless) {
    return frameless || (theme && theme.widgetStyle === "flat") ? 0 : original
}
function widgetFill(theme, original, frameless) {
    if (frameless || (theme && theme.widgetStyle === "outline")) return "transparent"
    const opacity = theme && Number.isFinite(theme.widgetOpacity) ? theme.widgetOpacity : 100
    if (opacity === 100) return original
    // Palette roles are hex RGB; keep alpha confined to the background.
    const hex = String(original)
    if (!/^#[0-9a-f]{6}$/i.test(hex)) return original
    return "#" + Math.round(255*Math.max(0,Math.min(100,opacity))/100).toString(16).padStart(2,"0") + hex.slice(1)
}
function iconSizeFor(theme, original, limit) {
    const scale = theme && Number.isFinite(theme.iconScale) ? Math.max(75,Math.min(125,theme.iconScale))/100 : 1
    return Math.max(0,Math.min(original*scale,limit))
}
function iconInk(theme, original) {
    const role = theme ? theme.iconColor : "original"
    return ['accent','text','muted'].includes(role) && theme[role] ? theme[role] : original
}
function sliderInk(theme, original) {
    const role = theme ? theme.sliderStyle : "original"
    return ['accent','muted'].includes(role) && theme[role] ? theme[role] : original
}
// Flare is confined to the spare horizontal margin; no change to content size.
function drawerFlare(availableWidth, panelWidth, panelHeight, requested) {
    const radius = Number.isFinite(requested) ? Math.max(0,Math.min(80,requested)) : 14
    return Math.max(0,Math.min(radius,(availableWidth-panelWidth)/2, panelHeight/4,panelWidth/2))
}

function themeLuminance(hex) {
    if (typeof hex !== "string" || !/^#[0-9a-fA-F]{6}$/.test(hex)) return 0
    function linear(i) {
        const v = parseInt(hex.slice(i, i + 2), 16) / 255
        return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear(1) + 0.7152 * linear(3) + 0.0722 * linear(5)
}
function isLightTheme(theme) {
    if (!theme || typeof theme !== "object") return false
    if (theme.mode === "light") return true
    if (theme.mode === "dark") return false
    if (typeof theme.bg === "string" && /^#[0-9a-fA-F]{6}$/.test(theme.bg))
        return themeLuminance(theme.bg) > 0.45
    return theme.name === "Arctic Light"
}
function iconPath(theme, glyph) {
    const weight = theme ? theme.iconWeight : "original"
    const weighted = glyph !== "play" && glyph !== "stop" && (weight === "thin" || weight === "bold")
    const dark = isLightTheme(theme) && (!theme.iconColor || theme.iconColor === "original")
    return (weighted ? weight+"/" : "") + (dark ? "dark/" : "") + glyph + ".svg"
}
function sliderWidth(theme) {
    return theme && Number.isFinite(theme.sliderTrackWidth) ? Math.max(4,Math.min(12,theme.sliderTrackWidth)) : audioTrackWidth
}

// Width of a complete audio channel, independent of track stroke and handle.
// Zero/absent preserves the historical fit-to-viewport algorithm.
function audioStripWidth(theme, availableWidth, count, spacing = 5) {
    const fixed = theme ? theme.audioStripWidth : 0
    if (Number.isFinite(fixed) && fixed !== 0) return Math.round(Math.max(70,Math.min(150,fixed)))
    const w = Number.isFinite(availableWidth) ? availableWidth : 0
    const n = Number.isFinite(count) ? Math.max(0,count) : 0
    return Math.max(70,Math.min(112,(w-spacing*Math.max(0,n-1))/Math.max(1,n)))
}

// Drawer content: 8 px host margins and 4 px mixer margins per side.
function audioDrawerWidth(theme, screenWidth, count, spacing = 5) {
    const cap=Math.max(0,Math.min(1000,screenWidth-32));
    const n=Math.max(0,Math.floor(count));
    const strip=audioStripWidth(theme, Math.max(0,cap-24),n,spacing);
    const natural=n*strip+Math.max(0,n-1)*spacing+24;
    return Math.min(cap,Math.max(n===0?220:160,Math.ceil(natural)));
}

// Physical-console models: 30 x 50 face (32 wide for Precision), with
// symmetric padding for stroke/shadow. Keep the centre on the volume axis.
var audioProHandleWidth = 34
var audioProHandleHeight = 56
function audioProStyle(style) {
    return style === "studio-pro" || style === "aluminium-minimal" || style === "precision"
}
// Eighth optional model. Existing IDs and dimensions remain unchanged.
function audioFaderTrackWidth(theme, style) {
    return style === "soft-b" ? Math.max(14, Math.min(18, sliderWidth(theme) + 7)) : sliderWidth(theme)
}
function audioFaderHandleHeight(style, availableHeight, inDrawer = false) {
    if (style === "soft-b") return Math.min(inDrawer ? 20 : 24, Math.max(0, (Number.isFinite(availableHeight) ? availableHeight : 40) * .6))
    if (!audioProStyle(style)) return inDrawer ? 18 : audioHandleHeight
    const space = Number.isFinite(availableHeight) ? availableHeight : audioProHandleHeight / 0.6
    return Math.max(0, Math.min(inDrawer ? 44 : audioProHandleHeight, space * 0.6))
}
function audioFaderHandleWidth(style, handleHeight, inDrawer = false) {
    if (style === "soft-b") return inDrawer ? 24 : 26
    return audioProStyle(style) ? audioProHandleWidth * handleHeight / audioProHandleHeight : inDrawer ? 30 : audioHandleWidth
}


// Native visual peak, not the volume setting and not calibrated dBFS.
// Two independent 6 px columns and a 1 px gap fit the legacy 70 px strip.
var audioMeterChannelWidth = 6
var audioMeterChannelGap = 1
var audioMeterWidth = 2 * audioMeterChannelWidth + audioMeterChannelGap
var audioMeterGap = 1
var audioMeterSegments = 14
function audioPeakLevel(peak) {
    return Number.isFinite(peak) && peak >= 0.02 ? Math.min(1, peak) : 0;
}
function audioPeakSegments(level, count = audioMeterSegments) {
    const v = audioPeakLevel(level);
    return v > 0 ? Math.min(count, Math.ceil(v * count)) : 0;
}
function audioPeakInk(index, count = audioMeterSegments) {
    return index >= count-1 ? "#ef6667" : index >= count-4 ? "#e6be65" : "#61c997";
}

// Twitch compose overlay: alpha applies only to surfaces, not text or icons.
var chatKeyboardHeight = 162
var chatKeyboardPadding = 5
var chatKeyboardGap = 3
var chatKeyboardOpacity = 0.60
var chatKeyboardKeyOpacity = 0.88
// Studio audio selector: logical pixels before the Studio zoom.
var studioAudioOptionHeight = 44
var studioAudioOptionFont = 13
var studioAudioMaxRows = 7
// Studio track selection rows inside the already scaled canvas.
var studioTrackRowHeight = 44
var studioTrackIndicatorSize = 24
var studioTrackFont = 15
