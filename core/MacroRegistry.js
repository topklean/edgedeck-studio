.pragma library

var SCHEMA_VERSION = 1
var MAX_MACROS = 128
var MAX_STEPS = 32
var MIN_DELAY_MS = 50
var MAX_DELAY_MS = 600000

var BLOCKED_STEP_ACTIONS = {
    none: true,
    macro_run: true,
    macro_switch: true,
    sd_multi_action: true,
    sd_multi_switch: true
}

var SPECIAL_STEP_ACTIONS = [
    {
        id: "macro_delay",
        labelKey: "streamdeck.macro.stepDelay",
        fallback: "Pause / Temporisation",
        params: [
            { key: "ms", type: "int", i18nLabelKey: "streamdeck.macro.delayMs", label: "Durée (ms)", default: 1000, min: 50, max: 60000 }
        ]
    },
    {
        id: "obs_source_pulse",
        labelKey: "streamdeck.macro.stepSourcePulse",
        fallback: "Aller-retour source OBS",
        params: [
            { key: "sceneName", type: "string", i18nLabelKey: "streamdeck.param.obsScene", label: "Scène OBS", source: "obs_scenes", i18nPlaceholderKey: "streamdeck.param.scenePlaceholder", placeholder: "Nom exact de la scène…" },
            { key: "sourceName", type: "string", i18nLabelKey: "streamdeck.param.obsSource", label: "Source OBS", source: "obs_sources", i18nPlaceholderKey: "streamdeck.param.sourcePlaceholder", placeholder: "Nom de la source…" },
            { key: "ms", type: "int", i18nLabelKey: "streamdeck.macro.delayMs", label: "Durée (ms)", default: 2000, min: 100, max: 60000 }
        ]
    }
]

function _tr(i18n, key, params, fallback) {
    if (typeof i18n === "function") return i18n(key, params, fallback)
    if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallback)
    let text = fallback !== undefined ? String(fallback) : String(key)
    if (params && typeof params === "object") {
        for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
    }
    return text
}

function defaultStore() {
    return { schemaVersion: SCHEMA_VERSION, macros: [] }
}

function clampDelayMs(value, fallbackMs) {
    const n = Number(value)
    if (!Number.isFinite(n)) return fallbackMs !== undefined ? fallbackMs : 1000
    return Math.max(MIN_DELAY_MS, Math.min(MAX_DELAY_MS, Math.round(n)))
}

var DEFAULT_MACRO_COLORS = [
    "#6366f1", "#8b5cf6", "#ec4899", "#ef4444",
    "#f59e0b", "#10b981", "#06b6d4", "#3b82f6"
]

var STEP_CATEGORIES = [
    { id: "all",    labelKey: "macroEditor.cat.all",    fallback: "Toutes" },
    { id: "timing", labelKey: "macroEditor.cat.timing", fallback: "Temporisation" },
    { id: "obs",    labelKey: "macroEditor.cat.obs",    fallback: "OBS Studio" },
    { id: "camera", labelKey: "macroEditor.cat.camera", fallback: "Caméra" },
    { id: "audio",  labelKey: "macroEditor.cat.audio",  fallback: "Audio" },
    { id: "music",  labelKey: "macroEditor.cat.music",  fallback: "Multimédia" },
    { id: "deck",   labelKey: "macroEditor.cat.deck",   fallback: "Deck" },
    { id: "sd",     labelKey: "macroEditor.cat.sd",     fallback: "Stream Deck" },
    { id: "system", labelKey: "macroEditor.cat.system", fallback: "Système" },
    { id: "plugin", labelKey: "macroEditor.cat.plugin", fallback: "Extensions" }
]

function normalizeStep(raw) {
    if (!raw || typeof raw !== "object" || Array.isArray(raw)) return null
    const act = typeof raw.actionType === "string" ? raw.actionType.trim().slice(0, 64) : ""
    if (!act || BLOCKED_STEP_ACTIONS[act]) return null
    const p = raw.params && typeof raw.params === "object" && !Array.isArray(raw.params)
        ? Object.assign({}, raw.params) : {}
    if (act === "macro_delay") p.ms = clampDelayMs(p.ms, 1000)
    else if (act === "obs_source_pulse") p.ms = clampDelayMs(p.ms, 2000)
    const delayMs = Math.max(0, Math.min(60000, Math.round(Number(raw.delayMs) || 0)))
    const enabled = raw.enabled === false ? false : true
    const note = typeof raw.note === "string" ? raw.note.trim().slice(0, 120) : ""
    const out = { actionType: act, params: p, delayMs: delayMs, enabled: enabled }
    if (typeof raw.nid === "string" && raw.nid.trim()) out.nid = raw.nid.trim().slice(0, 48)
    if (note) out.note = note
    if (raw.ui && typeof raw.ui === "object" && !Array.isArray(raw.ui)) {
        const ux = Number(raw.ui.x)
        const uy = Number(raw.ui.y)
        if (Number.isFinite(ux) && Number.isFinite(uy)) {
            out.ui = {
                x: Math.max(-4000, Math.min(12000, Math.round(ux))),
                y: Math.max(-4000, Math.min(12000, Math.round(uy)))
            }
        }
    }
    return out
}

function normalizeSteps(list) {
    if (!Array.isArray(list)) return []
    const out = []
    for (let i = 0; i < list.length && out.length < MAX_STEPS; ++i) {
        const clean = normalizeStep(list[i])
        if (clean) out.push(clean)
    }
    return out
}

function defaultNodePos(index) {
    const col = index % 3
    const row = Math.floor(index / 3)
    return { x: 224 + col * 288, y: 72 + row * 168 }
}

function graphFromSteps(steps) {
    const list = normalizeSteps(steps)
    const nodes = []
    const edges = []
    let prevId = "start"
    for (let i = 0; i < list.length; ++i) {
        const s = list[i]
        const nid = (s.nid && !nodes.some(n => n.id === s.nid)) ? s.nid : ("n" + (i + 1))
        const pos = (s.ui && typeof s.ui.x === "number" && typeof s.ui.y === "number")
            ? { x: s.ui.x, y: s.ui.y } : defaultNodePos(i)
        const node = {
            id: nid,
            actionType: s.actionType,
            params: Object.assign({}, s.params || {}),
            delayMs: s.delayMs || 0,
            enabled: s.enabled !== false,
            ui: pos
        }
        if (s.note) node.note = s.note
        nodes.push(node)
        edges.push({ id: "e-" + prevId + "-" + nid, from: prevId, to: nid })
        prevId = nid
    }
    return { nodes: nodes, edges: edges }
}

function normalizeGraph(rawGraph, fallbackSteps) {
    if (!rawGraph || typeof rawGraph !== "object" || !Array.isArray(rawGraph.nodes)) {
        return graphFromSteps(fallbackSteps || [])
    }
    const nodes = []
    const nodeMap = Object.create(null)
    for (let i = 0; i < rawGraph.nodes.length && nodes.length < MAX_STEPS; ++i) {
        const rn = rawGraph.nodes[i]
        const cleanStep = normalizeStep(rn)
        if (!cleanStep) continue
        let nid = (typeof rn.id === "string" && rn.id.trim()) ? rn.id.trim().slice(0, 48) : ("n" + (i + 1))
        if (nid === "start" || nodeMap[nid]) nid = "n" + (nodes.length + 1)
        while (nodeMap[nid]) nid = nid + "_"
        const pos = cleanStep.ui || defaultNodePos(nodes.length)
        const node = {
            id: nid,
            actionType: cleanStep.actionType,
            params: cleanStep.params,
            delayMs: cleanStep.delayMs,
            enabled: cleanStep.enabled,
            ui: pos
        }
        if (cleanStep.note) node.note = cleanStep.note
        nodeMap[nid] = node
        nodes.push(node)
    }
    const rawEdges = Array.isArray(rawGraph.edges) ? rawGraph.edges : []
    const edges = []
    const usedFrom = Object.create(null)
    const usedTo = Object.create(null)
    for (let j = 0; j < rawEdges.length; ++j) {
        const re = rawEdges[j]
        if (!re || typeof re !== "object") continue
        const from = typeof re.from === "string" ? re.from.trim() : ""
        const to = typeof re.to === "string" ? re.to.trim() : ""
        if (!from || !to || from === to) continue
        if (from !== "start" && !nodeMap[from]) continue
        if (!nodeMap[to]) continue
        if (usedFrom[from] || usedTo[to]) continue
        if (wouldCreateCycle(edges, from, to)) continue
        usedFrom[from] = true
        usedTo[to] = true
        const eid = (typeof re.id === "string" && re.id.trim()) ? re.id.trim().slice(0, 64) : ("e-" + from + "-" + to)
        edges.push({ id: eid, from: from, to: to })
    }
    return { nodes: nodes, edges: edges }
}

function wouldCreateCycle(edges, fromId, toId) {
    if (!fromId || !toId) return true
    if (fromId === toId) return true
    if (toId === "start") return true
    const nextByFrom = Object.create(null)
    if (Array.isArray(edges)) {
        for (let i = 0; i < edges.length; ++i) {
            const e = edges[i]
            if (e && e.from && e.to && e.from !== fromId && e.to !== toId)
                nextByFrom[e.from] = e.to
        }
    }
    let cur = toId
    const seen = Object.create(null)
    while (cur && !seen[cur]) {
        if (cur === fromId) return true
        seen[cur] = true
        cur = nextByFrom[cur] || ""
    }
    return false
}

function nextNodeId(graph) {
    const nodes = graph && Array.isArray(graph.nodes) ? graph.nodes : []
    const used = Object.create(null)
    for (let i = 0; i < nodes.length; ++i) {
        if (nodes[i] && nodes[i].id) used[nodes[i].id] = true
    }
    let n = nodes.length + 1
    while (used["n" + n]) n += 1
    return "n" + n
}

function connectEdge(graph, fromId, toId) {
    const base = normalizeGraph(graph, [])
    if (!fromId || !toId || fromId === toId || toId === "start") return base
    if (fromId !== "start" && !base.nodes.some(n => n.id === fromId)) return base
    if (!base.nodes.some(n => n.id === toId)) return base
    const filtered = base.edges.filter(e => e.from !== fromId && e.to !== toId)
    if (wouldCreateCycle(filtered, fromId, toId)) return base
    filtered.push({ id: "e-" + fromId + "-" + toId, from: fromId, to: toId })
    return { nodes: base.nodes, edges: filtered }
}

function disconnectEdge(graph, edgeId) {
    const base = normalizeGraph(graph, [])
    const id = String(edgeId || "")
    return { nodes: base.nodes, edges: base.edges.filter(e => e.id !== id) }
}

function removeNodesFromGraph(graph, nodeIds) {
    const base = normalizeGraph(graph, [])
    const drop = Object.create(null)
    if (Array.isArray(nodeIds)) {
        for (let i = 0; i < nodeIds.length; ++i) drop[String(nodeIds[i])] = true
    }
    return {
        nodes: base.nodes.filter(n => !drop[n.id]),
        edges: base.edges.filter(e => !drop[e.from] && !drop[e.to])
    }
}

function duplicateNodesInGraph(graph, nodeIds, offsetX, offsetY) {
    const base = normalizeGraph(graph, [])
    const dx = Number.isFinite(Number(offsetX)) ? Math.round(Number(offsetX)) : 48
    const dy = Number.isFinite(Number(offsetY)) ? Math.round(Number(offsetY)) : 48
    const pick = Object.create(null)
    if (Array.isArray(nodeIds)) {
        for (let i = 0; i < nodeIds.length; ++i) pick[String(nodeIds[i])] = true
    }
    const nextNodes = base.nodes.slice()
    const idMap = Object.create(null)
    const createdIds = []
    for (let i = 0; i < base.nodes.length && nextNodes.length < MAX_STEPS; ++i) {
        const orig = base.nodes[i]
        if (!pick[orig.id]) continue
        const newId = nextNodeId({ nodes: nextNodes })
        idMap[orig.id] = newId
        createdIds.push(newId)
        const clone = JSON.parse(JSON.stringify(orig))
        clone.id = newId
        clone.ui = {
            x: (orig.ui ? orig.ui.x : 224) + dx,
            y: (orig.ui ? orig.ui.y : 72) + dy
        }
        nextNodes.push(clone)
    }
    const nextEdges = base.edges.slice()
    for (let j = 0; j < base.edges.length; ++j) {
        const e = base.edges[j]
        if (idMap[e.from] && idMap[e.to]) {
            nextEdges.push({
                id: "e-" + idMap[e.from] + "-" + idMap[e.to],
                from: idMap[e.from],
                to: idMap[e.to]
            })
        }
    }
    return { graph: { nodes: nextNodes, edges: nextEdges }, createdIds: createdIds }
}

function connectedNodeOrder(graph) {
    const order = Object.create(null)
    if (!graph || !Array.isArray(graph.nodes) || !Array.isArray(graph.edges)) return order
    const nodeMap = Object.create(null)
    for (let i = 0; i < graph.nodes.length; ++i) nodeMap[graph.nodes[i].id] = graph.nodes[i]
    const nextByFrom = Object.create(null)
    for (let j = 0; j < graph.edges.length; ++j) {
        const e = graph.edges[j]
        if (e && e.from && e.to) nextByFrom[e.from] = e.to
    }
    let cur = nextByFrom["start"] || ""
    let idx = 0
    while (cur && nodeMap[cur] && order[cur] === undefined && idx < MAX_STEPS) {
        order[cur] = idx
        idx += 1
        cur = nextByFrom[cur] || ""
    }
    return order
}

function compileGraphToSteps(graph) {
    if (!graph || !Array.isArray(graph.nodes) || !Array.isArray(graph.edges)) return []
    const nodeMap = Object.create(null)
    for (let i = 0; i < graph.nodes.length; ++i) nodeMap[graph.nodes[i].id] = graph.nodes[i]
    const nextByFrom = Object.create(null)
    for (let j = 0; j < graph.edges.length; ++j) {
        const e = graph.edges[j]
        if (e && e.from && e.to) nextByFrom[e.from] = e.to
    }
    const out = []
    const seen = Object.create(null)
    let cur = nextByFrom["start"] || ""
    while (cur && nodeMap[cur] && !seen[cur] && out.length < MAX_STEPS) {
        seen[cur] = true
        const n = nodeMap[cur]
        const step = normalizeStep(Object.assign({}, n, { nid: n.id }))
        if (step) out.push(step)
        cur = nextByFrom[cur] || ""
    }
    return out
}

function normalizeMacro(raw, fallbackIdx) {
    const idx = Number.isFinite(fallbackIdx) ? fallbackIdx : 1
    const src = raw && typeof raw === "object" && !Array.isArray(raw) ? raw : {}
    const id = typeof src.id === "string" && src.id.trim()
        ? src.id.trim().slice(0, 48)
        : ("macro-" + idx)
    const name = typeof src.name === "string" && src.name.trim()
        ? src.name.trim().slice(0, 64)
        : ("Macro " + idx)
    const mode = src.mode === "switch" ? "switch" : "sequence"
    const hasGraph = !!(src.graph && typeof src.graph === "object" && Array.isArray(src.graph.nodes))
    const rawSteps = normalizeSteps(src.steps)
    const graph = hasGraph ? normalizeGraph(src.graph, rawSteps) : null
    const steps = graph ? compileGraphToSteps(graph) : rawSteps
    const hasGraphB = mode === "switch" && !!(src.graphB && typeof src.graphB === "object" && Array.isArray(src.graphB.nodes))
    const rawStepsB = mode === "switch" ? normalizeSteps(src.stepsB) : []
    const graphB = hasGraphB ? normalizeGraph(src.graphB, rawStepsB) : null
    const stepsB = mode === "switch" ? (graphB ? compileGraphToSteps(graphB) : rawStepsB) : []
    const out = {
        id: id,
        name: name,
        mode: mode,
        labelA: typeof src.labelA === "string" ? src.labelA.trim().slice(0, 32) : "",
        labelB: typeof src.labelB === "string" ? src.labelB.trim().slice(0, 32) : "",
        icon: typeof src.icon === "string" ? src.icon.trim().slice(0, 160) : "",
        color: typeof src.color === "string" ? src.color.trim().slice(0, 16) : "",
        category: typeof src.category === "string" ? src.category.trim().slice(0, 40) : "",
        description: typeof src.description === "string" ? src.description.trim().slice(0, 180) : "",
        steps: steps,
        stepsB: stepsB
    }
    if (graph) out.graph = graph
    if (graphB) out.graphB = graphB
    return out
}

function normalizeStore(raw) {
    const src = raw && typeof raw === "object" && !Array.isArray(raw) ? raw : {}
    const list = Array.isArray(src.macros) ? src.macros : []
    const out = []
    const seen = Object.create(null)
    for (let i = 0; i < list.length && out.length < MAX_MACROS; ++i) {
        const m = normalizeMacro(list[i], i + 1)
        if (seen[m.id]) continue
        seen[m.id] = true
        out.push(m)
    }
    return { schemaVersion: SCHEMA_VERSION, macros: out }
}

function findMacro(store, macroId) {
    if (!store || !Array.isArray(store.macros) || !macroId) return null
    const id = String(macroId)
    for (let i = 0; i < store.macros.length; ++i) {
        if (store.macros[i] && store.macros[i].id === id) return store.macros[i]
    }
    return null
}

function nextMacroId(store) {
    const macros = store && Array.isArray(store.macros) ? store.macros : []
    const used = Object.create(null)
    for (let i = 0; i < macros.length; ++i) {
        if (macros[i] && macros[i].id) used[macros[i].id] = true
    }
    let n = macros.length + 1
    while (used["macro-" + n]) n += 1
    return "macro-" + n
}

function createMacro(store, name, mode) {
    const base = normalizeStore(store)
    const id = nextMacroId(base)
    const n = base.macros.length + 1
    const macro = normalizeMacro({
        id: id,
        name: (typeof name === "string" && name.trim()) ? name.trim() : ("Macro " + n),
        mode: mode === "switch" ? "switch" : "sequence",
        steps: [],
        stepsB: []
    }, n)
    const next = { schemaVersion: SCHEMA_VERSION, macros: base.macros.concat([macro]) }
    return { store: next, macro: macro }
}

function upsertMacro(store, macroObj) {
    const base = normalizeStore(store)
    const clean = normalizeMacro(macroObj, base.macros.length + 1)
    let found = false
    const nextList = base.macros.map(m => {
        if (m.id === clean.id) {
            found = true
            return clean
        }
        return m
    })
    if (!found && nextList.length < MAX_MACROS) nextList.push(clean)
    return { schemaVersion: SCHEMA_VERSION, macros: nextList }
}

function duplicateMacro(store, macroId, copySuffix) {
    const base = normalizeStore(store)
    const orig = findMacro(base, macroId)
    if (!orig) return { store: base, macro: null }
    const id = nextMacroId(base)
    const suffix = (typeof copySuffix === "string" && copySuffix.trim()) ? copySuffix.trim() : " (copie)"
    const cloned = normalizeMacro({
        id: id,
        name: (orig.name + " " + suffix).trim().slice(0, 64),
        mode: orig.mode,
        labelA: orig.labelA,
        labelB: orig.labelB,
        icon: orig.icon,
        color: orig.color,
        category: orig.category,
        description: orig.description,
        steps: JSON.parse(JSON.stringify(orig.steps || [])),
        stepsB: JSON.parse(JSON.stringify(orig.stepsB || [])),
        graph: orig.graph ? JSON.parse(JSON.stringify(orig.graph)) : undefined,
        graphB: orig.graphB ? JSON.parse(JSON.stringify(orig.graphB)) : undefined
    }, base.macros.length + 1)
    const next = { schemaVersion: SCHEMA_VERSION, macros: base.macros.concat([cloned]) }
    return { store: next, macro: cloned }
}

function convertObsMacroSteps(obsSteps) {
    if (!Array.isArray(obsSteps)) return []
    const out = []
    for (let i = 0; i < obsSteps.length && out.length < MAX_STEPS; ++i) {
        const s = obsSteps[i]
        if (!s || typeof s !== "object") continue
        const t = String(s.type || "")
        if (t === "delay") {
            out.push(normalizeStep({ actionType: "macro_delay", params: { ms: clampDelayMs(s.ms, 1000) }, delayMs: 0, enabled: true }))
        } else if (t === "scene") {
            out.push(normalizeStep({ actionType: "obs_scene", params: { sceneName: String(s.scene || "") }, delayMs: 0, enabled: true }))
        } else if (t === "source_show") {
            out.push(normalizeStep({ actionType: "obs_actions.source_show", params: { sceneName: String(s.scene || ""), sourceName: String(s.source || "") }, delayMs: 0, enabled: true }))
        } else if (t === "source_hide") {
            out.push(normalizeStep({ actionType: "obs_actions.source_hide", params: { sceneName: String(s.scene || ""), sourceName: String(s.source || "") }, delayMs: 0, enabled: true }))
        } else if (t === "source_toggle") {
            out.push(normalizeStep({ actionType: "obs_source_toggle", params: { sceneName: String(s.scene || ""), sourceName: String(s.source || "") }, delayMs: 0, enabled: true }))
        } else if (t === "source_pulse") {
            out.push(normalizeStep({ actionType: "obs_source_pulse", params: { sceneName: String(s.scene || ""), sourceName: String(s.source || ""), ms: clampDelayMs(s.ms, 2000) }, delayMs: 0, enabled: true }))
        }
    }
    return out.filter(Boolean)
}

function activeStepsCount(steps) {
    if (!Array.isArray(steps)) return 0
    let c = 0
    for (let i = 0; i < steps.length; ++i) {
        if (steps[i] && steps[i].enabled !== false) c += 1
    }
    return c
}

function removeMacro(store, macroId) {
    const base = normalizeStore(store)
    const id = String(macroId || "")
    return {
        schemaVersion: SCHEMA_VERSION,
        macros: base.macros.filter(m => m.id !== id)
    }
}

function macrosMap(store) {
    const out = Object.create(null)
    const macros = store && Array.isArray(store.macros) ? store.macros : []
    for (let i = 0; i < macros.length; ++i) {
        if (macros[i] && macros[i].id) out[macros[i].id] = macros[i]
    }
    return out
}

function specialStepDef(actionType) {
    for (let i = 0; i < SPECIAL_STEP_ACTIONS.length; ++i) {
        if (SPECIAL_STEP_ACTIONS[i].id === actionType) return SPECIAL_STEP_ACTIONS[i]
    }
    return null
}

var DELAY_PRESETS = [
    { ms: 500,  label: "0,5 s" },
    { ms: 1000, label: "1 s" },
    { ms: 2000, label: "2 s" },
    { ms: 5000, label: "5 s" }
]

function formatDuration(ms) {
    const n = Math.max(0, Math.round(Number(ms) || 0))
    if (n < 60000) {
        const sec = n / 1000
        return (n % 1000 === 0 ? String(sec) : sec.toFixed(1).replace(".", ",")) + " s"
    }
    const totalSec = Math.round(n / 1000)
    const min = Math.floor(totalSec / 60)
    const rem = totalSec % 60
    return min + "m " + String(rem).padStart(2, "0") + "s"
}

function totalDelayMs(steps) {
    if (!Array.isArray(steps)) return 0
    let total = 0
    for (let i = 0; i < steps.length; ++i) {
        const s = steps[i]
        if (!s || s.enabled === false) continue
        if (s.actionType === "macro_delay" || s.actionType === "obs_source_pulse")
            total += clampDelayMs(s.params && s.params.ms, 1000)
        if (Number(s.delayMs) > 0) total += Math.round(Number(s.delayMs))
    }
    return total
}

function stepSummary(step, candidates, i18n) {
    if (!step) return ""
    const t = String(step.actionType || "")
    const p = step.params && typeof step.params === "object" ? step.params : {}
    if (t === "macro_delay")
        return _tr(i18n, "streamdeck.macro.stepDelay", null, "Pause") + " " + formatDuration(clampDelayMs(p.ms, 1000))
    if (t === "obs_source_pulse") {
        const dur = formatDuration(clampDelayMs(p.ms, 2000))
        return (p.sourceName ? String(p.sourceName) : _tr(i18n, "streamdeck.macro.stepSourcePulse", null, "Aller-retour source")) + " (" + dur + ")"
    }
    let title = t
    if (Array.isArray(candidates)) {
        const found = candidates.find(c => c && c.id === t)
        if (found && found.title) title = found.title
    }
    const detail = p.sceneName || p.sourceName || p.filterName || p.inputName || p.nodeLabel || p.pageName || p.keys || p.target || p.url || ""
    return detail ? (title + " : " + String(detail)) : title
}

function stepCandidates(allActionsList, i18n) {
    const out = []
    for (let i = 0; i < SPECIAL_STEP_ACTIONS.length; ++i) {
        const sp = SPECIAL_STEP_ACTIONS[i]
        out.push({
            id: sp.id,
            title: _tr(i18n, sp.labelKey, null, sp.fallback),
            category: sp.id === "obs_source_pulse" ? "obs" : "timing",
            params: sp.params,
            isSpecial: true
        })
    }
    const list = Array.isArray(allActionsList) ? allActionsList : []
    for (let j = 0; j < list.length; ++j) {
        const a = list[j]
        if (!a || !a.id || BLOCKED_STEP_ACTIONS[a.id]) continue
        if (a.id === "sd_separator" || a.id === "sd_clock" || a.id === "sd_page_indicator") continue
        const title = a.labelKey ? _tr(i18n, a.labelKey, null, a.fallback) : String(a.fallback || a.id)
        const cat = String(a.group || (a.isPlugin ? "plugin" : "system"))
        out.push({
            id: a.id,
            title: title,
            category: cat,
            actionDef: a,
            isSpecial: false
        })
    }
    return out
}
