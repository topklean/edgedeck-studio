// Read-only views of the shared collector; no synthetic measurements.
function valid(r) { return !!r && typeof r.value === "number" && Number.isFinite(r.value); }
function entries(map, kind) { return Array.isArray(map[kind]) ? map[kind] : []; }
function first(map,kind) { return entries(map,kind).find(valid) || null; }
function metricRow(label,r,max) { return {name:label,value:valid(r)?r.value:null,max:max}; }
function temperatureRows(map) {
 const nvme=entries(map,"disk_temp").find(r=>valid(r) && /^nvme\b/i.test(r.name||""));
 // Only label a board sensor when the driver or label identifies it.
 const board=entries(map,"sensor_temp").find(r=>valid(r) && /^(?:nct\d+|it87|it86|asus_wmi|asus_ec|gigabyte_wmi|w836\w*)(?:\b|\s)|(?:motherboard|system board|mainboard|systin|mother board)/i.test(r.name||""));
 return [metricRow("CPU",first(map,"temp"),100),metricRow("GPU",first(map,"gpu_temp"),100),metricRow("NVMe",nvme,100),metricRow("Carte mère",board,100)];
}
function storageRows(map) { return entries(map,"disk").filter(valid).map(r=>metricRow(r.name||r.id,r,100)); }
function networkSample(map, sourceId) {
 const wanted = (typeof sourceId === "string" && sourceId.length > 0) ? sourceId : "default";
 const r=entries(map,"rx").find(a=>a.id===wanted) || entries(map,"rx").find(a=>a.id==="default");
 const t=entries(map,"tx").find(a=>a.id===wanted) || entries(map,"tx").find(a=>a.id==="default");
 return {rx:valid(r)?r.value:null,tx:valid(t)?t.value:null,stamp:Math.max(r&&Number.isFinite(r.stamp)?r.stamp:0,t&&Number.isFinite(t.stamp)?t.stamp:0)};
}
function pushNetwork(history,sample,seconds) {
 if(!sample.stamp || (history.length && history[history.length-1].t>=sample.stamp))return history;
 return history.filter(p=>p.t>=sample.stamp-seconds).concat([{t:sample.stamp,rx:sample.rx,tx:sample.tx}]).slice(-3601);
}
