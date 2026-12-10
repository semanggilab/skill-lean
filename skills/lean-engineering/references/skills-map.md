# Peta skill

- OpenSpec: `openspec-propose`, `openspec-update-change`, `openspec-apply-change`, `openspec-archive-change`, `openspec-sync-specs` sesuai tahap; explore pada ide bila OpenSpec disebut eksplisit.
- graphity (default) atau graphify sesuai `graph_tool`: konteks dan dampak sebelum membaca sumber.
- Superpowers: `test-driven-development`, `systematic-debugging`, `verification-before-completion`, `requesting-code-review`.
- Matt Pocock: `grill-with-docs`, `grilling`, `domain-modeling` untuk requirement dan istilah.
- Addy: `security-and-hardening`, `doubt-driven-development`, `code-review-and-quality` sesuai risiko/review.
- `blocked-resolver`: triase Proxy Owner sebelum menyerahkan BLOCKED.

Jangan gunakan skill pihak ketiga `brainstorming`, `writing-plans`, `executing-plans`, `subagent-driven-development`, `using-git-worktrees`: alur dan aturan workspace sudah menentukan padanannya. Saat goal aktif, second opinion doubt-driven, daftar Ask First security, dan pengecualian meminta manusia pada TDD dicatat di BLOCKED, lalu kerjakan tugas independen.

| Skill | Kapan | Jalur |
|---|---|---|
| graphity (atau graphify) | Konteks dan dampak | Keduanya |
| openspec-propose/update/apply/archive/sync | Tahapan change | Lean |
| openspec-explore | Ide dengan OpenSpec disebut | Normal, tanpa change/goal |
| grilling, grill-with-docs, domain-modeling | Requirement dan istilah | Keduanya |
| test-driven-development | Implementasi task | Lean |
| systematic-debugging | Bug atau tes gagal | Lean |
| verification-before-completion | Sebelum klaim selesai | Lean |
| requesting-code-review, code-review-and-quality | Reviu perubahan | Lean; review diff Normal |
| security-and-hardening, doubt-driven-development | Risiko sesuai kebutuhan | Lean |
| blocked-resolver | Triase BLOCKED | Lean |

Sumber referensi: obra/superpowers, addyosmani/agent-skills, mattpocock/skills dan OpenSpec. `brainstorming`, `writing-plans`, `executing-plans`, `subagent-driven-development`, `using-git-worktrees` tidak dipakai karena bertabrakan dengan proses dan aturan workspace. Jika belum ada, periksa sumber dan metode instalasi masing-masing; langkah instalasi generik **[BELUM]** diverifikasi. Jangan menginstal otomatis tanpa otorisasi.

Saat goal aktif, second opinion, security Ask First, pengecualian TDD untuk meminta manusia, dan perubahan requirement/kontrak/skema dicatat dalam BLOCKED; lanjutkan task independen.

## Pemasangan

`scripts/lean-prepare.sh` menjalankan `openspec init` (bila CLI ada dan `openspec/` belum ada), menyalin skill graphify dari paketnya (hanya bila `graph_tool: graphify`), dan menawarkan pemasangan graphify CLI (`uv tool install graphifyy` atau `pipx install graphifyy`, default tidak). CLI openspec tidak dipasang otomatis: nama paketnya belum diverifikasi, jadi hanya TODO ke https://github.com/Fission-AI/OpenSpec. Sepuluh skill pendukung disalin secara default (satu konfirmasi, default ya) dari `--skills-from <dir>` atau induk folder skill, bila belum ada di target, plus `_third-party/` dan symlink Claude; `blocked-resolver` dirender dari templat (`templates/skills/blocked-resolver/SKILL.md.tmpl`) dengan nilai profil. Sumber: obra/superpowers, addyosmani/agent-skills, mattpocock/skills; `blocked-resolver` berasal dari workspace sumber. Rincian dan default `--yes`: [adopsi](adoption.md).
