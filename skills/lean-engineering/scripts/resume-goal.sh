#!/usr/bin/env bash
set -uo pipefail
trap 'rc=$?; echo "EXIT=$rc"' EXIT
change=${1:-}; repo=${2:-.}
[ -f "$change/tasks.md" ] || { echo 'tasks.md tidak ada' >&2; exit 1; }
id=$(basename "$change")
echo "Change: $id"
git -C "$repo" status --short || exit 1
git -C "$repo" log -5 --oneline || exit 1
if [ -f "$change/BLOCKED.md" ] && grep -E '^[[:space:]]*#{1,6}[[:space:]]+[ABC]-[0-9]+([[:space:][:punct:]]|$)' "$change/BLOCKED.md" | grep -Ev 'RESOLVED(-BY-PROXY)?' >/dev/null; then
 echo 'BLOCKED.md memiliki butir belum diselesaikan'; exit 2
fi
open=$(grep -E '^[[:space:]]*- \[ \]' "$change/tasks.md" || :)
[ -n "$open" ] || { echo 'Tidak ada task tersisa; verifikasi dan validasi.'; exit 0; }
printf 'Task tersisa:\n%s\n' "$open"
printf 'Goal: selesaikan task tersisa; cetak hasil %s dan openspec validate %s dengan EXIT=0. Berhenti dan tulis %s/BLOCKED.md setelah 3 kegagalan sama atau 25 turn; jangan push, merge, atau ubah requirement.\n' "${VERIFY_CMD:-perintah verifikasi repo di docs/GIT_WORKFLOW.md}" "$id" "$change"
