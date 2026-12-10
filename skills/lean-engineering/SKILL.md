---
name: lean-engineering
description: Klasifikasikan permintaan Lean atau Normal, jalankan change OpenSpec dan goal, pilih model dan effort, serta adopsi workflow Git repo anak. Bila bertentangan, AGENTS.md proyek menang.
---
# Lean Engineering

## 0. Muat profil proyek
Untuk workspace baru, mulai dengan `scripts/lean-prepare.sh [root]` (interaktif; `--dry-run` hanya rencana, `--yes` terima default, `--no-install` tanpa tawaran install). Pilih alat graf dengan `--graph-tool graphity|graphify` (default `graphity`; graphify tetap didukung; perpindahan antar alat lewat `scripts/graph-switch.sh`, rincian di [knowledge-graph](references/knowledge-graph.md)). Bila lean-prepare mencetak `AGENT_ACTION: blocked-resolver-refine`, kerjakan prompt itu di sesi ini sebelum melapor selesai. Rincian: [adopsi](references/adoption.md).
Instalasi ke proyek lain: bangun paket dengan `scripts/build-dist.sh <out_dir>`, lalu jalankan `install.sh`/`install.ps1` dari dist; panduan di `dist/README.md`.
Cari `LEAN-PROFILE.md` di root, kemudian baca instruksi root dan instruksi repo anak secara utuh sebelum mengubah repo anak. Jika profil tidak ada, ambil nilai dari `AGENTS.md`; selebihnya gunakan default yang terdokumentasi dan tandai nilai yang belum diketahui `TBD`. Tanyakan sebelum langkah yang bergantung pada nilai `TBD`. Instruksi repo anak berlaku di sana; Git/push/PR/MR mengikuti root dan `docs/GIT_WORKFLOW.md` anak. Instruksi proyek dan pengguna mengalahkan skill ini.

1. Klasifikasikan permintaan memakai [routing](references/routing.md). Pertanyaan ambigu: tanyakan jalurnya sebelum membuat change atau goal.
2. Baca dokumen pembuka profil dan query knowledge graph sesuai [knowledge graph](references/knowledge-graph.md). Jangan membangun graf tanpa permintaan.
3. Jalur Lean: periksa prasyarat, rencanakan dan validasi change, dapatkan persetujuan eksplisit, lalu kerjakan sesuai [alur Lean](references/lean-flow.md). Pilih pelaksana sesuai [model dan effort](references/model-effort.md). Ikuti [workflow Git](references/git-workflow.md).
4. Untuk onboarding gunakan [adopsi](references/adoption.md); untuk hambatan gunakan [Proxy Owner](references/blocked-resolver.md); pilih skill pendukung dengan [peta skill](references/skills-map.md).

Push langsung ke cabang terproteksi: tidak pernah. Approve/merge: tidak pernah, kecuali pengguna memintanya eksplisit pada MR itu; keputusan proxy tidak dapat menggantikannya. Menekan job jalur langsung atau mengubah proteksi cabang: hanya bila pengguna memintanya eksplisit pada permintaan itu; jangan gunakan `--no-verify`. Jangan klaim verifikasi lulus tanpa perintah dan keluarannya termasuk `EXIT=0`. Jangan tulis `VERIFIED` tanpa evidence. Perintah templat yang belum ditetapkan bukan bukti. Contoh profil: [LEAN-PROFILE](templates/LEAN-PROFILE.md).

## Keputusan cepat

| Permintaan | Jalur | Langkah awal |
|---|---|---|
| Spesifikasi atau implementasi | Lean | Cek prasyarat dan rencana |
| Audit kode/data atau tes | Lean | Tentukan cakupan dan bukti |
| Ide atau riset | Normal | Baca konteks dan jawab |
| Status atau review diff | Normal | Tracker/Git read-only |
| Campuran | Pisah | Jawab bagian Normal dahulu |
| Ambigu | Tanya | Jangan buat change atau goal |

## Urutan Lean

1. Baca profil, instruksi, dokumen pembuka dan graf.
2. Periksa CLI, repo, workflow, verify dan izin aktual.
3. Klarifikasi requirement bila perlu; buat proposal dan validasi.
4. Tunggu persetujuan eksplisit; validasi bukan persetujuan.
5. Buat goal berbukti dengan batas kegagalan dan turn.
6. Kerjakan task dengan model, TDD dan verifikasi yang sesuai.
7. Catat refleksi saat gagal; jangan ulang kondisi sama tanpa bukti baru.
8. Review independen, validasi, kumpulkan evidence dan archive sesuai sumber kanonik.
9. Jangan push atau merge kecuali diotorisasi dan diizinkan workflow.

## Kandidat model

Pakai tabel `model_candidates` profil untuk kandidat, effort, dan pasangan reviewer lintas keluarga. Pemilihan pelaksana oleh `scripts/delegate-plan.sh` (beban pool, batas 3 aktif per kandidat; [model-effort](references/model-effort.md)); multi-sub-agen dalam satu task tetap satu model. Kandidat cadangan hanya untuk arsitektur atau permintaan eksplisit; class high boleh memakai tier medium bila profil menyatakannya.

## Aturan keras

1. Jangan menebak fakta profil atau izin yang belum tersedia.
2. Ikuti instruksi tingkat lebih tinggi dan pengguna.
3. Jangan mengubah repo anak tanpa otorisasi.
4. Baca instruksi repo anak sebelum mengubahnya.
5. Jangan membuat graf atau memperbaruinya tanpa permintaan.
6. Normal tidak membuat change/goal dan repo anak tetap read-only.
7. Proposal harus disetujui sebelum implementasi.
8. Gunakan sumber requirement kanonik, bukan hasil turunan.
9. Jangan klaim lulus tanpa perintah, hasil dan exit yang tercatat.
10. Delegasi lewat skrip `scripts/delegate-plan.sh` (lihat `AGENTS.md`): nilai sub-task, jalankan skrip, ikuti hasilnya di Normal dan Lean; agen tidak memilih model sendiri.
10. Jangan mengklaim VERIFIED tanpa evidence.
11. Jangan bypass hook atau force push.
12. Patuhi larangan push terproteksi dan batas approve/merge di atas.
13. Catat hambatan dan lanjutkan pekerjaan independen bila goal aktif.
14. Setelah gangguan rekonsiliasi task, Git dan evidence sebelum resume.

## Indeks referensi

| Berkas | Baca bila… |
|---|---|
| [routing](references/routing.md) | menentukan Lean/Normal |
| [lean-flow](references/lean-flow.md) | merencanakan atau menjalankan change |
| [model-effort](references/model-effort.md) | memilih pekerja atau reviewer |
| [git-workflow](references/git-workflow.md) | bekerja di repo anak atau promosi |
| [blocked-resolver](references/blocked-resolver.md) | memproses BLOCKED |
| [adoption](references/adoption.md) | mengadopsi workspace atau repo |
| [knowledge-graph](references/knowledge-graph.md) | membaca atau memperbarui graf |
| [skills-map](references/skills-map.md) | memilih skill pendukung |

## Indeks templat

| Berkas | Baca bila… |
|---|---|
| [profil](templates/LEAN-PROFILE.md) | mendefinisikan fakta proyek |
| [instruksi root](templates/AGENTS-lean-section.md) | mengadopsi aturan root |
| [Claude](templates/CLAUDE.md) | menautkan instruksi Claude |
| [Kilo](templates/kilo-rules.md) | menyiapkan aturan Kilo |
| [CI/CD](templates/CICD.md) | mendokumentasikan gerbang platform |
| [workflow anak](templates/child-repo/docs/GIT_WORKFLOW.md) | mengadopsi repo anak |
| [tasks](templates/change/tasks.md) | membuat task change |
| [run-log](templates/change/run-log.md) | mencatat pelaksanaan dan evidence |
| [BLOCKED](templates/change/BLOCKED.md) | mencatat hambatan |
| [batch](templates/releases/TEMPLATE-batch.md) | menyiapkan batch rilis |
| [verify](templates/child-repo/scripts/verify.sh) | menyiapkan pemeriksaan repo |
| [promotion gate](templates/child-repo/scripts/promotion-gate.sh) | menerapkan gerbang promosi |
| [preflight](templates/child-repo/scripts/preflight.sh) | memeriksa source dan target |
| [direct lane](templates/child-repo/scripts/direct-lane.sh) | menyiapkan jalur langsung opsional |

## Indeks skrip

| Berkas | Gunakan bila… |
|---|---|
| [prepare](scripts/lean-prepare.sh) | menyiapkan workspace dan profil; memasang skill pendukung dan merender `blocked-resolver` dari [templat](templates/skills/blocked-resolver/SKILL.md.tmpl) (logika di `scripts/lean_prepare.py`) |
| [graph-update](scripts/graph-update.sh) | memperbarui graf sesuai mode |
| [graph-query](scripts/graph-query.sh) | query graf proyek |
| [graphity-ingest](scripts/graphity-ingest.sh) | update graf graphity (ingest registry, otomatis mengikuti kind source) |
| [graphity-query](scripts/graphity-query.sh) | query graf graphity |
| [doctor](scripts/lean-doctor.sh) | memeriksa prasyarat workspace |
| [adopt](scripts/adopt-child-repo.sh) | merencanakan atau menyalin templat anak |
| [resume](scripts/resume-goal.sh) | memulihkan pekerjaan setelah gangguan |
| [pool](scripts/model-pool.sh) | mencatat dan mengunci beban model |
| [usage](scripts/usage.py) | sisa kuota 5-jam dan mingguan Codex, Claude Code, Z.AI GLM (read-only; `--json`); dasar peringkat kandidat setara |

Perintah yang belum dikonfigurasi atau alat yang dilewati bukan bukti acceptance.

## Membaca profil

Urutan sumber nilai: pengguna > AGENTS.md root untuk Git/push/PR dan instruksi repo anak untuk hal lain di repo itu > profil > skill. Fakta yang belum diketahui tetap `TBD`.

Sebelum commit kode pertama, bila workflow, verify atau hook belum ada, jalankan adopsi. Jangan push/PR selama `cabang_environment`, `approval`, atau `push_checks` masih TBD.
