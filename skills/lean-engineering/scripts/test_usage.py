import unittest
from usage import normalize_codex, normalize_claude, normalize_zai, window, parse_claude_usage

class TestNormalize(unittest.TestCase):
    def test_codex(self):
        w={'usedPercent':25,'windowDurationMins':300,'resetsAt':1700000000}
        data={'rateLimits':{'primary':w},'rateLimitsByLimitId':{'codex':{'primary':w,'secondary':None}}}
        rows=normalize_codex(data)
        self.assertEqual(len(rows),1); self.assertEqual(rows[0]['remaining_percent'],75)
    def test_claude(self):
        rows=normalize_claude({'five_hour':{'utilization':30,'resets_at':'2026-12-10T12:00:00Z'},'seven_day':None,'extra_usage':{'utilization':4}})
        self.assertEqual(len(rows),1); self.assertEqual(rows[0]['duration_minutes'],300)
    def test_zai(self):
        rows=normalize_zai({'code':200,'data':{'limits':[{'type':'TOKENS_LIMIT','unit':6,'number':1,'percentage':80,'nextResetTime':1700000000000}]}})
        self.assertEqual(rows[0]['duration_minutes'],10080); self.assertTrue(rows[0]['resets_at'].startswith('2023-11-14'))
    def test_invalid(self):
        with self.assertRaises(ValueError): window('x',-1)
    def test_empty(self):
        self.assertEqual(normalize_codex({}),[])
        self.assertEqual(normalize_claude({}),[])
        self.assertEqual(normalize_zai({}),[])
    def test_zai_error(self):
        with self.assertRaises(RuntimeError): normalize_zai({'code':401})

class TestCredential(unittest.TestCase):
    def test_file(self):
        import os, tempfile
        from usage import credential
        with tempfile.NamedTemporaryFile('w', delete=False) as f:
            f.write('secret-value\n')
        old = {k: os.environ.pop(k, None) for k in ('X_TOK', 'X_TOK_FILE')}
        try:
            os.environ['X_TOK_FILE'] = f.name
            self.assertEqual(credential('X_TOK'), 'secret-value')
            os.environ['X_TOK'] = 'direct'
            self.assertEqual(credential('X_TOK'), 'direct')
            os.environ.pop('X_TOK'); os.environ['X_TOK_FILE'] = f.name + '.missing'
            with self.assertRaises(RuntimeError): credential('X_TOK')
        finally:
            os.unlink(f.name)
            for k in ('X_TOK', 'X_TOK_FILE'): os.environ.pop(k, None)
            for k, v in old.items():
                if v is not None: os.environ[k] = v

class TestClaudeUsageText(unittest.TestCase):
    SAMPLE = ("Current session: 37% used · resets Dec 10 at 11:59am (Asia/Jakarta)\n"
              "Current week (all models): 82% used · resets Dec 14 at 1:59am (Asia/Jakarta)")
    def test_parse(self):
        rows=parse_claude_usage(self.SAMPLE)
        self.assertEqual([r['used_percent'] for r in rows],[37,82])
        self.assertEqual([r['remaining_percent'] for r in rows],[63,18])
    def test_missing_is_none_not_zero(self):
        self.assertEqual(parse_claude_usage('tidak ada baris'),[])
        rows=parse_claude_usage('Current session: 5% used')
        self.assertEqual(len(rows),1)

if __name__=='__main__': unittest.main()
