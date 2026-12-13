#!/usr/bin/env python3
import getpass, json, os, re, tempfile
from twitch_transport import CONFIG

def main():
    print('Crée une application confidentielle sur https://dev.twitch.tv/console/apps')
    channel=input('Login Twitch (sans @) : ').strip().lower()
    client=input('Client ID : ').strip()
    secret=getpass.getpass('Client Secret (masqué) : ').strip()
    if not re.fullmatch(r'[a-z0-9_]{1,25}',channel) or not client or not secret:
        raise SystemExit('Valeurs invalides, aucun fichier modifié.')
    CONFIG.parent.mkdir(mode=0o700,parents=True,exist_ok=True)
    if CONFIG.exists() and input('Remplacer la configuration existante ? [o/N] ').strip().lower()!='o': return
    fd,tmp=tempfile.mkstemp(prefix='.twitch-',dir=CONFIG.parent)
    try:
        with os.fdopen(fd,'w') as f: json.dump({'channel':channel,'client_id':client,'client_secret':secret},f,indent=2)
        os.replace(tmp,CONFIG)
    finally:
        if os.path.exists(tmp): os.unlink(tmp)
    print('Configuration enregistrée en mode 600 ; aucun secret affiché.')
if __name__=='__main__': main()
