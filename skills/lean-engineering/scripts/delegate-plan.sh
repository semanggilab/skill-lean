#!/usr/bin/env bash
# Terjemahkan penilaian sub-task menjadi keputusan delegasi, deterministik (tanpa LLM, tanpa jaringan).
#
# Masukan (stdin atau --input FILE), JSON:
#   {"session":{"model":"sonnet 5.5","effort":"medium"},
#    "subtasks":[{"id":1,"criticallity":"high","complexity":"medium"}, ...]}
# Keluaran (stdout), satu objek JSON:
#   {"count":N,"model":"<model>:<effort>"}            -> buat N sub-agen dengan model+effort itu (seragam)
#   {"count":1,"model":"diri-sendiri"}                -> hanya bila subtask tunggal dan hasil == sesi
# Aturan:
#   class tiap subtask = max(criticallity, complexity); class gabungan = maksimum semua subtask (seragam).
#   Kandidat = model_candidates[class] di LEAN-PROFILE.md (dicari dari cwd ke atas, atau env LEAN_PROFILE).
#   Kandidat dengan 3 sub-agen aktif di pool (.agents/model-pool.json, hanya dibaca; env MODEL_POOL_FILE) dilewati.
#   Bila sesi (model+effort, setelah normalisasi) tercantum di kandidat yang masih bebas, hasilnya = sesi; selain itu
#   kandidat dengan beban aktif terendah, seri: keluarga berbeda dari sesi, seri lagi: urutan profil. Semua penuh: EXIT=3. "diri-sendiri" hanya bila subtask tepat satu dan hasil == sesi.
#   --usage / --usage-file F: peringkat kandidat menurut sisa kuota (usage_command profil + --json, atau JSON yang sama
#   dari berkas). Sisa kuota kandidat = minimum remaining_percent provider-nya (glm=zai, gpt=codex, haiku/sonnet/opus=claude);
#   kuota terbesar dipilih dulu (batas 3 aktif tetap berlaku); kuota 0% dibuang; tanpa data diurutkan terakhir. Gagal: abaikan.
#   --reviewer: tambahkan field "reviewer" (class medium/high; keluarga berbeda dari pelaksana; null = reviu satu-model).
#   --only-models a,b  menyaring kandidat ke model yang dapat dijalankan harness (mis. Claude Code:
#   haiku-5.5,sonnet-5.5,opus-5.5). Tidak ada kandidat tersisa: EXIT=3, tanpa keluaran JSON (tanya pengguna).
# Normalisasi nama: huruf kecil; spasi/underscore -> '-'; awalan 'claude-' dibuang; 'x-5-5' -> 'x-5.5'.
# Level sah: low|medium|high (ejaan 'criticallity' dan 'criticality' sama-sama diterima).
# Kode keluar: 0 ok; 64 masukan tidak sah; 3 profil/kandidat tidak ada.
set -uo pipefail
IFS= read -r -d '' PYSRC <<'PY'
import json, os, pathlib, re, sys

def die(code, msg):
    print(msg, file=sys.stderr); print(f'EXIT={code}', file=sys.stderr); sys.exit(code)

args = sys.argv[1:]; src = None; only = None; use_usage = False; usage_file = None; want_reviewer = False
while args:
    a = args.pop(0)
    if a == '--input' and args: src = args.pop(0)
    elif a == '--usage': use_usage = True
    elif a == '--usage-file' and args: usage_file = args.pop(0)
    elif a == '--reviewer': want_reviewer = True
    elif a == '--only-models' and args: only = {norm for norm in args.pop(0).split(',') if norm}
    else: die(64, f'Opsi tidak dikenal: {a}')

def norm_model(m):
    m = str(m).strip().lower().replace('_', '-').replace(' ', '-')
    m = re.sub(r'^claude-', '', m)
    m = re.sub(r'-(\d+)-(\d+)$', r'-\1.\2', m)
    return m

if only is not None: only = {norm_model(x) for x in only}
try:
    data = json.loads(open(src).read() if src else sys.stdin.read())
except Exception as e:
    die(64, f'JSON tidak sah: {e}')
try:
    sm = norm_model(data['session']['model']); se = str(data['session']['effort']).strip().lower()
    subs = data['subtasks']
    assert isinstance(subs, list) and subs, 'subtasks kosong'
    assert sm and se, 'session.model dan session.effort wajib'
except Exception as e:
    die(64, f'Masukan tidak lengkap: {e!r}')
rank = {'low': 0, 'medium': 1, 'high': 2}; names = ['low', 'medium', 'high']
cls = 0
for n, s in enumerate(subs, 1):
    if not isinstance(s, dict) or s.get('id') != n:
        die(64, f'id sub-task harus berurut 1..n; ditemukan {s.get("id") if isinstance(s, dict) else s!r} pada posisi {n}')
    crit = str(s.get('criticallity', s.get('criticality', ''))).strip().lower()
    comp = str(s.get('complexity', '')).strip().lower()
    if crit not in rank or comp not in rank:
        die(64, f'sub-task {n}: level harus low|medium|high (criticallity={crit!r}, complexity={comp!r})')
    cls = max(cls, rank[crit], rank[comp])
klass = names[cls]

env = os.environ.get('LEAN_PROFILE')
prof = pathlib.Path(env) if env else next((d / 'LEAN-PROFILE.md' for d in [pathlib.Path.cwd(), *pathlib.Path.cwd().parents] if (d / 'LEAN-PROFILE.md').is_file()), None)
if not prof or not prof.is_file(): die(3, 'LEAN-PROFILE.md tidak ditemukan (atau set LEAN_PROFILE).')
cands = {}; sec = None; cur = None
for line in prof.read_text().splitlines():
    if re.match(r'^model_candidates:\s*$', line): sec = True; continue
    if sec and re.match(r'^\S', line): break
    if sec:
        m = re.match(r'^  (\w+):\s*$', line)
        if m: cur = m.group(1); cands[cur] = []; continue
        m = re.match(r"^    - ['\"]?([^'\"]+?)['\"]?\s*$", line)
        if m and cur:
            mod, _, eff = m.group(1).rpartition(':')
            cands[cur].append((norm_model(mod), eff.strip().lower()))
lst = cands.get(klass) or []
if only is not None: lst = [c for c in lst if c[0] in only]
if not lst: die(3, f'Tidak ada kandidat untuk class {klass} (profil {prof}, filter {sorted(only) if only else "-"}). Tanyakan pengguna.')
# Beban aktif dari pool (hanya baca; entri > 24 jam dianggap basi). Batas 3 sub-agen aktif per kandidat.
import datetime as dt
pool_path = pathlib.Path(os.environ.get('MODEL_POOL_FILE') or prof.parent / '.agents/model-pool.json')
load = {}
try:
    now = dt.datetime.now(dt.timezone.utc)
    for e in json.loads(pool_path.read_text()):
        try:
            if (now - dt.datetime.fromisoformat(e['updated_at'])).total_seconds() > 86400: continue
        except Exception: pass
        k = (norm_model(e['model']), str(e['effort']).strip().lower()); load[k] = load.get(k, 0) + 1
except Exception:
    pass  # pool tak ada atau tak terbaca: anggap kosong
LIMIT = 3
free = [c for c in lst if load.get(c, 0) < LIMIT]
if not free: die(3, f'Semua kandidat class {klass} sudah {LIMIT} sub-agen aktif ({ {f"{m}:{e}": load.get((m, e), 0) for m, e in lst} }). Tunggu atau tanyakan pengguna.')
fam = lambda m: 'claude' if m.split('-')[0] in ('haiku', 'sonnet', 'opus') else m.split('-')[0]
provider = lambda m: {'claude': 'claude', 'glm': 'zai', 'gpt': 'codex'}.get(fam(m), fam(m))
# Sisa kuota (opsional): --usage menjalankan usage_command profil + '--json'; --usage-file membaca JSON yang sama.
# remaining kandidat = minimum remaining_percent semua window provider-nya; tanpa data => None (tidak dibuang, diurutkan terakhir).
rem = {}; have_usage = False
raw = None
if usage_file:
    try: raw = json.loads(open(usage_file).read())
    except Exception as e: print(f'usage-file tak terbaca: {e}', file=sys.stderr)
elif use_usage:
    m_ = re.search(r"(?m)^usage_command:\s*['\"]?(.+?)['\"]?\s*$", prof.read_text())
    if m_:
        import shlex, subprocess
        try:
            r_ = subprocess.run(shlex.split(m_.group(1)) + ['--json'], capture_output=True, text=True, timeout=60, cwd=prof.parent)
            raw = json.loads(r_.stdout)
        except Exception as e: print(f'usage_command gagal: {type(e).__name__}', file=sys.stderr)
    else: print('profil tanpa usage_command', file=sys.stderr)
if raw:
    provs = raw.get('providers', {})
    for c in lst:
        d = provs.get(provider(c[0]), {})
        ws = [w['remaining_percent'] for w in d.get('windows', []) if isinstance(w.get('remaining_percent'), (int, float))]
        rem[c] = min(ws) if ws and d.get('status') == 'ok' else None
    have_usage = any(v is not None for v in rem.values())
if have_usage:
    limited = [c for c in free if rem.get(c) == 0]   # limit habis: dibuang, bukan diturunkan
    free = [c for c in free if rem.get(c) != 0]
    if not free: die(3, f'Semua kandidat class {klass} terkena limit kuota ({[f"{m}:{e}" for m, e in limited]}). Tunggu reset atau tanyakan pengguna.')
def key(c):
    if have_usage: return (rem.get(c) is None, -(rem.get(c) or 0), lst.index(c))   # kuota terbesar dulu, tanpa data terakhir
    return (load.get(c, 0), fam(c[0]) == fam(sm), lst.index(c))                     # beban terendah, keluarga beda dari sesi, urutan profil
if (sm, se) in free: pick = (sm, se)            # sesi dipakai bila memenuhi, tidak penuh dan tidak terkena limit
else: pick = min(free, key=key)
res = f'{pick[0]}:{pick[1]}'
out = {'count': len(subs), 'model': 'diri-sendiri' if (len(subs) == 1 and pick == (sm, se)) else res}
if want_reviewer:
    # reviewer lintas keluarga: hanya class medium/high; keluarga berbeda dari pelaksana; null => reviu satu-model (umumkan)
    others = [c for c in free if fam(c[0]) != fam(pick[0])] if klass != 'low' else []
    out['reviewer'] = (lambda c: f'{c[0]}:{c[1]}')(min(others, key=key)) if others else None
    if klass != 'low' and not others: print('reviewer lintas keluarga tidak tersedia: reviu satu-model, umumkan', file=sys.stderr)
print(json.dumps(out, ensure_ascii=False))
print(f'class={klass} sesi={sm}:{se} kandidat={[f"{m}:{e}={load.get((m, e), 0)}aktif" + (f"/{rem[(m, e)]}%" if have_usage and rem.get((m, e)) is not None else "") for m, e in lst]} EXIT=0', file=sys.stderr)
PY
python3 -I -c "$PYSRC" "$@"
