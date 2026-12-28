// Stationary visualization of measured peak envelopes; spatial profiles are not PCM or FFT bins.
var modes = [
    {id:"retro",label:"Winamp Bars"}, {id:"mirror",label:"Modern Mirror"},
    {id:"trace",label:"Winamp Scope"}, {id:"ribbon",label:"Silk Ribbon"},
    {id:"radial",label:"Radial Halo"}, {id:"pulse",label:"Pulse Rings"},
    {id:"helix",label:"Alien Helix"}, {id:"dots",label:"Pixel Rain"},
    {id:"wire",label:"Wire Mesh"}, {id:"neon",label:"Neon Dual"}
];
function preferences(value) {
    let p = {};
    try { if (typeof value === "string" && value.length <= 8192) p = JSON.parse(value) || {}; } catch(e) {}
    return JSON.stringify({mode:modes.some(m=>m.id===p.mode)?p.mode:"mirror",
        source:typeof p.source === "string" && p.source.length <= 2048 && /^(app|out|in):[^\u0000]+$/.test(p.source)?p.source:"",
        gain:Number.isFinite(p.gain)?Math.round(Math.max(25,Math.min(300,p.gain))):100,
        response:["fast","balanced","soft"].includes(p.response)?p.response:"balanced",
        hold:p.hold!==false, glow:p.glow!==false, symmetric:p.symmetric!==false,
        density:[32,64].includes(p.density)?p.density:64});
}
function _tr(t, key, params, fallback) {
    if (typeof t === "function") return t(key, params, fallback);
    if (t && typeof t.t === "function") return t.t(key, params, fallback);
    let text = fallback !== undefined ? String(fallback) : String(key);
    if (params && typeof params === "object") {
        for (const k in params) text = text.split("{" + k + "}").join(String(params[k]));
    }
    return text;
}
function sourceRows(nodes, keyFor, saved, t) {
    const rows=[{key:"",label:_tr(t,"waveform.source.auto",null,"Automatique — flux de lecture"),available:true}];
    const counts=new Map();
    for (const n of new Set(nodes)) if(n && n.audio && !(n.isStream && n.isSink) && (n.name || n.description)) {
        const k=keyFor(n);
        counts.set(k,(counts.get(k)||0)+1);
        const cat = n.isStream ? _tr(t,"audio.cat.application",null,"Application") : n.isSink ? _tr(t,"audio.cat.output",null,"Sortie") : _tr(t,"audio.cat.input",null,"Entrée");
        if(counts.get(k)===1) rows.push({key:k,label:cat+" · "+(n.description||n.name),available:true});
    }
    const ambig = _tr(t,"waveform.source.ambiguousSuffix",null," (ambiguë)");
    for(const row of rows) if(counts.get(row.key)>1) { row.available=false; row.label+=ambig; }
    if(saved && !rows.some(r=>r.key===saved)) rows.push({key:saved,label:_tr(t,"audio.unavailablePrefix",{name:saved},"Indisponible · "+saved),available:false});
    return rows;
}
function selectNodes(nodes, source, keyFor) {
    const valid=Array.from(new Set(nodes.filter(n=>n && n.audio && !(n.isStream && n.isSink))));
    if(!source) return valid.filter(n=>n.isStream && !n.isSink);
    const matches=valid.filter(n=>(n.name||n.description) && keyFor(n)===source);
    return matches.length===1?matches:[];
}
function level(samples) {
    let max=null;
    for(const values of samples) if(values && values.length && Array.from(values).every(v=>Number.isFinite(v)&&v>=0))
        for(const v of values) max=Math.max(max===null?0:max,Math.min(1,v));
    return max;
}
// Aggregate native MONO or canonical FL/FR peaks. Silence is distinct from missing data.
function stereo(samples) {
    let l=null,r=null;
    for(const a of samples) {
        if(!a || (a.length!==1 && a.length!==2) || !Array.from(a).every(v=>Number.isFinite(v)&&v>=0)) continue;
        l=Math.max(l===null?0:l,Math.min(1,a[0]));
        r=Math.max(r===null?0:r,Math.min(1,a.length===1?a[0]:a[1]));
    }
    return l===null?null:{left:l,right:r};
}
var pointCount=64;
function clamp(v) { return Number.isFinite(v)?Math.max(0,Math.min(1,v)):0; }
function ease(previous,target,ms,attack,release) {
    const next=target+(previous-target)*Math.exp(-ms/(target>previous?attack:release));
    if(Math.abs(target-next)<(target===0?.001:.0001))return clamp(target);
    return clamp(next);
}
// No shifting, random phase, or temporal-to-spatial history. Each fixed anchor has
// its own deterministic response to the same measured stereo energy.
function advance(previous, sample, ms, prefs) {
    if(!sample || !Number.isFinite(sample.left)||!Number.isFinite(sample.right)||sample.left<0||sample.right<0) return null;
    const dt=Number.isFinite(ms)?Math.max(0,Math.min(100,ms)):20;
    const timing=prefs.response==="fast"?[14,100]:prefs.response==="soft"?[65,300]:[28,180];
    const state=previous||{left:0,right:0,values:Array(pointCount).fill(0),peaks:Array(pointCount).fill(0),holds:Array(pointCount).fill(0)};
    const left=ease(state.left,clamp(sample.left),dt,timing[0],timing[1]);
    const right=ease(state.right,clamp(sample.right),dt,timing[0],timing[1]);
    const values=[],peaks=[],holds=[];
    for(let i=0;i<pointCount;i++){
        const u=i/(pointCount-1), weight=.2+.8*Math.abs(Math.sin(u*11.7+.3)*Math.cos(u*6.2-.5));
        const mix=.5+.4*Math.sin(u*8.4+1.1);
        const target=weight*(clamp(sample.left)*mix+clamp(sample.right)*(1-mix));
        const v=ease(state.values[i],target,dt,timing[0]*(.65+.7*weight),timing[1]*(.7+.65*weight));
        let p=state.peaks[i], h=state.holds[i];
        if(!prefs.hold){p=v;h=0;}
        else if(v>=p){p=v;h=140;}
        else if(h>0){h=Math.max(0,h-dt);}
        else p=Math.max(v,p-dt/850);
        values.push(v);peaks.push(p<.001?0:p);holds.push(h);
    }
    if(previous && left===state.left && right===state.right &&
        values.every((v,i)=>v===state.values[i] && peaks[i]===state.peaks[i] && holds[i]===state.holds[i]))return previous;
    return {left,right,values,peaks,holds};
}
// Once the real signal and visible decay reach zero, stop the frame timer.
function needsAnimation(frame,sample) {
    return !!sample && (!frame || sample.left>0 || sample.right>0 ||
        frame.values.some(v=>v>0) || frame.peaks.some(v=>v>0) || frame.left>0 || frame.right>0);
}
function demo(prefs) {
    let f=null;
    for(let i=0;i<40;i++)f=advance(f,{left:.85,right:.58},20,prefs);
    return f;
}
function draw(ctx,w,h,frame,mode,theme,gain,prefs) {
    if(!Number.isFinite(w)||!Number.isFinite(h)||w<=0||h<=0) return;
    ctx.clearRect(0,0,w,h);
    if(!frame)return;
    const count=prefs.density===32?32:64, factor=gain/100;
    const at=i=>Math.round(i*(pointCount-1)/(count-1));
    const a=Array.from({length:count},(_,i)=>clamp(frame.values[at(i)]*factor));
    const peak=i=>clamp(frame.peaks[at(i)]*factor);
    const pad=Math.min(8,w/12,h/12), W=w-2*pad,H=h-2*pad,cx=w/2,cy=h/2;
    const step=W/count, x=i=>pad+(i+.5)*step, r=Math.min(W,H)/2;
    const accent=theme.accent, secondary=theme.secondary||theme.text, ink=theme.text, muted=theme.muted;
    const energy=Math.max(frame.left,frame.right), bottomScale=energy>0?frame.right/energy:0;
    const lower=i=>prefs.symmetric?a[i]:a[i]*bottomScale*(.72+.28*Math.cos(i/(count-1)*11.3)**2);
    const line=(points,color,width,alpha)=>{
        ctx.beginPath();ctx.strokeStyle=color;ctx.lineWidth=width;ctx.globalAlpha=alpha;
        points.forEach((p,i)=>i?ctx.lineTo(p[0],p[1]):ctx.moveTo(p[0],p[1]));ctx.stroke();
    };
    const circle=(x,y,radius,fill,color,alpha,width)=>{
        ctx.beginPath();ctx.arc(x,y,Math.max(0,radius),0,Math.PI*2);ctx.globalAlpha=alpha;
        if(fill){ctx.fillStyle=color;ctx.fill();}else{ctx.strokeStyle=color;ctx.lineWidth=width;ctx.stroke();}
    };
    const glowLine=(points,color,width,alpha)=>{
        if(prefs.glow){line(points,color,width*5,.07*alpha);line(points,color,width*2.7,.16*alpha);}
        line(points,color,width,alpha);
    };
    // Two spatial bases, fixed for the lifetime of the widget. No advancing phase.
    const shape=(i,which)=>{
        const u=i/(count-1);
        return which===0?(.68*Math.sin(u*19+.3)+.32*Math.sin(u*47-1.2)):
            (.67*Math.sin(u*15-1.4)+.33*Math.sin(u*39+.7));
    };
    const curve=(mix,scale)=>a.map((v,i)=>[x(i),cy+H*.47*v*scale*(shape(i,0)*(1-mix)+shape(i,1)*mix)]);
    const baseline=[[pad,cy],[w-pad,cy]];
    const lw=Math.max(.65,Math.min(2.4,H*.016));
    ctx.save();ctx.lineCap="round";ctx.lineJoin="round";
    if(mode==="retro") {
        const bars=count/2,bw=W/bars,sh=H/12;
        for(let i=0;i<bars;i++){
            const v=Math.max(a[i*2],a[i*2+1]), p=Math.max(peak(i*2),peak(i*2+1));
            const bx=pad+i*bw, lit=Math.ceil(v*12);
            for(let j=0;j<12;j++){
                ctx.globalAlpha=j<lit?1:.13;ctx.fillStyle=j<lit?(j>=10?secondary:accent):muted;
                ctx.fillRect(bx,pad+H-(j+1)*sh,Math.max(.1,bw*.74),Math.max(.1,sh*.76));
            }
            if(prefs.hold&&p>0){ctx.globalAlpha=.95;ctx.fillStyle=ink;ctx.fillRect(bx,pad+H-p*H,Math.max(.1,bw*.74),Math.max(.5,sh*.16));}
        }
    } else if(mode==="trace") {
        line(baseline,muted,.6,.35);glowLine(curve(.15,1),accent,lw,1);
    } else if(mode==="ribbon") {
        const top=a.map((v,i)=>[x(i),cy-v*H*.46]), bottom=a.map((v,i)=>[x(i),cy+lower(i)*H*.46]);
        ctx.beginPath();top.concat(bottom.slice().reverse()).forEach((p,i)=>i?ctx.lineTo(p[0],p[1]):ctx.moveTo(p[0],p[1]));
        ctx.closePath();ctx.globalAlpha=.28;ctx.fillStyle=accent;ctx.fill();
        line(top,accent,lw,1);line(bottom,accent,lw,.82);line(baseline,muted,.6,.3);
    } else if(mode==="wire") {
        // Layered translucent mesh, inspired by the monochrome reference.
        for(let k=0;k<18;k++){
            const t=k/17, p=a.map((v,i)=>{
                const u=i/(count-1), cross=.75*Math.sin(u*9.5+1)*Math.sin(Math.PI*t);
                return [x(i),cy+H*.45*v*((1-t)*shape(i,0)+t*shape(i,1)+cross*(t-.5))];
            });
            line(p,ink,k===0||k===17?lw:.65,k===0||k===17?.82:.20);
        }
    } else if(mode==="neon") {
        // Fine vertical filaments and crossing luminous curves; X anchors never move.
        a.forEach((v,i)=>line([[x(i),cy-v*H*.42],[x(i),cy+v*H*.42]],i%2?accent:secondary,.6,.22*v));
        glowLine(curve(0,1),accent,lw,1);glowLine(curve(1,-1),secondary,lw,.93);
    } else if(mode==="radial") {
        a.forEach((v,i)=>{
            const t=2*Math.PI*i/count-Math.PI/2, inner=r*.27, outer=r*(.27+.70*v);
            line([[cx+inner*Math.cos(t),cy+inner*Math.sin(t)],[cx+outer*Math.cos(t),cy+outer*Math.sin(t)]],accent,Math.max(.7,r*.045),.28+.72*v);
        });
    } else if(mode==="pulse") {
        for(let i=0;i<5;i++){
            const v=a[Math.floor(i*(count-1)/4)];
            const radius=r*(.13+i*.15+.12*v);
            circle(cx,cy,radius,false,i%2?secondary:accent,.12+.78*v,Math.max(.65,r*.025));
        }
    } else if(mode==="helix") {
        const p=a.map((v,i)=>[x(i),cy+Math.sin(i/(count-1)*26)*v*H*.46]),q=p.map(v=>[v[0],2*cy-v[1]]);
        p.forEach((v,i)=>{if(i%3===0)line([v,q[i]],muted,.8,.55);});line(p,accent,lw,1);line(q,secondary,lw,.85);
    } else if(mode==="dots") {
        a.forEach((v,i)=>{
            for(let j=0;j<7;j++){
                const dy=(j+.5)*H/15, size=Math.max(.3,Math.min(step*.30,H*.023));
                circle(x(i),cy-dy,size,true,accent,j<Math.ceil(v*7)?1:.10);
                circle(x(i),cy+dy,size,true,accent,j<Math.ceil(lower(i)*7)?.8:.10);
            }
        });
    } else {
        a.forEach((v,i)=>{
            const hh=v*H*.48;ctx.fillStyle=accent;ctx.globalAlpha=.5+.5*v;
            ctx.fillRect(x(i)-step*.32,cy-hh,Math.max(.1,step*.64),hh);
            ctx.globalAlpha=.35+.45*v;ctx.fillRect(x(i)-step*.32,cy,Math.max(.1,step*.64),lower(i)*H*.48);
        });
    }
    ctx.restore();
}

// M04: validate each local scalar; old waveformPrefs remains a read-only fallback.
var contract = {kind:"audio_waveform",version:1,rules:{
    mode:v=>modes.some(m=>m.id===v)?v:undefined,
    source:v=>typeof v==="string" && v.length<=2048 && (v==="" || /^(app|out|in):[^\u0000]+$/.test(v))?v:undefined,
    gain:v=>Number.isInteger(v)&&v>=25&&v<=300?v:undefined,
    response:v=>["fast","balanced","soft"].includes(v)?v:undefined,
    hold:v=>typeof v==="boolean"?v:undefined,
    glow:v=>typeof v==="boolean"?v:undefined,
    symmetric:v=>typeof v==="boolean"?v:undefined,
    density:v=>[32,64].includes(v)?v:undefined
}};
function effective(store,wid,legacy) {
    const p=JSON.parse(preferences(legacy));
    for (const key of Object.keys(contract.rules)) {
        const value=store.pluginSetting(wid,contract,key);
        if (value!==undefined) p[key]=value;
    }
    return JSON.stringify(p);
}
