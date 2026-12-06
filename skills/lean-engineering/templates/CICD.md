# CI/CD workspace

Isi profil dan fakta platform sebelum mengaktifkan. Nilai TBD bukan izin.

## 1. Alur

Cabang utama fitur dari produksi; cherry-pick `-x` ke cabang promosi dari target. Promosi berurutan: development → staging → produksi. Setiap tahap memerlukan merge, pipeline hijau dan bukti uji environment.

## 2. Cabang dan environment

| Cabang | Environment | Deploy otomatis |
|---|---|---|
| `<develop>` | development | TBD |
| `<staging>` | staging/UAT | TBD |
| `<produksi>` | production | TBD |

Namespace cabang per repo ditentukan profil; jangan menganggap semua repo sama.

## 3. Job CI

`verify` menjalankan `scripts/verify.sh ci`; `promotion-gate` memeriksa pola cabang dan asal commit. Job build/test dan deployment ditetapkan per repo. CD tidak dianggap aktif sampai dikonfigurasi dan dibuktikan.

## 4. Gerbang promosi

| Target | Sumber | Syarat |
|---|---|---|
| develop | `*-dev/<slug>` | snapshot utama lulus push checks |
| staging | `*-stg/<slug>` | DEV VERIFIED dan commit ada di develop |
| produksi | `feature|fix|hotfix/<slug>` | STG VERIFIED dan commit ada di staging |

## 5. Penegakan platform

GitLab: lindungi cabang environment, larang force push, wajibkan pipeline dan merge berwenang; gunakan merge commit atau fast-forward, bukan squash. GitHub: konfigurasikan branch protection/ruleset bila tersedia; pada paket yang tidak mendukungnya gerbang mungkin tidak dapat diwajibkan, catat keterbatasannya. Pengaturan platform diverifikasi pemilik.

| Repo | Platform | Proteksi | CI | Deploy | Status |
|---|---|---|---|---|---|
| TBD | TBD | TBD | TBD | TBD | TBD |

## 6. Jalur langsung opsional

GitLab dapat memakai MR berlabel `direct`, allowlist path untuk alat/CI/config/skrip/docs dan job manual; kode produk dilarang. Agen tidak menekan job atau mengubah/memulihkan proteksi tanpa instruksi eksplisit. Catat allowlist dan pemilik job di profil.

## 7. Bila gagal

| Kondisi | Tindakan |
|---|---|
| CI gagal | Perbaiki sumber dan ulang pemeriksaan terdampak |
| Konflik atau target bergerak | Cabang bersih dari target baru, cherry-pick dan preflight |
| Bukti tahap tidak ada | Tahan promosi dan lengkapi bukti |
| Proteksi atau izin hilang | Eskalasi ke pemilik |

## Variabel skrip dan pemetaan profil

| Variabel | Field profil / penggunaan |
|---|---|
| `PROD_BRANCH` | `environment_branches.production` |
| `DEV_BRANCH` | `environment_branches.development` |
| `STG_BRANCH` | `environment_branches.staging` |
| `BRANCH_NS` | `repos[].branch_namespace`, jika tidak ada `environment_branches.namespace` |
| `VERIFY_BASE` | basis diff CI yang diverifikasi |
| `VERIFY_FAST_CMD` | `repos[].verify.fast` |
| `VERIFY_AFFECTED_CMD` | `repos[].verify.affected` |
| `VERIFY_FULL_CMD` | `repos[].verify.full` |
| `VERIFY_COMMIT_EXTRA` | pemeriksaan commit tambahan |
| `VERIFY_STRICT` | `1` menggagalkan alat yang dilewati |
| `DIRECT_LANE_PATHS` | `direct_lane.allowlist` sebagai regex |
| `DIRECT_LANE_USERS` | pengguna yang diizinkan menjalankan job |
| `DIRECT_LANE_KEY` | kunci rahasia tipe file dari platform; jangan simpan di profil |

Sesuaikan nilai CI dengan profil. MR yang mengubah skrip gerbang atau CI wajib dibaca pemilik sebelum play `direct-lane-merge`; sarankan CODEOWNERS dan proteksi. Skrip gerbang diambil dari target; bootstrap pertama memakai sumber dengan peringatan dan memerlukan pemeriksaan pemilik.
