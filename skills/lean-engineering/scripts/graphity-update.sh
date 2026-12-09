#!/usr/bin/env bash
set -euo pipefail
trap 'rc=$?; echo "EXIT=$rc"' EXIT
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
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
case "$mode" in
 docs) graphity index --repo-root "$root" --docs-only ${extra[@]+"${extra[@]}"} ;;
 *) graphity index --repo-root "$root" ${extra[@]+"${extra[@]}"} ;;
esac
