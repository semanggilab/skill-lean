# Git, worktree dan promosi

Tiga tingkat: kebijakan root, `docs/GIT_WORKFLOW.md` anak untuk detail Git, instruksi anak untuk pekerjaan lain. Bila nilai langkah TBD, berhenti dan tanya. Perubahan repo anak hanya sesuai izin pengguna. Repo anak boleh mandiri (`link: independent`, tanpa gitlink) atau submodule (`link: submodule`); root tidak wajib repo git. Hanya untuk submodule: gitlink menunjuk commit anak yang sudah di-push dan diverifikasi. Lintas repo: provider/kontrak dulu, lalu consumer; verifikasi kompatibilitas.

Branch kerja `feature|fix|hotfix/<slug>` dari produksi remote terbaru; namespace opsional dari profil. Branch promosi `*-dev/<slug>` dari development dan `*-stg/<slug>` dari staging, cherry-pick commit terpilih dengan `-x`. Berturut-turut development → staging → produksi; tiap tahap memerlukan merge, pipeline hijau dan bukti uji environment sebelum berikutnya. Jangan squash, lompat tahap, merge branch promosi satu sama lain, force push atau `--no-verify`.

Gunakan checkout utama untuk satu tugas; worktree paralel di folder profil di luar pohon root, maksimal sesuai profil; tanyakan sebelum membuat folder. Bila repo anak submodule dan HEAD detached: `git switch` ke branch kerja sebelum mengedit. Jangan ganggu perubahan yang ada. Hook pre-commit menjalankan `verify.sh commit`, kecuali repo dikecualikan profil.

Preflight sebelum branch promosi, push dan PR/MR: fetch, cek divergensi sumber, target belum bergerak, mergeability, dan target memuat produksi; catat SHA dan hasil. Konflik/divergensi: buat branch baru dari baseline terbaru dan cherry-pick; jangan mengubah branch lama secara paksa tanpa izin. `gh`/`glab` membaca status aktual; jangan menebak. Push, buka PR/MR, approve dan merge memerlukan otorisasi serta workflow yang sudah lengkap.

Jalur langsung GitLab opsional hanya alat, CI, config, skrip dan docs pada allowlist, melalui MR `direct`, pemeriksaan dan job manual; agen tidak menekan job atau mengubah proteksi tanpa instruksi eksplisit. Platform dan proteksi mesti dikonfigurasi dan diuji pemilik; skrip bukan pengganti kebijakan platform.

Batch fitur siap menurut dependensi dan target; `batch.md` mencatat SHA target/source, commit, verifikasi, blocker dan status. Pisahkan status fitur dari status MR (`READY_FOR_BATCH`, `BATCH_TESTING`, `AWAITING_APPROVAL`, `CHANGES_REQUESTED`, `MERGED`, `PROMOTED`); bekukan commit saat menunggu approval kecuali perbaikan review yang diuji ulang. Ulang preflight bila target bergerak.

## Sebelas aturan inti

1. Satu change menggunakan satu slug di semua repo dan tahap.
2. Cabang utama fitur dibuat dari produksi terbaru.
3. Cabang promosi dibuat dari target masing-masing.
4. Cherry-pick commit eksplisit berurutan dengan `-x`.
5. Development, staging, produksi berjalan berurutan dan dibuktikan.
6. Perbaikan dikerjakan pada cabang utama lebih dahulu.
7. Jangan merge antar cabang promosi atau ke cabang utama.
8. Jangan squash: trailer asal harus terjaga.
9. Preflight sebelum promosi, push dan PR/MR.
10. Jangan push langsung ke cabang terproteksi.
11. Jangan force push atau gunakan `--no-verify`; approve/merge hanya atas permintaan eksplisit pengguna pada MR itu.

Tiga ref harus dicatat: **base** adalah baseline saat cabang dibuat; **source** adalah SHA perubahan yang dipromosikan; **target** adalah cabang dan SHA tujuan. Jangan menyamakan ketiganya.

Checkout utama untuk satu pekerjaan; worktree untuk pekerjaan paralel mengikuti direktori dan batas profil. Jangan ganggu perubahan yang ada. Repo anak mandiri cukup dikerjakan di repo itu; bila root juga repo git, repo anak mandiri diabaikan di `.gitignore` root agar tidak ikut ter-commit. Repo anak yang berupa submodule perlu branch kerja, bukan detached HEAD; root hanya menyimpan gitlink ke commit anak yang sudah dipush dan diverifikasi. Kerjakan dan verifikasi anak, push setelah izin, baru perbarui gitlink (submodule saja) jika diminta. Untuk perubahan lintas repo, urutkan dependensi, gunakan slug sama, verifikasi dan catat bukti setiap repo.

## Pre-commit

1. Hook berjalan per clone (`git config core.hooksPath .githooks`).
2. Periksa hanya staged changes dan whitespace/conflict markers.
3. Format/lint berkas berubah secara batch bila alat tersedia.
4. Hindari build, test dan typecheck penuh pada commit.
5. Jangan bypass dengan `--no-verify`; pengecualian upstream/fork harus dicatat pada profil.

## Gerbang dan preflight

| Target | Pola source | Syarat commit |
|---|---|---|
| develop | `feature-dev/`, `fix-dev/`, `hotfix-dev/` | berasal dari snapshot utama tervalidasi |
| staging | `feature-stg/`, `fix-stg/`, `hotfix-stg/` | sudah ada di develop |
| produksi | `feature/`, `fix/`, `hotfix/` | sudah ada di staging |

Tambahkan namespace sesuai profil. Jalankan `scripts/preflight.sh <target> [source]` dan catat output. Pemeriksaan manual:

```sh
git fetch origin --prune
git rev-list --left-right --count <source>...origin/<source>
git merge-tree --write-tree origin/<target> HEAD
git rev-list --count HEAD..origin/<target>
git rev-list --count origin/<target>..origin/<produksi>
```

Remote source lebih maju, target bergerak, divergensi atau konflik: berhenti; buat cabang `-r2` dari baseline terbaru dan cherry-pick commit relevan, ulangi tes. Jangan selaraskan branch terproteksi sendiri. Catat SHA source/target, waktu, mergeability, dan ulangi sebelum PR.

Jalur langsung GitLab opsional untuk allowlist alat, CI, config, skrip dan docs; kode produk dilarang. MR berlabel direct melalui pemeriksaan dan job manual. Pemulihan proteksi hanya oleh pemilik atau instruksi eksplisit; agen tidak menekan job atau mengubah proteksi sendiri.

## Release & MR Coordinator

| Peran | Tanggung jawab |
|---|---|
| Agen | Kumpulkan bukti, buat batch, preflight, pantau status aktual |
| Pemilik | Otorisasi push, approve, merge dan keputusan rilis |
| Platform | Terapkan pipeline dan proteksi yang dikonfigurasi |

Tahap 1: satu change satu PR; tahap 2: batching perubahan yang sudah siap, sesuai profil dan dependensi. Status fitur terpisah dari status MR:

| Urutan/status MR | Arti dan transisi |
|---|---|
| 0 `READY_FOR_BATCH` | siap masuk antrean |
| 1 `BATCH_TESTING` | snapshot batch diuji |
| 2 `AWAITING_APPROVAL` | bukti lengkap, commit dibekukan |
| 3 `CHANGES_REQUESTED` | perbaikan review diperlukan |
| 4 `APPROVED` | menunggu merge berwenang |
| 5 `MERGED` | tergabung pada target |
| 6 `PROMOTED` | tahap berikutnya sudah terbukti |
| `CLOSED` | ditutup tanpa merge |

Transisi mundur sah bila bukti kedaluwarsa, target bergerak, atau review meminta perubahan; catat alasan dan ulang verifikasi terdampak.

1. Antrekan menurut dependensi dan target.
2. Catat source, target, baseline dan commit pada batch.
3. Tes satu snapshot; gunakan ulang bukti hanya bila masih relevan.
4. Bekukan commit saat menunggu approval.
5. Izinkan hanya perbaikan review dan verifikasi ulang.
6. Target bergerak: ulang preflight dan uji yang terdampak.
7. Setelah merge catat hasil environment sebelum promosi berikutnya.

Baca status aktual dengan `gh pr view <n> --json state,reviewDecision,mergeStateStatus` atau `glab mr view <n>`.

| Bila gagal | Tindakan |
|---|---|
| Tes atau pipeline | Perbaiki di cabang utama, verifikasi ulang |
| Konflik atau target bergerak | Baseline terbaru, cabang bersih, cherry-pick dan preflight |
| Bukti environment belum ada | Tahan promosi dan lengkapi bukti |
| Proteksi/izin belum tersedia | Hentikan dan minta pemilik mengonfigurasi |
| Review meminta perubahan | Kembali ke perbaikan, uji ulang snapshot |

Checkout primary tidak dipakai untuk pekerjaan paralel. Repo upstream/fork dengan workflow sendiri memakai mode process-only: aturan promosi sebagai proses, workflow upstream tidak diubah; namespace cabang sendiri diperbolehkan. MR yang mengubah skrip gerbang atau CI wajib dibaca pemilik sebelum play direct-lane-merge; sarankan CODEOWNERS dan proteksi.

Push langsung ke cabang terproteksi: tidak pernah. Approve/merge: tidak pernah, kecuali pengguna memintanya eksplisit pada MR itu; keputusan proxy tidak dapat menggantikannya. Menekan job jalur langsung atau mengubah proteksi cabang: hanya bila pengguna memintanya eksplisit pada permintaan itu.

## Environment varian

Varian hanya menerima commit yang sudah ada pada environment induknya; varian bukan tahap baru dalam rantai promosi. Tetapkan `environment_branches.custom` di profil dan `CUSTOM_ENV_BRANCHES` di CI, misalnya `training:production,demo:staging`. Nama induk adalah `production`, `development`, atau `staging`; cabang induk dan namespace mengikuti variabel CI. Gerbang memeriksa asal commit dan kesetaraan patch.
