.pragma library
// Editor chrome only. Dashboard previews always receive the actual store theme.
var colors = Object.freeze({bg:"#0e1018", panel:"#141722", surface:"#181b29", border:"#292f45", accent:"#8552f5", text:"#eef1f8", muted:"#959cb8", secondary:"#7c839e", selected:"#261f42"})

// Stable INI values. Reordering the dashboard catalogue must not change a saved choice.
var ids = Object.freeze({
    "EdgeDeck Original":"edgedeck-original", "OLED Midnight":"oled-midnight",
    "Nord":"nord", "Catppuccin Mocha":"catppuccin-mocha", "Gruvbox":"gruvbox",
    "Cyberpunk":"cyberpunk", "Forest":"forest", "Arctic Light":"arctic-light",
    "Dracula":"dracula", "Tokyo Night":"tokyo-night", "One Dark Pro":"one-dark-pro",
    "Rosé Pine":"rose-pine", "Kanagawa":"kanagawa", "Catppuccin Latte":"catppuccin-latte",
    "Rosé Pine Dawn":"rose-pine-dawn", "GitHub Light":"github-light"
})

function choiceId(t) {
    if (!t || typeof t !== "object") return ""
    if (typeof t.id === "string" && /^[a-z0-9][a-z0-9_-]{0,63}$/.test(t.id)) return t.id
    return Object.prototype.hasOwnProperty.call(ids, t.name) ? ids[t.name] : ""
}

function choices(themes) {
    const list = [{id:"studio-minimal", name:"Studio Minimal", palette:colors, custom:false, mode:"dark"}]
    if (!Array.isArray(themes)) return list
    const seen = Object.create(null)
    seen["studio-minimal"] = true
    for (let i = 0; i < themes.length; ++i) {
        const t = themes[i]
        const cid = choiceId(t)
        if (!cid || seen[cid]) continue
        seen[cid] = true
        list.push({id:cid, name:t.name, palette:t, custom:!!t.custom, mode:t.mode || (luminance(t.bg) > 0.45 ? "light" : "dark")})
    }
    return list
}

function mix(a,b,amount) {
    let result = "#"
    for (let i=1; i<=5; i+=2) {
        const first = parseInt(a.slice(i,i+2),16)
        const last = parseInt(b.slice(i,i+2),16)
        result += ("0"+Math.round(first+(last-first)*amount).toString(16)).slice(-2)
    }
    return result
}

function luminance(hex) {
    function linear(i) {
        const v = parseInt(hex.slice(i,i+2),16)/255
        return v <= 0.04045 ? v/12.92 : Math.pow((v+0.055)/1.055,2.4)
    }
    return .2126*linear(1)+.7152*linear(3)+.0722*linear(5)
}

function contrast(a,b) {
    const x=luminance(a), y=luminance(b)
    return (Math.max(x,y)+.05)/(Math.min(x,y)+.05)
}

function readable(foreground, fallback, backgrounds) {
    for (let i=0; i<=10; ++i) {
        const ink = mix(foreground,fallback,i/10)
        if (backgrounds.every(bg => contrast(ink,bg)>=4.5)) return ink
    }
    return fallback
}

function controlFill(ink, enabled, down, selected, hovered, flat) {
    if (enabled && down) return ink.pressed
    if (selected) return ink.selected
    if (enabled && hovered) return ink.hover
    return flat ? "transparent" : ink.surface
}

// Copy only colors. Widget appearance and geometry never enter the editor.
function resolve(t) {
    const selected = t.selected || mix(t.panel,t.accent,.13)
    const hover = mix(t.surface,t.text,.07)
    const backgrounds = [t.bg,t.panel,t.surface,selected,hover]
    const onAccent = contrast(t.bg,t.accent) >= 4.5 ? t.bg
        : contrast("#000000",t.accent) > contrast("#ffffff",t.accent) ? "#000000" : "#ffffff"
    return Object.freeze({
        bg:t.bg, panel:t.panel, surface:t.surface, border:t.border, text:t.text,
        accent:t.accent, secondary:t.secondary, selected:selected,
        accentText:readable(t.accent,t.text,backgrounds),
        muted:readable(t.muted,t.text,[t.bg,t.panel,t.surface]),
        hover:hover, pressed:t.bg, focus:t.accent, onAccent:onAccent,
        disabled:readable(t.muted,t.text,backgrounds),
        danger:"#b42340", dangerText:"#ffffff", dangerPressed:"#821b30"
    })
}

var fallback = resolve(colors)

// Track visual reparenting (including loaders) without any shared mutable state.
// Detached controls and isolated Qt tests start with the historical palette.
function forItem(item) {
    for (let p = item; p; p = p.parent)
        if (p.studioThemeScope) return p.studioThemeScope.colors
    return fallback
}
