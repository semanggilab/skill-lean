## Lean Engineering

Instruksi pengguna dan kebijakan tingkat lebih tinggi berlaku. Profil proyek:
`LEAN-PROFILE.md`. Panduan lengkap: `.agents/skills/lean-engineering/SKILL.md`.

### Git root

- Root adalah dokumentasi/koordinasi bila profil menyatakannya.
- Branch root dan aturan commit mengikuti profil root.
- Repo anak dikerjakan hanya jika diotorisasi.
- Repo anak boleh mandiri atau submodule (`link` di profil); root tidak wajib repo git.
- Bila submodule: gitlink hanya menunjuk commit anak yang sudah dipush dan diverifikasi.
- Keluaran graf dan pool model tidak di-commit.
- Periksa tautan berubah dan `git diff --check` sebelum commit.

### Perutean

- Lean: spesifikasi, development, audit kode/data, perbaikan, tes, deploy.
- Normal: ide, riset, requirement, status, audit dokumen, penjelasan, review diff.
- Hasil audit berupa laporan tetap Lean.
- Campuran dipisah; Normal ke Lean hanya atas permintaan.
- Bila ambigu, tanya sebelum membuat change atau goal.
- Normal membaca dokumen pembuka dan graf; repo anak read-only.

### Konteks, model, dan hambatan

- **Graf (graphity, default):** untuk fungsi, dependensi, dampak, dan requirement, query graf dulu (`scripts/graphity-query.sh <istilah>`, atau `graphity slice <REQ>` / `graphity impact`), lalu baca hanya sumber yang ditunjuk; tanpa graf, baca berkas langsung. Graf diperbarui hanya atas permintaan dan dari sesi agen (`scripts/graphity-ingest.sh`); keluaran `.graphity/` tidak di-commit. Rincian: `.agents/skills/lean-engineering/references/knowledge-graph.md`.
- **Model dan effort — delegasi lewat skrip** (Normal dan Lean; sebelum kerja apa pun termasuk menjawab; rincian di `routing.md` dan `model-effort.md`). Keputusan siapa pelaksana tidak diambil agen, melainkan skrip:
  1. **Nilai (agen, tanpa tool):** pecah pekerjaan menjadi satu atau lebih sub-task bernomor 1..n; beri tiap sub-task `criticallity` dan `complexity` ∈ `low|medium|high`. Area risiko profil = high; perilaku pengguna atau data persisten ≥ medium; baca-saja/dokumen = low.
  2. **Terjemahkan (skrip):** `echo '{"session":{"model":"<nama model sesi, huruf kecil>","effort":"<default|low|medium|high|xhigh|max>"},"subtasks":[{"id":1,"criticallity":"…","complexity":"…"}]}' | bash .agents/skills/lean-engineering/scripts/delegate-plan.sh [--only-models <daftar>]`. Keluaran: `{"count":N,"model":"<model>:<effort>"}` atau `{"count":1,"model":"diri-sendiri"}` (hanya untuk sub-task tunggal yang sudah sesuai sesi). Harness Claude Code: tambahkan `--only-models haiku-5.5,sonnet-5.5,opus-5.5`; harness lain: sebut model yang dapat dijalankan, atau tanpa filter bila semua kandidat dapat. Opsi: `--usage` memeringkat menurut sisa kuota provider (kuota 0% dibuang), `--reviewer` menambah field `reviewer` lintas keluarga untuk class medium/high (`null` = reviu satu-model, umumkan); pakai `--reviewer` bila hasil dipakai untuk keputusan. Skrip membaca pool dan melewati kandidat yang sudah 3 sub-agen aktif; ia satu-satunya pengambil keputusan pelaksana, agen tidak memilih sendiri. EXIT=3 (tak ada kandidat atau semua penuh): tanyakan pengguna, jangan lanjut diam-diam.
  3. **Laksanakan (agen):** `diri-sendiri` → kerjakan sendiri. Selain itu panggil tepat `count` sub-agen, semuanya dengan model dan effort hasil skrip (parameter `model` dan `effort` wajib eksplisit; sub-task ke-i ke sub-agen ke-i). Sebelum tiap sub-agen: `bash .agents/skills/lean-engineering/scripts/model-pool.sh acquire <id> <model> <effort> <holder> <class>`; sesudahnya `release <id>`. Menulis "didelegasikan" tanpa memanggil tool subagen dilarang.
  4. **Laporkan:** tulis di jawaban JSON masukan dan JSON hasil skrip. Lean menjalankan langkah 1–3 saat menyusun `tasks.md` (sub-task = task) dan sebelum mengeksekusi; label task mengikuti class hasil nilai.
- **Hambatan:** `BLOCKED.md` diproses skill `blocked-resolver` (Proxy Owner: A dijalankan ulang, B diputuskan proxy, C dieskalasi ke pemilik) sebelum diserahkan ke pemilik; tidak berlaku di jalur Normal. Rincian: `.agents/skills/lean-engineering/references/blocked-resolver.md`.

### Aturan keras

1. Baca instruksi root, profil, dan instruksi anak sebelum mengubah anak.
2. Instruksi anak berlaku pada repo itu; Git mengikuti aturan root dan workflow anak sebagaimana profil mengaturnya.
3. Periksa prasyarat aktual; TBD pada langkah yang dibutuhkan harus diputuskan.
4. Validasi proposal bukan persetujuan; tunggu persetujuan sebelum implementasi.
5. Goal hanya penggerak; task dan bukti hidup di change dan Git.
6. Jangan klaim lulus tanpa perintah, keluaran dan EXIT; VERIFIED perlu bukti.
7. Jangan bypass hook atau force push; patuhi larangan push terproteksi dan batas approve/merge di bawah.
8. Gunakan branch kerja dan promosi berurutan sesuai workflow repo anak.
9. Saat gagal, catat refleksi; setelah batas tulis BLOCKED.
10. Setelah gangguan cocokkan tasks, Git dan evidence sebelum resume.

### Instruksi repo anak

| Repo | Instruksi | Pengecualian |
|---|---|---|
| TBD | TBD | TBD |

Push langsung ke cabang terproteksi: tidak pernah. Approve/merge: tidak pernah, kecuali pengguna memintanya eksplisit pada MR itu; keputusan proxy tidak dapat menggantikannya. Menekan job jalur langsung atau mengubah proteksi cabang: hanya bila pengguna memintanya eksplisit pada permintaan itu.
