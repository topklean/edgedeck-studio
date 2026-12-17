// Input is the output of core/plugin_registry.py, never a dashboard or a manifest.
// Only M01 checks physical files and links. Resolve relative to the project root.
function resolveWidget(registry, kind, surface) {
    if (!registry || registry.apiVersion !== 1 || !Array.isArray(registry.plugins)
            || typeof kind !== "string" || !/^[a-z][a-z0-9_-]{0,63}$/.test(kind)
            || (surface !== "deck" && surface !== "preview")) return null
    let result = null
    for (const plugin of registry.plugins) {
        if (!plugin || !Array.isArray(plugin.widgets)) return null
        for (const widget of plugin.widgets) {
            if (!widget || widget.kind !== kind) continue
            const file = surface === "preview" ? widget.preview : widget.view
            if (result || plugin.apiVersion !== 1 || typeof plugin.id !== "string"
                    || !/^[a-z][a-z0-9_-]{0,63}$/.test(plugin.id)
                    || typeof file !== "string"
                    || !/^(?:[A-Za-z0-9_-]+\/)*[A-Za-z0-9_-]+\.qml$/.test(file)
                    || !Array.isArray(plugin.services)) return null
            result = {kind: kind, pluginId: plugin.id, preview: surface === "preview",
                      path: "plugins/" + plugin.id + "/" + file,
                      services: plugin.services.slice()}
        }
    }
    return result
}

// Only JSON values from the host's public projections, never live service objects.
function widgetContext(definition, instance, theme, snapshots) {
    if (!definition || !instance || instance.kind !== definition.kind
            || typeof instance.wid !== "string" || !instance.wid) return null
    const services = {}
    for (const key of definition.services) {
        if (key !== "metrics" && key !== "stream") return null
        if (!snapshots || !Object.prototype.hasOwnProperty.call(snapshots, key)
                || !snapshots[key] || typeof snapshots[key] !== "object"
                || Array.isArray(snapshots[key])) return null
        services[key] = snapshots[key]
    }
    return JSON.parse(JSON.stringify({
        kind: definition.kind, wid: instance.wid, theme: theme,
        settings: instance.settings || {}, services: services,
        preview: definition.preview, active: !definition.preview && instance.active === true
    }))
}
