#!/usr/bin/env python3
"""Single read-only Linux collector. JSONL; no privileged or network commands by default."""
import collections
import concurrent.futures
import csv
import json
import ipaddress
import math
import os
import re
import shutil
import socket
import subprocess
import time
from pathlib import Path

from backend_protocol import emit
from system_io import read_tolerant as read

GIB=2**30
MIB=2**20

def number(v):
    try:
        n=float(v)
        return n if math.isfinite(n) else None
    except (TypeError, ValueError): return None

def scaled(v, divisor=1):
    n=number(v)
    return None if n is None else n/divisor

def ratio(n,d):
    return 100*n/d if n is not None and d is not None and d>0 else None

def delta(old,new):
    return new-old if old is not None and new is not None and new>=old else None

def command(args, timeout=2):
    if not shutil.which(args[0]): return None
    try:
        p=subprocess.run(args, capture_output=True, text=True, timeout=timeout, env={**os.environ,'LC_ALL':'C'})
        return p.stdout if p.returncode==0 else None
    except (OSError, subprocess.SubprocessError): return None

def record(value, source='default', name='Auto', detail='', maximum=None, rows=None):
    if isinstance(value,(int,float)) and not math.isfinite(value): value=None
    return {'id':str(source),'name':str(name),'value':round(value,2) if isinstance(value,(int,float)) else value,'detail':str(detail),'max':maximum,'rows':rows or [],'stamp':time.time()}

def add(out,key,value,source='default',name='Auto',detail='',maximum=None,rows=None):
    out.setdefault(key,[]).append(record(value,source,name,detail,maximum,rows))

def row(name,value): return {'name':str(name),'value':round(value,2) if isinstance(value,(int,float)) else value}

def cpu_snapshot():
    data={}
    for line in read('/proc/stat').splitlines():
        a=line.split()
        if a and re.fullmatch(r'cpu\d*',a[0]) and len(a)>=9:
            data[a[0]]=tuple(map(int,a[1:9]))
    return data

def cpu_delta(a,b):
    if a is None or b is None: return None,None
    d=[delta(x,y) for x,y in zip(a,b)]
    if None in d or sum(d)<=0:return None,None
    return ratio(sum(d)-d[3]-d[4],sum(d)),ratio(d[4],sum(d))

def net_snapshot():
    out={}
    for line in read('/proc/net/dev').splitlines():
        if ':' not in line: continue
        n,v=line.split(':',1); n=n.strip(); a=v.split()
        if n!='lo' and len(a)>=16:out[n]=tuple(map(int,a))
    return out

def disk_snapshot():
    out={}
    for p in Path('/sys/block').glob('*'):
        if p.name.startswith(('loop','ram','zram')):continue
        a=read(p/'stat').split()
        if len(a)>=11:out[p.name]=tuple(map(int,a))
    return out

def mem_snapshot():
    out={}
    for line in read('/proc/meminfo').splitlines():
        if ':' in line:
            k,v=line.split(':',1); a=v.split(); n=number(a[0]) if a else None
            if n is not None:out[k]=n*1024 if len(a)>1 and a[1]=='kB' else n
    return out

def sensors():
    out={}
    for p in sorted(Path('/sys/class/hwmon').glob('hwmon*')):
        chip=read(p/'name') or p.name
        try: stable=str((p/'device').resolve())
        except OSError: stable=str(p)
        for f in p.glob('*_input'):
            m=re.fullmatch(r'(temp|fan|power|in|curr)(\d+)_input',f.name)
            if not m:continue
            typ,idx=m.groups(); label=read(p/(typ+idx+'_label')) or typ+idx
            v=scaled(read(f),{'temp':1000,'power':1e6,'in':1000,'curr':1000,'fan':1}[typ]); key=stable+':'+f.name; name=chip+' · '+label
            if v is None:continue
            cat={'temp':'sensor_temp','fan':'fan_rpm','power':'sensor_power','in':'sensor_voltage','curr':'sensor_current'}[typ]
            add(out,cat,v,key,name,maximum=100 if typ=='temp' else None)
            if typ=='temp':
                low=label.lower()
                if chip in ('coretemp','k10temp','zenpower','cpu_thermal','acpitz') and chip!='acpitz': add(out,'temp',v,key,name,maximum=100)
                if chip in ('amdgpu','nouveau','nvidia'):
                    cat='gpu_hotspot' if 'junction' in low or 'hotspot' in low else 'gpu_mem_temp' if 'mem' in low else 'gpu_temp'
                    add(out,cat,v,key,name,maximum=100)
                if chip in ('nvme','drivetemp'):add(out,'disk_temp',v,key,name,maximum=100)
                if 'liquid' in low or 'coolant' in low:add(out,'liquid_temp',v,key,name)
            if typ=='fan' and 'pump' in label.lower():add(out,'pump_rpm',v,key,name)
    if out.get('temp'):
        vals=out['temp']; add(out,'temp',max(x['value'] for x in vals),'default','CPU max',maximum=100); vals.insert(0,vals.pop())
    return out

def gpu_metrics():
    out={}
    for p in sorted(Path('/sys/class/drm').glob('card[0-9]*/device')):
        if not (p/'gpu_busy_percent').exists():continue
        key=str(p.resolve()); name='AMD '+p.parent.name
        for k,f,div,mx in [('gpu','gpu_busy_percent',1,100),('gpu_mem_busy','mem_busy_percent',1,100),('vram','mem_info_vram_used',GIB,None),('vram_total','mem_info_vram_total',GIB,None)]:
            add(out,k,scaled(read(p/f),div),key,name,maximum=mx)
        u=scaled(read(p/'mem_info_vram_used'),GIB); t=scaled(read(p/'mem_info_vram_total'),GIB)
        add(out,'vram_pct',ratio(u,t),key,name,maximum=100)
        if out.get('vram'):out['vram'][-1]['max']=t
        for hw in (p/'hwmon').glob('hwmon*'):
            for k,pattern,div in [('gpu_power','power1_average',1e6),('gpu_fan','fan1_input',1),('gpu_clock','freq1_input',1e6),('gpu_mem_clock','freq2_input',1e6)]:
                v=scaled(read(hw/pattern),div)
                if v is not None:add(out,k,v,key,name)
    fields='uuid,name,utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw,clocks.current.graphics,clocks.current.memory,fan.speed,utilization.encoder,utilization.decoder'
    raw=command(['nvidia-smi','--query-gpu='+fields,'--format=csv,noheader,nounits'])
    if raw:
        for line in csv.reader(raw.splitlines(),skipinitialspace=True):
            if len(line)!=12:continue
            key,name,*v=line; v=[number(x) for x in v]; u=scaled(v[1],1024); t=scaled(v[2],1024)
            for k,value,mx in [('gpu',v[0],100),('vram',u,t),('vram_total',t,None),('vram_pct',ratio(u,t),100),('gpu_temp',v[3],100),('gpu_power',v[4],None),('gpu_clock',v[5],None),('gpu_mem_clock',v[6],None),('gpu_fan_pct',v[7],100),('gpu_encoder',v[8],100),('gpu_decoder',v[9],100)]:add(out,k,value,key,name,maximum=mx)
    return out

def slow_system(kinds=None):
    kinds=set(kinds or ())
    out={}
    add(out,'hostname',socket.gethostname()); add(out,'kernel',os.uname().release)
    release={k:v.strip('"') for k,v in (l.split('=',1) for l in read('/etc/os-release').splitlines() if '=' in l)}
    add(out,'distro',release.get('PRETTY_NAME'))
    raw=command(['systemctl','list-units','--type=service','--all','--no-legend','--no-pager','--plain']) if kinds & {'service_state','services_failed'} else None
    if raw is not None:
        entries=[l.split() for l in raw.splitlines() if l.strip()]; entries=[r for r in entries if len(r)>=4 and r[0].endswith('.service')]
        for r in entries[:512]: add(out,'service_state',r[2],r[0],r[0],r[3])
        bad=[r for r in entries if r[2]=='failed'];add(out,'services_failed',len(bad),rows=[row(r[0],r[2]) for r in bad[:30]])
    raw=command(['systemctl','--user','list-units','--type=service','--all','--no-legend','--no-pager','--plain']) if 'service_state' in kinds else None
    if raw is not None:
        for r in (l.split() for l in raw.splitlines()):
            if len(r)>=4 and r[0].endswith('.service'):add(out,'service_state',r[2],'user:'+r[0],'User · '+r[0],r[3])
    raw=command(['journalctl','-p','err','-n','10','--no-pager','-o','short-iso'],2) if 'journal_errors' in kinds else None
    if raw is not None:
        lines=[l for l in raw.splitlines() if l and not l.startswith('--')];add(out,'journal_errors',len(lines),detail='10 derniers événements accessibles',rows=[row('',l[:300]) for l in lines])
    for tool,args,k in [('docker',['docker','ps','--format','{{.Names}}\t{{.Status}}'],'containers'),('podman',['podman','ps','--format','{{.Names}}\t{{.Status}}'],'containers'),('virsh',['virsh','-r','-c','qemu:///system','list','--all','--name'],'vms')]:
        raw=command(args) if k in kinds else None
        if raw is not None:
            lines=[l for l in raw.splitlines() if l.strip()];add(out,k,len(lines),tool,tool,rows=[row(*((l.split('\t',1)+[''])[:2])) for l in lines[:30]])
    # Local package database only; never refresh pacman databases implicitly.
    raw=command(['pacman','-Qu']) if 'packages_updates' in kinds else None
    if raw is not None: add(out,'packages_updates',len(raw.splitlines()),detail='Bases pacman locales (peuvent être anciennes)',rows=[row('',l) for l in raw.splitlines()[:30]])
    for p in Path('/sys/class/power_supply').glob('*'):
        if read(p/'type')!='Battery':continue
        k=p.name; add(out,'battery',number(read(p/'capacity')),k,k,read(p/'status'),100)
        energy=number(read(p/'energy_now')); power=number(read(p/'power_now'))
        if read(p/'status')=='Discharging' and energy is not None and power and power>0:add(out,'battery_runtime',energy/power,k,k)
    profile=read('/sys/firmware/acpi/platform_profile')
    if profile:add(out,'power_profile',profile)
    return out

def mounts():
    out={}; seen=set()
    for l in read('/proc/self/mountinfo').splitlines():
        a=l.split();
        if len(a)<10 or '-' not in a:continue
        i=a.index('-'); fs=a[i+1]; target=re.sub(r'\\([0-7]{3})',lambda m:chr(int(m[1],8)),a[4])
        if target in seen or (target!='/' and fs not in ('ext4','btrfs','xfs','f2fs','vfat','exfat','ntfs3','zfs','fuseblk')):continue
        seen.add(target)
        try:u=shutil.disk_usage(target)
        except OSError:continue
        for k,v,mx in [('disk',ratio(u.used,u.total),100),('disk_free',u.free/GIB,u.total/GIB),('disk_used',u.used/GIB,u.total/GIB),('disk_total',u.total/GIB,None)]:add(out,k,v,target,target,f'{u.free/GIB:.1f} Gio libres',mx)
    for a in out.values():a.sort(key=lambda r:(r['id']!='/',r['id']))
    return out

def process_snapshot():
    out={}
    for p in Path('/proc').glob('[0-9]*'):
        s=read(p/'stat'); j=s.rfind(')')
        if j<0:continue
        a=s[j+2:].split()
        if len(a)<22:continue
        try:out[p.name]=(s[s.find('(')+1:j],int(a[11])+int(a[12]),int(a[19]),max(0,int(a[21]))*os.sysconf('SC_PAGE_SIZE'))
        except (ValueError,OSError):pass
    return out


PROBE_KINDS={'ping','jitter','packet_loss','dns_latency'}
SMART_KINDS={'smart_health','ssd_wear','smart_temp'}
def valid_target(value):
    if not isinstance(value,str) or not value or len(value)>253 or value.startswith('-'):return False
    try:ipaddress.ip_address(value);return '%' not in value
    except ValueError:pass
    return all(re.fullmatch(r'[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?',x) for x in value.rstrip('.').split('.'))

def selected_requests():
    root=Path(os.environ.get('EDGE_STUDIO_CONFIG',str(Path(os.environ.get('XDG_CONFIG_HOME',str(Path.home()/'.config')))/'edge-deck-studio')))
    try:
        raw=json.loads(read(root/'dashboard.json')); widgets=raw.get('widgets',[])
        if not isinstance(widgets,list):return set(),set(),set()
    except (ValueError,TypeError,AttributeError):return set(),set(),set()
    kinds=set(); ping=set(); dns=set()
    for w in widgets[:128]:
        if not isinstance(w,dict):continue
        k=w.get('kind'); target=w.get('monitorSource')
        if not isinstance(k,str):continue
        kinds.add(k)
        if k in PROBE_KINDS and valid_target(target):
            (dns if k=='dns_latency' else ping).add(target)
    return kinds,set(sorted(ping)[:8]),set(sorted(dns)[:8])

def ping_once(host):
    if not valid_target(host) or not shutil.which('ping'):return None,None
    try:
        p=subprocess.run(['ping','-n','-c','1','-W','1','--',host],capture_output=True,text=True,timeout=3,env={**os.environ,'LC_ALL':'C'})
    except (OSError,subprocess.SubprocessError):return None,None
    if p.returncode==1 and 'packet loss' in p.stdout:return False,None
    if p.returncode!=0:return None,None
    r=re.search(r'time[=<]\s*([0-9.]+)\s*ms',p.stdout)
    return True,number(r.group(1)) if r else None

def probe_targets(ping,dns):
    out={}
    for host in sorted(ping):
        ok,rtt=ping_once(host);out[('ping',host)]=(ok,rtt)
    for host in sorted(dns):
        if not valid_target(host):continue
        raw=command(['dig','+time=1','+tries=1','+stats',host,'A'],3)
        r=re.search(r'Query time:\s*(\d+)\s*msec',raw or '')
        ok=re.search(r'status:\s*NOERROR',raw or '')
        out[('dns',host)]=(bool(ok),number(r.group(1)) if ok and r else None)
    return out

def probe_records(results, histories):
    out={}
    for (typ,host),(ok,rtt) in results.items():
        if typ=='dns':add(out,'dns_latency',rtt,host,host,'Résolveur système · requête A');continue
        h=histories.setdefault(host,collections.deque(maxlen=20))
        if ok is not None:h.append((ok,rtt))
        losses=sum(not p[0] for p in h); pairs=[abs(a[1]-b[1]) for a,b in zip(h,list(h)[1:]) if a[0] and b[0] and a[1] is not None and b[1] is not None]
        add(out,'ping',rtt,host,host,'ICMP')
        add(out,'packet_loss',ratio(losses,len(h)) if ok is not None else None,host,host,f'{len(h)} dernières tentatives valides',100)
        add(out,'jitter',sum(pairs)/len(pairs) if pairs and ok is not None else None,host,host,'Moyenne des écarts RTT consécutifs')
    return out

def smart_metrics():
    out={}
    if not shutil.which('smartctl'):return out
    for p in sorted(Path('/sys/block').glob('*')):
        if not re.fullmatch(r'(?:sd[a-z]+|nvme\d+n\d+|hd[a-z]+)',p.name):continue
        dev='/dev/'+p.name
        if not os.access(dev,os.R_OK):continue
        try:
            r=subprocess.run(['smartctl','-j','-n','standby','-H','-A',dev],capture_output=True,text=True,timeout=4,env={**os.environ,'LC_ALL':'C'})
            if r.returncode<0 or r.returncode&7:continue
            j=json.loads(r.stdout)
        except (OSError,ValueError,subprocess.SubprocessError):continue
        name=j.get('model_name') or p.name; key=p.name
        passed=j.get('smart_status',{}).get('passed')
        if isinstance(passed,bool):add(out,'smart_health','OK' if passed else 'FAILED',key,name)
        nv=j.get('nvme_smart_health_information_log',{});wear=number(nv.get('percentage_used'))
        if wear is not None:add(out,'ssd_wear',wear,key,name,'Endurance NVMe estimée consommée',100)
        temp=number(j.get('temperature',{}).get('current'))
        if temp is not None:add(out,'smart_temp',temp,key,name,maximum=100)
    return out

class Collector:
    def __init__(self):
        self.cpu={}; self.net={}; self.disk={}; self.proc={}; self.t=None; self.proc_t=None; self.slow={}; self.next={}; self.futures={}; self.pool=concurrent.futures.ThreadPoolExecutor(max_workers=3); self.energy={}; self.request_sig=None; self.probe_history={}; self.probe_cache={}; self.probe_future=None; self.probe_next=0; self.probe_sig=None
    def cached(self,key,fn,interval,now):
        f=self.futures.get(key)
        if f and f.done():
            try:self.slow[key]=f.result()
            except Exception:self.slow[key]={}
            del self.futures[key]
        if key not in self.futures and now>=self.next.get(key,0):
            self.next[key]=now+interval; self.futures[key]=self.pool.submit(fn)
        return self.slow.get(key,{})
    def sample(self):
        out={}; now=time.monotonic(); dt=now-self.t if self.t is not None else None
        kinds,ping,dns=selected_requests()
        sig=tuple(sorted(kinds))
        if sig!=self.request_sig:self.next['slow']=0;self.request_sig=sig
        probe_sig=(tuple(sorted(ping)),tuple(sorted(dns)))
        if probe_sig!=self.probe_sig:
            self.probe_sig=probe_sig;self.probe_next=0;self.probe_cache={};self.probe_history={k:v for k,v in self.probe_history.items() if k in ping}
        if self.probe_future and self.probe_future.done():
            signature,f=self.probe_future_signature,self.probe_future;self.probe_future=None
            try:
                if signature==probe_sig:self.probe_cache=probe_records(f.result(),self.probe_history)
            except Exception:self.probe_cache={}
        if (ping or dns) and not self.probe_future and now>=self.probe_next:
            self.probe_next=now+5;self.probe_future_signature=probe_sig;self.probe_future=self.pool.submit(probe_targets,ping,dns)
        out.update(self.probe_cache)
        c=cpu_snapshot(); n=net_snapshot(); d=disk_snapshot(); mem=mem_snapshot()
        for k,v in c.items():
            p,wait=cpu_delta(self.cpu.get(k),v)
            if k=='cpu':add(out,'cpu',p,maximum=100);add(out,'cpu_iowait',wait,maximum=100)
            else:add(out,'cpu_core',p,k,k.upper(),maximum=100)
        cores=out.get('cpu_core',[]);add(out,'cpu_cores',len(cores),rows=[row(r['name'],r['value']) for r in cores],detail='Cœurs logiques')
        for p in sorted(Path('/sys/devices/system/cpu').glob('cpu[0-9]*/cpufreq/scaling_cur_freq')):
            k=p.parent.parent.name; v=scaled(read(p),1e6); mx=scaled(read(p.parent/'cpuinfo_max_freq'),1e6);add(out,'cpu_freq',v,k,k.upper(),maximum=mx)
        for p in sorted(Path('/sys/class/powercap').glob('*rapl:*')):
            if p.name.count(':')!=1:continue
            v=number(read(p/'energy_uj')); old=self.energy.get(p.name); self.energy[p.name]=(v,now)
            if old and v is not None and old[0] is not None:
                diff=v-old[0]; mx=number(read(p/'max_energy_range_uj'))
                if diff<0 and mx:diff+=mx
                if diff>=0 and now>old[1]:add(out,'cpu_power',diff/(now-old[1])/1e6,p.name,read(p/'name') or p.name)
        load=read('/proc/loadavg').split()
        for idx,key in enumerate(('load1','load5','load15')):add(out,key,number(load[idx]) if len(load)>idx else None)
        total=mem.get('MemTotal'); avail=mem.get('MemAvailable'); used=total-avail if total is not None and avail is not None else None
        swap=mem.get('SwapTotal'); sf=mem.get('SwapFree'); su=swap-sf if swap is not None and sf is not None else None
        for k,v,mx in [('ram',ratio(used,total),100),('ram_used',scaled(used,GIB),scaled(total,GIB)),('ram_total',scaled(total,GIB),None),('ram_available',scaled(avail,GIB),scaled(total,GIB)),('ram_cache',scaled(mem.get('Cached'),GIB),scaled(total,GIB)),('ram_buffers',scaled(mem.get('Buffers'),GIB),scaled(total,GIB)),('swap',ratio(su,swap),100),('swap_used',scaled(su,GIB),scaled(swap,GIB)),('swap_total',scaled(swap,GIB),None)]:add(out,k,v,maximum=mx)
        for p in Path('/sys/block').glob('zram*'):
            a=read(p/'mm_stat').split(); v=number(a[0]) if len(a)>=3 else None; compressed=number(a[1]) if len(a)>=3 else None
            add(out,'zram_used',scaled(v,GIB),p.name,p.name);add(out,'zram_ratio',v/compressed if v is not None and compressed and compressed>0 else None,p.name,p.name)
        for k in ('cpu','memory','io'):
            for l in read('/proc/pressure/'+k).splitlines():
                a=l.split(); vals=dict(x.split('=',1) for x in a[1:] if '=' in x)
                if a:add(out,'psi_'+k,number(vals.get('avg10')),a[0],a[0], 'Part du temps bloqué, moyenne 10 s',100)
        totals=[0,0]; valid=[False,False]
        for k,v in n.items():
            p=self.net.get(k); rx=delta(p[0],v[0]) if p else None; tx=delta(p[8],v[8]) if p else None
            for i,(name,z) in enumerate((('rx',rx),('tx',tx))):
                rate=z/dt/1e6 if z is not None and dt else None;add(out,name,rate,k,k)
                if rate is not None:totals[i]+=rate;valid[i]=True
            for key,idx in [('net_rx_total',0),('net_tx_total',8),('net_rx_errors',2),('net_tx_errors',10),('net_rx_drops',3),('net_tx_drops',11)]:add(out,key,v[idx]/GIB if 'total' in key else v[idx],k,k)
            add(out,'net_state',read('/sys/class/net/'+k+'/operstate') or None,k,k)
            speed=number(read('/sys/class/net/'+k+'/speed'));add(out,'net_speed',speed if speed is not None and speed>0 else None,k,k)
        for i,k in enumerate(('rx','tx')):
            add(out,k,totals[i] if valid[i] else None,'default','Toutes interfaces (hors lo)');out[k].insert(0,out[k].pop())
        for k,v in d.items():
            old=self.disk.get(k); ds=[delta(a,b) for a,b in zip(old,v)] if old else []
            if dt and len(ds)>=11 and all(ds[i] is not None for i in (0,2,3,4,6,7,9)):
                ops=ds[0]+ds[4]
                for name,val,mx in [('disk_read',ds[2]*512/dt/1e6,None),('disk_write',ds[6]*512/dt/1e6,None),('disk_iops',ops/dt,None),('disk_latency',(ds[3]+ds[7])/ops if ops else None,None),('disk_busy',min(100,ds[9]/dt/10),100)]:add(out,name,val,k,k,maximum=mx)
            else:
                for name in ('disk_read','disk_write','disk_iops','disk_latency','disk_busy'):add(out,name,None,k,k)
        for k,rs in self.cached('mounts',mounts,5,now).items():out[k]=rs
        for key,fn,interval in [('sensors',sensors,2),('gpu',gpu_metrics,2),('slow',lambda:slow_system(kinds),30)]:
            if key=='gpu' and not any(k.startswith(('gpu','vram')) or k in ('system','monitor_temperatures') for k in kinds):continue
            for k,rs in self.cached(key,fn,interval,now).items():out.setdefault(k,[]).extend(rs)
        if kinds & SMART_KINDS:
            for k,rs in self.cached('smart',smart_metrics,300,now).items():out[k]=rs
        # Process metrics use a real interval and starttime to avoid PID reuse.
        need_process=bool(kinds & {'top_cpu','top_ram','process_count'})
        if need_process and (self.proc_t is None or now-self.proc_t>=2):
            procs=process_snapshot(); seconds=now-self.proc_t if self.proc_t is not None else None; hz=os.sysconf('SC_CLK_TCK'); cpu_rows=[]; ram_rows=[]
            for pid,(name,ticks,start,rss) in procs.items():
                ram_rows.append(row(name+' ['+pid+']',rss/MIB)); prev=self.proc.get(pid)
                if prev and prev[2]==start and seconds and ticks>=prev[1]:cpu_rows.append(row(name+' ['+pid+']',100*(ticks-prev[1])/seconds/hz))
            cache={}
            for key,rs in [('top_cpu',cpu_rows),('top_ram',ram_rows)]:
                rs.sort(key=lambda r:r['value'],reverse=True);add(cache,key,rs[0]['value'] if rs else None,rows=rs[:10])
            add(cache,'process_count',len(procs));self.slow['processes']=cache;self.proc=procs;self.proc_t=now
        if need_process:out.update(self.slow.get('processes',{}))
        else:self.proc_t=None;self.proc={};self.slow.pop('processes',None)
        a=read('/proc/uptime').split();add(out,'uptime',number(a[0]) if a else None)
        # Local IP and socket state only, no outbound probing.
        for k,rs in self.cached('network',network_details,5,now).items():out[k]=rs
        self.cpu,self.net,self.disk,self.t=c,n,d,now
        def first(k):return (out.get(k) or [{}])[0].get('value')
        legacy={k:first(k) for k in ('cpu','ram','ram_used','ram_total','temp','disk','disk_free','rx','tx','uptime','gpu','vram','vram_total')}
        legacy['gpu_name']=(out.get('gpu') or [{}])[0].get('name','GPU non disponible')
        return {**legacy,'monitor':out,'sampleTime':time.time()}

def network_details():
    out={};raw=command(['ip','-j','address','show'])
    if raw:
        try:
            for i in json.loads(raw):
                for a in i.get('addr_info',[]):
                    if a.get('scope')=='host':continue
                    k=i['ifname']+':'+str(a.get('family'))+':'+str(a.get('local'));add(out,'local_ip',a.get('local'),k,i['ifname']+' · '+str(a.get('family')))
        except (ValueError,TypeError,KeyError):pass
    lines=[]; available=False
    for p in ('/proc/net/tcp','/proc/net/tcp6'):
        data=read(p)
        if data:available=True;lines.extend(data.splitlines()[1:])
    add(out,'tcp_connections',sum(1 for l in lines if len(l.split())>3 and l.split()[3]=='01') if available else None)
    for p in Path('/sys/class/net').glob('*'):
        if (p/'wireless').exists():
            raw=command(['iw','dev',p.name,'link'])
            if raw:
                m=re.search(r'signal:\s*(-?\d+)\s*dBm',raw); ssid=re.search(r'SSID:\s*(.*)',raw); freq=re.search(r'freq:\s*(\d+)',raw)
                add(out,'wifi_signal',number(m.group(1)) if m else None,p.name,p.name)
                add(out,'wifi_ssid',ssid.group(1) if ssid else None,p.name,p.name)
                add(out,'wifi_freq',number(freq.group(1)) if freq else None,p.name,p.name)
    return out

def main():
    c=Collector()
    try:
        while True:
            start=time.monotonic()
            try:emit(c.sample())
            except (OSError,ValueError,KeyError,IndexError):emit({'monitor':{},'error':'Collecte système indisponible'})
            time.sleep(max(.05,1-(time.monotonic()-start)))
    except (BrokenPipeError,KeyboardInterrupt):pass
    finally:c.pool.shutdown(wait=False,cancel_futures=True)

if __name__=='__main__':main()
