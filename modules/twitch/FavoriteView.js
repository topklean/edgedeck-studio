// Pure presentation: never mutate global rows, profiles or the stored order.
function entries(groups, rows, profiles, valid, prefs, editing, columns) {
    const result = [], query = (prefs.search || '').trim().toLowerCase()
    function info(login) { return Object.prototype.hasOwnProperty.call(profiles, login) ? profiles[login] : {} }
    function status(login) { return !valid ? 'unknown' : info(login).live === true ? 'live' : info(login).live === false ? 'offline' : 'unknown' }
    function rank(login) { return ['live','unknown','offline'].indexOf(status(login)) }
    function name(login) { return info(login).name || login }
    function audience(login) { return status(login)==='live' && Number.isFinite(info(login).viewers) ? info(login).viewers : -1 }
    for (const group of groups) {
        let members = rows.filter(r => r.groupId === group.id).map(r => r.login)
        const groupMatch = group.name.toLowerCase().includes(query)
        members = members.filter(c => (!query || groupMatch || c.includes(query) || name(c).toLowerCase().includes(query)) && (editing || prefs.filter==='all' || status(c)===prefs.filter))
        if (!editing && (query || prefs.filter!=='all') && !members.length && !(query && groupMatch && prefs.filter==='all')) continue
        if (!editing) members.sort((a,b) => rank(a)-rank(b) || (prefs.sort==='name' ? name(a).localeCompare(name(b)) : prefs.sort==='audience' ? audience(b)-audience(a) : 0))
        result.push({group:group.id, title:group.name, count:members.length, header:true, cells:[]})
        if (!editing && prefs.collapsed.includes(group.id) && !query) continue
        for(let i=0;i<members.length;i+=columns) result.push({group:group.id, header:false, cells:members.slice(i,i+columns)})
    }
    return result
}
