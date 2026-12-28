// Snapshot stable IDs instead of retaining a ListModel row or a delegate.
function capture(store, kind, id, overview) {
    if (!store.ready) return null
    if (kind === "widgets") {
        if (overview || !Array.isArray(id) || id.length === 0) return null
        const validIds = []
        const selected = Array.isArray(store.selectedWidgets) ? store.selectedWidgets : []
        for (const wid of id) {
            if (typeof wid !== "string" || validIds.indexOf(wid) >= 0) continue
            const w = store.widget(wid)
            if (w && w.pid === store.currentPage && selected.indexOf(wid) >= 0) validIds.push(wid)
        }
        if (validIds.length === 0) return null
        if (validIds.length === 1) return capture(store, "widget", validIds[0], false)
        const pIndex = store.pageIndex(store.currentPage)
        if (pIndex < 0) return null
        const pageName = store.pages.get(pIndex).name
        return { kind: "widgets", id: validIds.join(","), ids: validIds, pid: store.currentPage, overview: false,
                 revision: store.revision, current: store.currentPage, label: validIds.length + " widgets",
                 pageName: pageName, count: validIds.length,
                 title: "Supprimer " + validIds.length + " widgets ?",
                 detail: validIds.length + " widgets sélectionnés sur la page « " + pageName + " »" }
    }
    if (!id || (kind !== "page" && kind !== "widget")) return null
    const widget = kind === "widget" ? store.widget(id) : null
    if (kind !== "page" && !widget) return null
    const pid = widget ? widget.pid : id
    const index = store.pageIndex(pid)
    if (index < 0 || (!widget && store.pages.count <= 1)) return null
    if (!overview && (pid !== store.currentPage || (widget && id !== store.selectedWidget))) return null
    const name = store.pages.get(index).name
    const count = store.items(pid).length
    const label = widget ? widget.label || store.spec(widget.kind).name : name
    return { kind: kind, id: id, pid: pid, overview: overview,
             revision: store.revision, current: store.currentPage, label: label,
             pageName: name, count: count,
             title: widget ? "Supprimer le widget ?" : "Supprimer la page ?",
             detail: widget ? "« " + label + " » sur la page « " + name + " »"
                            : "« " + name + " » et ses " + count + " widget" + (count === 1 ? "" : "s") }
}

function apply(store, target) {
    if (!target || target.revision !== store.revision || target.current !== store.currentPage) return false
    const check = capture(store, target.kind, target.kind === "widgets" ? target.ids : target.id, target.overview)
    if (!check || check.pid !== target.pid || check.detail !== target.detail) return false
    if (target.kind === "page") {
        store.deletePage(target.pid)
        return store.pageIndex(target.pid) < 0
    }
    if (target.kind === "widgets") {
        store.removeWidgets(target.ids)
        return target.ids.every(wid => !store.widget(wid))
    }
    store.removeWidget(target.id)
    return !store.widget(target.id)
}
