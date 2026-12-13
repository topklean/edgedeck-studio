// MPRIS selection and command guards; also exercised by Node tests.
function selectPlayer(players, previous, preferred) {
    const valid = players.filter(p => p && p.key)
    const pinned = valid.find(p => p.key === preferred)
    if (pinned) return pinned.key
    const playing = valid.filter(p => p.playing)
    if (playing.length) return (playing.find(p => p.key === previous) || playing[0]).key
    const last = valid.find(p => p.key === previous && p.paused)
    if (last) return last.key
    const paused = valid.find(p => p.paused)
    if (paused) return paused.key
    return (valid.find(p => p.key === previous) || valid[0] || {}).key || ""
}
function canPerform(player, action) {
    if (!player || !player.canControl) return false
    if (action === "toggle") return !!player.canTogglePlaying
    if (action === "next") return !!player.canGoNext
    if (action === "previous") return !!player.canGoPrevious
    return false
}
function perform(player, action) {
    if (!canPerform(player, action)) return false
    if (action === "toggle") player.togglePlaying()
    else if (action === "next") player.next()
    else player.previous()
    return true
}
function artUrl(value) {
    return typeof value === "string" && /^(https?:\/\/|file:\/\/\/)/i.test(value) ? value : ""
}
