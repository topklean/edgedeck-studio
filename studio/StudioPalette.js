.pragma library
// Editor chrome only. Dashboard previews always receive the actual store theme.
var colors = Object.freeze({bg:"#111318", panel:"#1b1f27", surface:"#252b35", border:"#303642", accent:"#78d8ce", text:"#e5e9f0", muted:"#a1aab8", secondary:"#85909f", selected:"#293a40"})

// Stable INI values. Reordering the dashboard catalogue must not change a saved choice.
var ids = Object.freeze({
    "EdgeDeck Original":"edgedeck-original", "OLED Midnight":"oled-midnight",
    "Nord":"nord", "Catppuccin Mocha":"catppuccin-mocha", "Gruvbox":"gruvbox",
    "Cyberpunk":"cyberpunk", "Forest":"forest", "Arctic Light":"arctic-light"
})

function choices(themes) {
    return [{id:"studio-minimal", name:"Studio Minimal", palette:colors}].concat(
        themes.filter(t => Object.prototype.hasOwnProperty.call(ids,t.name))
              .map(t => ({id:ids[t.name], name:t.name, palette:t})))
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
