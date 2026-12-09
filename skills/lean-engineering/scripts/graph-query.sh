#!/usr/bin/env bash
set -euo pipefail
trap 'rc=$?; echo "EXIT=$rc"' EXIT
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
export GRAPHIFY_NO_AUTO_REFRESH=1
target=${1:-}; (($# == 0)) || shift
case "$target" in
 docs) graph="$root/graphify-out/graph.json"; mode=docs;;
 docs-repos) graph="$root/.graphify-docs/graph.json"; mode=docs;;
 code) graph="$root/.graphify-code/graph.json"; mode=code;;
 combined) graph="$root/.graphify-code/combined-graph.json"; mode=full;;
 *) echo 'Pemakaian: graph-query.sh <docs|docs-repos|code|combined> <perintah graphify> [argumen]' >&2; exit 2;;
esac
(($#)) || { echo 'Perintah graphify kosong.' >&2; exit 2; }
[[ -f $graph ]] || { echo "Graf belum ada: $graph (jalankan scripts/graph-update.sh $mode)" >&2; exit 1; }
py=${GRAPHIFY_PY:-}
if [[ -z $py ]]; then
 cli=$(command -v graphify || true)
 if [[ -n $cli ]]; then
  IFS= read -r line < "$cli" || true
  if [[ ${line:-} == '#!'* ]]; then
   candidate=${line#\#!}
   if [[ ${candidate%% *} == */env ]]; then
    candidate=${candidate#* }; candidate=${candidate#-S }; candidate=${candidate%% *}
    candidate=$(command -v "$candidate" || true)
   else candidate=${candidate%% *}; fi
   [[ -x $candidate && $candidate != */env ]] && py=$candidate
  fi
 fi
fi
py=${py:-${HOME:-}/.local/share/uv/tools/graphifyy/bin/python3}
"$py" -m graphify "$@" --graph "$graph"
