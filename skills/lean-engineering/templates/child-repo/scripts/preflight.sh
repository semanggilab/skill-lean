#!/usr/bin/env bash
# Preflight sebelum push dan sebelum MR/PR (GIT_WORKFLOW.md bagian 3). Tidak mengubah worktree.
# Pakai: scripts/preflight.sh <target> [sumber]     (sumber default HEAD; target: develop|staging|master)
#   1. fetch --prune
#   2. sumber sudah di remote: lokal tidak tertinggal/divergen dari origin/<sumber>
#   3. target: bisa di-merge (git merge-tree --write-tree) dan belum bergerak (HEAD..origin/<target> = 0)
#   4. target develop/staging: sudah memuat semua isi produksi (origin/<target>..origin/<produksi> = 0)
# Menolak (EXIT=1) pada: tertinggal/divergen, konflik, target bergerak, atau target tertinggal dari produksi.
# Mencetak baris `preflight:` siap tempel ke deskripsi MR atau batch.md, dan EXIT=<n> di baris terakhir.
set -uo pipefail
trap 'rc=$?; echo "EXIT=$rc"' EXIT
(git merge-tree -h 2>&1 || :) | grep -q -- --write-tree || { echo "GAGAL: git merge-tree --write-tree diperlukan (git >= 2.38)" >&2; exit 2; }
tgt="${1:?usage: preflight.sh <target> [sumber]}"; src="${2:-HEAD}"; PROD="${BRANCH_NS:-}${PROD_BRANCH:-master}"; rc=0
fail() { echo "GAGAL: $*" >&2; rc=1; }
git fetch origin --prune --quiet || { echo "GAGAL: fetch origin gagal" >&2; exit 1; }
git rev-parse -q --verify "origin/$tgt" >/dev/null || { echo "GAGAL: origin/$tgt tidak ada" >&2; exit 1; }
src_sha="$(git rev-parse "$src")" || { echo "GAGAL: sumber '$src' tidak ada" >&2; exit 1; }
tgt_sha="$(git rev-parse "origin/$tgt")"

# 2. sumber vs remote
if [ "$src" != HEAD ] && git rev-parse -q --verify "origin/$src" >/dev/null; then
  read -r only_local only_remote < <(git rev-list --left-right --count "$src...origin/$src")
  if [ "$only_remote" -gt 0 ] && [ "$only_local" -gt 0 ]; then fail "sumber '$src' divergen dari origin/$src (lokal+$only_local, remote+$only_remote); buat cabang pengganti -r2 dari origin/$tgt lalu cherry-pick"
  elif [ "$only_remote" -gt 0 ]; then fail "sumber '$src' tertinggal $only_remote commit dari origin/$src; jangan promosikan checkout usang"; fi
fi
# 3. target: mergeable dan belum bergerak
mergeable=yes
git merge-tree --write-tree "origin/$tgt" "$src_sha" >/dev/null 2>&1 || { mergeable=no; fail "konflik dengan origin/$tgt; buat cabang pengganti -r2 dari origin/$tgt lalu cherry-pick"; }
behind="$(git rev-list --count "$src_sha..origin/$tgt")"
[ "$behind" -eq 0 ] || fail "origin/$tgt sudah bergerak $behind commit sejak sumber dibuat; buat cabang pengganti -r2 dari origin/$tgt terbaru"
# 4. keselarasan dengan produksi
lag=0
case "$tgt" in "${BRANCH_NS:-}${DEV_BRANCH:-develop}"|"${BRANCH_NS:-}${STG_BRANCH:-staging}")
  if git rev-parse -q --verify "origin/$PROD" >/dev/null; then
    lag="$(git rev-list --count "origin/$tgt..origin/$PROD")"
    [ "$lag" -eq 0 ] || fail "origin/$tgt tertinggal $lag commit dari origin/$PROD; minta pemilik menyelaraskannya (fast-forward $tgt ke $PROD) sebelum push/MR, atau promotion-gate akan menolak"
  else
    fail "origin/$PROD tidak ada; fetch dulu"
  fi ;;
esac
echo "preflight: {at: $(date -u +%Y-%m-%dT%H:%MZ), source_sha: ${src_sha:0:12}, target_sha: ${tgt_sha:0:12}, behind_target: $behind, mergeable: $mergeable, behind_prod: $lag}"
[ "$rc" -eq 0 ] && echo "preflight lulus: $src -> $tgt"
exit "$rc"
