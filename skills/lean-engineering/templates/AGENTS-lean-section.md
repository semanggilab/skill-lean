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
