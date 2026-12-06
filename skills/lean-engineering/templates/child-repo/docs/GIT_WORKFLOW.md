# Git workflow

Cabang, Merge Request (MR/PR), dan promosi antar environment.
Agen membaca berkas ini sebagai kebenaran untuk repo ini; bila ada `TBD` pada hal yang dibutuhkan sebuah langkah, agen berhenti dan bertanya (jangan menebak).

## 0. Profil repo (isi per repo; hanya fakta yang bisa diperiksa)

```
repo: TBD
remote: TBD
remote_branches: TBD
platform: TBD # github|gitlab
cabang_environment:       # tiga cabang ini hanya berubah lewat MR/PR
  namespace: <prefix-opsional>
  develop: TBD   -> environment development      # biasanya develop
  staging: TBD   -> environment staging          # padanan UAT
  produksi: TBD -> environment production
ci: TBD                       # apa yang berjalan; gerbang promosi wajib (bagian 4)
deploy_otomatis: ya|tidak|TBD         # bila ya: cabang mana memicu deploy ke mana
approval: TBD        # agen tidak pernah approve atau merge
versi_dan_tag: kebijakan TBD (pemilik) · status <tanggal>: <fakta: berkas versi, tag yang ada>   # kapan versi dinaikkan dan tag dibuat (sesudah merge ke produksi)
hotfix: sama-dengan-fitur | TBD       # jalur cepat melewati staging hanya bila pemilik menuliskannya di sini
verify: scripts/verify.sh {commit|fast|affected|full}
commit_checks: TBD                  # hook pre-commit; tanpa build
push_checks: TBD                    # gerbang sebelum push (mis. lint, build, tes terkait)
```

Selama `cabang_environment`, `approval`, atau `push_checks` masih `TBD`, agen tidak boleh push atau membuka MR/PR.

## 1. Penamaan cabang kerja

| Jenis perubahan | Prefiks | Contoh |
|---|---|---|
| Fitur | `feature/` | `feature/contoh-api` |
| Perbaikan bug | `fix/` | `fix/embed-error-handler` |
| Perbaikan mendesak | `hotfix/` | `hotfix/upload-validation` |

- Setelah prefiks: slug kebab-case singkat. **Slug yang sama dipakai di semua tahap** (`feature/x` → `feature-dev/x` → `feature-stg/x`) agar mudah dilacak. Satu change OpenSpec = satu slug (`change-id`).
- **Cabang utama** (`feature/`, `fix/`, `hotfix/`) selalu dibuat dari `origin/<produksi>` terbaru. Inilah sumber perubahan kanonis dan satu-satunya cabang kerja yang di-MR ke produksi.

  ```sh
  git fetch origin --prune
  git switch -c feature/<slug> origin/<produksi>
  ```
- **Cabang promosi** tidak dibuat dari cabang utama; masing-masing dibuat dari cabang environment tujuan lalu menerima commit terpilih lewat `git cherry-pick`:
  - `feature-dev/`, `fix-dev/`, `hotfix-dev/` dari `origin/<develop>`
  - `feature-stg/`, `fix-stg/`, `hotfix-stg/` dari `origin/<staging>`
- Jangan merge cabang utama ke cabang promosi, dan jangan merge cabang promosi ke mana pun. Cherry-pick menjaga baseline tiap environment; SHA commit di tiap environment berbeda dan itu disengaja.

## 2. Alur promosi (berurutan, tiap tahap harus lulus dulu)

```text
feature|fix|hotfix/<slug>   (dari origin/<produksi>, diuji lokal)
        |
        +--> cherry-pick ke *-dev/<slug>  (dari origin/<develop>)  --> MR develop
        |        merge + pipeline lulus + verifikasi Development tercatat  = DEV VERIFIED
        |
        +--> cherry-pick ke *-stg/<slug>  (dari origin/<staging>)  --> MR staging
        |        merge + pipeline lulus + verifikasi Staging tercatat      = STG VERIFIED
        |
        +--> naikkan versi (bila aturan §0) --> MR cabang utama ke produksi --> merge/deploy --> tag
```

| Tahap | Cabang promosi | MR/PR ke | Boleh dimulai bila |
|---|---|---|---|
| Development | `*-dev/` dari `origin/<develop>` | `<develop>` | snapshot cabang utama lulus `push_checks` |
| Staging | `*-stg/` dari `origin/<staging>` | `<staging>` | **DEV VERIFIED** |
| Produksi | cabang utama asli | `<produksi>` | **STG VERIFIED** dan versi dinaikkan |

- **Tidak ada loncat tahap** dan tidak ada tahap paralel: MR staging tidak dibuka sebelum develop lulus, MR produksi tidak dibuka sebelum staging lulus.
- "Lulus" = MR sudah di-merge **dan** pipeline cabang environment itu hijau **dan** uji tahap itu tercatat (bagian 6). Tanpa bukti tercatat, jangan menyatakan tahap *verified*.
- Cherry-pick: tentukan commit milik perubahan (`git log --reverse --no-merges origin/<produksi>..feature/<slug>`), cherry-pick SHA secara eksplisit, urut dari tertua, **selalu dengan `-x`** (`git cherry-pick -x <sha> ...`): baris `(cherry picked from commit <sha>)` adalah bukti asal yang diperiksa gerbang promosi. Jangan ikutkan merge commit atau commit tak terkait. Konflik diselesaikan terhadap baseline environment tujuan; setelah itu jalankan ulang uji yang terdampak.
- Temuan saat uji Development atau Staging diperbaiki **di cabang utama dulu**, lalu hanya commit perbaikan itu yang di-cherry-pick ke cabang promosi yang masih aktif. Bila perbaikan terjadi saat staging berjalan, tahap develop yang sudah lulus tidak diulang kecuali perbaikan menyentuh area yang diuji di sana.
- Jangan push langsung ke `<develop>`, `<staging>`, atau `<produksi>`. Saat membuka MR ke cabang environment, aktifkan hapus-cabang-sumber-setelah-merge.
- Fitur yang menyentuh lebih dari satu repo memakai slug yang sama di tiap repo (koordinasi di dokumen koordinasi rilis workspace).
- Cabang `feature/`, `fix/`, `hotfix/` tidak dihapus sebelum MR produksi ter-merge.

## 3. Preflight sebelum push dan sebelum MR/PR

Jalankan: sebelum membuat cabang promosi, sebelum `git push`, dan segera sebelum membuka MR/PR. Gerbang `push_checks` sudah harus lulus pada snapshot yang sama.

**Otomatis:** `scripts/preflight.sh <target> [sumber]` menjalankan langkah 1–4 di bawah (tanpa mengubah worktree), menolak dengan `EXIT=1` bila tertinggal/divergen, konflik, target bergerak, atau `develop`/`staging` tertinggal dari produksi, dan mencetak baris `preflight:` siap tempel untuk langkah 5. Rincian manual:

1. `git fetch origin --prune`.
2. Bila source sudah ada di remote: `git rev-list --left-right --count <source>...origin/<source>` (hasil: `<hanya-lokal> <hanya-remote>`). Kanan `> 0` = lokal tertinggal; keduanya `> 0` = divergen. Jangan promosikan checkout usang dan jangan pull/merge/rebase otomatis: buat cabang bersih dari baseline yang benar lalu cherry-pick commit relevan. Source yang belum di-push boleh dipakai dengan SHA snapshot yang dicatat.
3. Cabang promosi selalu dari `origin/<target>` terbaru. Setelah cherry-pick dan uji, fetch ulang lalu periksa tanpa mengubah worktree:

   ```sh
   git fetch origin --prune
   git merge-tree --write-tree origin/<target> HEAD >/dev/null   # exit 0 = bisa di-merge; selain itu = konflik (butuh git >= 2.38)
   git rev-list --count HEAD..origin/<target>                      # > 0 = target sudah bergerak
   ```

4. **Keselarasan dengan produksi (target `develop` atau `staging`).** Karena produksi dapat menerima perubahan langsung (jalur langsung, CICD bagian 6) atau peleburan darurat, `develop` dan `staging` harus memuat semua isi `master` sebelum cabang promosi dibuat dan sebelum push:

   ```sh
   git fetch origin --prune
   git rev-list --count origin/<target>..origin/<produksi>    # > 0 = <target> tertinggal dari master
   git merge-base --is-ancestor origin/<develop> origin/<produksi> && echo "develop ancestor master"   # fast-forward mungkin
   ```

   Hitung `> 0` berarti **berhenti**: selaraskan dulu `<target>` dengan `master` (fast-forward `develop`, lalu `staging`, ke `master` bila keduanya ancestor `master`; bila tidak, tandai ke pemilik) sebelum push atau membuka MR. Penyelarasan memerlukan push ke cabang terproteksi, jadi **agen tidak melakukannya sendiri**: laporkan dan minta pemilik. Tanpa langkah ini `promotion-gate` menolak MR karena commit di `master` tidak ada di tahap sebelumnya.
5. Catat hasil preflight (SHA source, SHA target, mergeable ya/tidak, waktu) di deskripsi MR atau `batch.md`. Status mergeability di platform tetap diperiksa sebelum merge.

### Bila tertinggal, divergen, atau konflik

Selesaikan dengan **cherry-pick ke cabang bersih dari baseline terbaru**, bukan dengan merge atau rebase baseline ke cabang perubahan:

1. Identifikasi commit milik perubahan saja (`git log --reverse --no-merges origin/<base>..<cabang-sumber>`).
2. `git switch -c <nama-cabang>-r2 origin/<base>`; cherry-pick SHA eksplisit.
3. Konflik: pertahankan isi baseline, tambahkan hanya perubahan fitur, `git add`, `git cherry-pick --continue`. Bila arah penyelesaian tidak jelas, `git cherry-pick --abort` dan tanya pengguna.
4. Jalankan ulang uji yang terdampak dan perbarui bukti (bagian 6).
5. Cabang lama tidak dihapus atau di-force-push tanpa permintaan eksplisit. Bila sudah di-push atau punya MR terbuka, tampilkan opsinya (`--force-with-lease` ke cabang yang sama, atau cabang `-r2` dan MR diganti) dan tunggu persetujuan.

## 4. CI dan penegakan di platform

Ringkasan lintas repo dan status terkini ada di `CICD.md` workspace.

Aturan di bagian 2 ditegakkan oleh pipeline dan proteksi cabang, bukan hanya oleh kebiasaan:

- **Pipeline** (`.gitlab-ci.yml` atau `.github/workflows/promotion-gate.yml`) berjalan di setiap MR/PR dan push:
  - `verify`: `scripts/verify.sh ci` (spasi/konflik, format berkas yang berubah, pemeriksaan khusus repo).
  - `promotion-gate`: `scripts/promotion-gate.sh <sumber> <target>`. Target `develop`: sumber harus `*-dev/`. Target `staging`: sumber `*-stg/` dan tiap commit sudah ada di `develop`. Target produksi: sumber cabang utama dan tiap commit sudah ada di `staging`. "Sudah ada" dibuktikan lewat trailer `-x` atau patch yang setara.
- **Proteksi cabang** `develop`, `staging`, `master` (GitLab): push langsung tidak diizinkan; merge hanya Maintainer lewat MR; force-push dilarang; MR hanya bisa di-merge bila pipeline hijau. Metode merge: merge commit atau fast-forward, **bukan squash** (squash menghapus trailer `-x` dan merusak bukti gerbang).
- **Pengecualian GitHub:** repo privat di plan gratis tidak mendukung proteksi cabang atau ruleset, jadi gerbang di GitHub berjalan tetapi tidak dapat dijadikan syarat wajib; kepatuhan di sana bergantung pada aturan ini sampai plan atau visibilitas repo berubah.
- **CD (deploy):** belum ada artefak atau infrastruktur; tidak ada tahap deploy. Saat ada, tambahkan satu job per cabang environment (`develop`, `staging`, `master`) dan catat di `deploy_otomatis` (bagian 0).
- Bila `.gitlab-ci.yml` atau workflow diubah, ubahnya lewat alur promosi seperti perubahan lain.

### 4a. Jalur langsung (repo GitLab)

Perubahan alat/CI/config/skrip/docs boleh memakai MR berlabel `direct`: `promotion-gate` diganti `direct-lane-check` (allowlist path) dan job manual `direct-lane-merge` yang menggabungkan ke produksi lalu menyamakan `develop` dan `staging`. Kode produk tidak boleh lewat sini. Rincian: `CICD.md` workspace.

## 5. Operasi MR/PR

- Pakai `gh` (GitHub) atau `glab` (GitLab) bila terpasang dan sudah login; login adalah langkah pengguna. Jangan membaca atau mencetak token.
- Cek MR/PR yang sudah ada untuk cabang itu sebelum membuat yang baru.
- Tampilkan dulu repo, source, target, baseline, dan judul; baru buat setelah permintaan eksplisit. Push adalah langkah terpisah yang juga butuh permintaan eksplisit.
- Baca status dari platform (`gh pr view` / `glab mr view`), bukan dari ingatan. Agen tidak approve dan tidak merge kecuali pengguna meminta eksplisit pada MR itu.
- Saat status `AWAITING_APPROVAL`, daftar commit beku; hanya perbaikan review (dengan verifikasi ulang) yang masuk.

## 6. Bukti uji

- Satu snapshot kode yang tidak berubah cukup diuji **sekali**; hasil yang masih valid dipakai ulang di tahap berikutnya. Kode berubah → ulangi hanya uji yang terdampak.
- Catat di deskripsi/aktivitas MR (atau pipeline, atau `evidence/` change): cabang, SHA/snapshot, environment, perintah atau skenario, hasil, waktu, verifier. Jangan membuat berkas status di repo ini.
- Tiap tahap environment mencatat uji di environment-nya sendiri (hasil di develop tidak menggantikan staging).

## 7. Dilarang

- Push langsung ke `<develop>`, `<staging>`, `<produksi>`; force-push; `--no-verify`; squash-merge MR ke cabang environment; `git cherry-pick` tanpa `-x`.
- Membuka MR staging sebelum develop lulus, atau MR produksi sebelum staging lulus.
- Menggunakan cabang `*-dev/` atau `*-stg/` sebagai source MR produksi.
- Merge cabang promosi ke cabang promosi lain atau kembali ke cabang utama.

## 8. Aktivasi hook (sekali per clone)

```sh
git config core.hooksPath .githooks
```

Push langsung ke cabang terproteksi: tidak pernah. Approve/merge: tidak pernah, kecuali pengguna memintanya eksplisit pada MR itu; keputusan proxy tidak dapat menggantikannya. Menekan job jalur langsung atau mengubah proteksi cabang: hanya bila pengguna memintanya eksplisit pada permintaan itu.
