#!/usr/bin/env bash
# Instalasi skill lean-engineering ke sebuah proyek (Linux, macOS, Git Bash/WSL).
# Pakai:
#   curl -fsSL https://raw.githubusercontent.com/semanggilab/skill-lean/refs/heads/main/install.sh | bash
#   curl -fsSL .../install.sh | bash -s -- --dir <project> [--yes] [--claude|--no-claude] [--kilo|--no-kilo] [--no-prepare] [--no-install] [--force]
# Env: SKILL_LEAN_REPO (default semanggilab/skill-lean), SKILL_LEAN_REF (default main),
#      SKILL_LEAN_SOURCE=<dir> memakai dist lokal yang sudah dibangun build-dist.sh (tanpa unduhan).
# Pembagian tugas: installer menyalin lean-engineering; 10 skill pendukung, _third-party,
# blocked-resolver, aturan Kilo, dan tautan Claude lainnya dipasang oleh lean-prepare (--skills-from).
# Seluruh isi dibungkus main() yang baru dipanggil di baris terakhir: unduhan terpotong tidak menjalankan apa pun.
main() {
  set -uo pipefail
  trap 'rc=$?; echo "EXIT=$rc"' EXIT

  REPO="${SKILL_LEAN_REPO:-semanggilab/skill-lean}"
  REF="${SKILL_LEAN_REF:-main}"
  SOURCE="${SKILL_LEAN_SOURCE:-}"

  say() { printf '%s\n' "$*"; }
  die() { printf 'error: %s\n' "$*" >&2; exit "${2:-1}"; }
  usage() {
    say 'Pakai: install.sh [--dir <project>] [--yes] [--claude|--no-claude] [--kilo|--no-kilo] [--no-prepare] [--no-install] [--force]'
    say 'Env: SKILL_LEAN_REPO, SKILL_LEAN_REF, SKILL_LEAN_SOURCE=<dir-dist-lokal>'
    exit 0
  }

  DIR=""; YES=0; FORCE=0; WANT_CLAUDE=""; WANT_KILO=""; DO_PREPARE=1; DO_INSTALL=1; PREP_SKIP=""
  while [[ $# -gt 0 ]]; do
    case $1 in
      --dir) [[ $# -ge 2 ]] || die '--dir butuh argumen' 2; DIR=$2; shift 2 ;;
      --dir=*) DIR=${1#*=}; shift ;;
      --yes) YES=1; shift ;;
      --force) FORCE=1; shift ;;
      --claude) WANT_CLAUDE=yes; shift ;;
      --no-claude) WANT_CLAUDE=no; shift ;;
      --kilo) WANT_KILO=yes; shift ;;
      --no-kilo) WANT_KILO=no; shift ;;
      --no-prepare) DO_PREPARE=0; shift ;;
      --no-install) DO_INSTALL=0; shift ;;
      -h|--help) usage ;;
      *) die "opsi tidak dikenal: $1" 2 ;;
    esac
  done

  # Prompt dibaca dari /dev/tty bila stdin bukan tty (kasus curl | bash); tanpa tty: --yes otomatis.
  tty_open=0
  if [[ -t 0 ]]; then
    tty_open=1
  elif { : </dev/tty; } 2>/dev/null; then
    tty_open=1
  fi
  read_answer() { # read_answer <var>
    local v=""
    if [[ -t 0 ]]; then IFS= read -r v || v=""
    else IFS= read -r v </dev/tty || v=""
    fi
    printf -v "$1" '%s' "$v"
  }
  ask_yes() { # ask_yes <pertanyaan> <y|n>; status 0 = ya
    local prompt=$1 def=$2 ans hint
    if [[ $FORCE -eq 1 ]]; then return 0; fi
    if [[ $YES -eq 1 ]]; then [[ $def == y ]]; return; fi
    if [[ $tty_open -eq 0 ]]; then
      say '  (TTY tidak tersedia; melanjutkan dengan --yes otomatis)'
      YES=1
      [[ $def == y ]]; return
    fi
    hint='[Y/n]'; [[ $def == n ]] && hint='[y/N]'
    printf '%s %s ' "$prompt" "$hint" >&2
    local ans; read_answer ans
    case $ans in
      y|Y|ya|yes) return 0 ;;
      '') [[ $def == y ]] ;;
      n|N|tidak) return 1 ;;
      *) die "jawaban tidak dikenal: $ans (y/n)" 2 ;;
    esac
  }

  tmp=""
  trap 'rc=$?; if [[ -n $tmp && -d $tmp ]]; then rm -rf "$tmp"; fi; echo "EXIT=$rc"' EXIT

  if ! command -v python3 >/dev/null 2>&1; then
    say 'python3 tidak ditemukan; langkah prepare dilewati.'
    say '  TODO: pasang Python 3.9+ (mis. apt install python3 | dnf install python3 | brew install python@3 | https://www.python.org/downloads/),'
    say '  lalu jalankan ulang installer untuk menyiapkan LEAN-PROFILE.md. Skill tetap disalin sekarang.'
    DO_PREPARE=0
    PREP_SKIP='python3 tidak ada'
  fi
  if [[ -z $SOURCE ]] && ! command -v tar >/dev/null 2>&1; then
    die 'tar tidak ditemukan; dibutuhkan untuk mengekstrak arsip sumber' 1
  fi

  target=${DIR:-$PWD}
  [[ -d $target ]] || die "folder proyek tidak ada: $target" 1
  target=$(cd "$target" && pwd) || exit 1
  ask_yes "Instal skill lean-engineering ke $target?" y || die 'batal' 0

  if [[ -n $SOURCE ]]; then
    [[ -d $SOURCE ]] || die "SKILL_LEAN_SOURCE bukan folder: $SOURCE" 1
    src=$(cd "$SOURCE" && pwd) || exit 1
    say "sumber: $src (lokal)"
  else
    command -v curl >/dev/null 2>&1 || command -v wget >/dev/null 2>&1 \
      || die 'butuh curl atau wget untuk mengunduh sumber' 1
    tmp=$(mktemp -d) || die 'mktemp gagal' 1
    url="https://codeload.github.com/$REPO/tar.gz/$REF"
    say "unduh: $url"
    if command -v curl >/dev/null 2>&1; then
      curl -fsSL "$url" -o "$tmp/src.tar.gz" || die "gagal unduh (curl): $url" 1
    else
      wget -qO "$tmp/src.tar.gz" "$url" || die "gagal unduh (wget): $url" 1
    fi
    mkdir -p "$tmp/x" || exit 1
    tar -xzf "$tmp/src.tar.gz" -C "$tmp/x" || die 'arsip sumber rusak' 1
    src=""
    for d in "$tmp/x"/*/; do
      if [[ -d "${d}skills" ]]; then src=${d%/}; break; fi
    done
    [[ -n $src ]] || die 'arsip tidak memuat folder skills/' 1
  fi
  [[ -d "$src/skills/lean-engineering" ]] || die 'skills/lean-engineering tidak ada di sumber' 1

  copy_skill_tree() { # copy_skill_tree <src> <dst>; tanpa dist/ dan __pycache__
    mkdir -p "$2" || return 1
    tar -C "$1" --exclude=./dist --exclude=dist --exclude=__pycache__ --exclude='*.pyc' -cf - . \
      | tar -C "$2" -xf -
  }
  tree_files() { # daftar berkas relatif tanpa dist/, __pycache__, *.pyc (portabel GNU dan BSD/macOS)
    (cd "$1" && find . \( -name dist -o -name __pycache__ \) -prune -o \( -type f -o -type l \) ! -name '*.pyc' -print | LC_ALL=C sort)
  }
  same_tree() { # same_tree <a> <b>; 0 = isi sama
    local la lb f
    la=$(tree_files "$1") || return 1
    lb=$(tree_files "$2") || return 1
    [[ $la == "$lb" ]] || return 1
    while IFS= read -r f; do
      [[ -z $f ]] && continue
      cmp -s "$1/$f" "$2/$f" || return 1
    done <<<"$la"
    return 0
  }

  skills_dst="$target/.agents/skills"
  mkdir -p "$skills_dst" || exit 1
  dst_skill="$skills_dst/lean-engineering"
  src_skill="$src/skills/lean-engineering"
  if [[ -e $dst_skill || -L $dst_skill ]]; then
    if same_tree "$src_skill" "$dst_skill"; then
      say 'lean-engineering sudah ada (sama); dilewati'
    elif ask_yes 'lean-engineering sudah ada dan berbeda. Ganti (salinan lama pindah ke .bak-<waktu>)?' n; then
      bak="$dst_skill.bak-$(date +%Y%m%d-%H%M%S)"
      mv "$dst_skill" "$bak" || die 'gagal memindahkan salinan lama' 1
      say "cadangan: $bak"
      copy_skill_tree "$src_skill" "$dst_skill" || die 'gagal menyalin skill' 1
      [[ -e "$dst_skill/dist" ]] && die 'dist ikut tersalin' 1
      say "diganti: $dst_skill"
    else
      say "dipertahankan: $dst_skill (salinan lama)"
    fi
  else
    copy_skill_tree "$src_skill" "$dst_skill" || die 'gagal menyalin skill' 1
    [[ -e "$dst_skill/dist" ]] && die 'dist ikut tersalin' 1
    say "salin: $dst_skill"
  fi

  def_claude=n
  command -v claude >/dev/null 2>&1 && def_claude=y
  [[ -d "$target/.claude" ]] && def_claude=y
  if [[ $WANT_CLAUDE == yes ]]; then do_claude=1
  elif [[ $WANT_CLAUDE == no ]]; then do_claude=0
  elif ask_yes 'Siapkan Claude (tautan .claude/skills)?' "$def_claude"; then do_claude=1
  else do_claude=0; fi
  if [[ $do_claude -eq 1 ]]; then
    link="$target/.claude/skills/lean-engineering"
    mkdir -p "$target/.claude/skills" || exit 1
    if [[ -e $link || -L $link ]]; then
      say 'sudah ada: .claude/skills/lean-engineering'
    elif ln -s ../../.agents/skills/lean-engineering "$link" 2>/dev/null; then
      say 'tautan: .claude/skills/lean-engineering'
    else
      if copy_skill_tree "$dst_skill" "$link"; then
        say 'salinan (symlink gagal): .claude/skills/lean-engineering'
      else
        say 'gagal menautkan .claude/skills/lean-engineering'
      fi
    fi
  fi

  def_kilo=n
  command -v kilo >/dev/null 2>&1 && def_kilo=y
  [[ -d "$target/.kilo" ]] && def_kilo=y
  if [[ $WANT_KILO == yes ]]; then do_kilo=1
  elif [[ $WANT_KILO == no ]]; then do_kilo=0
  elif [[ $DO_PREPARE -eq 1 ]] && ask_yes 'Siapkan Kilo (aturan .kilo, oleh lean-prepare)?' "$def_kilo"; then do_kilo=1
  else do_kilo=0; fi

  rc=0
  if [[ $DO_PREPARE -eq 1 ]]; then
    prep="$dst_skill/scripts/lean-prepare.sh"
    if [[ ! -f $prep ]]; then
      say "TODO: $prep tidak ada; jalankan prepare manual."
      exit 3
    fi
    prep_args=("$target" --skills-from "$src/skills")
    [[ $YES -eq 1 || $FORCE -eq 1 ]] && prep_args+=(--yes)
    [[ $DO_INSTALL -eq 0 ]] && prep_args+=(--no-install)
    [[ $do_claude -eq 0 ]] && prep_args+=(--no-claude)
    [[ $do_kilo -eq 0 ]] && prep_args+=(--no-kilo)
    say "prepare: bash $prep ${prep_args[*]}"
    if { : </dev/tty; } 2>/dev/null; then
      bash "$prep" "${prep_args[@]}" </dev/tty || rc=$?
    else
      bash "$prep" "${prep_args[@]}" </dev/null || rc=$?
    fi
    if [[ $rc -ne 0 ]]; then say "prepare gagal (kode $rc)"; fi
  else
    say "prepare dilewati: ${PREP_SKIP:---no-prepare}"
  fi

  say ''
  say 'Ringkasan:'
  say "  proyek : $target"
  say "  skill  : .agents/skills/lean-engineering"
  say "  claude : $([[ $do_claude -eq 1 ]] && echo ya || echo tidak)"
  if [[ $DO_PREPARE -eq 1 ]]; then
    say "  kilo   : $([[ $do_kilo -eq 1 ]] && echo ya || echo tidak)"
    say '  10 skill pendukung + _third-party + blocked-resolver: oleh lean-prepare'
    say "  prepare: $([[ $rc -eq 0 ]] && echo selesai || echo "gagal (kode $rc)")"
  else
    say '  prepare: dilewati'
  fi
  [[ $DO_INSTALL -eq 0 ]] && say '  install alat: dilewati (--no-install)'
  exit $rc
}

main "$@"
