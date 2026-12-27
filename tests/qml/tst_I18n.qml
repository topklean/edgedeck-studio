import QtQuick
import QtTest
import "../../core" as Core

// Real Qt 6 runtime verification of core/I18n.qml:
// loads actual i18n/*.json dictionaries, defaults to system locale, and re-evaluates bindings live.
Item {
    id: root
    width: 320
    height: 120

    Core.I18n {
        id: svc
        configDir: ""
        envLang: "en_US.UTF-8"
        qtSystemLocaleOverride: "en_US"
    }

    Text {
        id: reactiveTab
        text: svc.t("studio.tabs.pages")
    }

    Text {
        id: reactivePluginTab
        text: svc.tabTitle("devices", "Périphériques")
    }

    TestCase {
        name: "I18nRuntime"
        when: windowShown

        function test_system_default_and_live_switch() {
            failOnWarning(/Binding loop detected|ReferenceError|TypeError/)
            // Default preference is "system" -> follows en_US.UTF-8
            compare(svc.normalizedPreference, "system")
            compare(svc.systemLocale, "en")
            compare(svc.effectiveLocale, "en")
            compare(svc.qtLocaleName, "en_US")
            compare(reactiveTab.text, "Pages & widgets")
            compare(reactivePluginTab.text, "Devices")
            compare(svc.choices()[0].label, "System (English (US))")

            // Verify Lot 2 pluralization & qtLocale date formatting
            compare(svc.tn("deletion.pageDetail", 1, { name: "Main" }), "“Main” and its 1 widget")
            compare(svc.tn("deletion.pageDetail", 3, { name: "Main" }), "“Main” and its 3 widgets")
            const sampleDate = new Date(2026, 11, 28, 14, 30, 0)
            verify(svc.qtLocale.toString(sampleDate, "ddd, MMM d, yyyy").includes("Dec"))

            // Live switch to French updates bindings immediately without restart
            svc.setLanguage("fr")
            compare(svc.normalizedPreference, "fr")
            compare(svc.effectiveLocale, "fr")
            compare(svc.qtLocaleName, "fr_FR")
            compare(reactiveTab.text, "Pages et widgets")
            compare(reactivePluginTab.text, "Périphériques")
            compare(svc.choices()[0].label, "Système (English (US))")
            compare(svc.tn("deletion.pageDetail", 1, { name: "Principal" }), "« Principal » et son 1 widget")
            compare(svc.tn("deletion.pageDetail", 3, { name: "Principal" }), "« Principal » et ses 3 widgets")
            verify(svc.qtLocale.toString(sampleDate, "ddd d MMM yyyy").toLowerCase().includes("déc"))

            // Switching back to system follows OS locale (and falls back to en for unsupported locales)
            svc.setLanguage("system")
            compare(svc.effectiveLocale, "en")
            compare(reactiveTab.text, "Pages & widgets")

            svc.envLang = "fr_FR.UTF-8"
            compare(svc.effectiveLocale, "fr")
            compare(reactiveTab.text, "Pages et widgets")

            svc.envLang = "de_DE.UTF-8"
            svc.qtSystemLocaleOverride = "de_DE"
            compare(svc.effectiveLocale, "en")
            compare(reactiveTab.text, "Pages & widgets")
        }
    }
}
