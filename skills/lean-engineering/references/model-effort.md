# Model dan effort

`criticality` mengukur akibat kesalahan: high untuk area risiko profil (mis. protocol, signing, registry, skema, lock, CI, keamanan, migrasi); medium untuk perilaku pengguna atau data persisten; low untuk docs dan baca-saja. `class = max(criticality, kompleksitas)`. Label task: `- [ ] 1. \`class:medium criticality:medium\` ...`; tanpa label medium. Deteksi sub-tugas lagi: `max(class task, deteksi sub)`; baca-saja murni boleh satu class lebih rendah, minimum low.

Gunakan tabel `model_candidates` profil untuk kandidat dan pasangan reviewer lintas keluarga. Pemilihan pelaksana dilakukan skrip `scripts/delegate-plan.sh` (masukan: model+effort sesi dan daftar sub-task dengan `criticallity`/`complexity`; keluaran: `{count, model}` atau `diri-sendiri`); class gabungan = maksimum semua sub-task, model+effort seragam, sesi dipakai bila tercantum di kandidat class. Agen tidak memilih sendiri.

Cadangan hanya untuk menyusun arsitektur atau atas permintaan eksplisit. Riset atau review untuk keputusan arsitektur berisiko di Normal bukan penyusunan arsitektur; cadangan tetap perlu permintaan eksplisit. Nama kandidat profil (mis. `Sonnet-5.5`) dipetakan ke alias atau ID harness (mis. `sonnet`) secara eksplisit; bila pemetaan tidak pasti, tanya atau umumkan. High boleh memakai tier medium bila profil menyatakan, tanpa mengurangi verifikasi. Orkestrator bekerja sendiri hanya bila memenuhi kandidat class/effort dan menang pembagian beban; selain itu delegate dengan target dan opsi effort eksplisit, bila harness dan otorisasi mengizinkan. T3: periksa `orchestrator_capabilities` sebelum delegate pertama, ulangi setelah error/pergantian provider, pilih hanya enabled dan `canRunChildTask`; lainnya periksa model, provider dan effort tersedia. Tidak ada kandidat medium/high: berhenti dan tanya; low boleh dikerjakan orkestrator. Kegagalan kuota/auth: pilih kandidat selevel lain.

Provider ekuivalen dapat memakai ID berprefiks dan nama opsi effort berbeda; verifikasi keduanya secara eksplisit. Perpindahan provider tetap handoff walau keluarga model sama. Saat limit dan pemilik meminta pindah, pilih kandidat selevel, bukan cadangan. Batas handoff antar provider default 3 per change/pekerjaan; handoff berikutnya dilarang. Pergantian model dalam sesi dan keluarga dengan konteks utuh tidak dihitung. Sebelum handoff simpan tasks, run-log dan WIP tervalidasi; sesi baru rekonsiliasi state, bukan hanya ingatan.

Pool `.agents/model-pool.json` (atau profil): satu entri per subagen aktif berisi id, model, effort, holder, class, started_at, updated_at; acquire sebelum sub-agen dibuat, release saat selesai, prune setelah 24 jam. Pool hanya mencatat; **keputusan pemilihan pelaksana ada di `scripts/delegate-plan.sh`**, yang membaca pool (hanya baca). Pool tak terbaca/ditulis: lanjutkan dan sebutkan.

Reviu independen class sama dan keluarga berbeda dari penulis; bila tak tersedia, umumkan satu-model. Dua kegagalan sama naik satu class; high gagal dua kali pada tier medium: berhenti dan tanya, cadangan perlu izin eksplisit. Tiga kegagalan sama tetap BLOCKED. Kalibrasi class dari dampak dan hasil nyata, jangan turunkan class tanpa keputusan pemilik. Run-log mencatat class task/sub, alasan deteksi, model/effort, hasil, verifikasi, intervensi dan handoff bernomor.

## Definisi dan pemilihan

| Tingkat | Criticality | Kompleksitas |
|---|---|---|
| low | Dokumen, format, eksplorasi baca-saja | Langkah sederhana dan jelas |
| medium | Perilaku pengguna atau data persisten | Beberapa komponen atau keputusan |
| high | Protocol, signing, registry, skema, lock, CI, keamanan, migrasi | Integrasi rumit atau ketidakpastian tinggi |

Class adalah maksimum keduanya; kompleksitas tidak menurunkan criticality. Gunakan `model_candidates` profil dan saring reviewer yang berbeda keluarga sebelum pembagian beban.

Hasil deteksi ulang sub-tugas wajib ditulis di brief subagen dan run-log. Bila harness tidak dapat menjalankan kandidat class, gunakan kandidat yang dapat dijalankan; bila tidak ada, catat di run-log dan tanyakan (BLOCKED.md saat goal aktif). Permintaan mengaktifkan atau memakai provider wajib melalui pemeriksaan ketersediaan harness: provider yang tidak muncul atau disabled tidak boleh dipakai meski tercantum di tabel. Handoff keempat tidak dilakukan: lanjutkan dengan kandidat yang masih dapat berjalan dan tunggu kuota pulih, atau berhenti dan tanya.

## Delegasi per harness

- Hanya bila harness adalah T3 Code: `orchestrator_capabilities` sebelum delegate pertama, ulang setelah error atau perubahan provider; `delegate_task` dengan `target.providerInstanceId`, `target.model`, dan `target.options` eksplisit. Default katalog dapat melanggar effort tabel.
- Claude: `Agent` dengan parameter `model` wajib diisi (alias: `Haiku-5.5`→`haiku`, `Sonnet-5.5`→`sonnet`, `Opus-5.5`→`opus`; nama lain tidak dapat dijalankan oleh `Agent`) dan, bila tool menyediakan parameter `effort`, isi sesuai kandidat (skill ini memintanya secara eksplisit). Tanpa `model`, sub-agen mewarisi atau memakai default dan melanggar tabel. Kandidat non-Claude tidak dapat dijalankan lewat `Agent`; umumkan dan pakai kandidat Claude yang memenuhi class.
- Codex: `spawn_agent` dengan model dan effort eksplisit bila diperlukan dan diizinkan.
- Harness lain (mis. Kilo, Cursor, Gemini CLI): pakai mekanisme subagen native harness itu dengan model dan effort eksplisit; bila tidak ada mekanisme delegasi, jangan mengarang perintah: umumkan, kerjakan hanya bila sesi memenuhi kandidat class, selain itu tanya.
- Provider ekuivalen: misalnya model ber-ID prefix provider lain dapat memakai opsi `effort`, bukan `thought_level`. Verifikasi ID dan nama opsi; model tanpa opsi effort yang diperlukan tidak memenuhi syarat.

## Perpindahan dan pool

Switch in-session dengan konteks utuh tidak dihitung sebagai handoff; pindah provider membuat sesi baru dengan handoff berbudget terbatas dan tanpa jaminan seluruh lampiran/state native ikut. Simpan task, run-log, bukti dan commit WIP tervalidasi dulu; penerima rekonsiliasi. Handoff maksimum sesuai profil, default tiga.

Di jalur Normal pool tetap dipakai saat mendelegasikan (acquire/release), tetapi tanpa change OpenSpec, goal, loop ReAct, label task atau run-log.

Pool array JSON: `id`, `model`, `effort`, `holder`, `class`, `started_at`, `updated_at`. `scripts/model-pool.sh` menyediakan acquire, touch, list, release dan prune; touch berkala, lepaskan saat selesai; lebih dari 24 jam boleh dipangkas.

Pemilihan pelaksana dilakukan `scripts/delegate-plan.sh` secara deterministik (agen tidak memilih sendiri): (1) class gabungan = maksimum `max(criticallity, complexity)` semua sub-task; (2) kandidat = `model_candidates[class]`, disaring `--only-models` (model yang dapat dijalankan harness); (3) kandidat dengan 3 sub-agen aktif di pool dilewati, semua penuh = EXIT=3 (tunggu atau tanya pengguna); (4) sesi dipakai bila tercantum dan tidak penuh (`diri-sendiri` bila sub-task tunggal); (5) selain itu kandidat dengan beban aktif terendah, seri: keluarga berbeda dari sesi, seri lagi: urutan profil. Opsi `--usage` (atau `--usage-file F`) memeringkat kandidat menurut sisa kuota: minimum `remaining_percent` semua window provider (glm=zai, gpt=codex, haiku/sonnet/opus=claude), terbesar dulu sampai batas 3 aktif; kuota 0% dibuang; provider tanpa data diurutkan terakhir (tidak dianggap 0%); `usage_command` gagal: diabaikan dan skrip memakai aturan beban. Opsi `--reviewer` menambah field `reviewer` (class medium/high): kandidat bebas dari keluarga berbeda dari pelaksana dengan peringkat yang sama; `null` berarti tidak ada kandidat lintas keluarga, dan reviu satu-model wajib diumumkan. Hasil `--usage` adalah snapshot; jangan dipanggil berulang (lihat bagian berikut).

Satu pemenang class tertinggi menjalankan batch; bila limit, sisa berpindah ke kandidat selevel. Pool tidak tersedia: lanjut aturan biasa dan ungkapkan. Dua kegagalan sama naik class; high gagal dua kali pada tier medium berhenti dan tanya. Tiga kegagalan sama menjadi BLOCKED. Run-log mencatat semua pemilihan, deteksi, verifikasi, intervensi dan nomor handoff.

## Sisa kuota dan batas paralel

Peringkat ini dihitung `scripts/delegate-plan.sh --usage`; bagian di bawah menjelaskan aturan dan batasannya, bukan langkah manual.

Bila profil menetapkan `usage_command` (bawaan: `python3 -I .agents/skills/lean-engineering/scripts/usage.py --provider all`; skrip bagian skill ini, read-only, exit 1 bila ada provider gagal), jalankan sekali per keputusan pembagian beban pada kandidat setara dan baca sisa jendela 5-jam dan mingguan tiap provider. Aturan:

1. Hanya memeringkat kandidat yang sudah lolos class, reviewer dan limit; sisa kuota bukan alasan menurunkan class.
2. Sisa kuota kandidat = yang lebih kecil antara sisa 5-jam dan sisa mingguan providernya (jendela yang paling dulu membatasi). Peringkat tertinggi = sisa terbesar.
3. Kandidat teratas menerima task baru sampai ada 3 task paralel aktif atas namanya di pool; task ke-4 dan seterusnya pindah ke kandidat setara berikutnya menurut peringkat yang sama.
4. Aturan ini berlaku per task terpisah. Sub-agen yang dibuat dalam satu task (multi-sub-agen) tidak dipecah dan tetap memakai model task itu.
5. Provider tanpa data (provider tak didukung, status `error`, atau nilai `null`) tidak dibuang dan tidak dianggap 0% terpakai; peringkatkan setelah yang berdata, lalu pakai beban aktif terendah. `usage_command` gagal atau tak ada: aturan beban biasa dan sebutkan.
6. Hasil `usage_command` adalah snapshot; ulangi bila lebih dari kira-kira 15 menit atau setelah handoff/limit. Jangan polling.
7. Catat di run-log perintah, ringkasan sisa tiap kandidat, pemenang, dan jumlah paralel aktif.
