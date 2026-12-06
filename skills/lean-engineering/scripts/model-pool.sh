#!/usr/bin/env bash
set -uo pipefail
trap 'rc=$?; echo "EXIT=$rc"' EXIT
python3 - "$@" <<'PY'
import datetime as dt, json, os, pathlib, sys, tempfile, fcntl
import subprocess
cwd=pathlib.Path.cwd()
prof=next((d for d in [cwd,*cwd.parents] if (d/'LEAN-PROFILE.md').is_file()), None)  # root workspace, bukan repo anak
root=subprocess.run(['git','rev-parse','--show-toplevel'],capture_output=True,text=True)
base=prof or (pathlib.Path(root.stdout.strip()) if root.returncode == 0 else cwd)
p=pathlib.Path(os.environ.get('MODEL_POOL_FILE') or str(base / '.agents/model-pool.json'))
a=sys.argv[1:]
if not a: print('usage: model-pool.sh list|acquire|touch|release|prune'); sys.exit(64)
try:
 if a[0] != 'list':
  p.parent.mkdir(parents=True,exist_ok=True)
  lock=open(str(p)+'.lock','a+')
  fcntl.flock(lock,fcntl.LOCK_EX)
 data=json.loads(p.read_text()) if p.exists() else []
 if not isinstance(data,list): raise ValueError('pool harus array')
 now=dt.datetime.now(dt.timezone.utc)
 op=a[0]
 if op=='list': print(json.dumps(data,indent=2)); sys.exit(0)
 if op=='acquire':
  if len(a)!=6: raise ValueError('acquire <id> <model> <effort> <holder> <class>')
  if any(x['id']==a[1] for x in data): raise ValueError('id sudah ada')
  data.append(dict(zip(('id','model','effort','holder','class'),a[1:])) | {'started_at':now.isoformat(),'updated_at':now.isoformat()})
 elif op=='touch':
  if len(a)!=2: raise ValueError('touch <id>')
  entry=next((x for x in data if x['id']==a[1]),None)
  if entry is None: raise ValueError('id tidak ada')
  entry['updated_at']=now.isoformat()
 elif op=='release':
  if len(a)!=2: raise ValueError('release <id>')
  data=[x for x in data if x['id']!=a[1]]
 elif op=='prune': data=[x for x in data if now-dt.datetime.fromisoformat(x['updated_at'].replace('Z','+00:00')) <= dt.timedelta(hours=24)]
 else: raise ValueError('operasi tidak dikenal')
 p.parent.mkdir(parents=True,exist_ok=True)
 fd,tmp=tempfile.mkstemp(dir=p.parent,prefix='.pool-')
 with os.fdopen(fd,'w') as f: json.dump(data,f,indent=2); f.write('\n')
 os.replace(tmp,p)
 print(json.dumps(data,indent=2))
except (ValueError,KeyError,OSError,json.JSONDecodeError) as e: print(f'GAGAL: {e}',file=sys.stderr); sys.exit(1)
PY
