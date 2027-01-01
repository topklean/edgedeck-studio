'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.join(__dirname, '..');
const read = f => fs.readFileSync(path.join(root, f), 'utf8');

const schema = vm.createContext({});
vm.runInContext(read('core/ThemeSchema.js').replace(/^\.pragma library/, ''), schema);

const palette = vm.createContext({});
vm.runInContext(read('studio/StudioPalette.js').replace(/^\.pragma library/, ''), palette);

const { Tokens } = require('./helpers/design_tokens');
const L = require('./helpers/layout')();

const plain = x => JSON.parse(JSON.stringify(x));
let count = 0;
const eq = (a, b, msg) => { assert.deepEqual(plain(a), plain(b), msg); count++; };
const ok = (v, msg) => { assert.ok(v, msg); count++; };

// 1. Built-in catalogue integrity (16 themes, historical indices 0..7 preserved)
eq(L.themes.length, 16, '16 built-in themes');
eq(L.themes.slice(0, 8).map(t => t.name), [
    'EdgeDeck Original', 'OLED Midnight', 'Nord', 'Catppuccin Mocha',
    'Gruvbox', 'Cyberpunk', 'Forest', 'Arctic Light'
], 'historical indices 0..7 unchanged');
eq(L.themes.slice(8).map(t => t.id), [
    'dracula', 'tokyo-night', 'one-dark-pro', 'rose-pine',
    'kanagawa', 'catppuccin-latte', 'rose-pine-dawn', 'github-light'
], '8 new popular themes appended');

const ids = new Set(L.themes.map(t => t.id));
eq(ids.size, 16, 'all built-in theme IDs unique');

// 2. Light/dark detection via luminance (no hardcoded Arctic Light name dependency)
for (const t of L.themes) {
    const expectedLight = t.mode === 'light';
    eq(schema.isLightTheme(t), expectedLight, 'schema.isLightTheme ' + t.name);
    eq(Tokens.isLightTheme(t), expectedLight, 'Tokens.isLightTheme ' + t.name);
    eq(Tokens.iconPath(t, 'volume-on'), (expectedLight ? 'dark/' : '') + 'volume-on.svg', 'iconPath ' + t.name);
}
// Custom light theme with arbitrary name must also get dark icons
const customLight = { name: 'Solarized Paper', bg: '#fdf6e3', panel: '#ffffff', surface: '#eee8d5', border: '#93a1a1', text: '#073642', muted: '#586e75', accent: '#268bd2', secondary: '#2aa198' };
eq(Tokens.isLightTheme(customLight), true, 'custom light detected by luminance');
eq(Tokens.iconPath(customLight, 'zoom-in'), 'dark/zoom-in.svg', 'custom light uses dark icons');

// 3. ThemeSchema normalization (flat & declarative JSON formats)
const flatRes = schema.normalizeTheme(customLight, { custom: true });
ok(flatRes.ok, 'flat theme normalized');
eq(flatRes.theme.id, 'solarized-paper');
eq(flatRes.theme.mode, 'light');
eq(flatRes.theme.black, '#090e18');
eq(flatRes.theme.custom, true);

const declarativeJson = schema.serializeTheme(flatRes.theme);
ok(typeof declarativeJson === 'string' && declarativeJson.includes('"schemaVersion": 1'), 'serialized declarative JSON');
const roundTrip = schema.parseThemesFile(declarativeJson);
ok(roundTrip.ok, 'round-trip single declarative JSON');
eq(roundTrip.themes.length, 1);
eq(roundTrip.themes[0].id, 'solarized-paper');
eq(roundTrip.themes[0].bg, '#fdf6e3');

// 4. Reject invalid themes gracefully
eq(schema.normalizeTheme(null).ok, false, 'reject null');
eq(schema.normalizeTheme({ name: '   ' }).ok, false, 'reject blank name');
eq(schema.normalizeTheme({ name: 'Broken', bg: 'red' }).ok, false, 'reject non-hex color');
eq(schema.parseThemesFile('{bad json').ok, false, 'reject malformed JSON');

// 5. Merge protection: custom themes cannot override built-in IDs
const merged = schema.mergeThemes(L.themes, [
    { id: 'nord', name: 'Fake Nord', bg: '#000000', panel: '#111111', surface: '#222222', border: '#333333', text: '#ffffff', muted: '#aaaaaa', accent: '#00ff00', secondary: '#ff00ff' },
    flatRes.theme
]);
eq(merged.length, 17, 'built-in nord protected, custom appended');
eq(merged[2].name, 'Nord', 'built-in nord untouched');
eq(merged[16].id, 'solarized-paper', 'custom theme appended');

// 6. StudioPalette choices automatically includes custom themes
const studioChoices = palette.choices(merged);
eq(studioChoices.length, 18, 'Studio Minimal + 16 built-in + 1 custom');
eq(studioChoices[17].id, 'solarized-paper');
eq(studioChoices[17].custom, true);
const customInk = palette.resolve(studioChoices[17].palette);
ok(palette.contrast(customInk.text, customInk.panel) >= 4.5, 'custom light Studio contrast');

// 7. Unique ID collision avoidance
eq(schema.uniqueThemeId('nord', ['nord', 'nord-2']), 'nord-3', 'collision suffixing');

// 8. LayoutOptions themeId validation (schema 1 backward compatibility)
eq(L.globalOption('themeId', ''), '', 'empty themeId allowed');
eq(L.globalOption('themeId', 'dracula'), 'dracula', 'valid themeId preserved');
eq(L.globalOption('themeId', 'Solarized_Custom-1'), 'solarized_custom-1', 'lowercased valid themeId');
eq(L.globalOption('themeId', '../evil'), '', 'invalid themeId rejected');

// 9. Themes file serialization round-trip (including Themes v2 bgGradient, semantic, preset)
const v2Theme = Object.assign({}, flatRes.theme, {
    bgGradient: '#eee8d5',
    semantic: { success: '#2aa198', warning: '#b58900', danger: '#dc322f', live: '#859900' },
    preset: { buttonShape: 'pill', widgetStyle: 'outline', widgetOpacity: 85, sliderHandleStyle: 'soft-b', bogusKey: 'ignored' }
});
const v2Norm = schema.normalizeTheme(v2Theme, { custom: true });
ok(v2Norm.ok, 'v2 theme normalized');
eq(v2Norm.theme.bgGradient, '#eee8d5', 'v2 bgGradient preserved');
eq(v2Norm.theme.semantic.danger, '#dc322f', 'v2 semantic color preserved');
eq(v2Norm.theme.preset, { buttonShape: 'pill', widgetStyle: 'outline', widgetOpacity: 85, sliderHandleStyle: 'soft-b' }, 'v2 preset sanitized');
eq(schema.hasPreset(v2Norm.theme), true, 'hasPreset true');

const fileText = schema.serializeThemesFile([v2Norm.theme]);
const reloaded = schema.parseThemesFile(fileText);
ok(reloaded.ok && reloaded.themes.length === 1 && reloaded.themes[0].id === 'solarized-paper', 'themes.json round-trip');
eq(reloaded.themes[0].bgGradient, '#eee8d5', 'themes.json v2 bgGradient round-trip');
eq(reloaded.themes[0].semantic.live, '#859900', 'themes.json v2 semantic round-trip');
eq(reloaded.themes[0].preset.buttonShape, 'pill', 'themes.json v2 preset round-trip');

console.log('Themes catalogue, luminance & JSON schema: ' + count + ' assertions PASS');
