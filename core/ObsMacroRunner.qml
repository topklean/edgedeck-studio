import QtQml
import "../widgets/ObsMacro.js" as ObsMacro

QtObject {
    id: runner
    required property var obsCollectors
    property var i18n: null
    function tr(key, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, null, fallbackText)
        return fallbackText
    }

    property var state: ({
        running: false,
        wid: "",
        stepIndex: -1,
        totalSteps: 0,
        stepType: "",
        stepLabel: "",
        remainingMs: 0,
        delayTotalMs: 0,
        errorWid: "",
        error: ""
    })

    property var _queue: []
    property int _index: -1
    property string _activeWid: ""
    property bool _waitingObs: false
    property double _delayEndMs: 0
    property int _delayTotalMs: 0

    function _idleState(errorWid, errorMsg) {
        return {
            running: false,
            wid: "",
            stepIndex: -1,
            totalSteps: 0,
            stepType: "",
            stepLabel: "",
            remainingMs: 0,
            delayTotalMs: 0,
            errorWid: errorWid || "",
            error: errorMsg || ""
        }
    }

    function _updateRunning(step, remainingMs, delayTotalMs) {
        state = {
            running: true,
            wid: _activeWid,
            stepIndex: _index,
            totalSteps: _queue.length,
            stepType: step ? step.type : "",
            stepLabel: step ? ObsMacro.stepSummary(step, i18n) : "",
            remainingMs: Math.max(0, Math.round(remainingMs || 0)),
            delayTotalMs: Math.max(0, Math.round(delayTotalMs || 0)),
            errorWid: "",
            error: ""
        }
    }

    function cancel(errorMsg) {
        const prevWid = _activeWid
        delayTimer.stop()
        _queue = []
        _index = -1
        _activeWid = ""
        _waitingObs = false
        _delayEndMs = 0
        _delayTotalMs = 0
        state = _idleState(errorMsg ? prevWid : "", errorMsg || "")
        return prevWid.length > 0
    }

    function run(wid, steps) {
        if (typeof wid !== "string" || wid.length === 0) return false
        if (state.running) return false
        if (!obsCollectors) return false
        const validSteps = ObsMacro.expandSteps(steps)
        if (validSteps.length === 0) return false
        const needsObsNow = validSteps.some(s => s.type !== "delay")
        if (needsObsNow && (!obsCollectors.obs || obsCollectors.obs.obs_connected !== true)) {
            state = _idleState(wid, tr("collectors.obsDisconnected", "OBS Studio déconnecté."))
            return false
        }
        _queue = validSteps
        _index = -1
        _activeWid = wid
        _waitingObs = false
        _advance()
        return true
    }

    function _advance() {
        delayTimer.stop()
        _waitingObs = false
        _delayEndMs = 0
        _delayTotalMs = 0
        _index += 1
        if (_index >= _queue.length) {
            _queue = []
            _index = -1
            _activeWid = ""
            state = _idleState("", "")
            return
        }
        const step = _queue[_index]
        if (step.type === "delay") {
            _delayTotalMs = step.ms
            _delayEndMs = Date.now() + step.ms
            _updateRunning(step, step.ms, step.ms)
            delayTimer.start()
            return
        }
        if (!obsCollectors || !obsCollectors.obs || obsCollectors.obs.obs_connected !== true) {
            cancel(tr("collectors.obsDisconnected", "OBS Studio déconnecté."))
            return
        }
        _updateRunning(step, 0, 0)
        if (step.type === "scene") {
            // Do not reactivate a scene that is already live in OBS.
            if (obsCollectors.obs.current_scene === step.scene) {
                _advance()
                return
            }
            _waitingObs = true
            if (!obsCollectors.switchObsScene(step.scene)) {
                cancel(tr("obsMacroRunner.sceneFailed", "Changement de scène impossible."))
            }
            return
        }
        if (step.type === "source_show" || step.type === "source_hide") {
            _waitingObs = true
            if (!obsCollectors.setObsSceneItem(step.scene, step.source, step.type === "source_show")) {
                cancel(tr("obsMacroRunner.sourceFailed", "Action sur l’objet impossible."))
            }
            return
        }
        if (step.type === "source_toggle") {
            _waitingObs = true
            if (!obsCollectors.toggleObsSceneItem(step.scene, step.source)) {
                cancel(tr("obsMacroRunner.toggleFailed", "Bascule de l’objet impossible."))
            }
            return
        }
        _advance()
    }

    readonly property Timer delayTimer: Timer {
        interval: 50
        repeat: true
        running: false
        onTriggered: {
            if (!runner.state.running || runner._index < 0 || runner._index >= runner._queue.length) {
                delayTimer.stop()
                return
            }
            const remaining = runner._delayEndMs - Date.now()
            if (remaining <= 0) {
                runner._advance()
            } else {
                runner._updateRunning(runner._queue[runner._index], remaining, runner._delayTotalMs)
            }
        }
    }

    readonly property Connections obsEvents: Connections {
        target: runner.obsCollectors
        function onObsCommandFinished(ok, message) {
            if (!runner._waitingObs) return
            runner._waitingObs = false
            if (!ok) {
                runner.cancel(message || runner.tr("collectors.obsCommandRefused", "Commande OBS refusée."))
            } else {
                runner._advance()
            }
        }
        function onObsChanged() {
            if (!runner.state.running) return
            if (!runner.obsCollectors || !runner.obsCollectors.obs || runner.obsCollectors.obs.obs_connected !== true) {
                const remainingNeedsObs = runner._queue.slice(Math.max(0, runner._index)).some(s => s.type !== "delay")
                if (remainingNeedsObs || runner._waitingObs)
                    runner.cancel(runner.tr("collectors.obsDisconnected", "OBS Studio déconnecté."))
            }
        }
    }
}
