// Persistent routing: Qt IDs are opaque and are not PipeWire IDs.
// QByteArray is exposed to QML JS as ArrayBuffer. Encode every byte, including
// zero and non-UTF8 bytes, before crossing the JSON/IPC boundary. Keep strings
// in a distinct namespace for backends exposing a string instead.
function _tr(t, key, params, fallback) {
    if (typeof t === "function") return t(key, params, fallback);
    if (t && typeof t.t === "function") return t.t(key, params, fallback);
    let text = fallback !== undefined ? String(fallback) : String(key);
    if (params && typeof params === "object") {
        for (const k in params) text = text.split("{" + k + "}").join(String(params[k]));
    }
    return text;
}
function encodeId(id) {
    if (typeof id === "string") return id.length ? "text:" + id : "";
    if (!(id instanceof ArrayBuffer) || !id.byteLength) return "";
    const bytes = new Uint8Array(id);
    const digits = "0123456789abcdef";
    let encoded = "hex:";
    for (let i = 0; i < bytes.length; i++)
        encoded += digits[bytes[i] >> 4] + digits[bytes[i] & 15];
    return encoded;
}
function findOutput(outputs, id) {
    if (typeof id !== "string" || id.length === 0) return null;
    for (let i = 0; i < outputs.length; i++) {
        if (encodeId(outputs[i].id) === id) return outputs[i];
    }
    return null;
}

function resolve(outputs, defaultOutput, requestedId) {
    const chosen = findOutput(outputs, requestedId);
    const device = chosen || defaultOutput;
    const selectedId = device ? encodeId(device.id) : "";
    return { device: device, requestedId: requestedId, selectedId: selectedId,
        blocked: !!requestedId && !chosen,
        state: chosen ? "selected" : requestedId ? "unavailable-muted"
            : (selectedId ? "system-default" : "unavailable") };
}

function describe(route) {
    return { requestedId: route.requestedId, selectedId: route.selectedId, selectedDescription: route.device ? (route.device.description || "") : "", state: route.state, blocked: route.blocked };
}

function describeOutputs(outputs) {
    const result = [];
    for (let i = 0; i < outputs.length; i++) {
        const d = outputs[i];
        result.push({ id: encodeId(d.id), description: d.description, isDefault: d.isDefault });
    }
    return result;
}

// Runtime handles are not PipeWire node IDs or persistent routes. Never guess by name.
function registerHandle(handles, wid, output, writeVolume) {
    if (!wid || !output) return handles;
    return handles.filter(h => h.output !== output).concat([{wid:wid, output:output, writeVolume:writeVolume}]);
}
function unregisterHandle(handles, output) {
    return handles.filter(h => h.output !== output);
}
function playerHandle(instances, handles, wid) {
    if (instances.filter(p=>p.wid===wid).length !== 1) return null;
    const matches=handles.filter(h=>h.wid===wid && h.output);
    return matches.length===1 ? matches[0] : null;
}
function writePlayerVolume(handle, level) {
    if (!handle || !Number.isFinite(level) || level<0 || level>1) return false;
    if (typeof handle.writeVolume === "function") handle.writeVolume(level);
    else handle.output.volume=level;
    return true;
}
function writePlayerMute(handle, muted) {
    if (!handle || typeof muted!=="boolean") return false;
    handle.output.userMuted=muted;
    return true;
}

// Only integrated media players are routable. MPRIS and Twitch statistics have no local audio.
function playerInstances(model, t) {
    const result = [];
    if (!model) return result;
    for (let i = 0; i < model.count; i++) {
        const w = model.get(i);
        const role = w.kind === "favorites" ? "twitch" : w.kind === "video" ? "video" : w.kind === "music_player" ? "music" : "";
        if (role) result.push({wid: w.wid, target: "widget:" + w.wid, role: role,
            pageId: w.pid, label: w.label || (role === "twitch" ? _tr(t, "audio.route.twitchFavorites", null, "Twitch Favoris")
                : role === "video" ? _tr(t, "audio.route.localVideo", null, "Vidéo locale")
                : _tr(t, "audio.route.musicPlayer", null, "Lecteur de musique"))});
    }
    return result;
}
function resolveTarget(instances, target) {
    const explicit = typeof target === "string" && target.startsWith("widget:");
    const matches = instances.filter(p => explicit ? p.target === target : p.role === target);
    if (matches.length === 1) return {ok: true, wid: matches[0].wid, role: matches[0].role};
    return {ok: false, error: matches.length > 1 ? "ambiguous-role" :
        explicit ? "unknown-widget" : (target === "twitch" || target === "video" || target === "music") ? "no-instance" : "unknown-role"};
}
function requestFor(requests, wid) {
    // Prefix keys so even user-provided widget IDs such as __proto__ are harmless.
    return requests["widget:" + wid] || "";
}
// Derive from the store model; no second mutable route registry.
function requestsFromModel(model) {
    const result = {};
    if (!model) return result;
    for (let i=0; i<model.count; i++) {
        const w=model.get(i);
        if ((w.kind === "favorites" || w.kind === "video" || w.kind === "music_player") && typeof w.audioDeviceId === "string" && w.audioDeviceId)
            result["widget:" + w.wid] = w.audioDeviceId;
    }
    return result;
}
function outputChoices(outputs, requestedId, t) {
    const described=describeOutputs(outputs).filter(d=>d.id);
    const choices=[{id:"", label:_tr(t, "studio.audioRoute.systemDefault", null, "Défaut système")}];
    const counts=new Map();
    for(const d of described) counts.set(d.description,(counts.get(d.description)||0)+1);
    for(const d of described) {
        if(choices.some(c=>c.id===d.id))continue;
        let label=d.description||d.id;
        if(counts.get(d.description)>1)label+=" · "+d.id;
        if(d.isDefault)label+=_tr(t, "audio.route.currentDefaultSuffix", null, " (défaut actuel)");
        choices.push({id:d.id,label:label});
    }
    if(requestedId&&!choices.some(c=>c.id===requestedId))
        choices.push({id:requestedId,label:_tr(t, "audio.unavailablePrefix", {name:requestedId}, "Indisponible · "+requestedId)});
    return choices;
}
