# Profil Lean proyek

Isi fakta yang diverifikasi; `TBD` harus diselesaikan sebelum langkah yang memerlukannya. Path relatif terhadap root.

```yaml
project: TBD
root: TBD
repos:
  - path: TBD
    stack: TBD
    platform: TBD # github | gitlab
    hook_exempt: false
    branch_namespace: ''
    adopt: full # full | process-only | none
    link: independent # independent (repo mandiri di bawah root, tanpa gitlink) | submodule (gitlink di root)
    verify: {commit: TBD, ci: TBD, fast: TBD, affected: TBD, full: TBD}
opening_documents: [TBD]
status_tracker: TBD
canonical_requirements: TBD # jika turunan, sertakan generator
risk_areas: [security, auth, payments, schema, migration, dependency-lock, CI, signing, public-api-contract] # sesuaikan
full_threshold_files: 3
environment_branches: {production: master, development: develop, staging: staging, namespace: '', custom: []} # custom: [{name: training, branch: training, variant_of: production, note: 'database training'}]
worktrees: {directory: TBD, max_per_repo: TBD}
model_candidates:
  low: ['GLM-5.3-Flash:low', 'Haiku-5.5:low', 'gpt-6-luna:low']
  medium: ['GLM-5.3-Flash:high', 'Sonnet-5.5:medium', 'gpt-6.1-terra:medium']
  high: ['GLM-5.3-Flash:high', 'Sonnet-5.5:medium', 'gpt-6.1-terra:medium']
  reserve: ['GLM-5.4:medium', 'Opus-5.5:medium', 'gpt-6.2-sol:medium']
handoff_limit: 3
goal_limits: {same_failure: 3, turns: 25}
model_pool: .agents/model-pool.json
usage_command: python3 -I .agents/skills/lean-engineering/scripts/usage.py --provider all # opsional; sisa kuota provider untuk memeringkat kandidat setara
graph_tool: graphity # graphity (default) | graphify; menentukan skrip graf dan graph_commands bawaan
graph_commands: {update: scripts/graphity-ingest.sh, query: scripts/graphity-query.sh}
```

Contoh untuk diadaptasi, bukan nilai aktual:

```yaml
# project: kader
# repos:
#   - {path: api, stack: NestJS, platform: gitlab, adopt: full, verify: {commit: TBD, ci: TBD, fast: TBD, affected: TBD, full: TBD}}
#   - {path: web, stack: Nuxt, platform: github, adopt: full, verify: {commit: TBD, ci: TBD, fast: TBD, affected: TBD, full: TBD}}
#   - {path: mobile, stack: Flutter, platform: gitlab, adopt: full, verify: {commit: TBD, ci: TBD, fast: TBD, affected: TBD, full: TBD}}
#   - {path: legacy, stack: PHP, platform: gitlab, adopt: full, verify: {commit: TBD, ci: TBD, fast: TBD, affected: TBD, full: TBD}}
```

## Field tambahan

```yaml
status_vocab: {feature: [IMPLEMENTING, VERIFIED, BATCHED, INTEGRATED, RELEASED], tests: [NOT_RUN, PASS_DEV]}
approval: TBD
platform_ci: TBD
direct_lane: {enabled: false, allowlist: [], recovery_owner: TBD}
harness_notes: {claude: TBD, codex: TBD, kilo: TBD, t3: TBD}
provider_equivalents: [] # provider, model_id, effort_option dan pemetaan nilai
repo_defaults:
  branch_namespace: ''
  verify: {commit: TBD, ci: TBD, fast: TBD, affected: TBD, full: TBD}
```

Contoh lengkap sebagai nilai ilustrasi **[BELUM]** diuji; sesuaikan fakta, izin, dan command sebelum dipakai:

```yaml
# project: contoh-multistack
# approval: owner
# platform_ci: gitlab
# status_vocab: {feature: [IMPLEMENTING, VERIFIED, BATCHED, INTEGRATED, RELEASED], tests: [NOT_RUN, PASS_DEV]}
# direct_lane: {enabled: false, allowlist: [], recovery_owner: owner}
# harness_notes: {claude: periksa, codex: periksa, kilo: periksa, t3: periksa}
# provider_equivalents: []
# repos:
#   - path: api
#     stack: NestJS
#     platform: gitlab
#     branch_namespace: ''
#     hook_exempt: false
#     verify: {commit: 'scripts/verify.sh commit', ci: 'scripts/verify.sh ci', fast: 'npm test', affected: 'npm test', full: 'npm test'}
#   - path: web
#     stack: Nuxt
#     platform: gitlab
#     branch_namespace: ''
#     hook_exempt: false
#     verify: {commit: 'scripts/verify.sh commit', ci: 'scripts/verify.sh ci', fast: 'npm test', affected: 'npm test', full: 'npm test'}
#   - path: mobile
#     stack: Flutter
#     platform: gitlab
#     branch_namespace: ''
#     hook_exempt: false
#     verify: {commit: 'scripts/verify.sh commit', ci: 'scripts/verify.sh ci', fast: 'flutter analyze', affected: 'flutter test', full: 'flutter test'}
# project: contoh-php
# approval: owner
# platform_ci: github
# status_vocab: {feature: [IMPLEMENTING, VERIFIED, BATCHED, INTEGRATED, RELEASED], tests: [NOT_RUN, PASS_DEV]}
# direct_lane: {enabled: false, allowlist: [], recovery_owner: owner}
# harness_notes: {claude: periksa, codex: periksa, kilo: periksa, t3: periksa}
# provider_equivalents: []
# repos:
#   - path: app
#     stack: PHP
#     platform: github
#     branch_namespace: ''
#     hook_exempt: false
#     verify: {commit: 'scripts/verify.sh commit', ci: 'scripts/verify.sh ci', fast: 'vendor/bin/phpunit', affected: 'vendor/bin/phpunit', full: 'vendor/bin/phpunit'}
```

Namespace `repos[].branch_namespace` menimpa `environment_branches.namespace`. Sesuaikan contoh kandidat model pada profil; class high boleh memakai tier medium sesuai profil.

## Variabel skrip dan pemetaan profil

| Variabel | Field profil / penggunaan |
|---|---|
| `PROD_BRANCH` | `environment_branches.production` |
| `DEV_BRANCH` | `environment_branches.development` |
| `STG_BRANCH` | `environment_branches.staging` |
| `CUSTOM_ENV_BRANCHES` | varian dan induk, mis. `training:production,demo:staging` |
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
