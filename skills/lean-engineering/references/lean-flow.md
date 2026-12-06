# Alur Lean

Periksa CLI `openspec --version`, root/store, skill yang dibutuhkan, instruksi dan profil repo, remote/cabang, workflow, hook, perintah verifikasi dan izin aktual; jangan menganggap tersedia. Jika prasyarat langkah hilang, tanya atau tulis BLOCKED saat goal aktif. Kontrak ada di `openspec/specs/`; sumber requirement kanonik dan tracker status ditentukan profil. Bila spesifikasi turunan dari sumber lain, ubah sumber kanonik dan jalankan generator yang ditetapkan, bukan mengedit turunan. Status tetap di tracker, dengan bukti di `evidence/`.

1. Tanpa goal: bila requirement belum jelas pakai `grill-with-docs`, lalu `openspec-propose`: proposal, design, delta spec, tasks. `openspec validate <id>`; revisi memakai `openspec-update-change` dan validasi lagi. Validasi struktur bukan persetujuan. Tunggu persetujuan eksplisit sebelum kode atau goal.
2. Letakkan change, tasks, BLOCKED dan evidence di `openspec/changes/<id>/` root; kode dan commit WIP di branch kerja repo anak. Goal hanya penggerak; rencana dan kemajuan ada di tasks dan Git.
3. Setelah disetujui, set goal seperti ini, mengganti batas sesuai profil:

   > Kerjakan change `<id>` sesuai task tersisa dan acceptance yang disetujui. Selesai hanya bila semua task diverifikasi dan perintah serta hasil `EXIT=0` dicetak di transkrip, termasuk validasi change dan review. Berhenti dan tulis `openspec/changes/<id>/BLOCKED.md` setelah 3 kegagalan penyebab sama atau 25 turn. Jangan push, merge, atau mengubah requirement.

4. Setiap task: TDD; bug dengan systematic-debugging; sebelum klaim selesai gunakan verification-before-completion. Catat perintah dan hasil, centang hanya setelah lulus, lalu commit WIP lokal sesuai aturan repo. Jika verifikasi belum didefinisikan atau `EXIT=2`, tanyakan perintahnya.
5. Review segar lintas keluarga dengan requesting-code-review, validate, isi evidence dan run-log termasuk class/model/effort dan intervensi. Archive dengan `--skip-specs` bila spesifikasi turunan; sinkronkan sumber kanonik dan generator terlebih dahulu jika requirement berubah.
6. Setelah kegagalan catat `## Refleksi` di tasks: percobaan, hasil, hipotesis, bukti dan keputusan; jangan ulang kondisi identik tanpa informasi baru.

## Adaptive Verification
`verify.sh commit` memeriksa perubahan staged tanpa build/test; `ci` memeriksa perubahan relatif target; `fast` untuk iterasi kecil, `affected` untuk dampak, `full` untuk seluruh cakupan. Wajib full pada area risiko profil atau lebih dari N berkas (default N=3). Perintah dan cakupan harus ditetapkan repo; templat `EXIT=2` belum siap. Gunakan hasil snapshot yang sama kembali hanya jika masih relevan.

## Kendali bukti
Sebelum task, setelah gangguan, dan sebelum penutupan cocokkan tujuan, scope, acceptance, diff dan evidence. Catat sumber, ref, lingkungan, cakupan dan batas. Pisahkan:

| Dasar | Pernyataan |
|---|---|
| Teramati | Keluaran perintah dan sumber yang diperiksa |
| Disimpulkan | Inferensi dan alasan dari bukti |
| Belum dibuktikan | Acceptance/lingkungan yang belum diuji |

Lulus test tidak otomatis berarti acceptance terpenuhi. Dokumentasikan konflik dan informasi hilang.

## Steer dan pemulihan
Tambahan requirement saat goal aktif: pause/hapus goal, tunggu turn selesai, commit WIP yang lulus, update change tanpa mengubah task selesai, validate, minta persetujuan ulang lalu buat goal baru; scope besar atau dapat dirilis terpisah menjadi change baru. Untuk kekurangan yang ditemukan sendiri, tulis BLOCKED dan lanjutkan task independen. Setelah gangguan cocokkan tasks, `git status`, `git log -5`, diff dan evidence; selesaikan BLOCKED dahulu. Goal lama dianggap hilang/paused; bersihkan jika masih aktif dan gunakan `scripts/resume-goal.sh` untuk goal baru dari task tersisa.

Saat goal aktif, second opinion, Ask First keamanan, pengecualian TDD untuk bertanya, atau perubahan requirement/kontrak/skema dicatat di BLOCKED sambil mengerjakan task independen. Proxy memprosesnya sebelum eskalasi. Claude: evaluator kecil membaca transkrip sehingga bukti harus tercetak. Codex: goal status dikelola alat goal, pause atas permintaan. Kilo: pertanyaan interaktif dapat mati saat goal; catat BLOCKED. Perilaku aktual harus diperiksa pada harness yang digunakan.

## Fakta goal per harness

| Harness | Perintah/alat | Penilai selesai | Persistensi dan perilaku |
|---|---|---|---|
| Claude | `/goal`, `/goal clear` | Evaluator membaca transkrip | Cetak bukti; anggap hilang setelah gangguan |
| Codex | alat create/update goal; pause atas permintaan | Sistem goal | Rekonsiliasi setelah gangguan; jangan menganggap status lama pasti |
| Kilo | perintah goal yang tersedia; pause | Harness | Pertanyaan interaktif dapat terlewat; catat BLOCKED |

Periksa kemampuan aktual harness; jangan mengarang perintah. Goal hanya penggerak, bukan sumber status.

| Fungsi | Pemilik |
|---|---|
| Requirement kanonik | Sumber yang ditetapkan profil |
| Rencana dan urutan | `tasks.md` dan Git |
| Kontrak | `openspec/specs/` atau sumber kanonik profil |
| Status fitur | Tracker proyek |
| Bukti | `evidence/` dan run-log |
| Keputusan bisnis dan otorisasi | Pemilik |

## Checklist prasyarat

- `openspec --version` dan `openspec store list`; jalankan dari root yang tepat.
- Periksa instruksi root dan anak, profil, skill, `git status`, `git remote -v`, `git branch -a`.
- Periksa workflow repo, hooks (`git config --get core.hooksPath`), perintah verifikasi dan izin platform.
- Jika prasyarat langkah hilang, tanya; saat goal aktif catat BLOCKED dan lanjut task independen.

## Status dan pemilihan verifikasi

Status fitur: `IMPLEMENTING`, `VERIFIED`, `BATCHED`, `INTEGRATED`, `RELEASED`. Hasil uji yang belum dijalankan `NOT_RUN`, lulus development `PASS_DEV`; profil menentukan penulisan dan bukti status.

```text
Area risiko?                        ya → full
Jumlah berkas > N atau peta kosong? ya → full
Ada uji terkait?                    ya → affected
Selain itu                             → fast
```

Perintah dan peta harus ada; `EXIT=2` berarti belum tersedia, bukan lulus. Hasil tes bukan bukti acceptance secara otomatis.

| Klaim | Dasar yang diperlukan |
|---|---|
| Requirement | sumber kanonik dan versi |
| Perilaku kode | kode pada ref yang diperiksa |
| Tes lulus | perintah, keluaran, exit, lingkungan dan cakupan |
| Status | tracker dan evidence |
| Kemampuan tool | versi, dokumentasi atau percobaan aktual |
| Penyebab bug | bukti reproduksi dan pengujian hipotesis |

## Resume universal

1. Anggap goal lama hilang atau paused; bersihkan bila masih aktif sesuai harness.
2. Baca `tasks.md`, acceptance dan `BLOCKED.md`; selesaikan hambatan dulu.
3. Periksa `git status`, `git log -5`, `git diff`, dan bukti pekerjaan setengah jadi.
4. Jangan ulang kegagalan pada kondisi identik tanpa informasi baru; catat hipotesis dan bukti di `## Refleksi`.
5. Jalankan `scripts/resume-goal.sh <change-dir> [repo-dir]`, lalu set goal baru dari task belum selesai dengan kriteria bukti dan batas.

Setelah dua kegagalan sama eskalasi class; tiga kegagalan sama atau 25 turn: berhenti dan tulis BLOCKED. Evaluasi kemajuan dari bukti, bukan jumlah percobaan. Steer: Claude `/goal clear`; Codex/Kilo pause sesuai alat yang tersedia, tunggu turn selesai dan simpan WIP tervalidasi sebelum memperbarui proposal dan meminta persetujuan ulang.

## Evals L0

`evidence/run-log.md` mencatat tanggal, agen/harness, model, effort, class task dan subtask, alasan deteksi, turn/token bila tersedia, perintah verifikasi dan EXIT, intervensi manusia, handoff bernomor dan catatan; jangan mengarang angka yang tidak tersedia.

Commit WIP lokal pada branch kerja tidak di-push. Sebelum commit kode pertama, bila docs/GIT_WORKFLOW.md, scripts/verify.sh, atau hook belum ada, jalankan adopsi. Jangan push/PR selama cabang_environment, approval, atau push_checks TBD.
