#!/usr/bin/env python3
"""Monitor usage/kuota (read-only) Codex (ChatGPT), Claude Code, Z.AI GLM; Python 3.10+, tanpa paket pihak ketiga.

Pakai: python3 -I .agents/skills/lean-engineering/scripts/usage.py [--provider all|codex|claude|zai] [--json] [--codex-tokens]
Credential: env CLAUDE_OAUTH_TOKEN / ZAI_API_KEY, atau berkas yang dibaca lewat CLAUDE_OAUTH_TOKEN_FILE /
ZAI_API_KEY_FILE (untuk T3 Code: request_secret delivery "file"). Jangan taruh nilai di argumen atau chat.
Exit 0 bila semua provider ok; 1 bila ada yang error/tanpa window; 2 bila argumen salah.
"""
import argparse, datetime as dt, json, math, os, queue, re, subprocess, threading, time
from urllib.request import Request, build_opener, HTTPRedirectHandler
from urllib.error import HTTPError, URLError

class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None

def credential(name):
    """Env `name`, atau isi berkas di env `name_FILE` (tanpa menampilkan nilainya)."""
    value = os.getenv(name)
    path = os.getenv(name + '_FILE')
    if not value and path:
        try:
            with open(path, encoding='utf-8') as f:
                value = f.read().strip()
        except OSError:
            raise RuntimeError(f'{name}_FILE tidak dapat dibaca') from None
    return value

def get(url, token, headers=None):
    if not token:
        raise RuntimeError('Credential missing (set ZAI_API_KEY atau ZAI_API_KEY_FILE)')
    req = Request(url, headers={'Authorization': 'Bearer '+token, 'Accept':'application/json', **(headers or {})})
    try:
        with build_opener(NoRedirect()).open(req, timeout=15) as res:
            return json.load(res)
    except HTTPError as e:
        raise RuntimeError(f'HTTP {e.code}; retry-after={e.headers.get("Retry-After", "unknown")}') from None
    except URLError:
        raise RuntimeError('Network/TLS failure') from None

def timestamp(value, divisor=1):
    if value is None: return None
    if isinstance(value, (int,float)):
        return dt.datetime.fromtimestamp(value/divisor, dt.timezone.utc).isoformat()
    return dt.datetime.fromisoformat(value.replace('Z','+00:00')).isoformat()

def window(scope, used, reset=None, minutes=None, divisor=1):
    if isinstance(used,bool) or not isinstance(used,(int,float)) or not math.isfinite(used) or used<0:
        raise ValueError('Invalid usage percentage')
    return dict(scope=scope, duration_minutes=minutes, used_percent=used,
                remaining_percent=max(0,100-used), resets_at=timestamp(reset,divisor))

def normalize_codex(data):
    buckets=data.get('rateLimitsByLimitId') or {'codex':data.get('rateLimits') or {}}
    rows=[]
    for key,bucket in buckets.items():
        for slot in ('primary','secondary'):
            w=bucket.get(slot)
            if w and w.get('usedPercent') is not None:
                rows.append(window(f'{key}/{slot}',w['usedPercent'],w.get('resetsAt'),w.get('windowDurationMins')))
    return rows

def normalize_claude(data):
    return [window(k,v['utilization'],v.get('resets_at'),300 if k=='five_hour' else 10080 if k.startswith('seven_day') else None)
            for k,v in data.items() if k!='extra_usage' and isinstance(v,dict) and v.get('utilization') is not None]

def normalize_zai(data):
    if data.get('success') is False or data.get('code') not in (None,200,'200',0,'0'):
        raise RuntimeError('Z.AI returned unsuccessful API status')
    rows=[]
    for w in (data.get('data') or {}).get('limits',[]):
        if w.get('percentage') is None: continue
        unit,num=w.get('unit'),w.get('number')
        mins=300 if (unit,num)==(3,5) else 10080 if (unit,num)==(6,1) else None
        row=window(f"{w.get('type','unknown')}/unit={unit}/number={num}",w['percentage'],w.get('nextResetTime'),mins,1000)
        rows.append(row)
    return rows

def codex(include_tokens=False):
    p=subprocess.Popen(['codex','app-server'],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,text=True,bufsize=1)
    q=queue.Queue()
    def reader():
        for line in p.stdout:
            try: q.put(json.loads(line))
            except ValueError: continue
        q.put(None)
    threading.Thread(target=reader,daemon=True).start()
    def send(obj):
        p.stdin.write(json.dumps(obj)+'\n'); p.stdin.flush()
    def rpc(i,method,params=None):
        obj={'id':i,'method':method}
        if params is not None: obj['params']=params
        send(obj); deadline=time.monotonic()+20
        while True:
            try: msg=q.get(timeout=max(0,deadline-time.monotonic()))
            except queue.Empty: raise RuntimeError(f'Codex timeout: {method}') from None
            if msg is None: raise RuntimeError('Codex app-server closed')
            if not isinstance(msg,dict) or msg.get('id')!=i or 'method' in msg: continue
            if 'error' in msg: raise RuntimeError(f'Codex RPC error: {method} ({msg["error"].get("code")})')
            return msg['result']
    try:
        rpc(1,'initialize',{'clientInfo':{'name':'usage_py','version':'0.1.0'}})
        send({'method':'initialized'})
        data=rpc(2,'account/rateLimits/read')
        out={'windows':normalize_codex(data)}
        if include_tokens:
            try: out['token_activity']=rpc(3,'account/usage/read')
            except RuntimeError as e: out['token_activity_error']=str(e)
        return out
    finally:
        p.terminate()
        try: p.wait(timeout=3)
        except subprocess.TimeoutExpired: p.kill(); p.wait()
        p.stdin.close(); p.stdout.close()

def parse_claude_usage(text):
    """Ambil persen dari teks `/usage` Claude Code. Baris yang tidak cocok menjadi None, bukan 0."""
    def pct(pattern):
        m=re.search(pattern,text)
        return int(m.group(1)) if m else None
    session=pct(r'Current session:\s*(\d+)%\s*used')
    week=pct(r'Current week \(all models\):\s*(\d+)%\s*used')
    rows=[]
    if session is not None:
        rows.append(window('claude/session',session,None,300))
    if week is not None:
        rows.append(window('claude/week-all-models',week,None,10080))
    return rows

def claude():
    """Baca `/usage` lewat mode print Claude Code (tanpa panggilan model, tanpa token di skrip)."""
    cwd=os.getenv('TMPDIR') or '/tmp'
    cmd=['claude','-p','/usage','--output-format','json','--no-session-persistence','--tools','','--max-budget-usd','0.05']
    try:
        proc=subprocess.run(cmd,cwd=cwd,capture_output=True,text=True,timeout=60)
    except FileNotFoundError:
        raise RuntimeError('claude CLI tidak ditemukan') from None
    except subprocess.TimeoutExpired:
        raise RuntimeError('claude /usage timeout') from None
    if proc.returncode!=0:
        raise RuntimeError(f'claude exit {proc.returncode}')
    try:
        result=json.loads(proc.stdout).get('result') or ''
    except ValueError:
        raise RuntimeError('keluaran claude bukan JSON') from None
    rows=parse_claude_usage(result)
    if not rows:
        raise RuntimeError('baris usage tidak ditemukan pada keluaran /usage')
    return {'windows':rows,'source':'claude -p /usage'}

def zai():
    data=get('https://api.z.ai/api/monitor/usage/quota/limit',credential('ZAI_API_KEY'))
    return {'windows':normalize_zai(data)}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--provider',choices=['all','codex','claude','zai'],default='all')
    parser.add_argument('--json',action='store_true')
    parser.add_argument('--codex-tokens',action='store_true')
    a=parser.parse_args(); results={}
    for name,fn in [('codex',lambda:codex(a.codex_tokens)),('claude',claude),('zai',zai)]:
        if a.provider not in ('all',name): continue
        try:
            r=fn(); r['status']='ok' if r['windows'] else 'unavailable'; results[name]=r
        except Exception as e:
            results[name]={'status':'error','error':str(e) if isinstance(e,RuntimeError) else type(e).__name__}
    output={'fetched_at':dt.datetime.now(dt.timezone.utc).isoformat(),'providers':results}
    if a.json: print(json.dumps(output,indent=2))
    else:
        for name,r in results.items():
            print(f'\n{name.upper()} [{r["status"]}]')
            if r.get('error'): print('  '+r['error'])
            for w in r.get('windows',[]):
                reset=w['resets_at']; local=dt.datetime.fromisoformat(reset).astimezone().isoformat(timespec='minutes') if reset else 'unknown'
                print(f'  {w["scope"]} ({w["duration_minutes"] or "?"} min): {w["used_percent"]}% used | {w["remaining_percent"]}% left | reset {local}')
            if 'token_activity' in r: print('  Token activity:',json.dumps(r['token_activity']))
            if 'token_activity_error' in r: print('  '+r['token_activity_error'])
    return 0 if all(r['status']=='ok' for r in results.values()) else 1

if __name__=='__main__': raise SystemExit(main())
