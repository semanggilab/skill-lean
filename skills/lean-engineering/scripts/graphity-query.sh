#!/usr/bin/env bash
set -euo pipefail
trap 'rc=$?; echo "EXIT=$rc"' EXIT
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# Enforcement runtime: profil harus menunjuk alat ini; lainnya tolak (pindah lewat graph-switch).
gt=$(sed -n 's/^graph_tool:[[:space:]]*//p' "$root/LEAN-PROFILE.md" 2>/dev/null | head -1 | tr -d "'\"")
[[ -z $gt || $gt == graphity ]] || { echo "Profil memakai graph_tool=$gt; skrip ini untuk graphity. Pindah lewat scripts/graph-switch.sh graphity." >&2; exit 3; }
export GRAPHIFY_NO_AUTO_REFRESH=1
# Argumen pertama boleh target ala graph-query.sh (docs|code|combined); graphity
# menyimpan satu graf, jadi target hanya dilewati dan sisanya diteruskan ke search.
if (($#)) && [[ $1 == docs || $1 == code || $1 == combined ]]; then shift; fi
(($#)) || { echo 'Pemakaian: graphity-query.sh [docs|code|combined] <istilah> [opsi graphity search]' >&2; exit 2; }
command -v graphity >/dev/null 2>&1 || { echo 'CLI graphity tidak ada di PATH.' >&2; exit 3; }
exec graphity search --repo-root "$root" "$@"
