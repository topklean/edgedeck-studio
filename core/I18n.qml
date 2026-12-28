import QtQuick
import QtCore as Core
import "I18n.js" as Logic
import "../i18n/languages.js" as LangManifest
import "../i18n/en.js" as DictEn
import "../i18n/fr.js" as DictFr

// Application-wide reactive i18n service (global across profiles, stored in app.ini).
// Defaults to system locale and switches language live without restarting Quickshell.
Item {
    id: i18n
    visible: false
    property string configDir: ""
    property string envLang: ""
    property string qtSystemLocaleOverride: ""
    property string preference: "system"

    readonly property var _manifest: LangManifest.data
    readonly property var _dicts: ({ en: DictEn.data, fr: DictFr.data })
    readonly property string defaultFallback: (_manifest && _manifest.defaultFallback) || "en"
    readonly property var languages: (_manifest && Array.isArray(_manifest.languages)) ? _manifest.languages : []
    readonly property var supportedCodes: {
        const out = []
        for (let i = 0; i < languages.length; ++i) {
            if (languages[i] && languages[i].code) out.push(languages[i].code)
        }
        return out.length > 0 ? out : ["en", "fr"]
    }
    readonly property string systemLocale: Logic.detectSystemLocale(
        [envLang, qtSystemLocaleOverride || Qt.locale().name],
        supportedCodes,
        defaultFallback
    )
    readonly property string normalizedPreference: Logic.normalizePreference(preference, supportedCodes)
    readonly property string effectiveLocale: Logic.resolveLocale(preference, systemLocale, supportedCodes, defaultFallback)
    readonly property string qtLocaleName: Logic.qtLocaleFor(effectiveLocale, languages, "en_US")
    readonly property var qtLocale: Qt.locale(qtLocaleName)

    function _settingsUrl(dir) {
        if (!dir || typeof dir !== "string") return ""
        const clean = dir.replace(/\/+$/, "") + "/app.ini"
        const encoded = clean.split("/").map(part => encodeURIComponent(part)).join("/")
        return clean.startsWith("/") ? "file://" + encoded : Qt.resolvedUrl("../" + encoded)
    }

    function setLanguage(code) {
        const next = Logic.normalizePreference(code, supportedCodes)
        if (preference !== next) preference = next
        if (storageLoader.item && storageLoader.item.language !== next)
            storageLoader.item.language = next
        return next
    }

    function t(key, params, explicitFallback) {
        return Logic.translate(_dicts, effectiveLocale, defaultFallback, key, params, explicitFallback)
    }

    function tn(baseKey, count, params) {
        return Logic.translatePlural(_dicts, effectiveLocale, defaultFallback, baseKey, count, params)
    }

    function tabTitle(tabId, defaultTitle) {
        if (!tabId) return defaultTitle || ""
        return Logic.translate(_dicts, effectiveLocale, defaultFallback, "studio.tabs." + tabId, null, defaultTitle || tabId)
    }

    function choices() {
        return Logic.languageChoices(languages, systemLocale, (k, p, fb) => Logic.translate(_dicts, effectiveLocale, defaultFallback, k, p, fb))
    }

    // Only instantiate Core.Settings when a configDir is configured (avoids QSettings warning in isolated tests).
    Loader {
        id: storageLoader
        active: i18n.configDir.length > 0
        sourceComponent: Core.Settings {
            location: i18n._settingsUrl(i18n.configDir)
            category: "App"
            property string language: "system"
            Component.onCompleted: {
                const loaded = Logic.normalizePreference(language, i18n.supportedCodes)
                if (i18n.preference !== loaded) i18n.preference = loaded
            }
        }
    }
}
