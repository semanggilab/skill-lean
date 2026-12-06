#!/usr/bin/env bash
set -uo pipefail
trap 'rc=$?; echo "EXIT=$rc"' EXIT
repo=${1:-}; shift || :
apply=0; hooks=0; force=0; direct=0; mode=full
while [ "$#" -gt 0 ]; do
 case "$1" in
 --apply) apply=1;; --hooks) hooks=1;; --force-hooks) force=1;; --direct-lane) direct=1;;
 --mode) shift; mode=${1:-};; *) echo "argumen tidak dikenal: $1" >&2; exit 64;; esac
 shift
done
case "$mode" in full|process-only) ;; *) echo 'mode harus full atau process-only' >&2; exit 64;; esac
[ -d "$repo" ] && git -C "$repo" rev-parse --git-dir >/dev/null 2>&1 || { echo 'repo tidak ditemukan' >&2; exit 1; }
# Root workspace: folder ber-LEAN-PROFILE.md terdekat di atas repo; root tidak harus repo git atau superproject.
root=""; d=$(cd "$repo/.." && pwd)
while [ -n "$d" ]; do [ -f "$d/LEAN-PROFILE.md" ] && { root=$d; break; }; [ "$d" = / ] && break; d=$(dirname "$d"); done
[ -n "$root" ] || root=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
if [ -f "$root/LEAN-PROFILE.md" ] && python3 - "$root/LEAN-PROFILE.md" "$repo" <<'PY'
import sys, re, os
text=open(sys.argv[1]).read(); repo=os.path.realpath(sys.argv[2]); root=os.path.dirname(os.path.realpath(sys.argv[1]))
for block in re.split(r'(?m)^\s*-\s+path:\s*',text)[1:]:
 lines=block.splitlines(); path=lines[0].strip().strip('"\'')
 if os.path.realpath(os.path.join(root,path))==repo and re.search(r'(?m)^\s+adopt:\s*none\s*(?:#.*)?$',block): sys.exit(0)
sys.exit(1)
PY
then echo 'adopt: none melarang adopsi' >&2; exit 1; fi
existing_hooks=$(git -C "$repo" config --get core.hooksPath || :)
if [ "$mode" = full ] && [ "$hooks" -eq 1 ] && [ -n "$existing_hooks" ] && [ "$existing_hooks" != .githooks ] && [ "$force" -ne 1 ]; then
 echo 'hooksPath sudah terisi; panggil scripts/verify.sh commit dari hook yang ada, atau gunakan --force-hooks' >&2; exit 1
fi
remote=$(git -C "$repo" remote get-url origin 2>/dev/null | sed -E 's#(://)[^/@]*@#\1#' || :)
platform=TBD
case "$remote" in *github*) platform=github;; *gitlab*) platform=gitlab;; esac
[ "$platform" != TBD ] || echo 'Platform CI: TBD; templat CI tidak disalin.'
base=$(cd "$(dirname "$0")/../templates/child-repo" && pwd)
while IFS= read -r -d '' source; do
 rel=${source#"$base"/}; target=$repo/$rel
 if [ "$mode" = process-only ] && [ "$rel" != docs/GIT_WORKFLOW.md ]; then continue; fi
 case "$rel" in .gitlab-ci.yml) [ "$platform" = gitlab ] || continue;; .github/workflows/*) [ "$platform" = github ] || continue;; scripts/direct-lane.sh) [ "$direct" -eq 1 ] || continue;; .githooks/*) [ "$hooks" -eq 1 ] || continue;; esac
 if [ -e "$target" ]; then echo "sudah ada, dilewati: $rel"; continue; fi
 echo "akan disalin: $rel"
 if [ "$apply" -eq 1 ]; then [ "$rel" != docs/GIT_WORKFLOW.md ] || new_workflow=1; mkdir -p "$(dirname "$target")" && cp -p "$source" "$target" || exit 1; fi
done < <(find "$base" -type f -print0)
if [ "$apply" -eq 1 ] && [ "$mode" = full ] && [ "$hooks" -eq 1 ]; then git -C "$repo" config core.hooksPath .githooks || exit 1; fi
if [ "$apply" -eq 1 ] && [ "${new_workflow:-0}" -eq 1 ]; then
 branches=$(git -C "$repo" for-each-ref --format='%(refname:short)' refs/remotes/origin | paste -sd, -)
 ci=TBD; [ "$mode" != full ] || case "$platform" in gitlab) ci=.gitlab-ci.yml;; github) ci=.github/workflows/promotion-gate.yml;; esac
 python3 - "$repo/docs/GIT_WORKFLOW.md" "${remote:-TBD}" "$branches" "$platform" "$ci" <<'PY'
import sys
from pathlib import Path
p=Path(sys.argv[1]); s=p.read_text()
for k,v in zip(('remote','remote_branches','platform','ci'),sys.argv[2:]): s=s.replace(k+': TBD',k+': '+(v or 'TBD'),1)
p.write_text(s)
PY
fi
if [ "$apply" -eq 1 ]; then git -C "$repo" remote -v | sed -E 's#(://)[^/@]*@#\1#g'; git -C "$repo" branch -r; fi
