// Peak-envelope visualization: no PCM, frequency bins or synthetic runtime signal.
var modes = [
    {id:"retro",label:"Retro LED"}, {id:"mirror",label:"Modern Mirror"},
    {id:"trace",label:"Scope Trace"}, {id:"ribbon",label:"Silk Ribbon"},
    {id:"radial",label:"Radial Halo"}, {id:"pulse",label:"Pulse Rings"},
    {id:"helix",label:"Alien Helix"}, {id:"dots",label:"Pixel Rain"}
];
function preferences(value) {
    let p = {};
    try { if (typeof value === "string" && value.length <= 8192) p = JSON.parse(value) || {}; } catch(e) {}
    return JSON.stringify({mode:modes.some(m=>m.id===p.mode)?p.mode:"mirror",
        source:typeof p.source === "string" && p.source.length <= 2048 && /^(app|out|in):[^\u0000]+$/.test(p.source)?p.source:"",
        gain:Number.isFinite(p.gain)?Math.round(Math.max(25,Math.min(300,p.gain))):100});
}
function sourceRows(nodes, keyFor, saved) {
    const rows=[{key:"",label:"Automatique — flux de lecture",available:true}];
    const counts=new Map();
    for (const n of nodes) if(n && n.audio && !(n.isStream && n.isSink) && (n.name || n.description)) {
        const k=keyFor(n);
        counts.set(k,(counts.get(k)||0)+1);
        if(counts.get(k)===1) rows.push({key:k,label:(n.isStream?"Application":n.isSink?"Sortie":"Entrée")+" · "+(n.description||n.name),available:true});
    }
    for(const row of rows) if(counts.get(row.key)>1) { row.available=false; row.label+=" (ambiguë)"; }
    if(saved && !rows.some(r=>r.key===saved)) rows.push({key:saved,label:"Indisponible · "+saved,available:false});
    return rows;
}
function selectNodes(nodes, source, keyFor) {
    const valid=Array.from(new Set(nodes.filter(n=>n && n.audio && !(n.isStream && n.isSink))));
    if(!source) return valid.filter(n=>n.isStream && !n.isSink);
    const matches=valid.filter(n=>(n.name||n.description) && keyFor(n)===source);
    return matches.length===1?matches:[];
}
// One grant per actual node object. Keep registration order stable across refreshes.
function owners(taps) {
    const seen=new Set(), result=[];
    for(const t of taps) if(t && t.wanted && t.node && t.monitor && !seen.has(t.node)) { seen.add(t.node); result.push(t); }
    return result;
}
function level(samples) {
    let max=null;
    for(const values of samples) if(values && values.length && Array.from(values).every(v=>Number.isFinite(v)&&v>=0))
        for(const v of values) max=Math.max(max===null?0:max,Math.min(1,v));
    return max;
}
function append(history, sample) {
    if(!Number.isFinite(sample)||sample<0) return [];
    return history.slice(-63).concat([Math.min(1,sample)]);
}
function demo() { return Array.from({length:64},(_,i)=>.06+.75*Math.abs(Math.sin(i*.27)*Math.cos(i*.083))+.12*Math.abs(Math.sin(i*1.7))); }
function draw(ctx,w,h,history,mode,theme,gain) {
    if(!Number.isFinite(w)||!Number.isFinite(h)||w<=0||h<=0) return;
    ctx.clearRect(0,0,w,h);
    const a=history.slice(-64).map(v=>Number.isFinite(v)?Math.max(0,Math.min(1,v*gain/100)):0);
    if(!a.length) return;
    const pad=Math.min(8,w/12,h/12), W=w-2*pad,H=h-2*pad,cx=w/2,cy=h/2;
    const step=W/64, x=i=>pad+(64-a.length+i+.5)*step;
    const r=Math.min(W,H)/2, accent=theme.accent, muted=theme.muted;
    const line=(points,color,width,alpha)=>{ctx.beginPath();ctx.strokeStyle=color;ctx.lineWidth=width;ctx.globalAlpha=alpha;points.forEach((p,i)=>i?ctx.lineTo(p[0],p[1]):ctx.moveTo(p[0],p[1]));ctx.stroke();};
    const circle=(x,y,r,fill,color,alpha,width)=>{ctx.beginPath();ctx.arc(x,y,Math.max(0,r),0,Math.PI*2);ctx.globalAlpha=alpha;if(fill){ctx.fillStyle=color;ctx.fill();}else{ctx.strokeStyle=color;ctx.lineWidth=width;ctx.stroke();}};
    ctx.save();ctx.lineCap="round";ctx.lineJoin="round";
    if(mode==="retro") {
        const bars=a.filter((_,i)=>i%2===0), bw=W/32, sh=H/12;
        bars.forEach((v,i)=>{for(let j=0;j<12;j++){ctx.globalAlpha=j<Math.ceil(v*12)?1:.12;ctx.fillStyle=j<Math.ceil(v*12)?accent:muted;ctx.fillRect(pad+(32-bars.length+i)*bw,pad+H-(j+1)*sh,Math.max(.1,bw*.74),Math.max(.1,sh*.76));}});
    } else if(mode==="trace" || mode==="ribbon") {
        const top=a.map((v,i)=>[x(i),cy-v*H*.46]), bottom=a.map((v,i)=>[x(i),cy+v*H*.46]);
        if(mode==="ribbon") {ctx.beginPath();top.concat(bottom.slice().reverse()).forEach((p,i)=>i?ctx.lineTo(...p):ctx.moveTo(...p));ctx.closePath();ctx.globalAlpha=.30;ctx.fillStyle=accent;ctx.fill();}
        line(top,accent,Math.max(.8,H*.015),1);line(bottom,accent,Math.max(.8,H*.015),mode==="trace"?.65:1);
        line([[pad,cy],[w-pad,cy]],muted,.6,.35);
    } else if(mode==="radial") {
        a.forEach((v,i)=>{const t=2*Math.PI*(64-a.length+i)/64-Math.PI/2, inner=r*.27, outer=r*(.27+.70*v);line([[cx+inner*Math.cos(t),cy+inner*Math.sin(t)],[cx+outer*Math.cos(t),cy+outer*Math.sin(t)]],accent,Math.max(.7,r*.045),.5+.5*v);});
    } else if(mode==="pulse") {
        a.slice(-8).forEach((v,i,b)=>{if(v>0)circle(cx,cy,r*(.12+.80*v),false,accent,(i+1)/b.length*.9,Math.max(.7,r*.025));});
    } else if(mode==="helix") {
        const p=a.map((v,i)=>[x(i),cy+Math.sin(i*.42)*v*H*.46]), q=p.map(v=>[v[0],2*cy-v[1]]);
        p.forEach((v,i)=>{if(i%3===0)line([v,q[i]],muted,.8,.55);});line(p,accent,Math.max(.8,H*.018),1);line(q,theme.text,Math.max(.8,H*.018),.75);
    } else if(mode==="dots") {
        a.forEach((v,i)=>{const n=Math.ceil(v*7);for(let j=0;j<n;j++){const dy=(j+.5)*H/15;circle(x(i),cy-dy,Math.max(.3,Math.min(step*.30,H*.023)),true,accent,1);circle(x(i),cy+dy,Math.max(.3,Math.min(step*.30,H*.023)),true,accent,.65);}});
    } else {
        a.forEach((v,i)=>{const hh=v*H*.48;ctx.fillStyle=accent;ctx.globalAlpha=.5+.5*v;ctx.fillRect(x(i)-step*.32,cy-hh,Math.max(.1,step*.64),hh);ctx.globalAlpha=.35+.45*v;ctx.fillRect(x(i)-step*.32,cy,Math.max(.1,step*.64),hh);});
    }
    ctx.restore();
}
