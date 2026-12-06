#!/usr/bin/env bash
# Pembungkus tipis: logika ada di lean_prepare.py (Python 3.9+, stdlib).
# Pakai: lean-prepare.sh [root] [--dry-run] [--yes] [--no-install] [--skills-from <dir>] [--no-claude] [--no-kilo] [--graph-tool graphify|graphity] [--agent-session|--no-agent-session]
set -uo pipefail
trap 'rc=$?; echo "EXIT=$rc"' EXIT
skill=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
if ! command -v python3 >/dev/null 2>&1; then
 echo 'python3 tidak ditemukan; pasang Python 3.9+ lalu ulangi.' >&2
 exit 1
fi
python3 -I -B "$skill/scripts/lean_prepare.py" "$skill" "$@"
