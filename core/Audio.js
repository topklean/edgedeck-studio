// A stable hardware node name is preferred to its transient PipeWire object ID.
function _tr(t, key, params, fallback) {
    if (typeof t === "function") return t(key, params, fallback);
    if (t && typeof t.t === "function") return t.t(key, params, fallback);
    let text = fallback !== undefined ? String(fallback) : String(key);
    if (params && typeof params === "object") {
        for (const k in params) text = text.split("{" + k + "}").join(String(params[k]));
    }
    return text;
}
function key(node) {
    return (node.isStream?(node.isSink?'capture:':'app:'):node.isSink?'out:':'in:')+(node.name||node.description||String(node.id));
}
function parseKeys(json) {
    try { let a=JSON.parse(json); if(Array.isArray(a))return a.filter(k=>typeof k==='string'); } catch(e) {}
    return [];
}
function visible(nodes, hiddenJson, inputs, outputs, apps, selectionJson) {
    let hidden=new Set(parseKeys(hiddenJson));
    let selected=typeof selectionJson==='string' && selectionJson!=='' ? new Set(parseKeys(selectionJson)) : null;
    return nodes.filter(n=>n && (n.isStream?apps:n.isSink?outputs:inputs) && !hidden.has(key(n)) && (!selected||selected.has(key(n))));
}
function selectionKeys(nodes) {
    return [...new Set(nodes.filter(n=>n).map(key))];
}
function toggleSelection(json, nodeKey, checked) {
    let keys=new Set(parseKeys(json));
    if(checked)keys.add(nodeKey);else keys.delete(nodeKey);
    return JSON.stringify([...keys]);
}
// Plain snapshots, no retained references to disappearing PipeWire objects.
function selectionRows(nodes, json, t) {
    let rows=[], seen=new Set();
    for(let n of nodes){
        if(!n)continue;
        let k=key(n);if(seen.has(k))continue;seen.add(k);
        let category=n.isStream
            ?(n.isSink?_tr(t,'audio.cat.capture',null,'Capture'):_tr(t,'audio.cat.application',null,'Application'))
            :n.isSink?_tr(t,'audio.cat.output',null,'Sortie'):_tr(t,'audio.cat.input',null,'Entrée');
        rows.push({key:k,label:category+' · '+(n.description||n.nickname||n.name||k),present:true});
    }
    for(let k of parseKeys(json))if(!seen.has(k)){seen.add(k);rows.push({key:k,label:_tr(t,'audio.unavailablePrefix',{name:k},'Indisponible · '+k),present:false});}
    let counts=new Map();
    for(let row of rows)counts.set(row.label,(counts.get(row.label)||0)+1);
    for(let row of rows)if(counts.get(row.label)>1)row.label+=' · '+row.key.slice(row.key.indexOf(':')+1);
    return rows;
}

// Drag in viewport coordinates, not in the moving strip.
function scrollOffset(start, delta, contentWidth, viewportWidth) {
    if (![start, delta, contentWidth, viewportWidth].every(Number.isFinite)) return 0;
    return Math.max(0, Math.min(Math.max(0, contentWidth - viewportWidth), start - delta));
}

// A saved order does not filter nodes. New nodes append; equal keys keep input order.
function ordered(nodes, json) {
    const ranks = new Map(parseKeys(json).map((k,i)=>[k,i]));
    if (!ranks.size) return nodes;
    return nodes.map((node,i)=>({node,i,rank:ranks.has(key(node))?ranks.get(key(node)):ranks.size}))
        .sort((a,b)=>a.rank-b.rank || a.i-b.i).map(row=>row.node);
}
// Move a visible key relative to the target, preserving slots for absent/hidden keys.
function movedOrder(nodes, json, from, to) {
    if (!Number.isInteger(from)||!Number.isInteger(to)||from<0||to<0||from>=nodes.length||to>=nodes.length||from===to) return null;
    const keys=selectionKeys(nodes), source=key(nodes[from]), target=key(nodes[to]);
    if(source===target)return null;
    keys.splice(keys.indexOf(source),1);
    keys.splice(keys.indexOf(target)+(from<to?1:0),0,source);
    const visibleSet=new Set(keys);
    const all=[...new Set(parseKeys(json).concat(keys))];
    let i=0;
    return JSON.stringify(all.map(k=>visibleSet.has(k)?keys[i++]:k));
}
function reorderTarget(center, stripWidth, spacing, count) {
    if(!Number.isFinite(center)||!Number.isFinite(stripWidth)||stripWidth<=0||!Number.isFinite(spacing)||spacing<0||count<=0)return -1;
    return Math.max(0,Math.min(count-1,Math.floor((center+spacing/2)/(stripWidth+spacing))));
}
function reorderScrollStep(x, width) {
    if(!Number.isFinite(x)||!Number.isFinite(width)||width<=0)return 0;
    const edge=Math.min(36,width/3);
    if(x<edge)return -Math.min(12,12*(edge-x)/edge);
    if(x>width-edge)return Math.min(12,12*(x-width+edge)/edge);
    return 0;
}

// Quickshell's native peak streams must never become mixer tracks themselves.
// Properties are reliable only once the node is tracked and ready.
function isPeakMonitor(node) {
    if (!node || !node.isStream) return false;
    if (node.name === "quickshell-peak-monitor") return true;
    const p = node.properties || {};
    return p["application.name"] === "Quickshell Peak Detect" ||
        ((p["stream.monitor"] === true || p["stream.monitor"] === "true") &&
         p["media.category"] === "Monitor" && p["media.name"] === "Peak detect");
}
function mixerNodes(nodes) {
    // Wait for stream metadata, otherwise a native monitor can recursively monitor itself.
    return nodes.filter(n => n && n.audio != null && (!n.isStream || n.ready) && !isPeakMonitor(n));
}
function sameNodes(a,b) {
    return Array.isArray(a) && Array.isArray(b) && a.length === b.length && a.every((node,i) => node === b[i]);
}

// Native peak capture can negotiate a different channel map (e.g. FL/FR for AUX0-3).
// Until Quickshell exposes capture-format selection, permit only standard mono/stereo.
// QML supplies the documented PwAudioChannel enum values; never infer from volume count.
function peakChannelsSupported(channels, mono, left, right) {
    if (!channels || !Number.isInteger(mono) || !Number.isInteger(left) || !Number.isInteger(right) || mono === left || mono === right || left === right) return false;
    if (channels.length === 1) return channels[0] === mono;
    if (channels.length === 2) return (channels[0] === left && channels[1] === right) || (channels[0] === right && channels[1] === left);
    return false;
}

// Actual capture positions from PwNodePeakMonitor.channels, not node order.
// A mismatch or incomplete/non-finite sample has no valid displayed level.
// Optional volume scales displayed peaks so meters follow the track's fader setting.
function peakMode(channels, mono, left, right) {
    return peakChannelsSupported(channels, mono, left, right) ? channels.length : 0;
}
function scalePeaks(values, volume) {
    if (!Array.isArray(values) || values.length === 0) return [];
    const gain = volume === undefined ? 1 : (Number.isFinite(volume) ? Math.min(1, Math.max(0, volume)) : NaN);
    if (!Number.isFinite(gain)) return [];
    const scaled = values.map(v => Number.isFinite(v) && v >= 0 ? v * gain : NaN);
    return scaled.every(Number.isFinite) ? scaled : [];
}
function peakValues(channels, peaks, expectedMode, mono, left, right, volume) {
    if (!expectedMode || peakMode(channels, mono, left, right) !== expectedMode || !peaks || peaks.length !== channels.length) return [];
    const sample = position => {
        for (let i=0; i<channels.length; i++) if (channels[i] === position) return peaks[i];
        return NaN;
    };
    const values = expectedMode === 1 ? [sample(mono)] : [sample(left), sample(right)];
    if (!values.every(v => Number.isFinite(v) && v >= 0)) return [];
    return volume === undefined ? values : scalePeaks(values, volume);
}
