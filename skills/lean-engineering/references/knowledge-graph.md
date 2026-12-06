# Knowledge graph

`graph_tool` di `LEAN-PROFILE.md` memilih alat graf: `graphify` (default, terintegrasi) atau `graphity` — belum terintegrasi, jadi cara install dan `graph_commands` tinggal TBD untuk diisi pemilik; tanpa perintah graf, baca berkas langsung.

Baca utuh dokumen pembuka ringkas di profil. Jika graf tersedia, query graf docs untuk requirement/keputusan/status, code untuk fungsi/dependensi/dampak, gabungan untuk lintas docs-code; cari istilah docs lalu code bila relasi gabungan lemah. Baca hanya sumber atau bagian yang dirujuk query. Gunakan graf repo individual bila tersedia. Jika graphify/graf tidak tersedia, baca langsung berkas relevan. Bangun/perbarui graf hanya bila diminta; keluaran graf tidak di-commit. Ekstraksi LLM lewat sesi agen, bukan API key; set `GRAPHIFY_NO_AUTO_REFRESH=1` agar tidak mengubah skill di home. Perintah dan path graf ditentukan profil.

| Graf | Isi | Kegunaan |
|---|---|---|
| docs | Dokumen root dan dokumen repo | Requirement, keputusan, status |
| code | AST kode per repo | Fungsi, dependensi, dampak |
| gabungan | Docs dan kode | Pertanyaan lintas sisi; edge bisa tidak lengkap |

Baca dokumen pembuka profil utuh; query graf dengan budget (contoh `graphify query "istilah" --budget 2000 --graph <path>`), lalu baca hanya sumber/bagian yang ditunjuk. Gunakan graf repo individual untuk cakupan satu repo. Jika graf gabungan berisik, cari istilah di docs dahulu lalu code.

Perbarui hanya atas permintaan dan dari sesi agen. Docs: `/graphify . --update --no-viz`; code: ekstraksi AST lokal; gabungan: ekstraksi dokumen melalui agen dan AST lokal. Jangan mengirim API key ke shell. Set `GRAPHIFY_NO_AUTO_REFRESH=1`. Keluaran mesin tidak di-commit. Tanpa graf atau graphify, baca berkas relevan langsung; jangan membangun graf sebagai fallback otomatis.

Gunakan `scripts/graph-update.sh docs|code|full|all` untuk pembaruan yang diminta dan `scripts/graph-query.sh docs|code|combined <argumen>` untuk query. `--allow-stale` memakai graf lama bila tersedia.
