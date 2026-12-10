# Perutean

| Jalur | Termasuk |
|---|---|
| Lean | Membuat spesifikasi; development termasuk PoC kode; audit atau analisis kode/data; bug fix; testing; deploy. Hasil berupa laporan tetap Lean. |
| Normal | Ide, riset, pengumpulan requirement, status, audit/analisis dokumen, penjelasan dan review diff/PR. |

Pisahkan permintaan campuran: jawab riset secara Normal; implementasi menunggu permintaan pengguna. Beralih Normal → Lean hanya atas permintaan. Bila ragu apakah diminta jawaban atau perubahan, tanyakan satu pertanyaan: “Kerjakan lewat jalur Lean, atau jawab biasa saja?” Jangan buat change atau goal sebelum jawaban. Audit memindai area kode/data untuk cacat; review diff/PR adalah Normal. Menyebut OpenSpec pada ide/riset tetap Normal; `openspec-explore` boleh dipakai tanpa change atau goal.

Normal tidak memakai change/proposal OpenSpec, goal, brownfield onboarding, refleksi terbatas, Adaptive Verification, batching, release coordinator, evals atau tracing. Baca dokumen pembuka profil dan query graf sesuai [knowledge graph](knowledge-graph.md); repo anak read-only, tanpa commit, push, perubahan status atau berkas di luar permintaan. Dokumen root hanya ditulis bila diminta. Skill penggalian requirement dan istilah diperbolehkan.

Alokasi model tetap berlaku: `class = max(criticality, kompleksitas)`. Normal low: penjelasan, status, ide ringan dan riset dokumentasi; medium: riset/review yang mendasari keputusan desain atau review diff produksi; high: review/riset mendalam pada area risiko profil untuk keputusan berisiko. **Langkah wajib sebelum menjawab (Normal):** (1) tulis satu baris `class:… criticality:… kompleksitas:…` beserta alasannya di jawaban, tanpa label task/run-log; (2) bandingkan class itu dengan model dan effort sesi saat ini terhadap `model_candidates` profil; (3) putuskan: sesi sudah memenuhi kandidat class → kerjakan sendiri; class low dan sesi lebih tinggi atau sama → kerjakan sendiri tanpa delegasi; class lebih tinggi dari sesi, atau pekerjaan berat yang cukup untuk kandidat lebih murah → delegasikan lewat mekanisme subagen harness yang sedang dipakai (lihat "Delegasi per harness" di [model-effort](model-effort.md); jangan mengasumsikan satu harness), dengan model dan effort eksplisit, dan dengan brief yang memuat class, alasan, dan pembatasan Normal (read-only, tanpa commit); (4) tulis hasil keputusan (`dikerjakan sendiri` atau `didelegasikan ke <model:effort>`) di jawaban. Harness tanpa mekanisme delegasi atau tanpa kandidat yang dapat dijalankan: tanyakan satu pertanyaan, jangan diam-diam memakai model sesi. Reviu lintas keluarga dan eskalasi berlaku; kegagalan ketiga berhenti dan tanya. Area risiko profil (mis. skema, migrasi, signing, registry, keamanan, CI) selalu menaikkan class ke high, termasuk untuk review diff. **Pool di Normal:** delegasi Normal tetap acquire dan release di `.agents/model-pool.json` lewat `scripts/model-pool.sh` agar pembagian beban dan batas paralel melihatnya; pool tak terbaca: lanjut dan sebutkan. Hanya itu yang ikut: Normal tidak membuat change OpenSpec, goal, loop ReAct per task, label task, atau run-log; itu yang membedakan Normal dari Lean. **Reviu lintas keluarga** di Normal wajib hanya bila hasilnya dipakai untuk keputusan (class medium ke atas); tanpa kandidat keluarga lain, umumkan reviu satu-model. **Effort:** bila harness tidak dapat mengatur effort secara native, tulis effort yang dimaksud di brief dan umumkan bahwa itu tidak dapat dijamin.

Contoh Lean: buat spesifikasi API, implementasi NestJS, tes Flutter, audit data PHP, deploy staging. Normal: ide harga, riset kompetitor, status change, konsistensi istilah docs, review PR Nuxt.

## Matriks keputusan

| Aspek | Lean | Normal |
|---|---|---|
| Jenis | Membangun, audit kode/data, tes, deploy | Ide, status, riset, review dan audit dokumen |
| OpenSpec/goal | Change dan goal setelah persetujuan | Tidak; explore hanya bila OpenSpec disebut eksplisit |
| Mekanisme dilewati | Tidak ada secara otomatis | Onboarding, refleksi terbatas, adaptive verification, batching, coordinator, evals/tracing |
| Konteks | Dokumen pembuka dan graf | Sama; status dari tracker dan Git secara read-only |
| Repo anak | Sesuai otorisasi dan instruksi repo | Read-only; tanpa commit, push atau perubahan status |
| Dokumen root | Artefak change sesuai proses | Hanya bila diminta |

1. Klasifikasikan bagian permintaan secara terpisah.
2. Audit kode/data tetap Lean walau hasilnya laporan.
3. Review diff/PR dan audit dokumen adalah Normal.
4. Permintaan campuran: riset Normal, implementasi menunggu permintaan.
5. Normal ke Lean hanya atas permintaan pengguna.
6. Bila maksud tindakan ambigu, tanya satu pertanyaan sebelum membuat change/goal.
7. OpenSpec eksplisit untuk ide/riset tidak mengubah jalur Normal.

Normal boleh memakai `grilling`, `grill-with-docs`, dan `domain-modeling`; pemetaan class, pembagian beban, reviu lintas keluarga dan eskalasi tetap berlaku. Gunakan alasan class/model di jawaban atau brief; tanpa tasks label dan run-log. Kegagalan ketiga: berhenti dan tanya.

| Permintaan | Jalur |
|---|---|
| Buat spesifikasi API | Lean |
| Implementasi NestJS | Lean |
| Perbaiki bug Nuxt | Lean |
| Jalankan tes Flutter | Lean |
| Audit data aplikasi PHP | Lean |
| Deploy staging | Lean |
| Review diff NestJS | Normal |
| Ide fitur Nuxt | Normal |
| Status tes Flutter | Normal |
| Jelaskan arsitektur PHP | Normal |
| Audit istilah dokumentasi | Normal |
| Riset kompetitor | Normal |

Agen sendiri menentukan ragu: kata kerja membangun tidak jelas atau hasil dapat berupa jawaban maupun perubahan. Deskripsi skill OpenSpec yang cocok bukan alasan masuk Lean; status change cukup dibaca dari tasks.md.
