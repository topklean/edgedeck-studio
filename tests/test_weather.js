const assert = require("assert");
const fs = require("fs");
const path = require("path");
const vm = require("vm");

const root = path.join(__dirname, "..");

function loadQmlJs(relPath) {
    const src = fs.readFileSync(path.join(root, relPath), "utf8").replace(/^\.pragma\s+library\s*/m, "");
    const ctx = {};
    vm.runInNewContext(src, ctx, { filename: relPath });
    return ctx;
}

const W = loadQmlJs("modules/weather/Weather.js");

let passed = 0;
function ok(cond, msg) {
    assert.ok(cond, msg);
    passed += 1;
}
function eq(a, b, msg) {
    assert.strictEqual(a, b, msg);
    passed += 1;
}

// 1. Default preferences & validation rules
const defs = JSON.parse(W.preferences("{}"));
eq(defs.cityName, "Paris");
eq(defs.lat, 48.8566);
eq(defs.lon, 2.3522);
eq(defs.units, "metric");
eq(defs.displayMode, "auto");
eq(defs.hourlyStyle, "bars");
eq(defs.refreshMinutes, 15);
eq(defs.showDetails, true);
eq(defs.showApparent, true);
eq(defs.showAmbientTint, true);

eq(W.contract.kind, "weather");
eq(W.contract.version, 1);
eq(W.contract.rules.lat(120), 90);
eq(W.contract.rules.lat(-95), -90);
eq(W.contract.rules.lat("bad"), undefined);
eq(W.contract.rules.lon(200), 180);
eq(W.contract.rules.units("imperial"), "imperial");
eq(W.contract.rules.units("kelvin"), undefined);
eq(W.contract.rules.displayMode("hourly"), "hourly");
eq(W.contract.rules.displayMode("invalid"), undefined);
eq(W.contract.rules.hourlyStyle("gradient"), "gradient");
eq(W.contract.rules.hourlyStyle("bars"), "bars");
eq(W.contract.rules.hourlyStyle("other"), undefined);
eq(W.contract.rules.refreshMinutes(30), 30);
eq(W.contract.rules.showDetails(false), false);

// 2. WMO icon, tint, formatting and demo forecast
eq(W.wmoIcon(0, true), "sun");
eq(W.wmoIcon(0, false), "moon");
eq(W.wmoIcon(61, true), "rain");
eq(W.wmoIcon(95, true), "thunder");
eq(W.formatTemp(18.6, "metric"), "19°C");
eq(W.formatTemp(68.2, "imperial"), "68°F");
eq(W.formatWind(13.4, "metric"), "13 km/h");
eq(W.formatWind(8.6, "imperial"), "9 mph");
eq(W.locationKey(48.85661, 2.35221, "metric"), "48.8566,2.3522|metric");

const demo = W.demoForecast("metric");
ok(demo.ok && demo.demo && demo.hourly.length === 6 && demo.daily.length === 5, "Demo forecast has 6 hourly and 5 daily entries");

const bounds = W.dailyTempBounds(demo.daily);
eq(bounds.min, 8);
eq(bounds.max, 21);
eq(bounds.span, 13);
const m0 = W.dailyBarMetrics(demo.daily[0], bounds);
ok(m0.startRatio >= 0 && m0.startRatio < 0.3 && m0.widthRatio > 0.5 && m0.startRatio + m0.widthRatio <= 1.0001, "dailyBarMetrics produces valid normalized thermal range");
const flatBounds = W.dailyTempBounds([{ min: 10, max: 10 }]);
eq(flatBounds.span, 1);
const mFlat = W.dailyBarMetrics({ min: 10, max: 10 }, flatBounds);
ok(mFlat.widthRatio >= 0.14 && mFlat.startRatio + mFlat.widthRatio <= 1, "dailyBarMetrics enforces minimum visible bar width");

eq(W.tempColorHex(-2, "metric"), "#60a5fa");
eq(W.tempColorHex(5, "metric"), "#38bdf8");
eq(W.tempColorHex(18, "metric"), "#a3e635");
eq(W.tempColorHex(30, "metric"), "#ef4444");
eq(W.tempColorHex(32, "imperial"), "#60a5fa");
const hBounds = W.hourlyTempBounds(demo.hourly);
eq(hBounds.min, 13);
eq(hBounds.max, 19);
ok(W.hourlyHeightRatio(13, hBounds) >= 0.21 && W.hourlyHeightRatio(19, hBounds) === 1, "hourlyHeightRatio spans 0.22..1.0");

// 3. Integration wiring checks
const tenorSrc = fs.readFileSync(path.join(root, "modules/weather/tenor/WeatherWorker.tenor"), "utf8");
const svcQml = fs.readFileSync(path.join(root, "modules/weather/WeatherService.qml"), "utf8");
const widgetQml = fs.readFileSync(path.join(root, "widgets/WeatherWidget.qml"), "utf8");
const hostQml = fs.readFileSync(path.join(root, "widgets/WidgetHost.qml"), "utf8");
const shellQml = fs.readFileSync(path.join(root, "shell.qml"), "utf8");
const catalogJs = fs.readFileSync(path.join(root, "core/LayoutCatalog.js"), "utf8");
const propsQml = fs.readFileSync(path.join(root, "studio/StudioWeatherProperties.qml"), "utf8");

ok(tenorSrc.includes("public class WeatherWorker") && tenorSrc.includes("open-meteo.com"), "Tenor weather worker implements Open-Meteo RPC");
ok(svcQml.includes("modules/weather/bin/weather_worker") && svcQml.includes("function searchCity("), "WeatherService wraps native Tenor binary");
ok(widgetQml.includes("isPanoramic") && widgetQml.includes("isTallLayout") && widgetQml.includes("isCompact"), "WeatherWidget supports compact, panoramic Edge and tall layouts");
ok(widgetQml.includes("Layout.fillWidth: false") && widgetQml.includes("dailyUseList"), "WeatherWidget pins left summary width and keeps hybrid daily layout");
ok(hostQml.includes('host.kind==="weather"?weatherComp') && hostQml.includes("WeatherWidget {"), "WidgetHost mounts WeatherWidget");
ok(shellQml.includes("WeatherMod.WeatherService") && shellQml.includes("property alias weatherService"), "shell.qml exposes singleton weatherService");
ok(catalogJs.includes("kind:'weather'"), "LayoutCatalog registers weather widget");
ok(propsQml.includes("citySearchInput") && propsQml.includes("displayModeCombo") && propsQml.includes("hourlyStyleCombo"), "StudioWeatherProperties exposes city search, display mode and hourly style");

console.log(`test_weather.js: ${passed}/${passed} PASS`);
