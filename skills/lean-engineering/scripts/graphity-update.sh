#!/usr/bin/env bash
set -euo pipefail
trap 'rc=$?; echo "EXIT=$rc"' EXIT
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# Enforcement runtime: profil harus menunjuk alat ini; lainnya tolak (pindah lewat graph-switch).
gt=$(sed -n 's/^graph_tool:[[:space:]]*//p' "$root/LEAN-PROFILE.md" 2>/dev/null | head -1 | tr -d "'\"")
[[ -z $gt || $gt == graphity ]] || { echo "Profil memakai graph_tool=$gt; skrip ini untuk graphity. Pindah lewat scripts/graph-switch.sh graphity." >&2; exit 3; }
agent=0
while IFS= read -r name; do
 case "$name" in CLAUDE_*|CODEX_*|KILO_*|T3CODE_*|T3_ACP_*|CURSOR_AGENT*|WINDSURF_*|GEMINI_CLI*) agent=1; break;; esac
done < <(compgen -e)
if (( ! agent )); then echo 'Hanya sesi agen yang boleh memperbarui graf.' >&2; exit 4; fi
mode=all
if (($#)) && [[ $1 != -* ]]; then mode=$1; shift; fi  # flag boleh mendahului mode
extra=()
while (($#)); do
 case "$1" in
  --) shift; extra=("$@"); break;;
  *) echo "Opsi tidak dikenal: $1" >&2; exit 2;;
 esac
 shift
done
command -v graphity >/dev/null 2>&1 || { echo 'CLI graphity tidak ada di PATH.' >&2; exit 3; }
case "$mode" in
 docs|code|full|all) ;;
 *) echo 'Pemakaian: graphity-update.sh [docs|code|full|all] [-- opsi index]' >&2; exit 2;;
esac
[[ -f $root/.graphity.yaml ]] || graphity init --repo-root "$root"
# Graphity menyimpan satu graf (.graphity/graph.db) untuk docs dan kode:
# mode docs memperbarui hanya docs; mode code/full/all membangun keduanya.
# Kait opsional proyek: requirement dibuat sebelum index; schema (http_routes, tables) sesudahnya,
# karena index menghapus keluaran schema dan schema-index tidak mengikuti symlink repo anak.
[[ -f $root/scripts/graphity-requirements.py ]] && python3 -I "$root/scripts/graphity-requirements.py" --root "$root"
case "$mode" in
 docs) graphity index --repo-root "$root" --docs-only ${extra[@]+"${extra[@]}"} ;;
 *) graphity index --repo-root "$root" ${extra[@]+"${extra[@]}"}
    [[ -x $root/scripts/graphity-schema-index.sh ]] && "$root/scripts/graphity-schema-index.sh" ;;
esac
