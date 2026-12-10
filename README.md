# skill-lean

Paket instalasi skill [lean-engineering](skills/lean-engineering/SKILL.md) + 10 skill pendukung (MIT) untuk satu workspace proyek. Satu perintah: salin skill ke `.agents/skills/`, tautkan harness, lalu siapkan `LEAN-PROFILE.md` via `lean-prepare`.

## Instalasi

Linux / macOS / Git Bash / WSL:

```bash
curl -fsSL https://raw.githubusercontent.com/semanggilab/skill-lean/refs/heads/main/install.sh | bash
```

Dengan opsi:

```bash
curl -fsSL https://raw.githubusercontent.com/semanggilab/skill-lean/refs/heads/main/install.sh | bash -s -- --dir ~/proyek --yes
```

Windows PowerShell 5.1+ / pwsh 7 (tanpa bash):

```powershell
irm https://raw.githubusercontent.com/semanggilab/skill-lean/refs/heads/main/install.ps1 | iex
```

Dengan opsi (bentuk `iex` tidak bisa membawa parameter; pakai scriptblock):

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/semanggilab/skill-lean/refs/heads/main/install.ps1))) -Dir C:\proyek -Yes
```

Prasyarat: `bash`, `tar`, `python3` (di Windows: PowerShell + Python 3.9+). Bila `python3`/`python` tidak ada, skill tetap disalin, prepare dilewati dengan TODO; pasang Python lalu jalankan ulang.

## Yang dipasang, di mana

```
<proyek>/.agents/skills/lean-engineering/   skill utama (wajib; installer)
<proyek>/.agents/skills/<10 skill>/         skill pendukung (oleh lean-prepare)
<proyek>/.agents/skills/_third-party/       lisensi MIT + README (oleh lean-prepare)
<proyek>/.agents/skills/blocked-resolver/   dibuat dari templat (oleh lean-prepare)
<proyek>/.claude/skills/<nama> -> ../../.agents/skills/<nama>   tautan (opsional)
<proyek>/.kilo/rules/<slug>-workspace.md    aturan Kilo (opsional; oleh lean-prepare)
<proyek>/LEAN-PROFILE.md, AGENTS.md/CLAUDE.md bagian Lean, scripts/graph-*.sh (oleh lean-prepare)
```

Kilo membaca `.agents/skills/` langsung; tidak perlu tautan.

## Opsi

| Opsi install.sh | install.ps1 | Arti |
|---|---|---|
| `--dir <project>` | `-Dir <project>` | Folder proyek tujuan (default: folder sekarang; dikonfirmasi) |
| `--yes` | `-Yes` | Terima semua default tanpa bertanya |
| `--force` | `-Force` | Ya untuk semua prompt (skill lama yang berbeda dipindah ke `.bak-<waktu>`) |
| `--claude` / `--no-claude` | `-Claude` / `-NoClaude` | Paksa buat / lewati tautan Claude (default: ya bila `claude` CLI atau `.claude/` ada) |
| `--kilo` / `--no-kilo` | `-Kilo` / `-NoKilo` | Paksi / lewati aturan Kilo (default: ya bila `kilo` CLI atau `.kilo/` ada) |
| `--no-prepare` | `-NoPrepare` | Hanya salin skill; tanpa LEAN-PROFILE/skill pendukung |
| `--no-install` | `-NoInstall` | Prepare jalan, tapi tanpa tawaran pasang alat (gum, graphity/graphify, gh/glab) |

Tanpa TTY (mis. `curl | bash` di pipeline), prompt dibaca dari `/dev/tty` bila ada; bila tidak ada, installer melanjutkan dengan `--yes` otomatis dan memberi tahu.

## Variabel lingkungan

| Variabel | Default | Arti |
|---|---|---|
| `SKILL_LEAN_REPO` | `semanggilab/skill-lean` | Repo sumber tarball/zip |
| `SKILL_LEAN_REF` | `main` | Ref (branch/tag/commit) |
| `SKILL_LEAN_SOURCE` | — | Folder dist lokal (hasil `build-dist.sh`); tanpa unduhan. Berguna untuk tes/offline |

## Menjalankan ulang

Aman dan idempoten: skill yang sama dilewati, berkas yang sudah ada tidak ditimpa tanpa konfirmasi; skill lama yang berbeda ditanya (default tidak) dan dibuat cadangan `.bak-<waktu>` sebelum diganti.

## Skill pihak ketiga

10 skill pendukung disalin dari repo pihak ketiga berlisensi MIT; daftar sumber dan commit ada di [skills/_third-party/README.md](skills/_third-party/README.md) beserta lisensinya.

## Uninstall

Hapus manual di folder proyek:

```bash
rm -rf .agents/skills/lean-engineering .agents/skills/blocked-resolver \
       .agents/skills/{test-driven-development,systematic-debugging,verification-before-completion,requesting-code-review,security-and-hardening,doubt-driven-development,code-review-and-quality,grill-with-docs,grilling,domain-modeling} \
       .agents/skills/_third-party
rm -f .claude/skills/lean-engineering   # dan tautan .claude/skills lain yang mengarah ke .agents/skills
rm -f LEAN-PROFILE.md
rm -f .kilo/rules/<nama-proyek>-workspace.md   # hanya berkas buatan lean-prepare; nama = folder proyek (huruf kecil)
```

Cadangan bertanda `*.bak-*` boleh dihapus juga. Bagian Lean di `AGENTS.md`/`CLAUDE.md` dan `scripts/graph-*.sh` dihapus manual bila tidak dipakai.

## Membangun dist

```bash
bash skills/lean-engineering/scripts/build-dist.sh <out_dir>   # sumber: folder skills di samping skill
bash skills/lean-engineering/scripts/build-dist.sh --force <out_dir>
SKILL_LEAN_SOURCE=<out_dir> bash <out_dir>/install.sh --dir <proyek>
```
