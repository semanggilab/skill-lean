#!/usr/bin/env bash
set -euo pipefail
trap 'rc=$?; echo "EXIT=$rc"' EXIT
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tool=${1:-}
[[ $tool == graphify || $tool == graphity ]] || { echo 'Pemakaian: graph-switch.sh <graphify|graphity> [--purge]' >&2; exit 2; }
purge=0
for a in "$@"; do [[ $a == --purge ]] && purge=1; done
old=$([[ $tool == graphify ]] && echo graphity || echo graphify)
# 1. CLI target harus siap sebelum apa pun diubah.
command -v "$tool" >/dev/null 2>&1 || { echo "CLI $tool tidak ada di PATH; install dulu sebelum pindah." >&2; exit 3; }
# 2. Skrip alat target tersedia di root (salin dari skill bila perlu).
files_of() { case "$1" in graphify) printf '%s\n' graph-update.sh graph-query.sh;; graphity) printf '%s\n' graphity-update.sh graphity-query.sh;; esac; }
src="$root/.agents/skills/lean-engineering/scripts"
for f in $(files_of "$tool"); do
  if [[ ! -f $root/scripts/$f ]]; then
    if [[ -f $src/$f ]]; then cp "$src/$f" "$root/scripts/$f" && chmod +x "$root/scripts/$f"
    else echo "Skrip $f tidak ditemukan di root maupun $src." >&2; exit 3; fi
  fi
done
# 3. Timpa graph_tool dan graph_commands di profil (cadangan .bak-<waktu>).
prof="$root/LEAN-PROFILE.md"
[[ -f $prof ]] || { echo 'LEAN-PROFILE.md tidak ada di root.' >&2; exit 3; }
bak="$prof.bak-$(date +%Y%m%d-%H%M%S)"
cp -p "$prof" "$bak"
python3 -I - "$prof" "$tool" <<'PY'
import re, sys
path, tool = sys.argv[1], sys.argv[2]
cmds = {
 'graphify': {'docs': 'scripts/graph-update.sh docs', 'code': 'scripts/graph-update.sh code',
              'combined': 'scripts/graph-update.sh full', 'query': 'scripts/graph-query.sh'},
 'graphity': {'docs': 'scripts/graphity-update.sh docs', 'code': 'scripts/graphity-update.sh code',
              'combined': 'scripts/graphity-update.sh full', 'query': 'scripts/graphity-query.sh'},
}[tool]
fmt = lambda v: f"'{v}'" if ' ' in v else v
block = 'graph_commands:\n' + ''.join(f'  {k}: {fmt(v)}\n' for k, v in cmds.items())
text = open(path, encoding='utf-8').read()
text, n1 = re.subn(r'(?m)^graph_tool:.*$', f'graph_tool: {tool}', text)
text, n2 = re.subn(r'(?m)^graph_commands:\n(?:  .*\n)+', block, text)
if n1 != 1 or n2 != 1:
    sys.exit('bentuk graph_tool/graph_commands di profil tidak dikenali; ubah manual (cadangan tetap dibuat)')
open(path, 'w', encoding='utf-8').write(text)
PY
echo "Profil dipindah ke $tool (cadangan: $bak)"
# 4. .gitignore untuk keluaran alat aktif.
gi="$root/.gitignore"; touch "$gi"
ensure() { grep -qxF "$1" "$gi" || printf '%s\n' "$1" >> "$gi"; }
if [[ $tool == graphity ]]; then ensure '.graphity/'
else ensure 'graphify-out/'; ensure '.graphify-code/'; ensure '.graphify-docs/'; fi
# 5. Tukar rujukan query di blocked-resolver bila ada.
br="$root/.agents/skills/blocked-resolver/SKILL.md"
if [[ -f $br ]]; then
  python3 -I - "$br" "$tool" <<'PY'
import sys
path, tool = sys.argv[1], sys.argv[2]
text = open(path, encoding='utf-8').read()
old, new = (('scripts/graph-query.sh', 'scripts/graphity-query.sh') if tool == 'graphity'
            else ('scripts/graphity-query.sh', 'scripts/graph-query.sh'))
if old in text:
    open(path, 'w', encoding='utf-8').write(text.replace(old, new))
    print(f'Rujukan query blocked-resolver diganti: {old} -> {new}')
PY
fi
# 6. Bangun graf alat baru; kegagalan tidak membatalkan perpindahan profil.
echo "-- membangun graf $tool"
build_rc=0
if [[ $tool == graphity ]]; then
  "$root/scripts/graphity-update.sh" full || build_rc=$?
else
  "$root/scripts/graph-update.sh" code || build_rc=$?
  echo 'AGENT_ACTION: graf docs graphify butuh ekstraksi LLM; di sesi agen jalankan /graphify . --update --no-viz bila diperlukan'
fi
# 7. VERIFIED hanya dengan bukti.
verified=0
if [[ $tool == graphity ]]; then
  if [[ -f $root/.graphity/graph.db ]] && graphity doctor; then verified=1; fi
else
  [[ -f $root/.graphify-code/graph.json ]] && verified=1
fi
if (( verified )); then
  echo "VERIFIED: graf $tool terpasang (bukti di atas)."
else
  echo 'GRAF BARU BELUM TERVERIFIKASI; perbaiki build di sesi agen sebelum --purge.' >&2
fi
# 8. Purge alat lama hanya setelah graf baru terverifikasi.
if (( purge )); then
  if (( ! verified )); then echo '--purge ditolak: graf baru belum terverifikasi.' >&2; exit 5; fi
  if [[ $old == graphify ]]; then
    rm -rf "$root/graphify-out" "$root/.graphify-code" "$root/.graphify-docs"
    rm -f "$root/scripts/graph-update.sh" "$root/scripts/graph-query.sh"
    echo "Artefak dan skrip $old dihapus."
  else
    rm -rf "$root/.graphity"
    if [[ -f $root/.graphity.yaml ]]; then
      yb="$root/.graphity.yaml.bak-$(date +%Y%m%d-%H%M%S)"
      mv "$root/.graphity.yaml" "$yb"
      echo ".graphity.yaml dipindah ke $yb (commit penghapusannya bila berkas itu tercommit)."
    fi
    rm -f "$root/scripts/graphity-update.sh" "$root/scripts/graphity-query.sh"
    echo "Artefak dan skrip $old dihapus."
  fi
else
  echo 'Tanpa --purge: sisa alat lama dibiarkan; jalankan ulang dengan --purge setelah graf baru terverifikasi.'
fi
