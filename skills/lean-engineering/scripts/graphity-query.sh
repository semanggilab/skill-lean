#!/usr/bin/env bash
set -euo pipefail
trap 'rc=$?; echo "EXIT=$rc"' EXIT
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# Argumen pertama boleh target ala graph-query.sh (docs|code|combined); graphity
# menyimpan satu graf, jadi target hanya dilewati dan sisanya diteruskan ke search.
if (($#)) && [[ $1 == docs || $1 == code || $1 == combined ]]; then shift; fi
(($#)) || { echo 'Pemakaian: graphity-query.sh [docs|code|combined] <istilah> [opsi graphity search]' >&2; exit 2; }
command -v graphity >/dev/null 2>&1 || { echo 'CLI graphity tidak ada di PATH.' >&2; exit 3; }
exec graphity search --repo-root "$root" "$@"
