#!/usr/bin/env python3
"""Uji delegate-plan.sh: python3 -I scripts/test_delegate_plan.py (dari folder skill atau root)."""
import datetime as dt, json, os, pathlib, subprocess, tempfile, unittest

SCRIPT = pathlib.Path(__file__).with_name('delegate-plan.sh')
PROFILE = """model_candidates:
  low:
    - 'GLM-5.3-Flash:low'
    - 'Haiku-5.5:low'
  medium:
    - 'GLM-5.3-Flash:high'
    - 'Sonnet-5.5:medium'
    - 'gpt-6.1-terra:medium'
  high:
    - 'Sonnet-5.5:medium'
    - 'gpt-6.1-terra:medium'
  reserve:
    - 'Opus-5.5:medium'
other: 1
"""

class T(unittest.TestCase):
    def setUp(self):
        self.d = pathlib.Path(tempfile.mkdtemp())
        (self.d / 'LEAN-PROFILE.md').write_text(PROFILE)
        self.pool = self.d / 'pool.json'

    def set_pool(self, items, age_h=0):
        ts = (dt.datetime.now(dt.timezone.utc) - dt.timedelta(hours=age_h)).isoformat()
        self.pool.write_text(json.dumps([{'id': f'{m}{i}', 'model': m, 'effort': e, 'holder': 'x', 'class': 'medium',
                                           'started_at': ts, 'updated_at': ts} for m, e, n in items for i in range(n)]))

    def run_(self, model, effort, subs, *flags):
        subtasks = [{'id': i + 1, 'criticallity': c, 'complexity': x} for i, (c, x) in enumerate(subs)]
        r = subprocess.run(['bash', str(SCRIPT), *flags], input=json.dumps({'session': {'model': model, 'effort': effort}, 'subtasks': subtasks}),
                           capture_output=True, text=True, env={**os.environ, 'LEAN_PROFILE': str(self.d / 'LEAN-PROFILE.md'), 'MODEL_POOL_FILE': str(self.pool)})
        return r.returncode, (json.loads(r.stdout) if r.stdout.strip() else None)

    def test_self_when_session_in_candidates_single(self):
        self.assertEqual(self.run_('haiku 5.5', 'low', [('low', 'low')]), (0, {'count': 1, 'model': 'diri-sendiri'}))

    def test_multiple_never_self_and_uniform(self):
        rc, o = self.run_('sonnet 5.5', 'medium', [('high', 'low'), ('low', 'low'), ('low', 'medium')])
        self.assertEqual((rc, o), (0, {'count': 3, 'model': 'sonnet-5.5:medium'}))

    def test_class_is_max_over_subtasks(self):
        rc, o = self.run_('haiku 5.5', 'low', [('low', 'low'), ('high', 'low')], '--only-models', 'haiku-5.5,sonnet-5.5')
        self.assertEqual(o['model'], 'sonnet-5.5:medium')

    def test_full_candidate_skipped(self):
        self.set_pool([('glm-5.3-flash', 'high', 3)])
        rc, o = self.run_('haiku 5.5', 'low', [('medium', 'low')])
        self.assertNotEqual(o['model'], 'glm-5.3-flash:high')

    def test_tie_prefers_family_different_from_session(self):
        self.set_pool([('glm-5.3-flash', 'high', 1)])
        rc, o = self.run_('haiku 5.5', 'low', [('medium', 'low')])
        self.assertEqual(o['model'], 'gpt-6.1-terra:medium')

    def test_stale_pool_entries_ignored(self):
        self.set_pool([('sonnet-5.5', 'medium', 3)], age_h=30)
        rc, o = self.run_('haiku 5.5', 'low', [('medium', 'low')], '--only-models', 'sonnet-5.5')
        self.assertEqual((rc, o['model']), (0, 'sonnet-5.5:medium'))

    def test_all_full_exit3(self):
        self.set_pool([('sonnet-5.5', 'medium', 3)])
        rc, o = self.run_('haiku 5.5', 'low', [('medium', 'low')], '--only-models', 'sonnet-5.5')
        self.assertEqual((rc, o), (3, None))

    def test_invalid_input_exit64(self):
        rc, o = self.run_('haiku 5.5', 'low', [('urgent', 'low')])
        self.assertEqual((rc, o), (64, None))

    def usage(self, **rem):
        f = self.d / 'usage.json'
        prov = {}
        for name, v in rem.items():
            prov[name] = {'status': 'ok', 'windows': [{'scope': 'w', 'remaining_percent': x} for x in v]} if v is not None else {'status': 'error'}
        f.write_text(json.dumps({'providers': prov}))
        return str(f)

    def test_usage_prefers_largest_remaining_then_cap(self):
        u = self.usage(claude=[80, 40], zai=[90], codex=[20])      # claude=min 40, zai=90, codex=20
        rc, o = self.run_('haiku 5.5', 'low', [('medium', 'low')], '--usage-file', u)
        self.assertEqual(o['model'], 'glm-5.3-flash:high')
        self.set_pool([('glm-5.3-flash', 'high', 3)])               # teratas penuh -> kandidat berikut menurut kuota
        rc, o = self.run_('haiku 5.5', 'low', [('medium', 'low')], '--usage-file', u)
        self.assertEqual(o['model'], 'sonnet-5.5:medium')

    def test_usage_zero_remaining_dropped_and_missing_last(self):
        u = self.usage(claude=[0], zai=None, codex=[5])             # claude habis, zai tanpa data, codex 5%
        rc, o = self.run_('haiku 5.5', 'low', [('medium', 'low')], '--usage-file', u)
        self.assertEqual(o['model'], 'gpt-6.1-terra:medium')

    def test_usage_all_limited_exit3(self):
        u = self.usage(claude=[0], zai=[0], codex=[0])
        rc, o = self.run_('haiku 5.5', 'low', [('medium', 'low')], '--usage-file', u)
        self.assertEqual((rc, o), (3, None))

    def test_usage_file_broken_falls_back(self):
        (self.d / 'u.json').write_text('bukan json')
        rc, o = self.run_('haiku 5.5', 'low', [('medium', 'low')], '--usage-file', str(self.d / 'u.json'))
        self.assertEqual((rc, o['model']), (0, 'glm-5.3-flash:high'))   # jatuh ke aturan beban: seri, keluarga beda dari sesi, urutan profil

    def test_reviewer_other_family_and_null_cases(self):
        rc, o = self.run_('haiku 5.5', 'low', [('medium', 'low')], '--reviewer', '--only-models', 'sonnet-5.5,gpt-6.1-terra')
        self.assertEqual((o['model'], o['reviewer']), ('gpt-6.1-terra:medium', 'sonnet-5.5:medium'))   # pelaksana gpt (keluarga beda dari sesi), reviewer keluarga lain
        rc, o = self.run_('haiku 5.5', 'low', [('medium', 'low')], '--reviewer', '--only-models', 'sonnet-5.5')
        self.assertEqual(o, {'count': 1, 'model': 'sonnet-5.5:medium', 'reviewer': None})
        rc, o = self.run_('haiku 5.5', 'low', [('low', 'low')], '--reviewer')
        self.assertEqual(o['reviewer'], None)

if __name__ == '__main__':
    unittest.main()
