# Knowledge graph

`graph_tool` di `LEAN-PROFILE.md` memilih alat graf: `graphify` (default) atau `graphity`; keduanya terintegrasi lewat `scripts/`. `graph_commands` di profil memuat perintah update dan query; tanpa perintah graf, baca berkas langsung. Install mengikuti paket masing-masing (CLI `graphify`/`graphity` di PATH); `graphity install` menyiapkan konfigurasi MCP agen bila dipakai.

Baca utuh dokumen pembuka ringkas di profil. Jika graf tersedia, query graf docs untuk requirement/keputusan/status, code untuk fungsi/dependensi/dampak, gabungan untuk lintas docs-code; cari istilah docs lalu code bila relasi gabungan lemah. Baca hanya sumber atau bagian yang dirujuk query. Gunakan graf repo individual bila tersedia. Jika graf tidak tersedia, baca langsung berkas relevan. Bangun/perbarui graf hanya bila diminta; keluaran graf tidak di-commit. Ekstraksi LLM lewat sesi agen, bukan API key. Perintah dan path graf ditentukan profil.

| Graf | graphify | graphity | Kegunaan |
|---|---|---|---|
| docs | `.graphify-docs/graph.json`; docs root dan tiap repo anak | `.graphity/graph.db` satu simpanan, mode `--docs-only` | Requirement, keputusan, status |
| code | `.graphify-code/graph.json`; AST per repo | `graphity index` penuh (docs+kode) | Fungsi, dependensi, dampak |
| gabungan | `combined-graph.json` hasil `merge-graphs` | simpanan yang sama | Pertanyaan lintas sisi; edge bisa tidak lengkap |

Query dengan budget (graphify: `graphify query "istilah" --budget 2000 --graph <path>`; graphity: `graphity search "istilah" --limit 25 --depth 1`), lalu baca hanya sumber/bagian yang ditunjuk. Untuk graphity, query bermuatan requirement memakai `graphity slice <REQ>` (docs-implementasi-test), dampak perubahan `graphity impact`, konsistensi `graphity check`.

Perbarui hanya atas permintaan dan dari sesi agen. Graphify: `/graphify . --update --no-viz`, set `GRAPHIFY_NO_AUTO_REFRESH=1` agar tidak mengubah skill di home; jangan mengirim API key ke shell. Graphity: `.graphity.yaml` memuat path docs, bahasa kode, dan exclude — disetel pemilik sesuai stack repo; `graphity init` sekali bila belum ada. Keluaran mesin (`.graphify-code/`, `.graphify-docs/`, `.graphity/`) tidak di-commit. Tanpa graf, baca berkas relevan langsung; jangan membangun graf sebagai fallback otomatis.

Gunakan `scripts/graph-update.sh docs|code|full|all` dan `scripts/graph-query.sh docs|docs-repos|code|combined <perintah graphify>` untuk graphify, `scripts/graphity-update.sh docs|code|full|all` dan `scripts/graphity-query.sh [docs|code|combined] <istilah>` untuk graphity. `--allow-stale` (graphify) memakai graf lama bila tersedia.

## Perpindahan alat (graphify ↔ graphity)

Pindahkan dengan `scripts/graph-switch.sh <graphify|graphity> [--purge]` di root. Skrip menolak bila CLI target tidak ada di PATH; menyalin skrip alat target dari folder skill bila belum ada; membuat cadangan `.bak-<waktu>` lalu menimpa `graph_tool` dan `graph_commands` di profil; melengkapi `.gitignore`; menukar rujukan query di `.agents/skills/blocked-resolver/SKILL.md`; membangun graf baru (`graphity-update.sh full`; graphify: `graph-update.sh code`, docs menyusul lewat `AGENT_ACTION /graphify`); dan menyatakan VERIFIED hanya dengan bukti — graphity: `.graphity/graph.db` ada dan `graphity doctor` lolos, graphify: `.graphify-code/graph.json` ada. `--purge` menolak bila graf baru belum terverifikasi; setelah lolos ia menghapus artefak dan skrip alat lama (`graphify-out/`, `.graphify-code/`, `.graphify-docs/`, atau `.graphity/`; keluar dari graphity memindahkan `.graphity.yaml` ke `.bak-<waktu>` — commit penghapusannya bila berkas itu tercommit). Tanpa skrip, lakukan langkah yang sama manual dengan urutan yang sama; jangan hapus graf lama sebelum graf baru lolos verifikasi, dan jangan tinggalkan profil yang menunjuk alat yang skripnya tidak ada.
