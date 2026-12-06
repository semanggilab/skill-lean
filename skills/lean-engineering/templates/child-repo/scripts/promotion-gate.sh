#!/usr/bin/env bash
# Gerbang promosi develop -> staging -> produksi (GIT_WORKFLOW.md bagian 2).
# Pakai: scripts/promotion-gate.sh <cabang-sumber> <cabang-target>   (dijalankan CI pada MR/PR)
#   target develop  : sumber harus bernama (feature|fix|hotfix)-dev/<slug>
#   target staging  : sumber (feature|fix|hotfix)-stg/<slug>, dan tiap commit-nya sudah ada di develop
#   target produksi : sumber (feature|fix|hotfix)/<slug>, dan tiap commit-nya sudah ada di staging
# "Sudah ada" = SHA asal (baris "(cherry picked from commit X)" dari `git cherry-pick -x`) ada di cabang
# tahap sebelumnya, atau patch-nya setara (git cherry). Merge commit diabaikan. Butuh riwayat penuh dan origin/*.
# Mencetak EXIT=<n> di baris terakhir.
set -uo pipefail
trap 'rc=$?; echo "EXIT=$rc"' EXIT
src="${1:?usage: promotion-gate.sh <sumber> <target>}"; tgt="${2:?usage: promotion-gate.sh <sumber> <target>}"
NS="${BRANCH_NS:-}"; PROD="${NS}${PROD_BRANCH:-master}"; DEV="${NS}${DEV_BRANCH:-develop}"; STG="${NS}${STG_BRANCH:-staging}"; rc=0
fail() { echo "GAGAL: $*" >&2; rc=1; }

case "$tgt" in
  "$DEV")  pat='^(feature|fix|hotfix)-dev/.+'; prev="" ;;
  "$STG")  pat='^(feature|fix|hotfix)-stg/.+'; prev="$DEV" ;;
  "$PROD")  pat='^(feature|fix|hotfix)/.+';     prev="$STG" ;;
  *)
    prev=""; custom=0
    IFS=',' read -r -a variants <<< "${CUSTOM_ENV_BRANCHES:-}"
    for variant in "${variants[@]}"; do
      [ -n "$variant" ] || continue
      name=${variant%%:*}; parent=${variant#*:}
      [ "$tgt" = "${NS}${name}" ] || continue
      custom=1
      case "$parent" in production) prev=$PROD;; development) prev=$DEV;; staging) prev=$STG;; *) fail "parent environment tidak dikenal: $parent";; esac
      break
    done
    if [ "$custom" -eq 0 ]; then echo "target bukan cabang environment: $tgt; dilewati"; exit 0; fi
    git rev-parse -q --verify "origin/$tgt" >/dev/null || fail "origin/$tgt tidak ada; fetch dulu"
    pat='^.+$' ;;

esac
if [ -n "$NS" ] && [[ "$src" != "$NS"* ]]; then fail "sumber wajib berawalan namespace $NS"; fi
[[ "${src#"$NS"}" =~ $pat ]] || fail "sumber '$src' tidak sesuai penamaan untuk target '$tgt' (pola: $pat)"

if [ -n "$prev" ] && [ "$rc" -eq 0 ]; then
  git rev-parse -q --verify "origin/$prev" >/dev/null || { fail "origin/$prev tidak ada; fetch dulu"; prev=""; }
fi
if [ -n "$prev" ] && [ "$rc" -eq 0 ]; then
  # commit di sumber yang belum ada di target, yang patch-nya setara dengan commit di cabang sebelumnya
  eq="$(git cherry "origin/$prev" HEAD "origin/$tgt" 2>/dev/null | sed -n 's/^- //p')"
  for c in $(git rev-list --no-merges --reverse "origin/$tgt..HEAD"); do
    grep -qx "$c" <<<"$eq" && continue
    ok=0
    for x in $c $(git log -1 --format=%B "$c" | sed -nE 's/^\(cherry picked from commit ([0-9a-f]{7,40})\)$/\1/p'); do
      if git cat-file -e "$x^{commit}" 2>/dev/null && git merge-base --is-ancestor "$x" "origin/$prev" 2>/dev/null; then ok=1; break; fi
      if [ -n "$(git log "origin/$prev" -1 --format=%H -F --grep="(cherry picked from commit $x" 2>/dev/null)" ]; then ok=1; break; fi
    done
    [ "$ok" -eq 1 ] || fail "commit $(git log -1 --format='%h %s' "$c") belum ada di $prev (promosikan ke $prev dulu; cherry-pick pakai -x)"
  done
fi
[ "$rc" -eq 0 ] && echo "gerbang promosi lulus: $src -> $tgt"
exit "$rc"
