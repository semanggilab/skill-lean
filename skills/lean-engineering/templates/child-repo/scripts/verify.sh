#!/usr/bin/env bash
set -uo pipefail
trap 'rc=$?; echo "diperiksa=$checked dilewati=$skipped"; echo "EXIT=$rc"' EXIT
checked=0; skipped=0
skip() { echo "DILEWATI: $*"; skipped=$((skipped+1)); [ "${VERIFY_STRICT:-0}" != 1 ] || rc=1; }
check() { checked=$((checked+1)); "$@" || rc=1; }
mode=${1:-}; rc=0
root=$(git rev-parse --show-toplevel) || exit 1
cd "$root" || exit 1
case "$mode" in
 fast|affected|full)
  case "$mode" in fast) cmd=${VERIFY_FAST_CMD:-};; affected) cmd=${VERIFY_AFFECTED_CMD:-};; full) cmd=${VERIFY_FULL_CMD:-};; esac
  [ -n "$cmd" ] || { echo "$mode belum dikonfigurasi" >&2; exit 2; }
  check bash -c "$cmd"; exit "$rc";;
 commit) git diff --cached --check || rc=1; args=(--cached);;
 ci) base=${VERIFY_BASE:-${CI_MERGE_REQUEST_TARGET_BRANCH_NAME:+origin/$CI_MERGE_REQUEST_TARGET_BRANCH_NAME}}; base=${base:-${GITHUB_BASE_REF:+origin/$GITHUB_BASE_REF}}; base=${base:-$(git rev-parse -q --verify HEAD~1 || git hash-object -t tree /dev/null)}
  git rev-parse --verify "$base" >/dev/null 2>&1 || { echo "basis CI tidak ada: $base" >&2; exit 2; }
  git diff --check "$base" HEAD || rc=1; args=("$base" HEAD);;
 *) echo 'usage: verify.sh {commit|ci|fast|affected|full}' >&2; exit 64;;
esac
node=(); dartfiles=(); phpfiles=(); rustfiles=(); gofiles=(); pyfiles=(); javafiles=()
shfiles=(); yamlfiles=(); jsonfiles=(); tomlfiles=()
while IFS= read -r -d '' file; do
 [ -f "$file" ] || continue
 case "$file" in
  *.js|*.jsx|*.ts|*.tsx|*.vue|*.mjs|*.cjs) node+=("$file");;  # termasuk React dan Nuxt/Vue
  *.dart) dartfiles+=("$file");;
  *.php) phpfiles+=("$file");;
  *.rs) rustfiles+=("$file");;
  *.go) gofiles+=("$file");;
  *.py) pyfiles+=("$file");;
  *.java) javafiles+=("$file");;
  *.sh|*.bash) shfiles+=("$file");;
  *.yml|*.yaml) yamlfiles+=("$file");;
  *.json) jsonfiles+=("$file");;
  *.toml) tomlfiles+=("$file");;
  *) # skrip tanpa ekstensi (mis. hook): kenali dari shebang
   [[ ${file##*/} == *.* ]] || ! head -n 1 "$file" 2>/dev/null | grep -Eq '^#!.*[/ ](ba)?sh([[:space:]]|$)' || shfiles+=("$file");;
 esac
done < <(git diff ${args[@]+"${args[@]}"} --name-only --diff-filter=ACMR -z)
if ((${#node[@]})); then
 if [ -f pnpm-lock.yaml ]; then runner=(pnpm exec); elif [ -f yarn.lock ]; then runner=(yarn); else runner=(npx --no-install); fi
 for tool in eslint prettier; do
  if [ -x "node_modules/.bin/$tool" ] && command -v "${runner[0]}" >/dev/null 2>&1; then
   opts=(); [ "$tool" != prettier ] || opts=(--check)
   check ${runner[@]+"${runner[@]}"} "$tool" ${opts[@]+"${opts[@]}"} ${node[@]+"${node[@]}"} || rc=1
  else skip "$tool lokal atau runner tidak tersedia"; fi
 done
fi
if ((${#dartfiles[@]})); then
 if command -v dart >/dev/null 2>&1; then
  check dart format --output=none --set-exit-if-changed ${dartfiles[@]+"${dartfiles[@]}"} || rc=1
  if [ -f pubspec.yaml ] && grep -Eq '^[[:space:]]*sdk:[[:space:]]*flutter([[:space:]]|$)' pubspec.yaml; then
   if command -v flutter >/dev/null 2>&1; then check flutter analyze ${dartfiles[@]+"${dartfiles[@]}"} || rc=1; else skip 'flutter tidak tersedia'; fi
  else check dart analyze ${dartfiles[@]+"${dartfiles[@]}"} || rc=1; fi
 else skip 'dart tidak tersedia'; fi
fi
if ((${#phpfiles[@]})); then
 if command -v php >/dev/null 2>&1; then for f in ${phpfiles[@]+"${phpfiles[@]}"}; do check php -l "$f" || rc=1; done; else skip 'php tidak tersedia'; fi
 if [ -x vendor/bin/php-cs-fixer ]; then check vendor/bin/php-cs-fixer fix --dry-run --diff -- ${phpfiles[@]+"${phpfiles[@]}"} || rc=1
 elif [ -x vendor/bin/phpcs ]; then check vendor/bin/phpcs ${phpfiles[@]+"${phpfiles[@]}"} || rc=1
 else skip 'php-cs-fixer/phpcs tidak tersedia'; fi
fi
if ((${#rustfiles[@]})); then
 if command -v rustfmt >/dev/null 2>&1; then
  edition=$(sed -nE 's/^[[:space:]]*edition[[:space:]]*=[[:space:]]*"([0-9]+)".*/\1/p' Cargo.toml 2>/dev/null | head -n 1)
  if [ -n "$edition" ]; then check rustfmt --check --edition "$edition" ${rustfiles[@]+"${rustfiles[@]}"} || rc=1; else skip 'edition Cargo.toml tidak ditemukan'; fi
 else skip 'rustfmt tidak tersedia'; fi
fi
if ((${#gofiles[@]})); then
 if command -v gofmt >/dev/null 2>&1; then
  check bash -c 'out=$(gofmt -l "$@") || exit 1; [ -z "$out" ] || { printf "perlu gofmt:\n%s\n" "$out"; exit 1; }' _ ${gofiles[@]+"${gofiles[@]}"} || rc=1
 else skip 'gofmt tidak tersedia'; fi
 if [ "$mode" = ci ]; then
  if command -v go >/dev/null 2>&1; then
   declare -A go_seen=()
   for f in "${gofiles[@]}"; do
    dir=$(dirname "$root/$f"); mod=$dir
    while [ "$mod" != "$root" ] && [ ! -f "$mod/go.mod" ]; do mod=$(dirname "$mod"); done
    if [ ! -f "$mod/go.mod" ]; then skip "go.mod tidak ditemukan untuk $f"; continue; fi
    pkg=.; [ "$dir" = "$mod" ] || pkg="./${dir#"$mod"/}"
    key="$mod/$pkg"; [ -z "${go_seen[$key]+x}" ] || continue
    go_seen[$key]=1
    check bash -c 'cd "$1" && go vet "$2"' _ "$mod" "$pkg"
   done
  else skip 'go tidak tersedia untuk go vet'; fi
 fi
fi
if ((${#pyfiles[@]})); then
 if command -v python3 >/dev/null 2>&1; then
  check python3 -c 'import ast,sys
for f in sys.argv[1:]: ast.parse(open(f,"rb").read(),f)' ${pyfiles[@]+"${pyfiles[@]}"} || rc=1
 else skip 'python3 tidak tersedia'; fi
 if command -v ruff >/dev/null 2>&1; then
  check ruff check ${pyfiles[@]+"${pyfiles[@]}"} || rc=1
  check ruff format --check ${pyfiles[@]+"${pyfiles[@]}"} || rc=1
 else skip 'ruff tidak tersedia'; fi
fi
if ((${#javafiles[@]})); then
 if command -v google-java-format >/dev/null 2>&1; then check google-java-format --dry-run --set-exit-if-changed ${javafiles[@]+"${javafiles[@]}"} || rc=1
 else skip 'google-java-format tidak tersedia (kompilasi Java ada di mode fast/full)'; fi
fi
# Berkas umum (skrip, konfigurasi): hanya sintaks, tanpa pemeriksaan berat.
if ((${#shfiles[@]})); then
 for f in ${shfiles[@]+"${shfiles[@]}"}; do check bash -n "$f" || rc=1; done
 if command -v shellcheck >/dev/null 2>&1; then check shellcheck -S error ${shfiles[@]+"${shfiles[@]}"} || rc=1; else skip 'shellcheck tidak tersedia'; fi
fi
if ((${#jsonfiles[@]} + ${#tomlfiles[@]} + ${#yamlfiles[@]})); then
 if command -v python3 >/dev/null 2>&1; then
  ((${#jsonfiles[@]})) && { check python3 -c 'import json,sys
for f in sys.argv[1:]: json.load(open(f,"rb"))' ${jsonfiles[@]+"${jsonfiles[@]}"} || rc=1; }
  if ((${#tomlfiles[@]})); then
   if python3 -c 'import tomllib' 2>/dev/null; then check python3 -c 'import tomllib,sys
for f in sys.argv[1:]: tomllib.load(open(f,"rb"))' ${tomlfiles[@]+"${tomlfiles[@]}"} || rc=1
   else skip 'tomllib tidak tersedia (python < 3.11)'; fi
  fi
  if ((${#yamlfiles[@]})); then
   if python3 -c 'import yaml' 2>/dev/null; then check python3 -c 'import yaml,sys
for f in sys.argv[1:]: list(yaml.safe_load_all(open(f,"rb")))' ${yamlfiles[@]+"${yamlfiles[@]}"} || rc=1
   else skip 'modul python yaml tidak tersedia'; fi
  fi
 else skip 'python3 tidak tersedia (cek JSON/TOML/YAML)'; fi
fi
if [ "$mode" = commit ] && [ -n "${VERIFY_COMMIT_EXTRA:-}" ]; then check bash -c "$VERIFY_COMMIT_EXTRA"; fi
exit "$rc"
