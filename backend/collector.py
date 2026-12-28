#!/usr/bin/env python3
"""Local JSON-lines collectors. No listener, no privileged access."""
import sys, time, shutil, subprocess, urllib.parse, urllib.error
from pathlib import Path
from datetime import datetime, timezone

from backend_protocol import emit
from system_io import read_strict as read
from twitch_transport import CONFIG, load_config as _load_config, load_account_logins, request

try:
    from i18n import tr
except ImportError:
    from backend.i18n import tr

def cpu():
    vals = list(map(int, read('/proc/stat').splitlines()[0].split()[1:9]))
    return sum(vals), vals[3]+vals[4]

def net():
    rows = [r.split(':',1) for r in read('/proc/net/dev').splitlines()[2:] if ':' in r]
    return {name.strip(): (int(v.split()[0]), int(v.split()[8])) for name,v in rows if name.strip() != 'lo'}

def rates(old, new, dt):
    common = old.keys() & new.keys()
    return [round(sum(max(0,new[k][i]-old[k][i]) for k in common)/max(dt,.001)/1e6, 2) for i in (0,1)]

def temperature():
    vals = []
    for hw in Path('/sys/class/hwmon').glob('hwmon*'):
        if read(hw/'name') in ('coretemp','k10temp','zenpower','cpu_thermal'):
            for f in hw.glob('temp*_input'):
                try: vals.append(int(read(f))/1000)
                except ValueError: pass
    return round(max(vals),1) if vals else None

def gpu():
    # Prefer the first AMD GPU exporting utilization; NVIDIA fallback.
    for dev in sorted(Path('/sys/class/drm').glob('card[0-9]*/device')):
        busy = read(dev/'gpu_busy_percent')
        if busy.isdigit():
            vram = read(dev/'mem_info_vram_used'); total = read(dev/'mem_info_vram_total')
            return {'gpu':int(busy),'gpu_name':'AMD GPU','vram':round(int(vram)/2**30,1) if vram.isdigit() else None,'vram_total':round(int(total)/2**30,1) if total.isdigit() else None}
    if shutil.which('nvidia-smi'):
        try:
            out = subprocess.check_output(['nvidia-smi','--query-gpu=name,utilization.gpu,memory.used,memory.total','--format=csv,noheader,nounits'],text=True,timeout=2,stderr=subprocess.DEVNULL)
            n,u,m,t = [x.strip() for x in out.splitlines()[0].split(',')]
            return {'gpu':int(u),'gpu_name':n,'vram':round(float(m)/1024,1),'vram_total':round(float(t)/1024,1)}
        except (OSError,ValueError,IndexError,subprocess.SubprocessError): pass
    return {'gpu':None,'gpu_name':tr('backend.collector.gpuUnavailable', 'GPU non disponible'),'vram':None,'vram_total':None}

def system_loop():
    old_cpu, old_net, old_t = cpu(), net(), time.monotonic()
    while True:
        time.sleep(2)
        try:
            c,n,t = cpu(),net(),time.monotonic()
            dt = c[0]-old_cpu[0]; idle=c[1]-old_cpu[1]
            percent=round(max(0,min(100,100*(dt-idle)/dt)),1) if dt>0 else None
            rx,tx=rates(old_net,n,t-old_t); old_cpu,old_net,old_t=c,n,t
            mem={r.split(':')[0]:int(r.split()[1]) for r in read('/proc/meminfo').splitlines() if ':' in r}
            total=mem['MemTotal']; used=total-mem['MemAvailable']; disk=shutil.disk_usage('/')
            emit(dict(cpu=percent,ram=round(100*used/total,1),ram_used=round(used/2**20,1),ram_total=round(total/2**20,1),temp=temperature(),disk=round(100*disk.used/disk.total,1),disk_free=round(disk.free/2**30,1),rx=rx,tx=tx,uptime=int(float(read('/proc/uptime').split()[0])),**gpu()))
        except (OSError,ValueError,KeyError,IndexError): emit({'error':tr('backend.collector.systemUnavailable', 'Collecte système indisponible')})

class Samples:
    def __init__(self): self.reset(None)
    def reset(self, stream_id): self.stream_id=stream_id; self.count=0; self.total=0; self.peak=0; self.history=[]
    def add(self, stream_id, viewers):
        if stream_id != self.stream_id: self.reset(stream_id)
        self.count+=1; self.total+=viewers; self.peak=max(self.peak,viewers)
        self.history=(self.history+[viewers])[-60:]
        return {'average':round(self.total/self.count,1),'peak':self.peak,'samples':self.count,'history':self.history}

def load_config():
    """Compatibility facade for callers of the historical collector."""
    return _load_config(CONFIG)

def twitch_loop():
    token=None; expiry=0; validated=0; previous=None; stats_by_channel={}; delay=30
    while True:
        wait=30
        try:
            cfg=load_config()
            if cfg!=previous:
                token=None; stats_by_channel.clear(); previous=cfg
            if cfg is None:
                emit({'status':'unconfigured','message':tr('backend.collector.configureTwitch', 'Configure twitch.json pour connecter ta chaîne.')})
            else:
                now=time.monotonic()
                if token is None or now>=expiry:
                    obj=request('https://id.twitch.tv/oauth2/token',form={'client_id':cfg['client_id'],'client_secret':cfg['client_secret'],'grant_type':'client_credentials'})
                    token=obj['access_token']; expiry=now+max(0,int(obj['expires_in'])-60); validated=0
                if not validated or now-validated>=3600:
                    obj=request('https://id.twitch.tv/oauth2/validate',headers={'Authorization':'OAuth '+token})
                    if obj['client_id']!=cfg['client_id']: raise ValueError('client id')
                    validated=now
                primary_login = cfg['channel'].strip().lower()
                logins = [primary_login]
                for _uid, login in load_account_logins(CONFIG.with_name('twitch-accounts.json')):
                    if login not in logins:
                        logins.append(login)
                live_by_login = {}
                headers = {'Client-Id':cfg['client_id'],'Authorization':'Bearer '+token}
                for i in range(0, len(logins), 100):
                    batch = logins[i:i+100]
                    data = request('https://api.twitch.tv/helix/streams?'+urllib.parse.urlencode({'user_login':batch,'first':len(batch)}, doseq=True), headers=headers)['data']
                    for s in data:
                        if isinstance(s, dict):
                            key = s.get('user_login') or s.get('user_name')
                            if isinstance(key, str) and key:
                                live_by_login[key.lower()] = s
                by_channel = {}
                now_iso = datetime.now(timezone.utc).isoformat()
                for login in logins:
                    tracker = stats_by_channel.setdefault(login, Samples())
                    s = live_by_login.get(login)
                    if not s:
                        tracker.reset(None)
                        by_channel[login] = {'status':'offline','channel':login,'message':tr('backend.collector.noLiveStream', 'Aucun live en cours.')}
                    else:
                        viewers = int(s['viewer_count'])
                        by_channel[login] = dict(status='live',channel=s['user_name'],title=s['title'],category=s['game_name'],started=s['started_at'],viewers=viewers,updated=now_iso,**tracker.add(s['id'],viewers))
                primary_payload = dict(by_channel[primary_login])
                primary_payload['by_channel'] = by_channel
                emit(primary_payload)
            delay=30
        except urllib.error.HTTPError as e:
            e.close()  # Only the status and retry headers are used below.
            if e.code==401: token=None
            if e.code==429:
                try: wait=max(30,int(e.headers.get('Ratelimit-Reset','0'))-int(time.time()),int(e.headers.get('Retry-After','0')))
                except ValueError: wait=60
            else: wait=delay; delay=min(delay*2,300)
            emit({'status':'error','message':tr('backend.collector.twitchHttpRetry', f'Twitch HTTP {e.code} — nouvelle tentative automatique.', code=e.code)})
        except PermissionError: emit({'status':'error','message':tr('backend.collector.twitchJsonPerms', 'twitch.json doit être privé (chmod 600).')})
        except (OSError,ValueError,KeyError,TypeError,AttributeError):
            emit({'status':'error','message':tr('backend.collector.twitchUnavailable', 'Configuration ou connexion Twitch indisponible.')}); wait=delay; delay=min(delay*2,300)
        time.sleep(wait)

if __name__=='__main__':
    if len(sys.argv)!=2 or sys.argv[1] not in ('system','twitch'): sys.exit('Usage: collector.py system|twitch')
    try: {'system':system_loop,'twitch':twitch_loop}[sys.argv[1]]()
    except (BrokenPipeError,KeyboardInterrupt): pass
