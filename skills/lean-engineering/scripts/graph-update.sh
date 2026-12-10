#!/usr/bin/env bash
set -euo pipefail
trap 'rc=$?; echo "EXIT=$rc"' EXIT
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# Enforcement runtime: profil harus menunjuk alat ini; lainnya tolak (pindah lewat graph-switch).
gt=$(sed -n 's/^graph_tool:[[:space:]]*//p' "$root/LEAN-PROFILE.md" 2>/dev/null | head -1 | tr -d "'\"")
[[ $gt == graphify ]] || { echo "Profil memakai graph_tool=$gt; skrip ini hanya untuk graphify (graph_tool kosong dibaca graphity). Pindah lewat scripts/graph-switch.sh graphify." >&2; exit 3; }
export GRAPHIFY_NO_AUTO_REFRESH=1
agent=0
while IFS= read -r name; do
 case "$name" in CLAUDE_*|CODEX_*|KILO_*|T3CODE_*|T3_ACP_*|CURSOR_AGENT*|WINDSURF_*|GEMINI_CLI*) agent=1; break;; esac
done < <(compgen -e)
if (( ! agent )); then echo 'Hanya sesi agen yang boleh memperbarui graf.' >&2; exit 4; fi
mode=all
if (($#)) && [[ $1 != -* ]]; then mode=$1; shift; fi  # flag boleh mendahului mode
force=(); extra=(); stale=0; list=0
while (($#)); do
 case "$1" in
  --force) force=(--force);; --allow-stale) stale=1;; --list-repos) list=1;;
  --) shift; extra=("$@"); break;;
  *) echo "Opsi tidak dikenal: $1" >&2; exit 2;;
 esac
 shift
done
case "$mode" in docs|code|full|all) ;; *) echo 'Pemakaian: graph-update.sh [docs|code|full|all] [--force] [--allow-stale] [--list-repos] [-- opsi extract]' >&2; exit 2;; esac
python_path() {
 if [[ -n ${GRAPHIFY_PY:-} ]]; then printf '%s\n' "$GRAPHIFY_PY"; return; fi
 local cli line interpreter
 cli=$(command -v graphify || true)
 if [[ -n $cli ]]; then
  IFS= read -r line < "$cli" || true
  if [[ $line == '#!'* ]]; then
   interpreter=${line#\#!}
   if [[ ${interpreter%% *} == */env ]]; then
    interpreter=${interpreter#* }; interpreter=${interpreter#-S }; interpreter=${interpreter%% *}
    interpreter=$(command -v "$interpreter" || true)
   else interpreter=${interpreter%% *}; fi
   if [[ -x $interpreter && $interpreter != */env ]]; then printf '%s\n' "$interpreter"; return; fi
  fi
 fi
 printf '%s\n' "${HOME:-}/.local/share/uv/tools/graphifyy/bin/python3"
}
py=$(python_path)
repos() {
 # Parsing YAML requires PyYAML; fail explicitly rather than silently choosing wrong repos.
 if [[ -f $root/LEAN-PROFILE.md ]]; then
  local result
  result=$("$py" - "$root/LEAN-PROFILE.md" <<'PY'
import re, sys
try:
 import yaml
except ImportError:
 sys.exit('PyYAML diperlukan untuk membaca LEAN-PROFILE.md')
s = open(sys.argv[1], encoding='utf-8').read()
m = re.search(r'^```ya?ml\s*\n(.*?)^```\s*$', s, re.M | re.S)
if not m: sys.exit('Blok YAML profil tidak ditemukan')
try: data = yaml.safe_load(m.group(1)) or {}
except yaml.YAMLError as e: sys.exit(f'YAML profil tidak valid: {e}')
if not isinstance(data, dict): sys.exit('Profil harus berupa mapping')
if 'repos' not in data or data['repos'] is None: sys.exit(0)
if data['repos'] == []: print('__EMPTY__'); sys.exit(0)  # daftar kosong disengaja: tanpa fallback .gitmodules
if not isinstance(data['repos'], list): sys.exit('repos harus berupa daftar')
for repo in data['repos']:
 if not isinstance(repo, dict) or not isinstance(repo.get('path'), str) or not repo['path'].strip():
  sys.exit('Setiap repo harus memiliki path')
 path = repo['path']
 if '\n' in path or path.startswith('/') or '..' in path.split('/') or path in ('.', 'TBD'):
  sys.exit(f'Path repo tidak valid: {path!r}')
 print(path.rstrip('/'))
PY
) || return $?
  if [[ $result == __EMPTY__ ]]; then return; fi
  if [[ -n $result ]]; then printf '%s\n' "$result"; return; fi
 fi
 if [[ -f $root/.gitmodules ]]; then
  git config -f "$root/.gitmodules" --get-regexp '^submodule\..*\.path$' | sed 's/^[^ ]* //' || true
 fi
}
mapfile -t repo_paths < <(true)
# Capture status explicitly: process substitution would hide parser errors.
repo_output=$(repos) || exit $?
if [[ -n $repo_output ]]; then mapfile -t repo_paths <<< "$repo_output"; fi
if ((list)); then printf '%s\n' "${repo_paths[@]}"; exit 0; fi
gx() { "$py" -m graphify "$@"; }
code_out="$root/.graphify-code"
docs_out="$root/.graphify-docs"
run_docs() {
 echo 'AGENT_ACTION: di root proyek jalankan /graphify . --update --no-viz'
 mkdir -p "$docs_out"
 local p dir out graph graphs=() n
 for p in "${repo_paths[@]}"; do
  dir="$root/$p/docs"
  if [[ ! -d $dir || -z $(ls -A "$dir" 2>/dev/null) ]]; then echo "-- lewati $p/docs (kosong atau belum checkout)"; continue; fi
  out="$docs_out/$p/graphify-out"
  mkdir -p "$out"
  "$py" -I - "$out" <<'PY'
import json, sys
from pathlib import Path
out = Path(sys.argv[1]); p = out / '.graphify_build.json'
cfg = json.loads(p.read_text()) if p.exists() else {}
cfg['excludes'] = ['**/graphify-out/', '**/.graphify-code/', '**/.graphify-docs/', '**/.repos/', '**/node_modules/', '**/target/', '**/build/', '**/dist/', '**/coverage/', '**/.next/']
p.write_text(json.dumps(cfg, indent=2) + '\n')
PY
  graph="$out/graph.json"
  if [[ ! -f $graph ]]; then
   printf 'AGENT_ACTION: cd "%s" && /graphify "%s" --no-viz\n' "$docs_out/$p" "$dir"
   continue
  fi
  n=$("$py" -I - "$dir" "$out" <<'PY'
import importlib.util, shutil, sys
from pathlib import Path
root, out = map(Path, sys.argv[1:]); man = out / 'manifest.json'
if not man.exists(): print(-1); raise SystemExit
from graphify.detect import detect_incremental
from graphify.watch import _read_build_excludes
skip = set()
if not shutil.which('pdftoppm'): skip.add('.pdf')
if importlib.util.find_spec('docx') is None: skip.update(('.docx', '.doc'))
r = detect_incremental(root, manifest_path=str(man), extra_excludes=_read_build_excludes(out))
print(sum(Path(f).suffix.lower() not in skip for t in ('document', 'paper', 'image', 'code') for f in r.get('new_files', {}).get(t, [])) + len(r.get('deleted_files', [])))
PY
) || n=-1
  if [[ $n == -1 || $n -gt 0 ]]; then
   printf 'AGENT_ACTION: cd "%s" && /graphify "%s" %s--no-viz\n' "$docs_out/$p" "$dir" "$([[ $n == -1 ]] || printf '%s ' --update)"
   continue
  fi
  graphs+=("$graph")
 done
 ((${#graphs[@]})) || { echo 'Tidak ada docs repo anak yang segar untuk digabung.' >&2; return 0; }
 gx merge-graphs "${graphs[@]}" --out "$docs_out/graph.json"
}
run_code() {
 local p dir graphs=() excludes=() pattern
 for pattern in '.repos/' 'node_modules/' 'dist/' 'target/' 'build/' 'coverage/' '.next/'; do excludes+=(--exclude "$pattern"); done
 mkdir -p "$code_out"
 for p in "${repo_paths[@]}"; do
  dir="$root/$p"
  if [[ ! -d $dir || -z $(ls -A "$dir" 2>/dev/null) ]]; then echo "-- lewati $p (kosong atau belum checkout)"; continue; fi
  echo "-- $p"
  gx extract "$dir" --code-only --no-viz --no-gitignore "${force[@]}" "${excludes[@]}" "${extra[@]}" --out "$code_out/$p"
  graphs+=("$code_out/$p/graphify-out/graph.json")
 done
 ((${#graphs[@]})) || { echo 'Tidak ada repo ber-checkout.' >&2; return 1; }
 gx merge-graphs "${graphs[@]}" --out "$code_out/graph.json"
}
run_full() {
 local full="$code_out/full" n graph="$code_out/full/graphify-out/graph.json"
 mkdir -p "$full/graphify-out"
 "$py" -I - "$full/graphify-out" "${repo_paths[@]}" <<'PY'
import json, sys
from pathlib import Path
out = Path(sys.argv[1]); p = out / '.graphify_build.json'
cfg = json.loads(p.read_text()) if p.exists() else {}
cfg['excludes'] = [f'!{s}/*' for s in sys.argv[2:]] + ['**/.repos/', '**/node_modules/', '**/target/', '**/build/', '**/dist/', '**/coverage/', '**/.next/']
p.write_text(json.dumps(cfg, indent=2) + '\n')
PY
 if (( ! stale )); then
  n=$("$py" -I - "$root" "$full/graphify-out" <<'PY'
import importlib.util, shutil, sys
from pathlib import Path
root, out = map(Path, sys.argv[1:]); man = out / 'manifest.json'
if not (out / 'graph.json').exists() or not man.exists(): print(-1); raise SystemExit
from graphify.detect import detect_incremental
from graphify.watch import _read_build_excludes
skip = set()
if not shutil.which('pdftoppm'): skip.add('.pdf')
if importlib.util.find_spec('docx') is None: skip.update(('.docx', '.doc'))
r = detect_incremental(root, manifest_path=str(man), extra_excludes=_read_build_excludes(out))
print(sum(Path(f).suffix.lower() not in skip for t in ('document', 'paper', 'image', 'code') for f in r.get('new_files', {}).get(t, [])) + len(r.get('deleted_files', [])))
PY
)
  if [[ $n == -1 || $n -gt 0 ]]; then
   echo "Graf penuh belum ada atau basi ($n)." >&2
   printf 'AGENT_ACTION: cd "%s" && /graphify "%s" %s--no-viz\n' "$full" "$root" "$([[ $n == -1 ]] || printf '%s ' --update)" >&2
   exit 3
  fi
 fi
 [[ -f $graph ]] || { echo 'Graf penuh belum ada.' >&2; return 1; }
 "$py" -I - "$graph" <<'PY'
import json, sys
with open(sys.argv[1], encoding='utf-8') as f: graph = json.load(f)
if not isinstance(graph.get('nodes'), list) or not graph['nodes']: sys.exit('Graf kosong atau tidak valid')
print(f"Graf penuh: {len(graph['nodes'])} node")
PY
 cp "$graph" "$code_out/combined-graph.json.new"
 mv "$code_out/combined-graph.json.new" "$code_out/combined-graph.json"
}
case "$mode" in docs) run_docs;; code) run_code;; full) run_full;; all) run_docs; run_code; run_full;; esac
