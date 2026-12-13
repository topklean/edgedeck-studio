// Snapshot stable IDs instead of retaining a ListModel row or a delegate.
function capture(store, kind, id, overview) {
    if (!store.ready || !id || (kind !== "page" && kind !== "widget")) return null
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
             title: widget ? "Supprimer le widget ?" : "Supprimer la page ?",
             detail: widget ? "« " + label + " » sur la page « " + name + " »"
                            : "« " + name + " » et ses " + count + " widget" + (count === 1 ? "" : "s") }
}

function apply(store, target) {
    if (!target || target.revision !== store.revision || target.current !== store.currentPage) return false
    const check = capture(store, target.kind, target.id, target.overview)
    if (!check || check.pid !== target.pid || check.detail !== target.detail) return false
    if (target.kind === "page") {
        store.deletePage(target.pid)
        return store.pageIndex(target.pid) < 0
    }
    store.removeWidget(target.id)
    return !store.widget(target.id)
}
