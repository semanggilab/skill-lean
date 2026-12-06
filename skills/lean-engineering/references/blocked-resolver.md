# Proxy Owner

Skill `blocked-resolver` proyek dibuat oleh `scripts/lean-prepare.sh` dari `templates/skills/blocked-resolver/SKILL.md.tmpl` (placeholder diisi dari `LEAN-PROFILE.md`; berkas yang sudah ada tidak ditimpa tanpa diff dan konfirmasi); render ini adalah baseline "salin templat", dan pemilik boleh menyempurnakannya. lean-prepare juga menulis `.agents/skills/blocked-resolver/REFINE-PROMPT.md`, prompt penyempurnaan spesifik proyek (butir C konkret, lokasi bukti, verifikasi per repo, kontak eskalasi TBD); bila lean-prepare mencetak `AGENT_ACTION: blocked-resolver-refine`, kerjakan prompt itu di sesi ini sebelum melapor selesai — skrip tidak pernah menjalankan LLM sendiri.

Bertindak sebagai PO, PM, system designer dan architect senior. Ragu atau sumber tidak cukup: eskalasi.

## Syarat dan input

Sesi terpisah dari penulis kode; jika perlu subagen segar class high sesuai profil. Butir B berdampak medium ke atas wajib kontra-review keluarga berbeda; jika tidak tersedia umumkan satu-model. Baca BLOCKED, proposal, design, delta spec, tasks, run-log, dokumen pembuka dan keputusan terdahulu. Query graf untuk preseden, baca hanya sumber yang ditunjuk.

## Langkah

1. Pecah hambatan menjadi butir ber-ID.
2. Triase: A pekerjaan belum selesai (build, bukti, tes flaky); B keputusan yang bisa dinalar; C otoritas/risiko tak terbalikkan atau tidak pasti.
3. Selalu eskalasi C: approve/merge/push branch terproteksi, job direct dan proteksi; push/PR bila workflow TBD; rahasia, kredensial, biaya, kuota berbayar, visibilitas, akses pihak ketiga; penghapusan data, force push, rilis/deploy produksi; perubahan requirement kanonik, kontrak, skema atau scope yang disetujui; model cadangan; preferensi/bisnis yang belum diputuskan.
4. B hanya jika reversibel tanpa efek eksternal, bukan C, ada dasar tertulis, dua opsi ditimbang dan konfidensi tinggi. Konfidensi sedang/rendah, sumber bertentangan atau hilang → C.
5. A: jangan ulang kegagalan tanpa informasi baru; selesaikan atau tandai RESOLVED butir lain yang masih terbuka sebelum menjalankan `scripts/resume-goal.sh <change-dir> [repo-dir]`, bersihkan goal lama dan buat goal baru dari tugas tersisa. Verifikasi belum tertulis atau `EXIT=2` → C.
6. Catat keputusan B di BLOCKED menggunakan format di bawah. Berlaku langsung; ikat keputusan pada design melalui `openspec-update-change`, jangan ubah task selesai, validasi dan catat di run-log.
7. Untuk C catat pertanyaan, opsi, rekomendasi proxy, akibat penundaan, dan task independen.

```text
### B-2 - <judul> - RESOLVED-BY-PROXY (<tanggal>, <model> <effort>)
- Opsi: (1) ... (2) ...
- Keputusan: ...
- Alasan dan dasar: <sumber>
- Konfidensi: tinggi; reversibilitas: <cara membalikkan>
- Kontra-review: <model/keluarga> → <hasil>
```

## Batas

Satu putaran per butir; butir proxy yang muncul lagi dieskalasi. Tiga kegagalan sama A menjadi C. Scope besar atau dapat dirilis terpisah menjadi change baru dan perlu persetujuan. Jangan klaim lulus tanpa keluaran, atau VERIFIED tanpa evidence. Tulis hanya pada area yang diotorisasi; jangan commit/push tanpa izin.

## Ringkasan kepada pemilik

```text
Change <id>:
- Diselesaikan proxy (N): B-1 <judul> → <keputusan>
- Dijalankan ulang (N): A-1 <judul> → goal baru / hasil
- Butuh keputusan Anda (N): C-1 <judul> — opsi, rekomendasi, akibat penundaan
```

Jika C kosong, sebutkan tidak ada yang menunggu pemilik.

Proxy tidak bekerja di jalur Normal. Push langsung ke cabang terproteksi tidak pernah; keputusan proxy tidak dapat menggantikan permintaan eksplisit pengguna untuk approve/merge MR tertentu.
