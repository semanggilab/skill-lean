#!/usr/bin/env bash
set -euo pipefail
trap 'rc=$?; echo "EXIT=$rc"' EXIT
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
# Enforcement runtime: profil harus menunjuk graphity; lainnya tolak (pindah lewat graph-switch).
gt=$(sed -n 's/^graph_tool:[[:space:]]*//p' "$root/LEAN-PROFILE.md" 2>/dev/null | head -1 | tr -d "'\"")
[[ -z $gt || $gt == graphity ]] || { echo "Profil memakai graph_tool=$gt; skrip ini untuk graphity. Pindah lewat scripts/graph-switch.sh graphity." >&2; exit 3; }
mode=all; reg_only=0
for a in "$@"; do
  case "$a" in
    --register-only) reg_only=1;;
    -h|--help) echo 'Pemakaian: graphity-ingest.sh [--register-only] [path-repo]' >&2; exit 0;;
    -*) echo "Opsi tidak dikenal: $a" >&2; exit 2;;
    *) mode=$a;;
  esac
done
# Kebutuhan skill: CLI graphity wajib ada sebelum apa pun dijalankan.
command -v graphity >/dev/null 2>&1 || { echo 'CLI graphity tidak ada di PATH; pasang dulu (kebutuhan skill).' >&2; exit 3; }
prof="$root/LEAN-PROFILE.md"
[[ -f $prof ]] || { echo 'LEAN-PROFILE.md tidak ada di root.' >&2; exit 3; }
# Workspace slug + daftar repo dibaca dari blok YAML profil (satu sumber dengan lean-prepare).
rows=$(python3 -I - "$prof" "$mode" <<'PY'
import re, sys
prof, want = sys.argv[1], sys.argv[2]
text = open(prof, encoding='utf-8').read()
m = re.search(r'^```ya?ml\s*\n(.*?)^```\s*$', text, re.M | re.S)
if not m:
    sys.exit('blok YAML profil tidak ditemukan')
block = m.group(1)
pm = re.search(r'(?m)^project:\s*(.+?)\s*$', block)
if not pm or not pm.group(1).strip():
    sys.exit('nilai project tidak ada di profil')
def ws_slug(s):
    s = re.sub(r'[^a-z0-9]+', '-', s.strip().strip('\'"').lower()).strip('-')
    return s or 'workspace'
def proj_slug(s):
    s = s.strip().strip('\'"')
    s = re.sub(r'(?<=[a-z0-9])(?=[A-Z])', '-', s)
    s = re.sub(r'[^a-z0-9]+', '-', s.lower()).strip('-')
    return s or 'project'
slug = ws_slug(pm.group(1))
lines = block.splitlines()
repos = []
try:
    i = next(k for k, l in enumerate(lines) if re.match(r'^repos:\s*(\[\s*\])?\s*$', l))
except StopIteration:
    i = None
if i is not None and not re.match(r'^repos:\s*\[\s*\]\s*$', lines[i]):
    seen = {}
    for l in lines[i + 1:]:
        mm = re.match(r'^  - path:\s*(.+?)\s*$', l)
        if mm:
            p = mm.group(1).strip().strip('\'"')
            base = proj_slug(p)
            n = seen.get(base, 0)
            seen[base] = n + 1
            repos.append((p, base if not n else f'{base}-{n + 1}'))
        elif l.startswith('  '):
            continue
        else:
            break
if want != 'all':
    repos = [r for r in repos if r[0] == want]
    if not repos:
        sys.exit(f'repo "{want}" tidak ada di profil')
print(slug)
for p, s in repos:
    print(f'{s}\t{p}')
PY
) || exit $?
[[ -n $rows ]] || { echo 'Tidak ada project untuk didaftarkan.' >&2; exit 0; }
slug=$(sed '1q;d' <<< "$rows")
mapfile -t rest < <(sed '1d' <<< "$rows")
# reg: registrasi idempoten — galat "already" (workspace/project sudah ada) sukses, lainnya fatal.
reg() {
  local out rc
  out=$(graphity "$@" 2>&1) && return 0
  rc=$?
  if [[ $out != *"already"* ]]; then
    printf '%s\n' "$out" >&2
    exit "$rc"
  fi
}
# add_source <kind> <nama> <path>: cetak slug source yang akan di-ingest —
# nama baru bila berhasil dibuat, atau slug source lama dari pesan penolakan
# (graphity mengizinkan satu source per kind per project; path di-kanonicalisasi,
# jadi pintu/symlink ke checkout fisik yang sama terdeteksi sebagai source yang ada).
add_source() {
  local kind=$1 name=$2 path=$3 out
  if out=$(graphity source add --workspace "$slug" --project "$pslug" --name "$name" --path "$path" --kind "$kind" 2>&1); then
    printf '%s' "$name"; return 0
  fi
  if [[ $out == *"is already registered as source "* ]]; then
    out=${out##*is already registered as source \`}
    out=${out%%\`*}
    [[ -n $out ]] && { printf '%s' "$out"; return 0; }
  fi
  printf '%s\n' "$out" >&2
  return 1
}
# Registrasi: workspace + project + source per repo (docs kind documentation, root repo kind code).
reg workspace create "$slug"
echo "-- workspace: $slug"
kept=(); targets=()
for row in "${rest[@]}"; do
  IFS=$'\t' read -r pslug rpath <<< "$row"
  if [[ ! -d $rpath || -z $(ls -A "$rpath" 2>/dev/null) ]]; then echo "-- lewati $rpath (kosong atau belum checkout)"; continue; fi
  reg project add --workspace "$slug" "$pslug"
  docs_target=''; code_target=''
  if [[ -d $rpath/docs && -n $(ls -A "$rpath/docs" 2>/dev/null) ]]; then
    docs_target=$(add_source documentation "$pslug-docs" "$rpath/docs") || exit 1
  fi
  code_target=$(add_source code "$pslug-code" "$rpath") || exit 1
  kept+=("$pslug"); targets+=("$docs_target|$code_target")
  echo "-- $rpath (project $pslug terdaftar)"
done
if (( reg_only )); then
  echo 'Registrasi selesai (tanpa ingest).'
  exit 0
fi
# ing <source>: ingest satu source dengan mode bawaan graphity (adaptive);
# kegagalan parsial ("remain stale", mis. file yang tidak bisa diurai) tidak
# menghentikan run — graphity mengulanginya nanti.
ing() {
  local out rc
  out=$(graphity ingest --workspace "$slug" --source "$1" 2>&1) && { printf '%s\n' "$out"; return 0; }
  rc=$?
  printf '%s\n' "$out"
  if [[ $out == *"remain stale"* ]]; then
    return 0
  fi
  exit "$rc"
}
for i in "${!kept[@]}"; do
  IFS='|' read -r docs_target code_target <<< "${targets[$i]}"
  [[ -n $docs_target ]] && ing "$docs_target"
  ing "$code_target"
done
echo "Ingest workspace $slug selesai."
