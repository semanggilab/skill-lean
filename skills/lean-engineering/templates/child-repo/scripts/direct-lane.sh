#!/usr/bin/env bash
# Jalur langsung ke produksi untuk perubahan alat/CI/config/skrip/docs (CICD.md bagian 6).
# Dipakai CI GitLab pada MR yang diberi label `direct`; melewati gerbang promosi.
#   scripts/direct-lane.sh check   : tolak bila diff menyentuh berkas di luar allowlist, atau memuat commit kode produk
#   scripts/direct-lane.sh merge   : (job manual) gabungkan sumber MR ke produksi dengan merge commit (tanpa squash),
#                                    lalu samakan develop dan staging dengan produksi (fast-forward saja)
# Variabel: PROD_BRANCH (default master); DIRECT_LANE_PATHS (regex allowlist, default di bawah);
#   DIRECT_LANE_USERS (daftar login GitLab dipisah koma yang boleh menjalankan merge; wajib);
#   DIRECT_LANE_KEY (variabel tipe file berisi kunci privat deploy key dengan hak push; hanya untuk `merge`,
#   dan hanya diterima job di environment direct-lane); CI_* dari GitLab.
# Mencetak EXIT=<n> di baris terakhir.
set -uo pipefail
trap 'rc=$?; echo "EXIT=$rc"' EXIT
mode="${1:-}"; PROD="${BRANCH_NS:-}${PROD_BRANCH:-master}"
case "$mode" in check|merge) ;; *) echo "mode tidak dikenal: $mode" >&2; exit 64;; esac
ALLOW="${DIRECT_LANE_PATHS:-^(\.gitlab-ci\.yml|\.github/.*|\.githooks/.*|\.gitignore|\.gitattributes|scripts/.*|docs/.*|[^/]+\.md)$}"
rc=0; fail() { echo "GAGAL: $*" >&2; rc=1; }
src="${CI_MERGE_REQUEST_SOURCE_BRANCH_NAME:?hanya jalan pada pipeline MR}"; tgt="${CI_MERGE_REQUEST_TARGET_BRANCH_NAME:-}"
[ "$tgt" = "$PROD" ] || fail "label direct hanya sah untuk MR ke $PROD (target: $tgt)"
git rev-parse -q --verify "origin/$PROD" >/dev/null || fail "origin/$PROD tidak ada"

if [ "$rc" -eq 0 ]; then
  bad="$(git diff --name-only "origin/$PROD...HEAD" | grep -Ev "$ALLOW" || true)"
  [ -z "$bad" ] || fail "berkas di luar allowlist jalur langsung (kode produk wajib lewat develop -> staging -> $PROD):
$bad"
fi

if [ "$rc" -eq 0 ] && [ "$mode" = "merge" ]; then
  case ",${DIRECT_LANE_USERS:-}," in *",${GITLAB_USER_LOGIN:-?},"*) ;; *) fail "pengguna '${GITLAB_USER_LOGIN:-?}' tidak ada di DIRECT_LANE_USERS" ;; esac
  [ -s "${DIRECT_LANE_KEY:-}" ] || fail "DIRECT_LANE_KEY (file kunci deploy key) kosong"
fi
if [ "$rc" -eq 0 ] && [ "$mode" = "merge" ]; then
  host="${CI_SERVER_HOST:?}"; chmod 600 "$DIRECT_LANE_KEY"
  export GIT_SSH_COMMAND="ssh -i $DIRECT_LANE_KEY -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new"
  git remote set-url origin "git@${host}:${CI_PROJECT_PATH}.git"
  git config user.name "direct-lane"; git config user.email "direct-lane@noreply.${host}"
  git checkout -q -B "$PROD" "origin/$PROD"
  git merge --no-ff -q -m "Merge $src ke $PROD (jalur langsung, MR !${CI_MERGE_REQUEST_IID:-?}, oleh ${GITLAB_USER_LOGIN})

Direct-Lane: !${CI_MERGE_REQUEST_IID:-?}" "$CI_COMMIT_SHA" || fail "merge gagal (konflik); rebase sumber di atas $PROD"
  if [ "$rc" -eq 0 ]; then
    git push origin "HEAD:refs/heads/$PROD" || fail "push $PROD ditolak (proteksi atau token tanpa hak push)"
  fi
  if [ "$rc" -eq 0 ]; then
    for br in "${BRANCH_NS:-}${DEV_BRANCH:-develop}" "${BRANCH_NS:-}${STG_BRANCH:-staging}"; do
      if git rev-parse -q --verify "origin/$br" >/dev/null; then
        git merge-base --is-ancestor "origin/$br" HEAD || { fail "$br bukan ancestor $PROD; samakan manual"; continue; }
        git push origin "HEAD:refs/heads/$br" || fail "push $br ditolak"
      fi
    done
  fi
fi
[ "$rc" -eq 0 ] && echo "jalur langsung ($mode) lulus: $src -> $PROD"
exit "$rc"
