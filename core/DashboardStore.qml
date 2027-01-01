import QtQuick
import Quickshell.Io
import "Layout.js" as L
import "ThemeSchema.js" as ThemeSchema
import "Overview.js" as O
import "Swipe.js" as S
import "UndoHistory.js" as H

Item {
    id: store
    visible: false
    property string configPath
    property var i18n: null
    function _tr(key, params, fallbackText) {
        const svc = (typeof store !== "undefined" && store) ? store.i18n : null
        if (svc && typeof svc.t === "function") return svc.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    property bool allowEmptyPages: false
    property alias pages: pageModel
    property alias widgets: widgetModel
    readonly property var catalog: L.catalog
    property var customThemes: []
    readonly property var themes: ThemeSchema.mergeThemes(L.themes, customThemes)
    property int themeIndex: 0
    readonly property int effectiveThemeIndex: {
        const wanted = globalSettings && typeof globalSettings.themeId === "string" ? globalSettings.themeId : ""
        if (wanted) {
            for (let i = 0; i < themes.length; ++i) {
                if (themes[i] && themes[i].id === wanted) return i
            }
        }
        return Math.max(0, Math.min(themes.length - 1, themeIndex))
    }
    readonly property string customThemeStatus: customThemesStore.lastMessage
    readonly property bool customThemeError: customThemesStore.lastError
    readonly property string customThemesPath: customThemesStore.themesPath
    property int canvasCols: 64
    property int canvasRows: 18
    readonly property var gridBounds: ({cols: canvasCols, rows: canvasRows})
    property var globalSettings: L.globalOptions({})
    // Non-persistent direction hint, valid only during choosePage's synchronous signal.
    property int navigationStep: 0
    function setGlobal(key,value) {
        if(!ready)return false
        let v=L.globalOption(key,value)
        if(v===undefined)return false
        if(globalSettings[key]!==v){let next=Object.assign({},globalSettings);next[key]=v;globalSettings=next;save()}
        return true
    }
    function resetGlobals() {if(!ready)return;globalSettings=L.globalOptions({});themeIndex=0;save()}
    // Visual preferences travel with the effective palette, not the stored theme list.
    readonly property string buttonShape: globalSettings.buttonShape
    readonly property string buttonStyle: globalSettings.buttonStyle
    readonly property var theme: Object.assign({}, themes[effectiveThemeIndex] || themes[0], {buttonShape:buttonShape, buttonStyle:buttonStyle,
        widgetShape:globalSettings.widgetShape, widgetStyle:globalSettings.widgetStyle, widgetOpacity:globalSettings.widgetOpacity,
        iconScale:globalSettings.iconScale, iconColor:globalSettings.iconColor, iconWeight:globalSettings.iconWeight, sliderTrackWidth:globalSettings.sliderTrackWidth, audioStripWidth:globalSettings.audioStripWidth, audioPeakMeter:globalSettings.audioPeakMeter, sliderShape:globalSettings.sliderShape, sliderStyle:globalSettings.sliderStyle, sliderHandleStyle:globalSettings.sliderHandleStyle})
    property string currentPage: "page-1"
    property string selectedWidget: ""
    property var selectedWidgets: []
    property string selectionAnchor: ""
    property bool _syncingSelection: false
    onSelectedWidgetChanged: {
        if (_syncingSelection) return
        _syncingSelection = true
        if (!selectedWidget) {
            if (selectedWidgets.length > 0) selectedWidgets = []
            selectionAnchor = ""
        } else if (selectedWidgets.indexOf(selectedWidget) < 0) {
            selectedWidgets = [selectedWidget]
            selectionAnchor = selectedWidget
        }
        _syncingSelection = false
    }
    function isWidgetSelected(id) { return !!id && selectedWidgets.indexOf(id) >= 0 }
    function selectWidget(id) {
        _syncingSelection = true
        if (id && widgetIndex(id) >= 0 && widget(id).pid === currentPage) {
            selectedWidgets = [id]
            selectedWidget = id
            selectionAnchor = id
        } else {
            selectedWidgets = []
            selectedWidget = ""
            selectionAnchor = ""
        }
        _syncingSelection = false
    }
    function toggleWidgetSelection(id) {
        if (!id || widgetIndex(id) < 0 || widget(id).pid !== currentPage) return
        _syncingSelection = true
        const idx = selectedWidgets.indexOf(id)
        let next
        if (idx >= 0) {
            next = selectedWidgets.filter(w => w !== id)
            selectedWidgets = next
            selectedWidget = next.length > 0 ? next[next.length - 1] : ""
            if (selectionAnchor === id) selectionAnchor = next.length > 0 ? next[0] : ""
        } else {
            next = selectedWidgets.concat([id])
            selectedWidgets = next
            selectedWidget = id
            if (!selectionAnchor) selectionAnchor = id
        }
        _syncingSelection = false
    }
    function selectWidgetRange(targetId) {
        if (!targetId || widgetIndex(targetId) < 0 || widget(targetId).pid !== currentPage) return
        const ordered = items(currentPage).slice().sort((a, b) => (a.gy - b.gy) || (a.gx - b.gx) || a.wid.localeCompare(b.wid))
        const targetIdx = ordered.findIndex(it => it.wid === targetId)
        if (targetIdx < 0) return
        let anchorId = selectionAnchor
        if (!anchorId || ordered.findIndex(it => it.wid === anchorId) < 0)
            anchorId = selectedWidgets.length > 0 ? selectedWidgets[0] : targetId
        const anchorIdx = ordered.findIndex(it => it.wid === anchorId)
        if (anchorIdx < 0) {
            selectWidget(targetId)
            return
        }
        const lo = Math.min(anchorIdx, targetIdx)
        const hi = Math.max(anchorIdx, targetIdx)
        const rangeIds = ordered.slice(lo, hi + 1).map(it => it.wid)
        _syncingSelection = true
        selectionAnchor = anchorId
        selectedWidgets = rangeIds
        selectedWidget = targetId
        _syncingSelection = false
    }
    function setWidgetSelection(ids) {
        _syncingSelection = true
        const clean = []
        if (Array.isArray(ids)) {
            for (const id of ids) {
                if (typeof id === "string" && id && clean.indexOf(id) < 0 && widgetIndex(id) >= 0 && widget(id).pid === currentPage)
                    clean.push(id)
            }
        }
        selectedWidgets = clean
        selectedWidget = clean.length > 0 ? clean[clean.length - 1] : ""
        selectionAnchor = clean.length > 0 ? clean[0] : ""
        _syncingSelection = false
    }
    function clearSelection() { selectWidget("") }
    property string status: ""
    property int revision: 0
    property int musicLibraryRevision: 0
    function notifyMusicLibraryChanged() { musicLibraryRevision++ }
    property bool ready: false
    // Opaque JSON is never appended to a ListModel or passed to a view.
    property string preservedJson: "{}"
    property int serial: 0
    // Bounded 10-step undo/redo history for Studio editing actions (preserved per profile path).
    property var historyState: H.create("", H.MAX_STEPS)
    property var _historyByPath: ({})
    property bool _applyingHistory: false
    property string saveState: "saved" // "pending" | "saving" | "saved" | "error"
    readonly property bool canUndo: historyState.past.length > 0
    readonly property bool canRedo: historyState.future.length > 0
    readonly property int undoCount: historyState.past.length
    readonly property int redoCount: historyState.future.length
    Timer {
        id: saveSettleTimer
        interval: 450
        repeat: false
        onTriggered: if (store.saveState === "saving") store.saveState = "saved"
    }
    Timer {
        id: deferredPageSaveTimer
        interval: 320
        repeat: false
        onTriggered: store.save(true)
    }
    function markPendingSave() {
        if (!ready) return
        saveSettleTimer.stop()
        saveState = "pending"
    }
    function clearPendingSave() {
        if (!ready) return
        if (saveState === "pending") saveState = "saved"
    }
    // Ephemeral Studio clipboard for single or multi-widget copy/paste across pages (including M04 settings).
    property var clipboardWidgets: []
    readonly property bool hasClipboardWidget: clipboardWidgets.length > 0
    readonly property string clipboardLabel: {
        if (clipboardWidgets.length === 0) return ""
        if (clipboardWidgets.length > 1) return clipboardWidgets.length + " widgets"
        const first = clipboardWidgets[0]
        const s = spec(first.kind)
        return first.label || (s ? s.name : first.kind)
    }
    ListModel { id: pageModel }
    ListModel { id: widgetModel }
    CustomThemesStore {
        id: customThemesStore
        configPath: store.configPath
        enabled: !store.allowEmptyPages
        i18n: store.i18n
        onThemesUpdated: {
            store.customThemes = customThemesStore.themes
            store.revision++
        }
        onThemeImported: (themeId, themeName) => {
            if (store.ready && themeId) store.setThemeById(themeId)
        }
    }
    FileView {
        id: disk
        path: store.configPath
        blockLoading: true
        blockWrites: true
        atomicWrites: true
        onSaveFailed: error => {
            saveSettleTimer.stop()
            store.saveState = "error"
            store.status = store._tr("store.saveError", { error: error }, "Échec de sauvegarde : " + error)
        }
    }
    function uid(prefix) { return prefix + "-" + Date.now() + "-" + (++serial) }
    function pageIndex(id) { for(let i=0;i<pages.count;i++) if(pages.get(i).pid===id) return i; return -1 }
    function widgetIndex(id) { for(let i=0;i<widgets.count;i++) if(widgets.get(i).wid===id) return i; return -1 }
    function widget(id) { let i=widgetIndex(id); return i<0?null:widgets.get(i) }
    function spec(kind) { return L.spec(kind) }
    function isMonitor(kind) { let s=L.spec(kind);return !!(s && s.monitor) }
    function isSummary(kind) { let s=L.spec(kind);return !!(s && s.summary) }
    function overlayChoices(t) {
        const translator = t || (typeof store !== "undefined" && store ? store.i18n : null)
        const tr = (key, fb) => (typeof translator === "function" ? translator(key, null, fb) : (translator && typeof translator.t === "function" ? translator.t(key, null, fb) : fb))
        let choices=[{label:tr("studio.drawer.choiceAudio", "Mixeur audio (global)"),value:"audio"},{label:tr("studio.drawer.choiceOff", "Désactivé"),value:"off"}]
        for(let i=0;i<widgets.count;i++) {
            let w=widgets.get(i)
            if(!L.overlayEligible(w.kind))continue
            let pi=pageIndex(w.pid), name=pi>=0?pages.get(pi).name:""
            const specName = tr("catalog.widget." + w.kind, L.spec(w.kind).name)
            choices.push({label:name+" · "+(w.label||specName),value:"widget:"+w.wid})
        }
        return choices
    }
    function overlaySource() {
        let choice=globalSettings.overlayWidget, w=choice.startsWith("widget:")?widget(choice.slice(7)):null
        // Copy roles before model changes: never retain a ListModel.get object.
        let rows=w?[Object.assign({wid:w.wid,kind:w.kind,label:w.label,path:w.path,hiddenJson:w.hiddenJson,showInputs:w.showInputs,showOutputs:w.showOutputs,showApps:w.showApps,fontSize:w.fontSize},L.monitorOptions(w))]:[]
        let source=L.overlaySource(choice,rows,globalSettings.drawerAudioSelection)
        if(!source)return null
        return Object.assign({},source,{spec:L.spec(source.kind),options:L.monitorOptions(source)})
    }
    function monitorOptionsFor(id) { let w=widget(id); return L.monitorOptions(w || {}) }
    function items(pid) {
        let a=[]; for(let i=0;i<widgets.count;i++) {let w=widgets.get(i);if(w.pid===pid) a.push({wid:w.wid,gx:w.gx,gy:w.gy,gw:w.gw,gh:w.gh})} return a
    }
    function has(kind) { for(let i=0;i<widgets.count;i++) if(widgets.get(i).kind===kind) return true; return false }
    function snapshot() {
        let p=[],w=[]
        for(let i=0;i<pages.count;i++){let x=pages.get(i);p.push({pid:x.pid,name:x.name,icon:L.pageIcon(x.icon)})}
        for(let i=0;i<widgets.count;i++){let x=widgets.get(i); w.push(Object.assign({wid:x.wid,pid:x.pid,kind:x.kind,gx:x.gx,gy:x.gy,gw:x.gw,gh:x.gh,label:x.label,titleVAlign:L.titleVAlign(x.titleVAlign),path:x.path,hiddenJson:x.hiddenJson,audioOrderJson:x.audioOrderJson,showInputs:x.showInputs,showOutputs:x.showOutputs,showApps:x.showApps,fontSize:x.fontSize,latencyProfile:x.latencyProfile,audioDeviceId:x.audioDeviceId,twitchAccountId:L.isTwitchWidget(x.kind)?L.twitchAccountId(x.twitchAccountId):"",waveformPrefs:x.waveformPrefs,favoritePrefs:L.favoritePreferences(x.favoritePrefs)}, L.monitorOptions(x), L.twitchToolbarOptions(x)))}
        const base = {schemaVersion:1, themeIndex:themeIndex,
            globalSettings:L.globalOptions(globalSettings), currentPage:currentPage,
            pages:p, widgets:w}
        if (canvasCols !== L.COLS || canvasRows !== L.ROWS) {
            base.canvasCols = canvasCols
            base.canvasRows = canvasRows
        }
        return L.dashboardSnapshot(base, preservedJson)
    }
    function _serializedSnapshot() {
        return JSON.stringify(snapshot(), null, 2) + "\n"
    }
    function save(skipHistory) {
        if(!ready) return
        const text = _serializedSnapshot()
        if (!_applyingHistory) {
            historyState = skipHistory
                ? H.replacePresent(historyState, text)
                : H.push(historyState, text)
            if (configPath) _historyByPath[configPath] = historyState
        }
        if (!skipHistory) {
            saveState = "saving"
            saveSettleTimer.restart()
        }
        status = _tr("store.savedLocally", null, "Configuration enregistrée localement")
        disk.setText(text)
    }
    function flushToDisk() {
        if (!ready) return
        if (typeof deferredPageSaveTimer !== "undefined" && deferredPageSaveTimer && deferredPageSaveTimer.running) {
            deferredPageSaveTimer.stop()
            save(true)
        } else if (saveState === "pending") {
            save(true)
        }
        if (typeof disk.waitForJob === "function") disk.waitForJob()
    }
    function forgetHistoryForPath(path) {
        if (!path || !_historyByPath) return
        if (Object.prototype.hasOwnProperty.call(_historyByPath, path)) {
            const next = Object.assign({}, _historyByPath)
            delete next[path]
            _historyByPath = next
        }
    }
    function _reconcilePages(targetPages) {
        const keep = Object.create(null)
        for (let i = 0; i < targetPages.length; ++i) keep[targetPages[i].pid] = true
        for (let i = pages.count - 1; i >= 0; --i) {
            if (!keep[pages.get(i).pid]) pages.remove(i)
        }
        for (let i = 0; i < targetPages.length; ++i) {
            const tp = targetPages[i]
            const targetIcon = L.pageIcon(tp.icon)
            let idx = pageIndex(tp.pid)
            if (idx < 0) {
                pages.insert(i, {pid: tp.pid, name: tp.name, icon: targetIcon})
            } else {
                if (pages.get(idx).name !== tp.name) pages.setProperty(idx, "name", tp.name)
                if (L.pageIcon(pages.get(idx).icon) !== targetIcon) pages.setProperty(idx, "icon", targetIcon)
                if (idx !== i) pages.move(idx, i, 1)
            }
        }
    }
    function _reconcileWidgets(targetWidgets) {
        const byId = Object.create(null)
        for (let i = 0; i < targetWidgets.length; ++i) byId[targetWidgets[i].wid] = targetWidgets[i]
        for (let i = widgets.count - 1; i >= 0; --i) {
            const cur = widgets.get(i)
            const target = byId[cur.wid]
            if (!target || target.kind !== cur.kind) widgets.remove(i)
        }
        const present = Object.create(null)
        for (let i = 0; i < widgets.count; ++i) {
            const cur = widgets.get(i)
            const target = byId[cur.wid]
            present[cur.wid] = true
            if (!target) continue
            const patch = {}
            let dirty = false
            for (const key of Object.keys(target)) {
                if (cur[key] !== target[key]) {
                    patch[key] = target[key]
                    dirty = true
                }
            }
            if (dirty) widgets.set(i, patch)
        }
        for (let i = 0; i < targetWidgets.length; ++i) {
            const target = targetWidgets[i]
            if (!present[target.wid]) widgets.append(target)
        }
    }
    function _applyHistorySnapshot(text, label) {
        if (!ready || typeof text !== "string" || !text) return false
        let state
        try { state = L.readDashboard(text, {allowEmptyPages: allowEmptyPages}) }
        catch (error) { return false }
        _applyingHistory = true
        const prevSelection = selectedWidgets.slice()
        const d = state.model
        if (preservedJson !== state.preserved) preservedJson = state.preserved
        _reconcilePages(d.pages)
        _reconcileWidgets(d.widgets)
        if (!allowEmptyPages) {
            if (JSON.stringify(globalSettings) !== JSON.stringify(d.globalSettings))
                globalSettings = d.globalSettings
            if (themeIndex !== d.themeIndex)
                themeIndex = d.themeIndex
        }
        const nextCols = Number.isInteger(d.canvasCols) ? d.canvasCols : L.COLS
        const nextRows = Number.isInteger(d.canvasRows) ? d.canvasRows : L.ROWS
        if (canvasCols !== nextCols) canvasCols = nextCols
        if (canvasRows !== nextRows) canvasRows = nextRows
        if (currentPage !== d.currentPage)
            currentPage = d.currentPage
        setWidgetSelection(prevSelection)
        revision++
        saveState = "saving"
        saveSettleTimer.restart()
        disk.setText(text)
        _applyingHistory = false
        status = label
        return true
    }
    function undo() {
        if (!ready) return false
        const step = H.undo(historyState)
        if (!step) return false
        historyState = step.state
        if (configPath) _historyByPath[configPath] = historyState
        return _applyHistorySnapshot(step.snapshot, _tr("store.undone", null, "Action annulée"))
    }
    function redo() {
        if (!ready) return false
        const step = H.redo(historyState)
        if (!step) return false
        historyState = step.state
        if (configPath) _historyByPath[configPath] = historyState
        return _applyHistorySnapshot(step.snapshot, _tr("store.redone", null, "Action rétablie"))
    }
    function load() {
        ready = false
        let d = allowEmptyPages ? L.emptyDisplayConfig(canvasCols, canvasRows) : L.defaultConfig(), bad = false
        try {
            const state = L.readDashboard(disk.text(), {allowEmptyPages: allowEmptyPages})
            preservedJson = state.preserved
            d = state.model
        } catch (error) {
            bad = true
            preservedJson = "{}"
            console.warn("EdgeDeck Studio: configuration invalide; sauvegarde automatique suspendue")
        }
        pages.clear(); widgets.clear()
        for(let p of d.pages) pages.append(p)
        for(let w of d.widgets) widgets.append(w)
        canvasCols = Number.isInteger(d.canvasCols) ? d.canvasCols : L.COLS
        canvasRows = Number.isInteger(d.canvasRows) ? d.canvasRows : L.ROWS
        globalSettings=d.globalSettings;themeIndex=d.themeIndex;currentPage=d.currentPage
        ready=!bad
        revision++
        const initialText = ready ? _serializedSnapshot() : ""
        if (ready) {
            const cached = (configPath && _historyByPath && Object.prototype.hasOwnProperty.call(_historyByPath, configPath))
                ? _historyByPath[configPath]
                : null
            if (cached && cached.present === initialText) {
                historyState = cached
            } else {
                historyState = H.create(initialText, H.MAX_STEPS)
                if (configPath) _historyByPath[configPath] = historyState
            }
        } else {
            historyState = H.create("", H.MAX_STEPS)
        }
        saveSettleTimer.stop()
        saveState = ready ? "saved" : "error"
        status = bad
            ? _tr("store.invalidJson", null, "JSON invalide : sauvegarde suspendue. Restaurer dashboard.json ou confirmer la réinitialisation.")
            : _tr("store.ready", null, "Prêt")
    }
    function reloadFromPath(newPath) {
        if (typeof newPath !== "string" || !newPath) return
        if (configPath && ready) {
            _historyByPath[configPath] = historyState
        }
        clearSelection()
        clipboardWidgets = []
        if (typeof clearTwitchToolbarPreview === "function") clearTwitchToolbarPreview()
        if (typeof clearMonitorSimulationPreview === "function") clearMonitorSimulationPreview()
        if (configPath !== newPath) configPath = newPath
        disk.reload()
        if (typeof disk.waitForJob === "function") disk.waitForJob()
        load()
    }
    Component.onCompleted: if (configPath) load()
    function resetBroken() {
        if (!ready) {
            preservedJson = L.readDashboard(JSON.stringify(L.defaultConfig())).preserved
            ready = true
            const resetText = _serializedSnapshot()
            historyState = H.create(resetText, H.MAX_STEPS)
            saveState = "saving"
            saveSettleTimer.restart()
            save(true)
        }
    }
    function pluginSetting(id, contract, key) {
        const index = widgetIndex(id)
        if (!ready || index < 0) return undefined
        return L.pluginSetting(preservedJson, id, widgets.get(index).kind, contract, key)
    }
    function setPluginSetting(id, contract, key, value) {
        const index = widgetIndex(id)
        if (!ready || index < 0) return false
        const kind = widgets.get(index).kind
        const start = revision
        const next = L.changePluginSetting(preservedJson, id, kind, contract, key, value)
        // Local validation can run JS. Never retain a model row across that call.
        const target = widgetIndex(id)
        if (next === undefined || !ready || revision !== start || target < 0 ||
                widgets.get(target).kind !== kind) return false
        if (next === preservedJson) return true
        preservedJson = next
        revision++
        save()
        return true
    }
    function choosePage(id,step) {
        if(pageIndex(id)<0 || id===currentPage) return
        navigationStep=step===1||step===-1?step:0
        currentPage=id;navigationStep=0;selectedWidget=""
        if (typeof deferredPageSaveTimer !== "undefined" && deferredPageSaveTimer) deferredPageSaveTimer.restart()
        else save(true)
    }
    function nextPage(delta) {
        let i=pageIndex(currentPage), target=S.adjacent(i,delta,pages.count,globalSettings.wrapPages)
        if(target>=0 && target!==i)choosePage(pages.get(target).pid,delta)
    }
    function addPage() {
        if(pages.count>=32){status=_tr("store.limitPages", null, "Limite : 32 pages");return}
        let id=uid("page");pages.append({pid:id,name:"Page "+(pages.count+1),icon:""});currentPage=id;selectedWidget="";revision++;save()
    }
    function addMonitoringPreset() {
        if(!ready){status=_tr("store.restoreBeforeTemplate", null, "Restaure la configuration avant d’ajouter un modèle");return false}
        let d
        try { d=L.withMonitoringPreset(snapshot(),uid("page")) }
        catch(e) {status=String(e.message || e);return false}
        const p=d.pages[d.pages.length-1]
        pages.append(p)
        for(let w of d.widgets) if(w.pid===p.pid) widgets.append(w)
        currentPage=p.pid;selectedWidget="";revision++;save()
        return true
    }
    function renamePage(value, id) {
        const pid = id === undefined ? currentPage : id
        const i = pageIndex(pid)
        if (i < 0 || typeof value !== "string" || !value.trim()) return false
        const next = value.trim().slice(0, 80)
        if (pages.get(i).name === next) return false
        pages.setProperty(i, "name", next)
        revision++
        save()
        return true
    }
    function setPageIcon(iconKey, id) {
        if (!ready) return false
        const pid = id === undefined ? currentPage : id
        const i = pageIndex(pid)
        if (i < 0) return false
        const next = L.pageIcon(iconKey)
        if (L.pageIcon(pages.get(i).icon) === next) return false
        pages.setProperty(i, "icon", next)
        revision++
        save()
        return true
    }
    function duplicatePage(id) {
        if (!ready) return ""
        if (pages.count >= 32) { status = _tr("store.limitPages", null, "Limite : 32 pages"); return "" }
        const pid = id === undefined ? currentPage : id
        const srcIdx = pageIndex(pid)
        if (srcIdx < 0) return ""
        const srcPage = pages.get(srcIdx)
        const srcItems = items(pid)
        const clips = []
        let skippedSingle = 0
        for (const w of srcItems) {
            const s = spec(w.kind)
            if (!s) continue
            if (s.single) { skippedSingle++; continue }
            clips.push(_snapshotClipboardItem(w))
        }
        if (widgets.count + clips.length > 128) { status = _tr("store.limitWidgets", null, "Limite : 128 widgets"); return "" }
        const newPid = uid("page")
        const copyName = (srcPage.name + " (copie)").slice(0, 80)
        pages.insert(srcIdx + 1, {pid: newPid, name: copyName, icon: L.pageIcon(srcPage.icon)})
        for (const clip of clips) {
            const newWid = uid("widget")
            if (clip.preservedData)
                preservedJson = L.cloneWidgetData(preservedJson, clip.preservedData, newWid, clip.kind)
            widgets.append(Object.assign({
                wid: newWid,
                pid: newPid,
                kind: clip.kind,
                label: clip.label,
                titleVAlign: L.titleVAlign(clip.titleVAlign),
                path: clip.path,
                hiddenJson: clip.hiddenJson,
                audioOrderJson: clip.audioOrderJson,
                showInputs: clip.showInputs,
                showOutputs: clip.showOutputs,
                showApps: clip.showApps,
                fontSize: clip.fontSize,
                latencyProfile: clip.latencyProfile,
                audioDeviceId: clip.audioDeviceId,
                twitchAccountId: clip.twitchAccountId,
                waveformPrefs: clip.waveformPrefs,
                favoritePrefs: clip.favoritePrefs,
                gx: clip.gx,
                gy: clip.gy,
                gw: clip.gw,
                gh: clip.gh
            }, L.monitorOptions(clip), L.twitchToolbarOptions(clip)))
        }
        currentPage = newPid
        selectedWidget = ""
        selectedWidgets = []
        revision++
        save()
        status = skippedSingle > 0
            ? _tr("store.pageDuplicatedSkippedSingle", null, "Page dupliquée (module unique non dupliqué)")
            : _tr("store.pageDuplicated", null, "Page dupliquée")
        return newPid
    }
    function movePageTo(id, to) {
        if (!ready) return false
        let from=pageIndex(id)
        if(!O.validMove(from,to,pages.count)) return false
        pages.move(from,to,1);revision++;save();return true
    }
    function movePage(delta) { return movePageTo(currentPage,pageIndex(currentPage)+delta) }
    function deletePage(id) {
        const pid = id === undefined ? currentPage : id
        if (!ready) return
        if (!allowEmptyPages && pages.count <= 1) { status = _tr("store.keepOnePage", null, "Conserver au moins une page"); return }
        const i = pageIndex(pid)
        if (i < 0) return
        for (let j = widgets.count - 1; j >= 0; --j)
            if (widgets.get(j).pid === pid) widgets.remove(j)
        pages.remove(i)
        if (pid === currentPage) currentPage = pages.count > 0 ? pages.get(Math.min(i, pages.count - 1)).pid : ""
        if (!widget(selectedWidget)) selectedWidget = ""
        revision++
        save()
    }
    function addWidget(kind) {
        let s=spec(kind);if(!s)return
        if(pages.count===0 || pageIndex(currentPage)<0){status=_tr("store.addPageFirst", null, "Ajoute d’abord une page sur cet écran.");return}
        if(widgets.count>=128){status=_tr("store.limitWidgets", null, "Limite : 128 widgets");return}
        if(s.single&&has(kind)){status=_tr("store.singleTwitchOnly", null, "Une seule instance de ce module Twitch est autorisée");return}
        let r=L.findFree(kind,items(currentPage),gridBounds);if(!r){status=_tr("store.noSpace", null, "Pas assez de place. Libère une zone ou ajoute une page.");return}
        let id=uid("widget")
        widgets.append(Object.assign({wid:id,pid:currentPage,kind:kind,label:"",titleVAlign:"",path:"",hiddenJson:"[]",audioOrderJson:"[]",showInputs:true,showOutputs:true,showApps:true,fontSize:24,latencyProfile:"low",audioDeviceId:"",twitchAccountId:"",waveformPrefs:"",favoritePrefs:L.favoritePreferences("")},r,L.monitorOptions({monitorUseGlobalDesign:true}),L.twitchToolbarOptions({})))
        selectWidget(id);revision++;save()
    }
    function _snapshotClipboardItem(w) {
        return Object.assign({
            kind: w.kind,
            pid: w.pid,
            gx: w.gx,
            gy: w.gy,
            gw: w.gw,
            gh: w.gh,
            label: w.label,
            titleVAlign: L.titleVAlign(w.titleVAlign),
            path: w.path,
            hiddenJson: w.hiddenJson,
            audioOrderJson: w.audioOrderJson,
            showInputs: w.showInputs,
            showOutputs: w.showOutputs,
            showApps: w.showApps,
            fontSize: w.fontSize,
            latencyProfile: w.latencyProfile,
            audioDeviceId: w.audioDeviceId,
            twitchAccountId: L.isTwitchWidget(w.kind) ? L.twitchAccountId(w.twitchAccountId) : "",
            waveformPrefs: w.waveformPrefs,
            favoritePrefs: L.favoritePreferences(w.favoritePrefs),
            preservedData: L.extractWidgetData(preservedJson, w.wid, w.kind)
        }, L.monitorOptions(w), L.twitchToolbarOptions(w))
    }
    function copyWidgets(ids) {
        if (!ready || !Array.isArray(ids) || ids.length === 0) return false
        const list = []
        const seen = {}
        for (const id of ids) {
            if (typeof id !== "string" || seen[id]) continue
            const i = widgetIndex(id)
            if (i < 0) continue
            const w = widgets.get(i)
            if (!spec(w.kind)) continue
            seen[id] = true
            list.push(_snapshotClipboardItem(w))
        }
        if (list.length === 0) return false
        clipboardWidgets = list
        if (list.length === 1) {
            const s = spec(list[0].kind)
            status = _tr("store.widgetCopied", { label: list[0].label || _tr("catalog.widget." + list[0].kind, null, s.name) }, "Widget copié : " + (list[0].label || s.name))
        } else {
            status = _tr("store.widgetsCopied", { count: list.length }, list.length + " widgets copiés")
        }
        return true
    }
    function copyWidget(id) { return copyWidgets([id]) }
    function pasteWidgets() {
        if (!ready || clipboardWidgets.length === 0) return []
        const clips = clipboardWidgets
        const eligible = []
        const seenSingle = {}
        let skippedSingle = 0
        for (const clip of clips) {
            const s = spec(clip.kind)
            if (!s) continue
            if (s.single && (has(clip.kind) || seenSingle[clip.kind])) {
                skippedSingle++
                continue
            }
            if (s.single) seenSingle[clip.kind] = true
            eligible.push(clip)
        }
        if (eligible.length === 0) {
            status = skippedSingle > 0
                ? _tr("store.singleTwitchOnly", null, "Une seule instance de ce module Twitch est autorisée")
                : _tr("store.nothingToPaste", null, "Aucun widget à coller")
            return []
        }
        if (widgets.count + eligible.length > 128) {
            status = _tr("store.limitWidgets", null, "Limite : 128 widgets")
            return []
        }
        const pageItems = items(currentPage)
        let placements = null
        if (eligible.length === 1) {
            const c = eligible[0]
            const samePage = c.pid === currentPage
            const r = L.findFreeSize(c.kind, pageItems, c.gw, c.gh, samePage ? c.gx : undefined, samePage ? c.gy : undefined, gridBounds)
            if (r) placements = [r]
        } else {
            const samePage = eligible.every(c => c.pid === currentPage)
            placements = L.findFreeGroup(eligible, pageItems, samePage, gridBounds)
            if (!placements) {
                const tempItems = pageItems.slice()
                const fallback = []
                for (const c of eligible) {
                    const r = L.findFreeSize(c.kind, tempItems, c.gw, c.gh, undefined, undefined, gridBounds)
                    if (!r) { fallback.length = 0; break }
                    fallback.push(r)
                    tempItems.push(Object.assign({wid: "tmp-" + fallback.length, kind: c.kind}, r))
                }
                if (fallback.length === eligible.length) placements = fallback
            }
        }
        if (!placements) {
            status = _tr("store.noSpacePaste", null, "Pas assez de place sur cette page pour coller la sélection.")
            return []
        }
        const createdIds = []
        for (let idx = 0; idx < eligible.length; ++idx) {
            const clip = eligible[idx]
            const r = placements[idx]
            const id = uid("widget")
            if (clip.preservedData)
                preservedJson = L.cloneWidgetData(preservedJson, clip.preservedData, id, clip.kind)
            widgets.append(Object.assign({
                wid: id,
                pid: currentPage,
                kind: clip.kind,
                label: clip.label,
                titleVAlign: L.titleVAlign(clip.titleVAlign),
                path: clip.path,
                hiddenJson: clip.hiddenJson,
                audioOrderJson: clip.audioOrderJson,
                showInputs: clip.showInputs,
                showOutputs: clip.showOutputs,
                showApps: clip.showApps,
                fontSize: clip.fontSize,
                latencyProfile: clip.latencyProfile,
                audioDeviceId: clip.audioDeviceId,
                twitchAccountId: clip.twitchAccountId,
                waveformPrefs: clip.waveformPrefs,
                favoritePrefs: clip.favoritePrefs
            }, r, L.monitorOptions(clip), L.twitchToolbarOptions(clip)))
            createdIds.push(id)
        }
        setWidgetSelection(createdIds)
        revision++
        save()
        if (createdIds.length === 1) {
            const s = spec(eligible[0].kind)
            status = _tr("store.widgetPasted", { label: eligible[0].label || _tr("catalog.widget." + eligible[0].kind, null, s.name) }, "Widget collé : " + (eligible[0].label || s.name))
        } else {
            status = _tr("store.widgetsPasted", { count: createdIds.length }, createdIds.length + " widgets collés")
        }
        return createdIds
    }
    function pasteWidget() {
        const ids = pasteWidgets()
        return ids.length > 0 ? ids[ids.length - 1] : ""
    }
    property real editSnapStep: 0.5
    function moveWidgetsGroup(origins, dx, dy, write) {
        if (!ready || !Array.isArray(origins) || origins.length === 0) return false
        const pageItems = items(currentPage)
        const firstIdx = widgetIndex(origins[0].wid)
        const curDx = firstIdx >= 0 ? widgets.get(firstIdx).gx - origins[0].gx : 0
        const curDy = firstIdx >= 0 ? widgets.get(firstIdx).gy - origins[0].gy : 0
        const st = editSnapStep > 0 ? editSnapStep : 0.5
        let moved = L.moveGroupDelta(origins, dx, dy, pageItems, st, gridBounds)
        if (!moved && Math.abs(dx - curDx) > 1e-6) moved = L.moveGroupDelta(origins, dx, curDy, pageItems, st, gridBounds)
        if (!moved && Math.abs(dy - curDy) > 1e-6) moved = L.moveGroupDelta(origins, curDx, dy, pageItems, st, gridBounds)
        if (!moved) { status = _tr("store.moveOverlap", null, "Déplacement refusé : chevauchement"); return false }
        let changed = false
        for (const m of moved) {
            const idx = widgetIndex(m.wid)
            if (idx < 0) continue
            const cur = widgets.get(idx)
            if (cur.gx !== m.gx || cur.gy !== m.gy) {
                widgets.set(idx, {gx: m.gx, gy: m.gy, gw: m.gw, gh: m.gh})
                changed = true
            }
        }
        if (changed) { revision++; if (write) save(); else markPendingSave() }
        return true
    }
    function applyWidgetPositions(updates) {
        if (!ready || !Array.isArray(updates) || updates.length === 0) return false
        const byId = Object.create(null)
        for (let i = 0; i < updates.length; ++i) {
            const u = updates[i]
            if (!u || typeof u.wid !== "string") return false
            byId[u.wid] = u
        }
        const pageItems = items(currentPage)
        const nextRects = []
        for (let i = 0; i < pageItems.length; ++i) {
            const it = pageItems[i]
            const u = byId[it.wid]
            if (u) {
                const cur = widget(it.wid)
                if (!cur) return false
                const r = L.rect(cur.kind, u.gx, u.gy, u.gw, u.gh, 0.05, gridBounds)
                if (!r) return false
                nextRects.push(Object.assign({wid: it.wid, kind: cur.kind}, r))
            } else {
                nextRects.push(it)
            }
        }
        if (!L.fitsGroup(nextRects, [], [], gridBounds)) {
            status = _tr("store.placementOverlap", null, "Placement refusé : chevauchement")
            return false
        }
        let changed = false
        for (let i = 0; i < nextRects.length; ++i) {
            const nr = nextRects[i]
            if (!byId[nr.wid]) continue
            const idx = widgetIndex(nr.wid)
            if (idx < 0) continue
            const cur = widgets.get(idx)
            if (cur.gx !== nr.gx || cur.gy !== nr.gy || cur.gw !== nr.gw || cur.gh !== nr.gh) {
                widgets.set(idx, {gx: nr.gx, gy: nr.gy, gw: nr.gw, gh: nr.gh})
                changed = true
            }
        }
        if (changed) {
            revision++
            save()
        }
        return true
    }
    function nudgeWidgets(ids, dx, dy) {
        if (!ready || !Array.isArray(ids) || ids.length === 0) return false
        const origins = []
        for (const id of ids) {
            const w = widget(id)
            if (w && w.pid === currentPage) origins.push({wid: w.wid, kind: w.kind, gx: w.gx, gy: w.gy, gw: w.gw, gh: w.gh})
        }
        return moveWidgetsGroup(origins, dx, dy, true)
    }
    function alignWidgets(ids, edge) {
        if (!ready || !Array.isArray(ids) || ids.length < 2) return false
        const origins = []
        for (const id of ids) {
            const w = widget(id)
            if (w && w.pid === currentPage) origins.push({wid: w.wid, kind: w.kind, gx: w.gx, gy: w.gy, gw: w.gw, gh: w.gh})
        }
        const aligned = L.alignGroup(origins, edge, items(currentPage), gridBounds)
        if (!aligned) { status = _tr("store.alignOverlap", null, "Alignement refusé : chevauchement"); return false }
        let changed = false
        for (const m of aligned) {
            const idx = widgetIndex(m.wid)
            if (idx < 0) continue
            const cur = widgets.get(idx)
            if (cur.gx !== m.gx || cur.gy !== m.gy) {
                widgets.set(idx, {gx: m.gx, gy: m.gy, gw: m.gw, gh: m.gh})
                changed = true
            }
        }
        if (changed) { revision++; save(); status = _tr("store.widgetsAligned", null, "Widgets alignés") }
        return true
    }
    function setOptionMany(ids, key, value) {
        if (!ready || !Array.isArray(ids) || ids.length === 0) return false
        let any = false
        for (const id of ids) {
            const i = widgetIndex(id)
            if (i < 0) continue
            let v = value
            if (["fontSize", "showInputs", "showOutputs", "showApps", "titleVAlign"].indexOf(key) < 0) {
                v = L.monitorOption(key, value)
                if (v === undefined) continue
            }
            if (key === "fontSize") v = L.clamp(value, 10, 80)
            if (key === "titleVAlign") v = L.titleVAlign(value)
            if (widgets.get(i)[key] !== v) {
                widgets.setProperty(i, key, v)
                any = true
            }
        }
        if (any) { revision++; save() }
        return any
    }
    function canMoveWidgetTo(id,pid,x,y) {
        let i=widgetIndex(id)
        if(!ready||i<0||pageIndex(pid)<0)return null
        let w=widgets.get(i),r=L.rect(w.kind,x,y,w.gw,w.gh,0.05,gridBounds)
        if(!r||!L.fits(r,items(pid),id,w.kind))return null
        return r
    }
    function moveWidgetTo(id,pid,x,y) {
        let i=widgetIndex(id),r=canMoveWidgetTo(id,pid,x,y)
        if(!r){status=_tr("store.moveOccupied", null, "Déplacement refusé : emplacement occupé ou invalide");return false}
        let w=widgets.get(i)
        if(w.pid===pid&&w.gx===r.gx&&w.gy===r.gy)return true
        // Mutate the existing model row, preserving widget ID, settings and Loader.
        widgets.set(i,Object.assign({pid:pid},r));revision++;save();return true
    }
    function setGeometry(id,x,y,w,h,write) {
        let i=widgetIndex(id);if(i<0)return false
        let old=widgets.get(i),r=L.rect(old.kind,x,y,w,h,0.05,gridBounds)
        if(!r||!L.fits(r,items(old.pid),id,old.kind)){status=_tr("store.placementOverlap", null, "Placement refusé : chevauchement");return false}
        if(old.gx===r.gx&&old.gy===r.gy&&old.gw===r.gw&&old.gh===r.gh)return true
        widgets.set(i,r);revision++;if(write)save();else markPendingSave();return true
    }
    // Ephemeral Studio feedback: never serialized or written to disk.
    property var twitchToolbarPreview: null
    function previewTwitchToolbar(id, alpha) {
        const i=widgetIndex(id)
        if(!ready||i<0||widgets.get(i).kind!=="favorites")return
        twitchToolbarPreview={wid:id,alpha:L.twitchToolbarOpacity(alpha)}
    }
    function clearTwitchToolbarPreview(id) {
        if(twitchToolbarPreview && (!id || twitchToolbarPreview.wid===id))twitchToolbarPreview=null
    }
    property var monitorSimulationPreview: null
    function previewMonitorSimulation(id, value) {
        const i=widgetIndex(id)
        if(!ready||i<0||!isMonitor(widgets.get(i).kind))return
        const num=Number(value)
        if(!Number.isFinite(num))return
        monitorSimulationPreview={wid:id,value:Math.max(0,Math.min(100,Math.round(num)))}
    }
    function clearMonitorSimulationPreview(id) {
        if(monitorSimulationPreview && (!id || monitorSimulationPreview.wid===id))monitorSimulationPreview=null
    }
    // Sole mutation path for both Studio and IPC. Never write a suspended config.
    function setAudioRoute(id,value) {
        let i=widgetIndex(id)
        if(!ready||i<0||typeof value!=="string"||!L.integratedAudio(widgets.get(i).kind))return false
        let route=L.audioDeviceId(value)
        if(route===undefined)return false
        if(widgets.get(i).audioDeviceId===route)return true
        widgets.setProperty(i,"audioDeviceId",route);revision++;save();return true
    }
    function setOption(id,key,value) {
        let i=widgetIndex(id);if(i<0)return
        if(["label","titleVAlign","path","hiddenJson","audioOrderJson","showInputs","showOutputs","showApps","fontSize","latencyProfile","twitchAccountId","favoritePrefs","twitchToolbarShowBorder","twitchToolbarOpacity","twitchToolbarEnabled"].indexOf(key)<0) { value=L.monitorOption(key,value); if(value===undefined)return }
        if(key==="twitchAccountId"){if(!ready||!L.isTwitchWidget(widgets.get(i).kind))return;value=L.twitchAccountId(value)}
        if(key==="favoritePrefs"){if(!ready||widgets.get(i).kind!=="twitch_favorites")return;value=L.favoritePreferences(value)}
        if(key==="audioOrderJson"){if(!ready||widgets.get(i).kind!=="audio")return;value=L.audioOrder(value)}
        if(key==="twitchToolbarShowBorder"||key==="twitchToolbarOpacity"||key==="twitchToolbarEnabled") {
            if(!ready||widgets.get(i).kind!=="favorites")return
            value=key==="twitchToolbarOpacity"?L.twitchToolbarOpacity(value):value!==false
        }
        if(key==="label")value=String(value).slice(0,500)
        if(key==="titleVAlign")value=L.titleVAlign(value)
        if(key==="path")value=String(value).slice(0,2000)
        if(key==="fontSize")value=L.clamp(value,10,80)
        if(key==="latencyProfile")value=L.latencyProfile(value)
        if(widgets.get(i)[key]===value)return
        widgets.setProperty(i,key,value);revision++;save()
    }
    function setWidgetKind(id, newKind) {
        if (!ready) return false
        const i = widgetIndex(id)
        if (i < 0) return false
        const cur = widgets.get(i)
        if (!cur || cur.kind === newKind) return true
        const oldSpec = spec(cur.kind)
        const nextSpec = spec(newKind)
        if (!oldSpec || !nextSpec) return false
        if (nextSpec.single && has(newKind)) return false
        if (!!oldSpec.monitor !== !!nextSpec.monitor || !!oldSpec.summary !== !!nextSpec.summary) return false
        widgets.setProperty(i, "kind", newKind)
        if (nextSpec.monitor) {
            widgets.setProperty(i, "monitorSource", "")
            widgets.setProperty(i, "monitorStyle", "auto")
        }
        revision++
        save()
        return true
    }
    function removeWidget(id) {
        const i = widgetIndex(id)
        if (!ready || i < 0) return
        widgets.remove(i)
        if (isWidgetSelected(id)) setWidgetSelection(selectedWidgets.filter(w => w !== id))
        else if (selectedWidget === id) clearSelection()
        revision++
        save()
    }
    function removeWidgets(ids) {
        if (!ready || !Array.isArray(ids) || ids.length === 0) return
        let removed = false
        for (const id of ids) {
            const i = widgetIndex(id)
            if (i >= 0) { widgets.remove(i); removed = true }
        }
        if (!removed) return
        setWidgetSelection(selectedWidgets.filter(w => ids.indexOf(w) < 0))
        revision++
        save()
    }
    function setTheme(i, applyPreset) {
        if (i < 0 || i >= themes.length) return
        const target = themes[i]
        themeIndex = i < L.themes.length ? i : 0
        const nextId = (target && typeof target.id === "string") ? target.id : ""
        let next = Object.assign({}, globalSettings)
        let changed = next.themeId !== nextId
        next.themeId = nextId
        if (applyPreset === true && target && target.preset && typeof target.preset === "object") {
            for (const key in target.preset) {
                const validated = L.globalOption(key, target.preset[key])
                if (validated !== undefined && next[key] !== validated) {
                    next[key] = validated
                    changed = true
                }
            }
        }
        if (changed) globalSettings = next
        save()
    }
    function applyThemePreset(themeObj) {
        if (!ready || !themeObj || !themeObj.preset || typeof themeObj.preset !== "object") return false
        const next = Object.assign({}, globalSettings)
        let changed = false
        for (const key in themeObj.preset) {
            const validated = L.globalOption(key, themeObj.preset[key])
            if (validated !== undefined && next[key] !== validated) {
                next[key] = validated
                changed = true
            }
        }
        if (changed) {
            globalSettings = next
            save()
        }
        return changed
    }
    function setThemeById(id, applyPreset) {
        const clean = ThemeSchema.validThemeId(id)
        if (!clean) return false
        for (let i = 0; i < themes.length; ++i) {
            if (themes[i] && themes[i].id === clean) {
                setTheme(i, applyPreset)
                return true
            }
        }
        return false
    }
    function saveCustomTheme(raw, originalId) {
        return customThemesStore.saveCustomTheme(raw, originalId)
    }
    function deleteCustomTheme(id) {
        const activeId = globalSettings && globalSettings.themeId ? globalSettings.themeId : ""
        const ok = customThemesStore.deleteCustomTheme(id)
        if (ok && activeId === id) {
            setTheme(0)
        }
        return ok
    }
    function importCustomThemeFile(filePath) {
        return customThemesStore.importFromFile(filePath)
    }
    function importCustomThemeText(jsonText) {
        return customThemesStore.importFromText(jsonText)
    }
    function exportThemeToFile(themeObj, filePath) {
        return customThemesStore.exportToFile(themeObj, filePath)
    }
    function setCanvasGrid(cols, rows) {
        if (!ready) return false
        const b = L.normalizeBounds({cols: Math.round(cols), rows: Math.round(rows)})
        if (canvasCols === b.cols && canvasRows === b.rows) return true
        canvasCols = b.cols
        canvasRows = b.rows
        // Clamp any widget extending past the new bounds while keeping placements non-overlapping per page.
        for (let p = 0; p < pages.count; ++p) {
            const pid = pages.get(p).pid
            const placed = []
            for (let i = 0; i < widgets.count; ++i) {
                const cur = widgets.get(i)
                if (cur.pid !== pid) continue
                let r = L.rect(cur.kind, cur.gx, cur.gy, cur.gw, cur.gh, 0.05, b)
                if (!r || !L.fits(r, placed, cur.wid, cur.kind))
                    r = L.findFreeSize(cur.kind, placed, cur.gw, cur.gh, cur.gx, cur.gy, b)
                if (r) {
                    if (cur.gx !== r.gx || cur.gy !== r.gy || cur.gw !== r.gw || cur.gh !== r.gh)
                        widgets.set(i, r)
                    placed.push(Object.assign({wid: cur.wid, kind: cur.kind}, r))
                }
            }
        }
        revision++
        save()
        return true
    }
}
