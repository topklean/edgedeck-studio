// Consume only the validated M01 registry. No service is exposed by this host.
function contributions(registry) {
    if (!registry || registry.apiVersion !== 1 || !Array.isArray(registry.plugins)) return []
    const ids = ["pages", "macros", "global", "drawer", "accounts"]
    const validId = value => typeof value === "string" && /^[a-z][a-z0-9_-]{0,63}$/.test(value)
    const result = []
    for (const plugin of registry.plugins) {
        if (!plugin || plugin.apiVersion !== 1 || !validId(plugin.id)
                || !Array.isArray(plugin.studioTabs) || !Array.isArray(plugin.services)) return []
        for (const tab of plugin.studioTabs) {
            if (!tab || !validId(tab.id) || ids.includes(tab.id)
                    || typeof tab.title !== "string" || !tab.title.trim()
                    || !Number.isInteger(tab.order) || tab.order < 0 || tab.order > 2147483647
                    || typeof tab.view !== "string"
                    || !/^(?:[A-Za-z0-9_-]+\/)*[A-Za-z0-9_-]+\.qml$/.test(tab.view)) return []
            ids.push(tab.id)
            result.push({id: tab.id, title: tab.title, order: tab.order,
                         path: plugin.services.length ? "" : "plugins/" + plugin.id + "/" + tab.view})
        }
    }
    return result.sort((a, b) => a.order - b.order || (a.id < b.id ? -1 : 1))
}
