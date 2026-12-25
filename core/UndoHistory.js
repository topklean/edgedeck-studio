.pragma library

var MAX_STEPS = 10

function create(initialSnapshot, maxSteps) {
    const limit = Number.isInteger(maxSteps) && maxSteps > 0 ? maxSteps : MAX_STEPS
    return {
        past: [],
        present: typeof initialSnapshot === "string" ? initialSnapshot : "",
        future: [],
        maxSteps: limit
    }
}

function push(state, nextSnapshot) {
    if (!state || typeof nextSnapshot !== "string" || !nextSnapshot) return state
    if (!state.present) {
        return {past: [], present: nextSnapshot, future: [], maxSteps: state.maxSteps || MAX_STEPS}
    }
    if (nextSnapshot === state.present) return state
    const limit = state.maxSteps || MAX_STEPS
    let nextPast = state.past.concat([state.present])
    if (nextPast.length > limit)
        nextPast = nextPast.slice(nextPast.length - limit)
    return {past: nextPast, present: nextSnapshot, future: [], maxSteps: limit}
}

// Keep past/future intact when updating non-undoable state such as active page navigation.
function replacePresent(state, nextSnapshot) {
    if (!state || typeof nextSnapshot !== "string" || !nextSnapshot) return state
    return {
        past: state.past.slice(),
        present: nextSnapshot,
        future: state.future.slice(),
        maxSteps: state.maxSteps || MAX_STEPS
    }
}

function undo(state) {
    if (!state || !Array.isArray(state.past) || state.past.length === 0) return null
    const limit = state.maxSteps || MAX_STEPS
    const prev = state.past[state.past.length - 1]
    const nextPast = state.past.slice(0, state.past.length - 1)
    let nextFuture = state.present ? [state.present].concat(state.future) : state.future.slice()
    if (nextFuture.length > limit)
        nextFuture = nextFuture.slice(0, limit)
    return {
        snapshot: prev,
        state: {past: nextPast, present: prev, future: nextFuture, maxSteps: limit}
    }
}

function redo(state) {
    if (!state || !Array.isArray(state.future) || state.future.length === 0) return null
    const limit = state.maxSteps || MAX_STEPS
    const next = state.future[0]
    const nextFuture = state.future.slice(1)
    let nextPast = state.present ? state.past.concat([state.present]) : state.past.slice()
    if (nextPast.length > limit)
        nextPast = nextPast.slice(nextPast.length - limit)
    return {
        snapshot: next,
        state: {past: nextPast, present: next, future: nextFuture, maxSteps: limit}
    }
}

function comparableSnapshot(text) {
    if (typeof text !== "string" || !text) return ""
    try {
        const parsed = JSON.parse(text)
        if (parsed && typeof parsed === "object" && !Array.isArray(parsed)) {
            delete parsed.currentPage
            return JSON.stringify(parsed)
        }
    } catch (e) {}
    return text
}

function needsSave(state, savedComparable) {
    if (!state || typeof state.present !== "string" || !state.present) return false
    if (typeof savedComparable !== "string" || !savedComparable) return false
    return comparableSnapshot(state.present) !== savedComparable
}
