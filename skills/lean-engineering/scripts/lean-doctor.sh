#!/usr/bin/env bash
set -uo pipefail
trap 'rc=$?; echo "EXIT=$rc"' EXIT
root=${1:-.}; rc=0
[ -d "$root" ] || { echo 'MISSING: root' >&2; exit 1; }
root=$(cd "$root" && pwd)
for f in AGENTS.md .agents/skills/lean-engineering/SKILL.md; do
 if [ -f "$root/$f" ]; then echo "ada: $f"; else echo "MISSING: $f"; rc=1; fi
done
for f in CLAUDE.md LEAN-PROFILE.md openspec .codex .kilo kilo.json .claude/skills/lean-engineering; do
 if [ -e "$root/$f" ]; then echo "ada: $f"; else echo "WARN: $f tidak tersedia"; fi
done
gt=graphity
[ -f "$root/LEAN-PROFILE.md" ] && gt=$(sed -nE 's/^graph_tool:[[:space:]]*([a-z]+).*/\1/p' "$root/LEAN-PROFILE.md" | head -1)
gt=${gt:-graphity}
if [ "$gt" = graphify ]; then gscripts='scripts/graph-update.sh scripts/graph-query.sh'; else gscripts='scripts/graphity-ingest.sh scripts/graphity-query.sh'; fi
for f in $gscripts; do
 if [ -e "$root/$f" ]; then echo "ada: $f"; else echo "WARN: $f tidak tersedia (graph_tool=$gt)"; fi
done
extra=graphity-mcp; [ "$gt" = graphify ] && extra=
for tool in openspec "$gt" $extra gh glab; do if command -v "$tool" >/dev/null 2>&1; then echo "$tool: $(command -v "$tool")"; else echo "WARN: $tool tidak ditemukan"; fi; done
if [ -f "$root/.gitmodules" ]; then git -C "$root" submodule status || echo 'WARN: status submodule gagal'; fi
repos=()
if [ -f "$root/LEAN-PROFILE.md" ]; then
 while IFS= read -r line; do [ -z "$line" ] || repos+=("$root/$line"); done < <(sed -nE 's/^[[:space:]]*(-[[:space:]]*)?path:[[:space:]]*([^#[:space:]]+).*/\2/p' "$root/LEAN-PROFILE.md" | tr -d "'\"")
fi
if [ "${#repos[@]}" -eq 0 ] && [ -f "$root/.gitmodules" ]; then
 while IFS= read -r line; do repos+=("$root/$line"); done < <(git config -f "$root/.gitmodules" --get-regexp '^submodule\..*\.path$' | cut -d ' ' -f2-)
fi
if [ "${#repos[@]}" -eq 0 ]; then
 while IFS= read -r -d '' marker; do repos+=("${marker%/.git}"); done < <(find "$root" -mindepth 2 -maxdepth 4 -name .git -print0)
fi
for repo in ${repos[@]+"${repos[@]}"}; do
 echo "repo: $repo"
 if ! git -C "$repo" rev-parse --git-dir >/dev/null 2>&1; then echo 'WARN: repo belum di-checkout'; continue; fi
 for f in AGENTS.md CLAUDE.md docs/GIT_WORKFLOW.md scripts/verify.sh; do [ ! -f "$repo/$f" ] || echo "  ada: $f"; done
 if [ -f "$repo/docs/GIT_WORKFLOW.md" ]; then
  grep -E 'cabang_environment:|^[[:space:]]*(develop|staging|produksi|approval|push_checks):.*TBD' "$repo/docs/GIT_WORKFLOW.md" || :
 fi
 echo "  hooksPath: $(git -C "$repo" config --get core.hooksPath || echo default)"
 rel=${repo#"$root"/}
 if [ -f "$root/.gitmodules" ] && git config -f "$root/.gitmodules" --get-regexp '^submodule\..*\.path$' | cut -d ' ' -f2- | grep -qxF "$rel"; then echo '  link: submodule (gitlink)'; else echo '  link: independent (tanpa gitlink)'; fi
done
exit "$rc"
