# Adopsi

Instalasi lintas mesin: `scripts/build-dist.sh <out_dir>` menyusun dist (`install.sh`, `install.ps1`, `README.md`, `skills/`); `SKILL_LEAN_SOURCE=<out> bash <out>/install.sh --dir <proyek>` menyalin skill lalu memanggil `lean-prepare` (`--skills-from`), Windows memakai `install.ps1`. Panduan: `dist/README.md`.

## Workspace
Struktur bebas: root boleh repo git atau folder biasa; repo anak boleh repo mandiri di bawah root (`link: independent`, tanpa gitlink) atau submodule (`link: submodule`). Tidak ada keharusan gitlink. Root dicari dari argumen, lalu folder ber-`LEAN-PROFILE.md` terdekat, lalu root git, lalu folder kerja; jalankan dari root workspace pada percobaan pertama. Bila root repo git, repo anak mandiri ditawarkan masuk `.gitignore` root.

Mulai dengan `scripts/lean-prepare.sh [root] [--dry-run] [--yes] [--no-install] [--skills-from <dir>] [--no-claude] [--no-kilo] [--graph-tool graphity|graphify] [--agent-session|--no-agent-session]`. Pembungkus bash meneruskan semua argumen ke `python3 -I scripts/lean_prepare.py <dir-skill> [root] [opsi]` (Python 3.9+, stdlib, pathlib; berjalan juga dengan `python` biasa di Windows; bila symlink gagal, folder disalin dan dicatat). `--no-claude`/`--no-kilo` melewati pemasangan harness itu walau terdeteksi. UI: gum, whiptail, atau prompt biasa (`LEAN_UI=gum|whiptail|plain` memaksa).

Langkah: salin skill ke `.agents/skills/lean-engineering` (salinan berbeda: tampilkan beda berkas, tanya, lama dipindah ke `.bak-<waktu>`); buat/lengkapi `AGENTS.md` dan `CLAUDE.md`; symlink Claude, aturan Kilo; `.gitignore`; pindai folder dan susun `LEAN-PROFILE.md` (stack, platform, verify, risiko, cabang environment dari `git branch -r`, environment varian beserta `CUSTOM_ENV_BRANCHES`; `graph_tool` dipilih lewat `--graph-tool` atau ditanya, default `graphity`); salin skrip graf sesuai `graph_tool` (`graphity`: `graphity-update.sh`+`graphity-query.sh`+`graphity-ingest.sh`; `graphify`: `graph-update.sh`+`graph-query.sh`), `graph_commands` terisi sesuai alat (graphity: `update` ingest otomatis + `query`; graphify: `docs`/`code`/`combined`/`query`); perpindahan alat sesudah adopsi memakai `scripts/graph-switch.sh <graphify|graphity> [--purge]`; graphity juga dibuatkan workspace registry dan ingest di akhir prepare (`scripts/graphity-ingest.sh [--register-only] [path-repo]`, bisa dipanggil ulang penuh atau per repo); render `blocked-resolver` dari templat dengan nilai profil (baseline) dan tulis `REFINE-PROMPT.md`, prompt penyempurnaan spesifik proyek — di sesi agen dicetak `AGENT_ACTION: blocked-resolver-refine` + `PROMPT_FILE:` diikuti prompt, di shell interaktif dicetak penuh dengan penanda BEGIN/END, dengan `--yes` hanya path + hint; pasang 10 skill pendukung (+ `_third-party/`); `openspec init` bila CLI ada dan `openspec/` belum ada (proyek tercatat di `~/.local/share/openspec/projects.json` oleh OpenSpec); salin skill graphify dari paketnya hanya bila `graph_tool: graphify` dan CLI ada (graphity: skill `graphity` dan MCP dipasang terpisah, lihat tabel tawaran). Bila lean-prepare mencetak `AGENT_ACTION: blocked-resolver-refine`, kerjakan prompt itu di sesi ini sebelum melapor selesai — skrip tidak pernah menjalankan LLM sendiri. Berkas yang ada dan berbeda tidak ditimpa tanpa diff, konfirmasi, dan cadangan (`.bak`, atau `.bak-<waktu>` bila `.bak` ada); `REFINE-PROMPT.md` mengikuti aturan tulis yang sama. Kredensial pada URL remote dibuang sebelum dicetak atau disimpan. Proses ulang tidak mengubah apa pun.

Skill pendukung (test-driven-development, systematic-debugging, verification-before-completion, requesting-code-review, security-and-hardening, doubt-driven-development, code-review-and-quality, grill-with-docs, grilling, domain-modeling) disalin dengan satu konfirmasi default ya dari `--skills-from`, atau induk folder skill bila tak diberi; hanya yang belum ada (yang berbeda dilaporkan, tidak ditimpa), plus symlink Claude; yang tidak ada di sumber menjadi TODO.

**`--yes`**: terima nilai terdeteksi tanpa TTY (skill pendukung dan `blocked-resolver` baru ikut dipasang); berkas yang belum ada dibuat, yang sudah ada dibiarkan (tambahan ke `AGENTS.md`/`CLAUDE.md` dan timpa profil ditolak); tidak ada yang dipasang dan `auth login` dilewati. **`--dry-run`** tanpa tulis dan tanpa install; **`--no-install`** hanya melewati install.

**Tawaran install** (tiap tawaran dicetak dulu; konfirmasi default tidak; tanpa `--no-install`/`--dry-run`):

| Alat | Cara | Bila tidak ada jalur |
|---|---|---|
| gum (hanya bila gum dan whiptail tak ada, UI tidak dipaksa) | `brew install gum`; atau apt bila `apt-cache policy gum` punya Candidate | cetak https://github.com/charmbracelet/gum; setelah berhasil UI beralih ke gum |
| graphity CLI (default; `graph_tool: graphity`) | tidak ada paket terpublikasi; build dari checkout Graphity: `cargo install --path crates/graphity-cli --force` (menghasilkan `graphity` dan `graphity-mcp`), tidak dijalankan otomatis | cetak TODO; perintah graf tidak jalan sebelum `graphity` ada di PATH |
| graphity MCP (opsional) | `graphity install --agent <claude\|codex\|kilo\|...> [--location local\|global] [--skill]`; tinjau dulu dengan `--dry-run`. Server `graphity-mcp --graphity` (workspace registry, `GRAPHITY_HOME`); `update_graph` mati kecuali `GRAPHITY_MCP_ALLOW_WRITE=1` dan `GRAPHITY_MCP_WRITE_WORKSPACES` | cetak TODO bila `graphity-mcp` tidak ada; prepare tidak menulis konfigurasi MCP sendiri; CLI tetap jalan tanpa MCP |
| graphify CLI (hanya `graph_tool: graphify`) | `uv tool install graphifyy`, atau `pipx install graphifyy` | cetak TODO |
| openspec CLI | tidak dipasang (nama paket npm belum diverifikasi) | TODO ke https://github.com/Fission-AI/OpenSpec |
| gh / glab (sesuai platform remote root dan repo) | brew, atau apt bila ada Candidate; `sudo` hanya bila bukan root dan `sudo` ada, setelah konfirmasi | cetak https://cli.github.com / https://gitlab.com/gitlab-org/cli |

Setelah install gh/glab, atau bila CLI ada tetapi `auth status` gagal, ditawarkan `gh auth login` / `glab auth login` interaktif (dilewati dengan `--yes`); token tidak dibaca atau dicetak.

**Default `verify` per stack** (hanya perintah yang prasyaratnya ada; multi-stack digabung `&&`; selainnya `TBD`; semuanya usulan yang harus ditinjau pemilik):

| Stack | fast | affected | full |
|---|---|---|---|
| Node (pm dari lockfile) | `<pm> run lint`, atau `typecheck` | `<pm> run test` | lint, typecheck, test, build yang ada |
| Go | `go vet ./...` | `go test ./...` | keduanya |
| Flutter / Dart | `flutter analyze` / `dart analyze` | `flutter test` / `dart test` | keduanya |
| PHP | phpstan bila ada | pest atau phpunit bila ada | keduanya |
| Python | `ruff check .` bila ruff dikonfigurasi | `pytest` bila dikonfigurasi | keduanya |
| Maven | `mvn -q compile` | `mvn -q test` | `mvn -q verify` |
| Gradle (wajib `./gradlew`) | `./gradlew assemble` | `./gradlew test` | `./gradlew check` |
| Rust | `cargo check` | `cargo test` | keduanya |
| Umum | TBD | TBD | TBD |

`commit` dan `ci` selalu `scripts/verify.sh commit|ci`. Nilai yang tidak valid (`adopt`, `platform`, path repo, nama atau cabang environment varian) ditanya ulang; dengan `--yes` memakai default.

Belum diverifikasi: perilaku gum/whiptail pada TTY nyata dan `kilo.json` (dilewati dengan TODO).
Periksa izin, alat, remote dan kondisi aktual. Profil disusun oleh skrip di atas; tempel [snippet](../templates/AGENTS-lean-section.md) ke AGENTS root; `CLAUDE.md` menunjuk `@AGENTS.md`, konfigurasi Kilo menunjuk instruksi root. Buat/isi CICD.md atau docs/CICD.md, `.agents/skills/` dan symlink relatif `.claude/skills/`. Abaikan `.agents/model-pool.json` dan keluaran graf di `.gitignore`. Jalankan `openspec init` hanya setelah memastikan kebutuhan dan dampaknya.

## Repo anak
Baca instruksi anak utuh. `scripts/adopt-child-repo.sh <repo>` hanya merencanakan; `--apply` menyalin templat yang belum ada tanpa menimpa. Isi fakta yang bisa diperiksa (`git remote -v`, `git branch -r`, berkas CI); lainnya TBD. Jangan menimpa AGENTS/CLAUDE anak; rujukan workflow hanya jika diminta. Lengkapi workflow dan commit tersendiri di branch kerja. Selama `cabang_environment`, `approval`, atau `push_checks` TBD jangan push/PR; tanya pemilik. Pasang verify dan hook, `git config core.hooksPath .githooks`, lalu buktikan `scripts/verify.sh commit` dengan `EXIT=0`; konfigurasi per clone. Semua perubahan repo anak memerlukan otorisasi relevan.

## Contoh pemeriksaan [BELUM]
Perintah berikut contoh yang harus disesuaikan dan diuji per repo, bukan jaminan tersedia:

| Stack | commit / ci pada berkas berubah | fast / full sebelum push |
|---|---|---|
| Node/NestJS, React (`.js/.jsx/.ts/.tsx`) | deteksi npm/pnpm/yarn dari lockfile; prettier/eslint lokal | tes, build dan `tsc --noEmit` |
| Nuxt | eslint | `nuxi typecheck`, build dan tes |
| Flutter/Dart | `dart format --set-exit-if-changed` | `flutter analyze` atau `dart analyze`, `flutter test` |
| PHP | `php -l`, php-cs-fixer/phpcs bila ada | phpstan, phpunit/pest |
| Rust | rustfmt pada berkas berubah | `cargo test`, pemeriksaan workspace |
| Go | `gofmt -l`; CI juga `go vet` paket berubah bila modul dan alat tersedia | `go vet ./...`, `go test ./...` |
| Python | sintaks (`ast.parse`); `ruff check` dan `ruff format --check` bila ada | `pytest`, mypy/pyright bila dipakai |
| Java | `google-java-format --dry-run` bila ada (kompilasi tidak di commit) | `mvn -q verify` / `gradle check` |
| Umum (skrip, konfigurasi) | `bash -n` untuk `.sh` dan skrip ber-shebang sh/bash tanpa ekstensi, shellcheck (`-S error`) bila ada; sintaks JSON, TOML (python 3.11+), YAML (bila modul python `yaml` ada) | biasanya tidak perlu; isi bila ada pemeriksaan khusus |

Bila alat tidak ada, laporkan; jangan menyamakan pemeriksaan yang dilewati dengan bukti lengkap.

## Onboarding langkah demi langkah

1. Periksa instruksi dan kondisi workspace; jangan menimpa berkas yang ada.
2. Salin folder skill ke `.agents/skills/lean-engineering/`; buat `mkdir -p .claude/skills` dan `ln -s ../../.agents/skills/lean-engineering .claude/skills/lean-engineering` jika belum ada.
3. Pastikan `.codex/` dan `.kilo/` membaca `.agents/skills/`; mekanisme khusus harness **[BELUM]** diverifikasi, jangan mengklaim otomatis.
4. Salin `templates/LEAN-PROFILE.md` ke root dan isi fakta; pertahankan TBD bila belum diketahui.
5. Tempel `templates/AGENTS-lean-section.md` ke AGENTS root; buat `CLAUDE.md` berisi `@AGENTS.md` bila sesuai; adaptasi `templates/kilo-rules.md`.
6. Buat `CICD.md` dari templat; abaikan `.agents/model-pool.json`, `.agents/model-pool.json.lock`, dan keluaran graf pada `.gitignore`.
7. Periksa `openspec --version`, lalu `openspec init` setelah memastikan dampak; periksa hasil dan store.
8. Jalankan `scripts/lean-doctor.sh <workspace>` dan catat fakta serta kekurangan.

## Adopsi anak terurut

1. Baca AGENTS/CLAUDE anak lengkap dan periksa branch, status, remote serta CI; jangan menimpanya.
2. Jalankan `scripts/adopt-child-repo.sh <repo>` (dry-run), tinjau, lalu `scripts/adopt-child-repo.sh <repo> --apply` jika diotorisasi.
3. Isi fakta dari remote dan branch; keputusan tak diketahui tetap TBD. Selama environment, approval, atau push_checks TBD, jangan push/PR.
4. Konfigurasi verify per mode; pengecualian hook untuk repo upstream/fork ditetapkan dalam profil.
5. `git config core.hooksPath .githooks`, lalu `scripts/verify.sh commit`; simpan keluaran dan `EXIT=0`.
6. Commit adopsi secara terpisah pada branch kerja bila diotorisasi; jangan menimpa instruksi anak.

| Stack [BELUM] | commit | fast | affected | full |
|---|---|---|---|---|
| NestJS | eslint/prettier berubah | lint/tes cepat | tes modul terkait | build, typecheck, semua tes |
| Nuxt | eslint/prettier berubah | lint/tes cepat | tes komponen terkait | build, typecheck, semua tes |
| Flutter | format/analyze berubah | analyze | tes terkait | analyze dan seluruh tes |
| PHP Laravel/plain | lint dan formatter berubah | analisis cepat | tes terkait | analisis dan suite lengkap |
| Rust | rustfmt berubah | cargo check | tes paket terkait | seluruh workspace |
| Go | gofmt berubah; CI juga go vet paket berubah | `go vet` | `go test` paket terkait | `go vet` dan `go test ./...` |
| Python | sintaks dan ruff berubah | ruff/typecheck | tes modul terkait | typecheck dan seluruh tes |
| Java | formatter berubah | kompilasi | tes kelas terkait | build dan seluruh tes |
| Umum | sintaks skrip/konfigurasi berubah | tidak ada | tidak ada | tidak ada (atau validasi khusus) |

Ini contoh, bukan perintah atau cakupan yang terverifikasi; pemilik repo menetapkan perintah aktual.

Bukti hook terpasang memerlukan EXIT=0 dan dilewati=0; bila alat dilewati, sebutkan sebagai [BELUM].
