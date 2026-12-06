#!/usr/bin/env bash
# Bangun folder distribusi skill lean-engineering untuk repo publikasi.
# Pakai: build-dist.sh [--skills-from <dir>] [--force] <out_dir>
# Hasil: <out>/install.sh install.ps1 README.md skills/{lean-engineering,<10 skill>,_third-party}
set -uo pipefail
trap 'rc=$?; echo "EXIT=$rc"' EXIT

skill=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
RELATED=(test-driven-development systematic-debugging verification-before-completion
  requesting-code-review security-and-hardening doubt-driven-development
  code-review-and-quality grill-with-docs grilling domain-modeling)

out=""; from=""; force=0
while [[ $# -gt 0 ]]; do
  case $1 in
    --skills-from) [[ $# -ge 2 ]] || { echo 'error: --skills-from butuh argumen' >&2; exit 2; }; from=$2; shift 2 ;;
    --skills-from=*) from=${1#*=}; shift ;;
    --force) force=1; shift ;;
    -h|--help) echo 'Pakai: build-dist.sh [--skills-from <dir>] [--force] <out_dir>'; exit 0 ;;
    -*) echo "error: opsi tidak dikenal: $1" >&2; exit 2 ;;
    *) [[ -z $out ]] || { echo 'error: out_dir hanya satu' >&2; exit 2; }; out=$1; shift ;;
  esac
done
[[ -n $out ]] || { echo 'error: sebutkan <out_dir>' >&2; exit 2; }
base=$from
[[ -n $base ]] || base=$(cd -- "$skill/.." && pwd)
[[ -d $base ]] || { echo "error: folder sumber skill tidak ada: $base" >&2; exit 1; }

missing=()
for name in "${RELATED[@]}"; do [[ -d "$base/$name" ]] || missing+=("$name"); done
if (( ${#missing[@]} > 0 )); then
  echo "error: skill tidak ditemukan di $base: ${missing[*]}" >&2
  exit 1
fi
[[ -d "$base/_third-party" ]] || { echo "error: _third-party tidak ditemukan di $base" >&2; exit 1; }
for f in dist/install.sh dist/install.ps1 dist/README.md; do
  [[ -f "$skill/$f" ]] || { echo "error: $f belum ada di skill" >&2; exit 1; }
done

MARK=.skill-lean-dist
if [[ -e $out ]]; then
  if [[ -n $(ls -A "$out" 2>/dev/null) ]]; then
    if [[ $force -eq 0 ]]; then
      echo "error: tujuan tidak kosong: $out (--force hanya mengganti hasil build-dist sebelumnya)" >&2; exit 1
    fi
    [[ -f "$out/$MARK" ]] || { echo "error: $out bukan hasil build-dist (tidak ada $MARK); tidak dihapus" >&2; exit 1; }
  fi
fi
parent=$(cd -- "$(dirname -- "$out")" 2>/dev/null && pwd) || { echo "error: folder induk tidak ada: $out" >&2; exit 1; }
stage=$(mktemp -d "$parent/.build-dist.XXXXXX") || exit 1
trap 'rc=$?; [[ -n ${stage:-} && -d $stage ]] && rm -rf -- "$stage"; echo "EXIT=$rc"' EXIT

copy_tree() { # copy_tree <src> <dst>; tanpa dist/, cache Python, cadangan, dan berkas OS
  mkdir -p "$2" || return 1
  tar -C "$1" --exclude=./dist --exclude=__pycache__ --exclude='*.pyc' --exclude='*.bak' \
    --exclude='*.bak-*' --exclude='.DS_Store' -cf - . | tar -C "$2" -xf -
}

copy_tree "$skill" "$stage/skills/lean-engineering" || exit 1
[[ ! -e "$stage/skills/lean-engineering/dist" ]] || { echo 'error: dist ikut tersalin' >&2; exit 1; }
for name in "${RELATED[@]}" _third-party; do
  copy_tree "$base/$name" "$stage/skills/$name" || exit 1
done
cp "$skill/dist/install.sh" "$skill/dist/install.ps1" "$skill/dist/README.md" "$stage/" || exit 1
: > "$stage/$MARK"
leftover=$(find "$stage" \( -name __pycache__ -o -name '*.pyc' -o -name '*.bak' -o -name '*.bak-*' \) -print)
[[ -z $leftover ]] || { echo "error: berkas terlarang ikut: $leftover" >&2; exit 1; }
if [[ -e $out ]]; then rm -rf -- "$out" || exit 1; fi
mv -- "$stage" "$out" || exit 1
stage=""

echo "dist siap: $out"
echo "  install.sh  install.ps1  README.md"
echo "  skills/ : lean-engineering + ${#RELATED[@]} skill + _third-party (sumber: $base)"
exit 0
