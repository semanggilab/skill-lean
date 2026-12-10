#!/usr/bin/env python3
"""Siapkan workspace Lean: berkas harness, LEAN-PROFILE.md, OpenSpec, graphity (atau graphify), gh/glab.

Dipanggil oleh lean-prepare.sh: lean_prepare.py <dir-skill> [root] [opsi].
Hanya stdlib, Python 3.9+. Semua instalasi paket di balik konfirmasi (default tidak).
"""
import sys

if sys.version_info < (3, 9):
    sys.exit('Python 3.9+ diperlukan')

import argparse
import difflib
import json
import os
import re
import shlex
import shutil
import subprocess
import time
from pathlib import Path

SKILL_NAME = 'lean-engineering'
EXCLUDED = {'node_modules', 'vendor', 'build', 'dist', 'target', 'graphify-out', '.graphify-code',
            'scripts', 'openspec'}  # scripts/ dan openspec/ dibuat oleh lean-prepare sendiri
ENV_ROLES = ('production', 'development', 'staging')
PLATFORMS = ('github', 'gitlab', 'lainnya', 'TBD')
ADOPT_MODES = ('full', 'process-only', 'none')
RISK_DEFAULTS = ['security', 'auth', 'payments', 'schema', 'migration', 'dependency-lock',
                 'CI', 'signing', 'public-api-contract']
MODEL_DEFAULTS = {
    'low': ['GLM-5.3-Flash:low', 'Haiku-5.5:low', 'gpt-6-luna:low'],
    'medium': ['GLM-5.3-Flash:high', 'Sonnet-5.5:medium', 'gpt-6.1-terra:medium'],
    'high': ['GLM-5.3-Flash:high', 'Sonnet-5.5:medium', 'gpt-6.1-terra:medium'],
    'reserve': ['GLM-5.4:medium', 'Opus-5.5:medium', 'gpt-6.2-sol:medium'],
}
GRAPH_COMMANDS = {
    'docs': 'scripts/graph-update.sh docs',
    'code': 'scripts/graph-update.sh code',
    'combined': 'scripts/graph-update.sh full',
    'query': 'scripts/graph-query.sh',
}
GRAPH_SCRIPTS = ('graph-update.sh', 'graph-query.sh')
GRAPHITY_COMMANDS = {
    # Graphity menyimpan satu graf dan tiap source registry punya kind
    # (documentation/code), jadi ingest tidak memilih docs/code/combined.
    'update': 'scripts/graphity-ingest.sh',
    'query': 'scripts/graphity-query.sh',
}
GRAPHITY_SCRIPTS = ('graphity-update.sh', 'graphity-query.sh', 'graphity-ingest.sh')
GRAPH_TOOLS = ('graphity', 'graphify')
REFINE_PATH = '.agents/skills/blocked-resolver/REFINE-PROMPT.md'
# Awalan nama env penanda sesi agen (aturan sama dengan scripts/graph-update.sh); nilai tidak pernah dibaca.
AGENT_ENV_PREFIXES = ('CLAUDE_', 'CODEX_', 'KILO_', 'T3CODE_', 'T3_ACP_', 'CURSOR_AGENT',
                      'WINDSURF_', 'GEMINI_CLI')
RELATED_SKILLS = ('test-driven-development', 'systematic-debugging', 'verification-before-completion',
                  'requesting-code-review', 'security-and-hardening', 'doubt-driven-development',
                  'code-review-and-quality', 'grill-with-docs', 'grilling', 'domain-modeling')
THIRD_PARTY_DIR = '_third-party'
BLOCKED_TEMPLATE = 'templates/skills/blocked-resolver/SKILL.md.tmpl'
BLOCKED_NOTE = ('<!-- Dibuat oleh lean-prepare dari templat skill lean-engineering '
                '(templates/skills/blocked-resolver/SKILL.md.tmpl). Pemilik boleh menyempurnakannya '
                'lewat sesi agen. -->')
GITIGNORE_ENTRIES = ('graphify-out/', '.graphify-code/', '.graphity/', '.agents/model-pool.json')
LOCKFILES = {'package-lock.json', 'pnpm-lock.yaml', 'yarn.lock', 'bun.lock', 'bun.lockb', 'composer.lock',
             'cargo.lock', 'go.sum', 'poetry.lock', 'pubspec.lock', 'pipfile.lock', 'uv.lock'}
OPENSPEC_URL = 'https://github.com/Fission-AI/OpenSpec'
GUM_URL = 'https://github.com/charmbracelet/gum'
# CLI per platform: (cli, platform, paket brew, paket apt, URL resmi)
PLATFORM_CLIS = (('gh', 'github', 'gh', 'gh', 'https://cli.github.com'),
                 ('glab', 'gitlab', 'glab', 'glab', 'https://gitlab.com/gitlab-org/cli'))
OPENSPEC_TOOL_IDS = {'claude': 'claude', 'codex': 'codex', 'kilo': 'kilocode'}
# Berkas skill graphify di paket (verifikasi: sama dengan salinan di .claude/ dan .codex/).
GRAPHIFY_TARGETS = (('.agents', 'skill-agents.md', 'agents'), ('.claude', 'skill.md', 'claude'),
                    ('.codex', 'skill-codex.md', 'codex'))


# --------------------------------------------------------------------------- util

def have(cmd):
    return shutil.which(cmd) is not None


def run(args, cwd=None, timeout=30):
    """Jalankan perintah dan kembalikan stdout (string kosong bila gagal)."""
    try:
        done = subprocess.run(args, cwd=cwd, text=True, stdout=subprocess.PIPE,
                              stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL, timeout=timeout)
    except (OSError, subprocess.SubprocessError):
        return ''
    return done.stdout.strip()


def read_text(path):
    try:
        return Path(path).read_text(encoding='utf-8', errors='replace')
    except OSError:
        return ''


def is_root_user():
    return hasattr(os, 'geteuid') and os.geteuid() == 0


def agent_session_detected():
    """True bila ada nama env berawalan penanda sesi agen; nilai env tidak pernah dibaca."""
    return any(name.startswith(AGENT_ENV_PREFIXES) for name in os.environ)


def timestamp():
    return time.strftime('%Y%m%d%H%M%S')


def unique_path(base):
    """Kembalikan base, atau base-1, base-2, ... yang belum ada."""
    candidate, n = Path(base), 0
    while candidate.exists() or candidate.is_symlink():
        n += 1
        candidate = Path(f'{base}-{n}')
    return candidate


def strip_credentials(url):
    """Buang user:password@ (dan query/fragment) dari URL remote."""
    url = url.strip()
    if '://' in url:
        scheme, rest = url.split('://', 1)
        rest = re.split(r'[?#]', rest, maxsplit=1)[0]
        authority, slash, path = rest.partition('/')
        if '@' in authority:  # userinfo hanya di authority; '@' di path dibiarkan
            authority = authority.rsplit('@', 1)[1]
        rest = authority + slash + path
        return f'{scheme}://{rest}'
    if '@' in url and not url.startswith(('/', '.')):
        host_part = url.split(':', 1)[0]  # bentuk scp: user@host:path
        if '@' in host_part:
            url = url.split('@', 1)[1] if host_part.count('@') == 1 else url.rsplit('@', 1)[1]
    return url


def platform_of(clean_url):
    """github | gitlab | lainnya | TBD dari URL yang sudah dibersihkan."""
    if not clean_url:
        return 'TBD'
    rest = clean_url.split('://', 1)[-1]
    host = re.split(r'[/:]', rest, maxsplit=1)[0].lower()
    if host == 'github.com' or host.endswith('.github.com'):
        return 'github'
    if 'gitlab' in host:
        return 'gitlab'
    return 'lainnya'


def remote_url(path):
    """URL origin tanpa kredensial ('' bila tidak ada)."""
    return strip_credentials(run(['git', '-C', str(path), 'remote', 'get-url', 'origin']))


LINK_MODES = ('independent', 'submodule')


def find_profile_root(start):
    """Folder terdekat (start atau leluhurnya) yang memuat LEAN-PROFILE.md, atau None."""
    for folder in [start, *start.parents]:
        if (folder / 'LEAN-PROFILE.md').is_file():
            return folder
    return None


def is_git_repo(path):
    return (Path(path) / '.git').exists()


def walk(base, max_depth):
    """os.walk terpangkas: lewati dir tersembunyi dan EXCLUDED, batasi kedalaman."""
    for dirpath, dirnames, filenames in os.walk(base):
        depth = len(Path(dirpath).relative_to(base).parts)
        dirnames[:] = sorted(d for d in dirnames if d not in EXCLUDED and not d.startswith('.'))
        yield Path(dirpath), list(dirnames), sorted(filenames)
        if depth + 1 >= max_depth:
            dirnames[:] = []


# --------------------------------------------------------------------------- YAML

_PLAIN_RE = re.compile(r'^[A-Za-z][A-Za-z0-9_./+-]*$')
_RESERVED = {'true', 'false', 'null', 'yes', 'no', 'on', 'off', 'y', 'n', '~'}


def yaml_scalar(value):
    """Scalar YAML aman: string diberi kutip bila bukan teks polos yang tak ambigu."""
    if value is None:
        return 'null'
    if isinstance(value, bool):
        return 'true' if value else 'false'
    if isinstance(value, int):
        return str(value)
    text = str(value)
    if _PLAIN_RE.match(text) and text.lower() not in _RESERVED:
        return text
    if re.search(r'[\x00-\x1f\x7f]', text):
        return json.dumps(text, ensure_ascii=False)
    return "'" + text.replace("'", "''") + "'"


def _is_filled(value):
    return isinstance(value, (dict, list)) and len(value) > 0


def _inline(value):
    if isinstance(value, dict):
        return '{}'
    if isinstance(value, list):
        return '[]'
    return yaml_scalar(value)


def yaml_lines(value, indent=0):
    """Emitter YAML blok kecil untuk dict/list/scalar (tanpa list bersarang)."""
    pad = ' ' * indent
    lines = []
    if isinstance(value, dict):
        for key, item in value.items():
            if _is_filled(item):
                lines.append(f'{pad}{yaml_scalar(key)}:')
                lines.extend(yaml_lines(item, indent + 2))
            else:
                lines.append(f'{pad}{yaml_scalar(key)}: {_inline(item)}')
    elif isinstance(value, list):
        for item in value:
            if isinstance(item, dict) and item:
                sub = yaml_lines(item, indent + 2)
                lines.append(f'{pad}- {sub[0][indent + 2:]}')
                lines.extend(sub[1:])
            elif isinstance(item, list) and item:
                raise ValueError('list bersarang tidak didukung')
            else:
                lines.append(f'{pad}- {_inline(item)}')
    else:
        lines.append(pad + _inline(value))
    return lines


def _yaml_value(text):
    """Scalar/inline YAML dari keluaran yaml_scalar (plain, '...', "...", [], {})."""
    text = text.strip()
    if text.startswith("'") and text.endswith("'") and len(text) >= 2:
        return text[1:-1].replace("''", "'")
    if text.startswith('"'):
        return json.loads(text)
    if text == '[]':
        return []
    if text == '{}':
        return {}
    if text in ('true', 'false'):
        return text == 'true'
    if text == 'null':
        return None
    return int(text) if re.match(r'^-?\d+$', text) else text


def load_profile(text):
    """Baca blok ```yaml LEAN-PROFILE.md (subset keluaran yaml_lines); ValueError bila tak terbaca."""
    match = re.search(r'```yaml\n(.*?)\n```', text, re.S)
    if not match:
        raise ValueError('blok yaml tidak ditemukan')
    lines = [(len(x) - len(x.lstrip(' ')), x.strip()) for x in match.group(1).split('\n')
             if x.strip() and not x.strip().startswith('#')]
    key_re = re.compile(r'^([A-Za-z0-9_./+-]+):(?: (.*))?$')

    def block(pos, indent):
        if lines[pos][1].startswith('- '):
            out = []
            while pos < len(lines) and lines[pos][0] == indent and lines[pos][1].startswith('- '):
                rest = lines[pos][1][2:]
                if key_re.match(rest):  # item dict: baris pertama diperlakukan sebagai kunci pada indent+2
                    lines[pos] = (indent + 2, rest)
                    item, pos = block(pos, indent + 2)
                else:
                    item, pos = _yaml_value(rest), pos + 1
                out.append(item)
            return out, pos
        out = {}
        while pos < len(lines) and lines[pos][0] == indent and not lines[pos][1].startswith('- '):
            found = key_re.match(lines[pos][1])
            if not found:
                raise ValueError('baris tak dikenal: ' + lines[pos][1])
            key, value = found.group(1), found.group(2)
            pos += 1
            if value is None or value == '':
                if pos < len(lines) and lines[pos][0] > indent:
                    out[key], pos = block(pos, lines[pos][0])
                else:
                    out[key] = None
            else:
                out[key] = _yaml_value(value)
        return out, pos
    if not lines:
        raise ValueError('blok yaml kosong')
    data, pos = block(0, lines[0][0])
    if pos != len(lines) or not isinstance(data, dict):
        raise ValueError('struktur yaml tak dikenal')
    return data


# --------------------------------------------------------------------------- UI

class UI:
    """Prompt: gum, whiptail, atau plain (stdin biasa). --yes selalu memakai default."""

    MAX_TRIES = 5

    def __init__(self, yes, backend):
        self.yes = yes
        self.backend = backend

    # -- backend mentah; None berarti dibatalkan/EOF
    def _plain_read(self, prompt, default):
        shown = f'{prompt} [{default}]: ' if default != '' else f'{prompt}: '
        print(shown, end='', flush=True)
        line = sys.stdin.readline()
        if line == '':
            print()
            return None
        line = line.strip()
        if not sys.stdin.isatty():
            print(line)
        return line or default

    def _raw_input(self, prompt, default):
        if self.backend == 'gum':
            done = subprocess.run(['gum', 'input', '--prompt', prompt + ': ', '--value', default],
                                  stdout=subprocess.PIPE, text=True)
            return (done.stdout.strip() or default) if done.returncode == 0 else None
        if self.backend == 'whiptail':
            done = subprocess.run(['whiptail', '--inputbox', prompt, '10', '70', default],
                                  stderr=subprocess.PIPE, text=True)
            return (done.stderr.strip() or default) if done.returncode == 0 else None
        return self._plain_read(prompt, default)

    # -- API
    def input(self, prompt, default='', validate=None):
        """Tanya satu nilai. validate(v) mengembalikan pesan salah ('' bila valid)."""
        if self.yes:
            return default
        for _ in range(self.MAX_TRIES):
            value = self._raw_input(prompt, default)
            if value is None:
                return default
            error = validate(value) if validate else ''
            if not error:
                return value
            print('  tidak valid: ' + error)
        print('  terlalu banyak salah; memakai default: ' + (default or '(kosong)'))
        return default

    def confirm(self, prompt, default=False):
        if self.yes:
            return default
        if self.backend == 'gum':
            cmd = ['gum', 'confirm', prompt] + ([] if default else ['--default=false'])
            return subprocess.run(cmd).returncode == 0
        if self.backend == 'whiptail':
            cmd = ['whiptail', '--yesno', prompt, '10', '70'] + ([] if default else ['--defaultno'])
            return subprocess.run(cmd).returncode == 0

        def check(v):
            return '' if v.lower() in ('y', 'yes', 'ya', 'n', 'no', 'tidak', 't') else 'jawab y atau n'
        answer = self.input(prompt + ' (y/n)', 'y' if default else 'n', check)
        return answer.lower() in ('y', 'yes', 'ya')

    def choose_one(self, prompt, options, default):
        if self.yes:
            return default
        if self.backend == 'gum':
            done = subprocess.run(['gum', 'choose', '--selected', default, *options],
                                  stdout=subprocess.PIPE, text=True)
            picked = done.stdout.strip()
            return picked if done.returncode == 0 and picked in options else default
        if self.backend == 'whiptail':
            items = [x for o in options for x in (o, o)]
            done = subprocess.run(['whiptail', '--menu', prompt, '20', '70', str(len(options)), *items],
                                  stderr=subprocess.PIPE, text=True)
            return done.stderr.strip() if done.returncode == 0 else default

        def check(v):
            return '' if v in options else 'pilih salah satu dari: ' + ', '.join(options)
        return self.input(f'{prompt} ({"/".join(options)})', default, check)

    def choose_many(self, prompt, options, selected):
        if self.yes:
            return list(selected)
        if self.backend == 'gum':
            cmd = ['gum', 'choose', '--no-limit']
            for item in selected:
                cmd += ['--selected', item]
            done = subprocess.run(cmd + list(options), stdout=subprocess.PIPE, text=True)
            return done.stdout.splitlines() if done.returncode == 0 else list(selected)
        if self.backend == 'whiptail':
            cmd = ['whiptail', '--checklist', prompt, '20', '75', '12']
            for item in options:
                cmd += [item, item, 'ON' if item in selected else 'OFF']
            done = subprocess.run(cmd, stderr=subprocess.PIPE, text=True)
            return shlex.split(done.stderr) if done.returncode == 0 else list(selected)

        def check(v):
            names = [x.strip() for x in v.split(',') if x.strip()]
            bad = [x for x in names if x not in options]
            return ('tidak dikenal: ' + ', '.join(bad)) if bad else ''
        print(prompt + ': ' + ', '.join(options))
        answer = self.input('Pilih (nama dipisah koma, "-" = tidak ada)', ','.join(selected),
                            lambda v: '' if v.strip() == '-' else check(v))
        if answer.strip() == '-':
            return []
        return [x.strip() for x in answer.split(',') if x.strip()]


def pick_backend():
    """(backend, dipaksa). LEAN_UI=gum|whiptail|plain memaksa pilihan."""
    forced = os.environ.get('LEAN_UI', '')
    if forced:
        if forced not in ('gum', 'whiptail', 'plain') or (forced != 'plain' and not have(forced)):
            sys.exit(f'LEAN_UI={forced} tidak tersedia (pilih gum, whiptail, atau plain)')
        return forced, True
    for name in ('gum', 'whiptail'):
        if have(name):
            return name, False
    return 'plain', False


# --------------------------------------------------------------------------- deteksi stack

def _node_scripts(path):
    try:
        data = json.loads(read_text(path / 'package.json'))
    except ValueError:
        data = {}
    return data


def _node_stack(path):
    data = _node_scripts(path)
    deps = {**data.get('dependencies', {}), **data.get('devDependencies', {})}
    label = next((name for key, name in (('@nestjs/core', 'NestJS'), ('nuxt', 'Nuxt'), ('next', 'Next.js'),
                                         ('react', 'React'), ('vue', 'Vue')) if key in deps), 'Node')
    manager = next((pm for lock, pm in (('pnpm-lock.yaml', 'pnpm'), ('yarn.lock', 'yarn'), ('bun.lock', 'bun'),
                                        ('bun.lockb', 'bun'), ('package-lock.json', 'npm'))
                    if (path / lock).exists()), 'npm')
    scripts = data.get('scripts') if isinstance(data.get('scripts'), dict) else {}

    def cmd(name):
        return f'{manager} run {name}' if name in scripts else None
    fast = cmd('lint') or cmd('typecheck')
    full = ' && '.join(c for c in (cmd('lint'), cmd('typecheck'), cmd('test'), cmd('build')) if c)
    return label, {'fast': fast, 'affected': cmd('test'), 'full': full or None}


def _pubspec_stack(path):
    if re.search(r'sdk:\s*flutter', read_text(path / 'pubspec.yaml')):
        return 'Flutter', {'fast': 'flutter analyze', 'affected': 'flutter test',
                           'full': 'flutter analyze && flutter test'}
    return 'Dart', {'fast': 'dart analyze', 'affected': 'dart test', 'full': 'dart analyze && dart test'}


def _php_stack(path):
    text = read_text(path / 'composer.json')
    label = 'Laravel' if 'laravel/framework' in text else 'PHP'

    def present(tool):
        return (path / 'vendor/bin' / tool).exists() or re.search(r'["/]' + tool + r'["/]', text) is not None
    analysis = 'vendor/bin/phpstan analyse' if present('phpstan') else None
    runner = 'vendor/bin/pest' if present('pest') else 'vendor/bin/phpunit' if present('phpunit') else None
    full = ' && '.join(c for c in (analysis, runner) if c)
    return label, {'fast': analysis, 'affected': runner, 'full': full or None}


def _python_stack(path):
    files = [path / n for n in ('pyproject.toml', 'setup.py', 'setup.cfg', 'tox.ini')]
    files += sorted(path.glob('requirements*.txt'))
    text = ' '.join(read_text(f) for f in files).lower()
    hint = next((name for name in ('Django', 'FastAPI', 'Flask') if name.lower() in text), '')
    ruff = 'ruff' in text or (path / 'ruff.toml').exists() or (path / '.ruff.toml').exists()
    pytest = 'pytest' in text or (path / 'pytest.ini').exists()
    fast = 'ruff check .' if ruff else None
    affected = 'pytest' if pytest else None
    full = ' && '.join(c for c in (fast, affected) if c)
    label = 'Python' + (f' ({hint})' if hint else '')
    return label, {'fast': fast, 'affected': affected, 'full': full or None}


def detect_stacks(path):
    """Kembalikan (label stack digabung '+', verify fast/affected/full) untuk satu folder."""
    found = []
    has = lambda name: (path / name).exists()  # noqa: E731
    if has('package.json'):
        found.append(_node_stack(path))
    if has('pubspec.yaml'):
        found.append(_pubspec_stack(path))
    if has('composer.json'):
        found.append(_php_stack(path))
    if has('go.mod'):
        found.append(('Go', {'fast': 'go vet ./...', 'affected': 'go test ./...',
                             'full': 'go vet ./... && go test ./...'}))
    if has('pyproject.toml') or has('setup.py') or list(path.glob('requirements*.txt')):
        found.append(_python_stack(path))
    if has('pom.xml'):
        found.append(('Java (Maven)', {'fast': 'mvn -q compile', 'affected': 'mvn -q test',
                                       'full': 'mvn -q verify'}))
    if has('build.gradle') or has('build.gradle.kts'):
        gradle = {'fast': './gradlew assemble', 'affected': './gradlew test', 'full': './gradlew check'}
        found.append(('Java/Kotlin (Gradle)', gradle if has('gradlew') else {}))
    if has('Cargo.toml'):
        found.append(('Rust', {'fast': 'cargo check', 'affected': 'cargo test',
                               'full': 'cargo check && cargo test'}))
    label = '+'.join(name for name, _ in found) or 'Umum'
    verify = {}
    for mode in ('fast', 'affected', 'full'):
        parts = [cmds[mode] for _, cmds in found if cmds.get(mode)]
        verify[mode] = ' && '.join(parts) or 'TBD'
    return label, verify


def risk_hints(repo):
    """{risiko: path bukti relatif} dari penelusuran terbatas satu repo."""
    found = {}

    def add(risk, where):
        found.setdefault(risk, where)
    for ci in ('.gitlab-ci.yml', '.github/workflows'):
        if (repo / ci).exists():
            add('CI', repo / ci)
    for here, dirs, files in walk(repo, 4):
        for name in dirs:
            low = name.lower()
            if low in ('migrations', 'migration'):
                add('migration', here / name)
            elif low == 'auth':
                add('auth', here / name)
            elif low.startswith('payment'):
                add('payments', here / name)
            elif low in ('k8s', 'kubernetes', 'helm'):
                add('deploy', here / name)
        for name in files:
            low = name.lower()
            if low == 'schema.prisma':
                add('schema', here / name)
            elif low in LOCKFILES:
                add('dependency-lock', here / name)
            elif low.startswith('dockerfile'):
                add('deploy', here / name)
            elif low.endswith('.proto') or low.startswith(('openapi', 'swagger')):
                add('public-api-contract', here / name)
            elif low.startswith('payment'):
                add('payments', here / name)
    return found


def remote_branches(repo):
    """Nama cabang remote (tanpa awalan remote) dari `git branch -r`."""
    names = set()
    for line in run(['git', '-C', str(repo), 'branch', '-r']).splitlines():
        line = line.strip()
        if not line or ' -> ' in line:
            continue
        names.add(line.split('/', 1)[1] if '/' in line else line)
    return names


def tree_files(base):
    """Himpunan path relatif berkas di bawah base (tanpa __pycache__)."""
    out = set()
    for dirpath, dirnames, filenames in os.walk(base):
        dirnames[:] = [d for d in dirnames if d != '__pycache__']
        for name in filenames:
            out.add(str(Path(dirpath, name).relative_to(base)))
    return out


def tree_diff(new, old):
    """(baru, hilang, beda) antara salinan skill baru dan salinan lama."""
    a, b = tree_files(new), tree_files(old)
    differ = sorted(f for f in a & b if not _same_file(Path(new, f), Path(old, f)))
    return sorted(a - b), sorted(b - a), differ


def _same_file(x, y):
    import filecmp
    try:
        return filecmp.cmp(x, y, shallow=False)
    except OSError:
        return False


# --------------------------------------------------------------------------- alur utama

class Report:
    def __init__(self):
        self.created, self.skipped, self.todo = [], [], []


class Prepare:
    def __init__(self, args, skill, root, ui):
        self.args, self.skill, self.root, self.ui = args, skill, root, ui
        self.dry = args.dry_run
        self.installs = not (args.no_install or args.dry_run)
        self.agent_session = args.agent_session if args.agent_session is not None else agent_session_detected()
        self.report = Report()
        self.harness = set()
        self.profile_data = {}
        self.platforms = set()
        self.blocked_status = None  # 'written' | 'unchanged' | 'kept' untuk baseline blocked-resolver

    # -- pencatatan dan penulisan aman
    def rel(self, path):
        try:
            return Path(path).relative_to(self.root).as_posix()
        except ValueError:
            return str(path)

    def made(self, path, what='buat'):
        print(f'{"rencana " if self.dry else ""}{what}: {self.rel(path)}')
        self.report.created.append(self.rel(path))

    def skip(self, path, why):
        print(f'lewati: {self.rel(path)} ({why})')
        self.report.skipped.append(f'{self.rel(path)} ({why})')

    def todo(self, text):
        print('TODO: ' + text)
        self.report.todo.append(text)

    def backup_path(self, path):
        """Cadangan selalu bertanda waktu: `<nama>.bak-<waktu>`."""
        return unique_path(f'{path}.bak-{timestamp()}')

    def write(self, path, data, prompt=None, timestamped=False):
        """Tulis berkas; bila isi berbeda tampilkan diff, minta konfirmasi, buat cadangan."""
        path = Path(path)
        exists = path.exists()
        old = read_text(path) if exists else None
        if old == data:
            return False
        if exists:
            diff = list(difflib.unified_diff(old.splitlines(True), data.splitlines(True),
                                             fromfile=self.rel(path), tofile='baru', n=1))
            print(''.join(diff[:60]).rstrip('\n'))
            if len(diff) > 60:
                print(f'... ({len(diff) - 60} baris diff lagi)')
            if not self.ui.confirm(prompt or f'Timpa {self.rel(path)} (cadangan dibuat)?', False):
                self.skip(path, 'dipertahankan')
                return False
            backup = (unique_path(f'{path}.bak-{timestamp()}') if timestamped else self.backup_path(path))
            print(f'{"rencana " if self.dry else ""}cadangan: {self.rel(backup)}')
            if not self.dry:
                shutil.copy2(path, backup)
        if not self.dry:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(data, encoding='utf-8')
        self.made(path, 'ubah' if exists else 'buat')
        return True

    def copy_if_absent(self, src, dst):
        """Salin berkas/folder hanya bila tujuan belum ada."""
        if dst.exists() or dst.is_symlink():
            return False
        if not self.dry:
            dst.parent.mkdir(parents=True, exist_ok=True)
            if src.is_dir():
                shutil.copytree(src, dst, symlinks=True, ignore=shutil.ignore_patterns('__pycache__'))
            else:
                shutil.copy2(src, dst)
        self.made(dst, 'salin')
        return True

    def link_skill(self, name):
        dest = self.root / '.claude/skills' / name
        if dest.exists() or dest.is_symlink():
            return
        if not self.dry:
            dest.parent.mkdir(parents=True, exist_ok=True)
            try:
                dest.symlink_to('../../.agents/skills/' + name, target_is_directory=True)
            except (OSError, NotImplementedError):
                # mis. Windows tanpa mode developer: salin folder sebagai gantinya
                shutil.copytree(self.root / '.agents/skills' / name, dest, ignore=shutil.ignore_patterns('__pycache__'))
                print(f'  catatan: symlink gagal; {self.rel(dest)} berupa salinan folder (perbarui manual bila sumber berubah)')
                self.made(dest, 'salin (pengganti symlink)')
                return
        self.made(dest, 'tautkan')

    # -- UI: tawarkan gum
    def offer_gum(self, forced):
        if self.ui.backend != 'plain' or forced:
            return
        if self.offer_install('gum (UI prompt)', 'gum', 'gum', GUM_URL) and have('gum'):
            self.ui.backend = 'gum'
            print('UI beralih ke gum')

    # -- pemasangan paket (selalu di balik konfirmasi default tidak)
    def install_plan(self, brew_pkg, apt_pkg):
        """Perintah install: brew, atau apt bila ada Candidate; None bila tak ada jalur."""
        if have('brew'):
            return ['brew', 'install', brew_pkg]
        if have('apt-cache') and re.search(r'Candidate:\s*(?!\(none\))\S+', run(['apt-cache', 'policy', apt_pkg])):
            cmd = ['apt-get', 'install', '-y', apt_pkg]
            if is_root_user():
                return cmd
            return ['sudo'] + cmd if have('sudo') else None
        return None

    def offer_install(self, label, brew_pkg, apt_pkg, url):
        """Tawarkan pasang `label`; True bila perintah berhasil dijalankan."""
        return self.offer_command(label, self.install_plan(brew_pkg, apt_pkg), url)

    def offer_command(self, label, cmd, url=None):
        if not cmd:
            self.todo(f'pasang {label} manual' + (f': {url}' if url else ''))
            return False
        text = shlex.join(cmd)
        print(f'tawaran pasang {label}: {text}')
        if not self.installs:
            print('  (tidak dijalankan: --no-install atau --dry-run)')
            return False
        sudo = ' (memakai sudo)' if cmd[0] == 'sudo' else ''
        if not self.ui.confirm(f'Pasang {label} dengan `{text}`{sudo}?', False):
            self.report.skipped.append(f'install {label}')
            return False
        try:
            code = subprocess.run(cmd).returncode
        except OSError as err:
            code = 127
            print(f'  gagal menjalankan: {err}')
        print(f'  install {label}: {"berhasil" if code == 0 else f"gagal (kode {code})"}')
        if code != 0:
            self.report.todo.append(f'install {label} gagal')
        return code == 0

    # -- (a) harness
    def ensure_skill(self):
        target = self.root / '.agents/skills' / SKILL_NAME
        if target.is_symlink() or target.exists():
            if target.resolve() == self.skill.resolve():
                return
            new, gone, differ = tree_diff(self.skill, target)
            if not (new or gone or differ):
                return
            print(f'Salinan skill di {self.rel(target)} berbeda dari sumber:')
            for tag, names in (('baru di sumber', new), ('hanya di salinan lama', gone), ('beda isi', differ)):
                for name in names[:15]:
                    print(f'  {tag}: {name}')
                if len(names) > 15:
                    print(f'  {tag}: ... +{len(names) - 15} berkas lagi')
            if not self.ui.confirm('Ganti dengan salinan baru (yang lama dipindah ke .bak-<waktu>)?', False):
                self.skip(target, 'salinan berbeda dipertahankan')
                return
            backup = unique_path(f'{target}.bak-{timestamp()}')
            print(f'{"rencana " if self.dry else ""}cadangan: {self.rel(backup)}')
            if self.dry:
                self.made(target, 'salin')
                return
            target.rename(backup)
        elif not self.ui.confirm(f'Salin skill ke {self.rel(target)}?', True):
            self.skip(target, 'ditolak')
            return
        self.copy_if_absent(self.skill, target)

    def ensure_agents_and_claude(self):
        section = read_text(self.skill / 'templates/AGENTS-lean-section.md')
        agents = self.root / 'AGENTS.md'
        if not agents.exists():
            self.write(agents, '# Instruksi workspace\n\n' + section)
        elif '## Lean Engineering' not in read_text(agents):
            self.write(agents, read_text(agents).rstrip() + '\n\n' + section,
                       'Tambahkan bagian Lean ke AGENTS.md (cadangan dibuat)?')
        claude = self.root / 'CLAUDE.md'
        if 'claude' not in self.harness:
            return  # --no-claude atau Claude tidak terdeteksi: CLAUDE.md tidak disentuh
        if not claude.exists():
            self.write(claude, read_text(self.skill / 'templates/CLAUDE.md'))
        elif '@AGENTS.md' not in read_text(claude):
            self.write(claude, '@AGENTS.md\n' + read_text(claude),
                       'Tambahkan @AGENTS.md di awal CLAUDE.md (cadangan dibuat)?')

    def detect_harness(self):
        self.harness = {name for name in ('claude', 'codex', 'kilo')
                        if have(name) or (self.root / ('.' + name)).exists()}
        for flag, name in ((self.args.no_claude, 'claude'), (self.args.no_kilo, 'kilo')):
            if flag:
                self.harness.discard(name)
        print('Harness terdeteksi: ' + (', '.join(sorted(self.harness)) or 'tidak ada'))
        if 'claude' in self.harness:
            self.link_skill(SKILL_NAME)
        if 'kilo' in self.harness:
            slug = re.sub(r'[^a-z0-9-]', '-', self.root.name.lower()).strip('-') or 'proyek'
            self.copy_if_absent(self.skill / 'templates/kilo-rules.md', self.root / '.kilo/rules' / f'{slug}-workspace.md')
            if not (self.root / 'kilo.json').exists():
                self.todo('kilo.json belum dibuat: kunci konfigurasi belum diverifikasi [BELUM]')

    def update_gitignore(self):
        path = self.root / '.gitignore'
        old = read_text(path)
        missing = [x for x in GITIGNORE_ENTRIES if x not in old.splitlines()]
        if not missing:
            return
        if not self.dry:
            sep = '' if not old or old.endswith('\n') else '\n'
            path.write_text(old + sep + '\n'.join(missing) + '\n', encoding='utf-8')
        self.made(path, 'tambah ' + ', '.join(missing) + ' ke')

    def ignore_independent_repos(self, repos):
        """Root git + repo anak mandiri: tawarkan masuk .gitignore root agar tidak ter-`git add` sebagai embedded repo."""
        if not is_git_repo(self.root):
            return
        todo = [r['path'] for r in repos if r.get('link') == 'independent'
                and subprocess.run(['git', '-C', str(self.root), 'check-ignore', '-q', r['path'] + '/'],
                                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode != 0]
        if not todo:
            return
        if not self.ui.confirm('Root adalah repo git; abaikan repo anak mandiri di .gitignore root (' + ', '.join(todo) + ')?', True):
            print('catatan: repo anak mandiri tidak diabaikan; hati-hati `git add` di root')
            return
        path = self.root / '.gitignore'
        old = read_text(path)
        lines = ['/' + p.strip('/') + '/' for p in todo if '/' + p.strip('/') + '/' not in old.splitlines()]
        if not lines:
            return
        if not self.dry:
            sep = '' if not old or old.endswith('\n') else '\n'
            path.write_text(old + sep + '\n'.join(lines) + '\n', encoding='utf-8')
        self.made(path, 'abaikan repo anak mandiri ' + ', '.join(lines) + ' di')

    # -- (b) profil
    def scan_folders(self):
        """Subfolder langsung + path .gitmodules -> (nama terurut, {nama: url submodule})."""
        names = {p.name for p in self.root.iterdir()
                 if p.is_dir() and not p.name.startswith('.') and p.name not in EXCLUDED}
        urls = {}
        gitmodules = self.root / '.gitmodules'
        if gitmodules.exists():
            raw = run(['git', 'config', '-f', str(gitmodules), '--get-regexp', r'^submodule\..*\.(path|url)$'])
            by_name = {}
            for line in raw.splitlines():
                match = re.match(r'^submodule\.(.+)\.(path|url)\s+(.*)$', line)
                if match:
                    by_name.setdefault(match.group(1), {})[match.group(2)] = match.group(3)
            for entry in by_name.values():
                if entry.get('path') and not self.valid_path(entry['path']):
                    names.add(entry['path'])
                    urls[entry['path']] = strip_credentials(entry.get('url', ''))
        return sorted(names), urls

    def valid_path(self, value):
        # Cek leksikal (os.path tidak mengikuti symlink) agar symlink ke folder tetap valid.
        base = os.path.abspath(self.root)
        target = os.path.normpath(os.path.join(base, value or ''))
        if not (target == base or target.startswith(base + os.sep)):
            return 'path harus berada di bawah root'
        try:
            ok = bool(value) and (self.root / value).is_dir()
        except OSError:
            ok = False
        return '' if ok else 'folder tidak ada di bawah root'

    def ask_repo(self, name, sub_urls):
        path = self.root / name
        label, verify = detect_stacks(path)
        url = remote_url(path) or sub_urls.get(name, '')
        platform = platform_of(url)
        self.platforms.add(platform)
        print(f'\n[{name}] stack={label} platform={platform}' + (f' remote={url}' if url else ''))
        ui = self.ui
        repo = {'path': ui.input('path', name, self.valid_path),
                'stack': ui.input('stack', label, lambda v: '' if v.strip() else 'tidak boleh kosong'),
                'platform': ui.input('platform (' + '/'.join(PLATFORMS) + ')', platform,
                                     lambda v: '' if v in PLATFORMS else 'pilih: ' + ', '.join(PLATFORMS)),
                'hook_exempt': False,
                'branch_namespace': ui.input('branch_namespace', '', lambda v: '' if ' ' not in v else 'tanpa spasi'),
                'adopt': ui.choose_one('adopt', list(ADOPT_MODES), 'full'),
                # Cara repo anak terhubung ke root: submodule (gitlink) hanya bila terdaftar di .gitmodules;
                # selain itu repo mandiri di bawah root. Tidak ada keharusan memakai gitlink.
                'link': ui.choose_one('link (submodule/independent)', list(LINK_MODES),
                                      'submodule' if name in sub_urls else 'independent')}
        modes = [('commit', 'scripts/verify.sh commit'), ('ci', 'scripts/verify.sh ci'),
                 ('fast', verify['fast']), ('affected', verify['affected']), ('full', verify['full'])]
        repo['verify'] = {mode: ui.input('verify ' + mode, default,
                                         lambda v: '' if v.strip() else 'tidak boleh kosong')
                          for mode, default in modes}
        repo['hook_exempt'] = ui.confirm('hook_exempt (repo upstream/fork tanpa hook)?', False)
        return repo

    def collect_repos(self):
        folders, sub_urls = self.scan_folders()
        gits = [x for x in folders if is_git_repo(self.root / x)]
        print('Folder: ' + ', '.join(f'{x}{" [git]" if x in gits else ""}' for x in folders))
        selected = self.ui.choose_many('Pilih folder yang menjadi repo (git dipilih otomatis)', folders, gits)
        selected = [x for x in folders if x in selected]  # urutan stabil
        repos, risks, branches = [], list(RISK_DEFAULTS), set(remote_branches(self.root))  # root ikut, untuk workspace satu-repo
        for name in selected:
            repos.append(self.ask_repo(name, sub_urls))
            branches |= remote_branches(self.root / name)
            for risk, where in risk_hints(self.root / name).items():
                print(f'  risiko {risk}: {self.rel(where)}')
                if risk not in risks:
                    risks.append(risk)
        return repos, risks, branches

    def ask_risks(self, risks):
        text = self.ui.input('risk_areas (pisah koma)', ','.join(risks),
                             lambda v: '' if [x for x in v.split(',') if x.strip()] else 'minimal satu')
        return list(dict.fromkeys(x.strip() for x in text.split(',') if x.strip()))

    def ask_environments(self, branches):
        def valid(v):
            return '' if v and ' ' not in v else 'tidak boleh kosong atau berspasi'
        prod = 'master' if 'master' in branches else 'main' if 'main' in branches else 'TBD'
        env = {'production': self.ui.input('production (cabang)', prod, valid),
               'development': self.ui.input('development (cabang)', 'develop' if 'develop' in branches else 'TBD', valid),
               'staging': self.ui.input('staging (cabang)', 'staging' if 'staging' in branches else 'TBD', valid),
               'namespace': ''}
        env['custom'] = self.ask_custom_envs(env)
        return env

    def ask_custom_envs(self, env):
        custom = []
        reserved = set(ENV_ROLES) | {v for v in (env['production'], env['development'], env['staging']) if v != 'TBD'}
        while self.ui.confirm('Tambah environment varian (mis. training)?', False):
            def valid(v):
                if not v or ' ' in v:
                    return 'tidak boleh kosong atau berspasi'
                if v in reserved or v in {c['name'] for c in custom} | {c['branch'] for c in custom}:
                    return f'{v} sudah dipakai environment lain'
                return ''
            name = self.ui.input('nama environment', '', valid)
            if not name:
                break
            branch = self.ui.input('cabang', name, valid)
            parent = self.ui.choose_one('variant_of', list(ENV_ROLES), 'production')
            note = self.ui.input('catatan', '')
            custom.append({'name': name, 'branch': branch, 'variant_of': parent, 'note': note})
        print('CUSTOM_ENV_BRANCHES=' + ','.join(f'{c["branch"]}:{c["variant_of"]}' for c in custom))
        return custom

    def opening_documents(self):
        docs = []
        if (self.root / 'README.md').is_file():
            docs.append('README.md')
        for here, _dirs, files in walk(self.root, 3):
            for name in files:
                if name.lower().endswith('.md') and re.search(r'blueprint|progress|architecture', name, re.I):
                    docs.append(self.rel(here / name))
        return docs or ['TBD']

    def ask_models(self):
        print('Kandidat model default:')
        for cls, items in MODEL_DEFAULTS.items():
            print(f'  {cls}: ' + ', '.join(items))
        if self.ui.confirm('Pakai kandidat model default?', True):
            return {k: list(v) for k, v in MODEL_DEFAULTS.items()}
        models = {}
        for cls, items in MODEL_DEFAULTS.items():
            text = self.ui.input(f'model {cls} (pisah koma, nama:effort)', ','.join(items),
                                 lambda v: '' if v.strip() and all(re.match(r'^\S+:[a-z]+$', x.strip())
                                                                   for x in v.split(',')) else 'format nama:effort')
            models[cls] = [x.strip() for x in text.split(',')]
        return models

    def build_profile(self):
        repos, risks, branches = self.collect_repos()
        self.ignore_independent_repos(repos)
        print()
        risks = self.ask_risks(risks)
        envs = self.ask_environments(branches)
        graph_tool = self.args.graph_tool or self.ui.choose_one('graph_tool', list(GRAPH_TOOLS), 'graphity')
        if not have(graph_tool):
            self.todo(f'CLI {graph_tool} tidak ada di PATH; pasang sesuai paketnya'
                      + (' (graphity: build dari checkout Graphity dengan `cargo install --path crates/graphity-cli --force`; menghasilkan `graphity` dan `graphity-mcp`)' if graph_tool == 'graphity' else '')
                      + ' — perintah graf tidak jalan sebelum terpasang')
        data = {
            'project': self.ui.input('project', self.root.name, lambda v: '' if v.strip() else 'tidak boleh kosong'),
            'root': str(self.root),
            'repos': repos,
            'opening_documents': self.opening_documents(),
            'status_tracker': 'TBD',
            'canonical_requirements': 'TBD',
            'risk_areas': risks,
            'full_threshold_files': 3,
            'environment_branches': envs,
            'worktrees': {'directory': '../worktrees', 'max_per_repo': 2},
            'model_candidates': self.ask_models(),
            'handoff_limit': 3,
            'goal_limits': {'same_failure': 3, 'turns': 25},
            'model_pool': '.agents/model-pool.json',
            'usage_command': 'python3 -I .agents/skills/lean-engineering/scripts/usage.py --provider all',
            'graph_tool': graph_tool,
            'graph_commands': dict(GRAPHITY_COMMANDS if graph_tool == 'graphity' else GRAPH_COMMANDS),
        }
        self.profile_data = data
        head = ('# Profil Lean proyek\n\nDibuat oleh `lean-prepare.sh`. Nilai `TBD` harus diselesaikan '
                'sebelum langkah yang memerlukannya. Path relatif terhadap root.\n\n```yaml\n')
        profile = head + '\n'.join(yaml_lines(data)) + '\n```\n'
        path = self.root / 'LEAN-PROFILE.md'
        old = read_text(path) if path.exists() else None
        wrote = self.write(path, profile, 'LEAN-PROFILE.md sudah ada dan berbeda. Timpa (cadangan dibuat)? n = pertahankan')
        if old is not None and old != profile and not wrote:
            # profil lama dipertahankan: semua langkah berikutnya mengikuti isi profil di disk
            try:
                kept = load_profile(old)
            except ValueError as err:
                print(f'  peringatan: LEAN-PROFILE.md yang dipertahankan tidak terbaca ({err}); '
                      'langkah berikutnya memakai nilai yang diminta')
            else:
                self.profile_data = data = kept
                graph_tool = kept.get('graph_tool') or 'graphity'
                if self.args.graph_tool and self.args.graph_tool != graph_tool:
                    print(f'catatan: --graph-tool {self.args.graph_tool} diabaikan; LEAN-PROFILE.md yang dipertahankan '
                          f'memakai graph_tool={graph_tool}. Pindahkan lewat scripts/graph-switch.sh, '
                          'atau timpa profil untuk mengganti.')
        for name in (GRAPHITY_SCRIPTS if graph_tool == 'graphity' else GRAPH_SCRIPTS):
            self.copy_if_absent(self.skill / 'scripts' / name, self.root / 'scripts' / name)

    def copy_related_skills(self):
        """Pasang 10 skill pendukung (+ _third-party) dari sumber; hanya yang belum ada."""
        source = Path(self.args.skills_from).expanduser() if self.args.skills_from else self.skill.parent
        if not source.is_dir():
            self.todo(f'sumber skill tidak ditemukan: {source}')
            return
        target_base = self.root / '.agents/skills'
        missing = [n for n in RELATED_SKILLS if not (source / n).is_dir()]
        if missing:
            self.todo('skill pendukung tidak ada di sumber: ' + ', '.join(missing))
        present = [n for n in RELATED_SKILLS if (source / n).is_dir()]
        absent = [n for n in present if not (target_base / n).exists() and not (target_base / n).is_symlink()]
        for name in present:
            if name not in absent:
                new, gone, differ = tree_diff(source / name, target_base / name)
                if new or gone or differ:
                    print(f'  skill {name} sudah ada dan berbeda dari sumber (tidak ditimpa)')
        third = source / THIRD_PARTY_DIR
        need_third = third.is_dir() and not (target_base / THIRD_PARTY_DIR).exists()
        if absent or need_third:
            if not self.ui.confirm(f'Pasang {len(absent)} skill pendukung dari {source}?', True):
                self.skip(target_base, 'skill pendukung ditolak')
                return
            for name in absent:
                self.copy_if_absent(source / name, target_base / name)
            if need_third:
                self.copy_if_absent(third, target_base / THIRD_PARTY_DIR)
        if 'claude' in self.harness:
            for name in present:
                if (target_base / name).exists() or self.dry:
                    self.link_skill(name)

    def generate_blocked_resolver(self):
        """Render templat blocked-resolver dengan nilai profil ke .agents/skills/blocked-resolver."""
        template = read_text(self.skill / BLOCKED_TEMPLATE)
        if not template:
            self.todo(f'templat tidak ditemukan: {BLOCKED_TEMPLATE}')
            return
        data = self.profile_data
        env = data.get('environment_branches') or {}
        branches = [env.get(k) for k in ENV_ROLES if env.get(k) and env.get(k) != 'TBD']
        branches += [c['branch'] for c in env.get('custom') or []]
        docs = [d for d in data.get('opening_documents', []) if d != 'TBD']
        default_commands = GRAPHITY_COMMANDS if data.get('graph_tool', 'graphity') == 'graphity' else GRAPH_COMMANDS
        graph_query = (data.get('graph_commands') or {}).get('query') or default_commands['query']
        values = {
            'PROJECT': data.get('project', self.root.name),
            'GRAPH_QUERY': graph_query,
            'OPENING_DOCUMENTS': ', '.join(f'`{d}`' for d in docs) or 'dokumen pembuka di `LEAN-PROFILE.md` (belum ditetapkan)',
            'RISK_AREAS': ', '.join(data.get('risk_areas', [])) or 'lihat `risk_areas` di `LEAN-PROFILE.md`',
            'PROTECTED_BRANCHES': ', '.join(f'`{b}`' for b in branches) or 'cabang environment di `LEAN-PROFILE.md` (masih TBD; anggap semuanya terproteksi)',
        }
        text = template
        for key, value in values.items():
            text = text.replace('{{' + key + '}}', value)
        left = re.findall(r'\{\{[^}]*\}\}', text)
        if left:
            self.todo('blocked-resolver tidak dibuat; placeholder tersisa: ' + ', '.join(sorted(set(left))))
            return
        text = re.sub(r'(?m)^description: (.*)$', lambda m: 'description: ' + json.dumps(m.group(1), ensure_ascii=False), text, count=1)
        head, sep, body = text.partition('\n---\n\n')  # sisipkan catatan setelah frontmatter
        text = f'{head}\n---\n\n{BLOCKED_NOTE}\n\n{body}' if sep else f'{BLOCKED_NOTE}\n\n{text}'
        target = self.root / '.agents/skills/blocked-resolver/SKILL.md'
        before = read_text(target)
        wrote = self.write(target, text, 'blocked-resolver sudah ada dan berbeda. Timpa (cadangan bertanda waktu)?', timestamped=True)
        self.blocked_status = 'unchanged' if before == text else ('written' if wrote else 'kept')
        if 'claude' in self.harness and (target.exists() or self.dry):
            self.link_skill('blocked-resolver')

    def build_refine_prompt(self):
        """Prompt penyempurnaan blocked-resolver (Indonesia) berisi fakta profil proyek ini."""
        data = self.profile_data
        env = data.get('environment_branches') or {}
        custom = env.get('custom') or []
        custom_text = ', '.join(f"{c.get('name')}:{c.get('branch')} (variant_of {c.get('variant_of')})"
                                for c in custom) or 'tidak ada'
        repo_lines = '\n'.join(f"  - {r.get('path')}: stack={r.get('stack')}, platform={r.get('platform')}, "
                               f"adopt={r.get('adopt')}" for r in data.get('repos', [])) or '  - (tidak ada)'
        commands = data.get('graph_commands') or {}
        commands_text = ', '.join(f'{k}={v}' for k, v in commands.items()) or 'TBD'
        models = data.get('model_candidates', {})
        models_text = '; '.join(f"{cls}={', '.join(items)}" for cls, items in models.items()) or 'TBD'
        project = data.get('project', self.root.name)
        if self.blocked_status == 'kept':
            intro = ('Berkas `.agents/skills/blocked-resolver/SKILL.md` sudah ada dan berbeda dari baseline '
                     'templat; lean-prepare mempertahankannya. Sempurnakan berkas yang ada itu.')
        else:
            intro = ('lean-prepare merender baseline `.agents/skills/blocked-resolver/SKILL.md` dari templat '
                     '`templates/skills/blocked-resolver/SKILL.md.tmpl`. Sempurnakan berkas hasil render itu.')
        return f"""# Sempurnakan skill blocked-resolver untuk {project}

{intro} Revisi `.agents/skills/blocked-resolver/SKILL.md` agar spesifik workspace ini. Kerjakan di sesi ini; jangan commit.

## Langkah
1. Baca penuh: `LEAN-PROFILE.md`; `AGENTS.md` dan `CLAUDE.md` di root; `AGENTS.md`/`CLAUDE.md`/`docs/GIT_WORKFLOW.md` tiap repo anak bila ada; skill `.agents/skills/lean-engineering`: `SKILL.md`, `references/blocked-resolver.md`, `references/routing.md`, `references/model-effort.md`.
2. Revisi `.agents/skills/blocked-resolver/SKILL.md` agar cocok workspace ini:
   - butir C konkret proyek ini: branch terproteksi, deploy/CD, rahasia, biaya, data/migrasi sesuai stack tiap repo;
   - lokasi bukti dan preseden (dokumen pembuka, tracker, keputusan terdahulu, graf bila ada);
   - perintah verifikasi per repo;
   - kontak eskalasi: isi TBD.
3. Pertahankan aturan keras: frontmatter `name: blocked-resolver`; triase A/B/C; tidak pernah approve, merge, atau push ke branch terproteksi; ragu atau tidak pasti → C; satu putaran proxy per butir; proxy tidak dipakai di jalur Normal.
4. Tunjukkan diff dan minta persetujuan pemilik sebelum menyimpan; jangan commit.
5. Laporkan apa yang berubah.

## Fakta proyek (dari LEAN-PROFILE.md)
- project: {project}
- repos:
{repo_lines}
- environment_branches: production={env.get('production')}, development={env.get('development')}, staging={env.get('staging')}; custom: {custom_text}
- risk_areas: {', '.join(data.get('risk_areas', [])) or 'TBD'}
- graph_tool: {data.get('graph_tool', 'graphity')}
- graph_commands: {commands_text}
- model_candidates: {models_text}
"""

    def print_framed_prompt(self, prompt):
        print(f'Refine prompt: {self.rel(self.root / REFINE_PATH)}')
        print('Salin dan tempel ke sesi agen (Claude/Codex/Kilo) di root proyek ini.')
        print('----- BEGIN PROMPT -----')
        print(prompt)
        print('----- END PROMPT -----')

    def refine_blocked_resolver(self):
        """Tulis REFINE-PROMPT.md lalu cetak prompt sesuai mode (shell atau sesi agen)."""
        if not self.blocked_status:
            return
        prompt = self.build_refine_prompt()
        path = self.root / REFINE_PATH
        overwrite = 'REFINE-PROMPT.md sudah ada dan berbeda. Timpa (cadangan bertanda waktu)?'
        if self.dry:
            self.write(path, prompt, overwrite, timestamped=True)
            self.print_framed_prompt(prompt)
            return
        self.write(path, prompt, overwrite, timestamped=True)
        if self.agent_session:
            print('AGENT_ACTION: blocked-resolver-refine')
            print(f'PROMPT_FILE: {path}')
            print(prompt)
        elif self.args.yes:
            print(f'REFINE-PROMPT: {path} (kerjakan di sesi agen root proyek ini)')
        else:
            self.print_framed_prompt(prompt)

    # -- (c)(d) alat
    def setup_openspec(self):
        if not have('openspec'):
            self.todo(f'pasang CLI openspec sesuai {OPENSPEC_URL} (nama paket belum diverifikasi)')
            return
        ids = sorted(OPENSPEC_TOOL_IDS[x] for x in self.harness)
        if not ids:
            self.skip(self.root / 'openspec', 'tidak ada harness terdeteksi untuk `openspec init`')
            return
        exists = (self.root / 'openspec').exists()
        if exists and not self.ui.confirm('Folder openspec sudah ada. Jalankan openspec init lagi?', False):
            return
        cmd = ['openspec', 'init', '--tools', ','.join(ids), '--scope', 'project', str(self.root)]
        print(f'{"rencana " if self.dry else ""}jalankan: {shlex.join(cmd)}')
        if self.dry:
            return
        done = subprocess.run(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, text=True)
        print('\n'.join(done.stdout.strip().splitlines()[-8:]))
        if done.returncode == 0:
            self.report.created.append('openspec/')
        else:
            self.todo(f'openspec init gagal (kode {done.returncode})')

    def graphify_package_dir(self):
        cli = shutil.which('graphify')
        first = read_text(cli).splitlines()[:1] if cli else []
        if not first or not first[0].startswith('#!'):
            return None
        tokens = first[0][2:].split()
        if tokens and Path(tokens[0]).name == 'env':
            tokens = [t for t in tokens[1:] if not t.startswith('-')]
        if not tokens:
            return None
        found = run([tokens[0], '-I', '-c', 'import graphify,pathlib;print(pathlib.Path(graphify.__file__).parent)'])
        return Path(found) if found else None

    def setup_graphify(self):
        if self.profile_data.get('graph_tool', 'graphity') != 'graphify':
            return  # graphity: semua langkah graphify (install, skill, perintah) dilewati
        if not have('graphify'):
            cmd = (['uv', 'tool', 'install', 'graphifyy'] if have('uv')
                   else ['pipx', 'install', 'graphifyy'] if have('pipx') else None)
            if cmd:
                self.offer_command('graphify (paket graphifyy)', cmd)
            else:
                self.todo('pasang CLI graphify: paket PyPI `graphifyy` (uv tool install atau pipx install)')
        if not have('graphify'):
            return
        package = self.graphify_package_dir()
        if package is None:
            self.todo('lokasi paket graphify tidak ditemukan; skill graphify tidak disalin')
            return
        for folder, filename, bundle in GRAPHIFY_TARGETS:
            if folder != '.agents' and folder.lstrip('.') not in self.harness:
                continue  # hanya harness yang dipilih (--no-claude dihormati)
            dest, src = self.root / folder / 'skills/graphify', package / filename
            if not src.exists() or dest.exists():
                continue
            if not self.dry:
                dest.mkdir(parents=True)
                shutil.copy2(src, dest / 'SKILL.md')
                refs = package / 'skills' / bundle / 'references'
                if refs.is_dir():
                    shutil.copytree(refs, dest / 'references')
            self.made(dest, 'salin skill graphify ke')

    def setup_graphity(self):
        if self.profile_data.get('graph_tool', 'graphity') != 'graphity':
            return
        if not have('graphity'):
            return  # TODO CLI sudah dicatat di build_profile
        if not have('graphity-mcp'):
            self.todo('graphity-mcp tidak ada di PATH; MCP graphity belum bisa dipakai (CLI tetap jalan)')
        self.todo('MCP graphity (opsional): tinjau `graphity install --agent <claude|codex|kilo|...> --dry-run`, '
                  'lalu jalankan tanpa --dry-run atas persetujuan pemilik; prepare tidak menulis konfigurasi MCP')

    def register_graphity(self):
        """Segera setelah profil dibuat: workspace graphity + registrasi docs/code tiap repo."""
        if self.profile_data.get('graph_tool', 'graphity') != 'graphity':
            return
        if not have('graphity'):
            return  # TODO pemasangan sudah dicatat di build_profile
        cmd = [str(self.root / 'scripts' / 'graphity-ingest.sh'), '--register-only']
        print(f'{"rencana " if self.dry else ""}jalankan: {shlex.join(cmd)} (workspace + registrasi project graphity)')
        if self.dry:
            return
        done = subprocess.run(cmd, cwd=self.root, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, text=True)
        print('\n'.join(done.stdout.strip().splitlines()[-6:]))
        if done.returncode != 0:
            self.todo(f'registrasi workspace graphity gagal (kode {done.returncode})')

    def ingest_graphity(self):
        """Akhir proses prepare: ingest semua project; ulangi kapan saja lewat scripts/graphity-ingest.sh."""
        if self.profile_data.get('graph_tool', 'graphity') != 'graphity':
            return
        if not have('graphity'):
            return
        cmd = [str(self.root / 'scripts' / 'graphity-ingest.sh')]
        print(f'{"rencana " if self.dry else ""}jalankan: {shlex.join(cmd)} (ingest semua project, akhir prepare)')
        if self.dry:
            return
        done = subprocess.run(cmd, cwd=self.root, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, text=True)
        print('\n'.join(done.stdout.strip().splitlines()[-8:]))
        if done.returncode != 0:
            self.todo(f'ingest graphity gagal (kode {done.returncode}); jalankan ulang scripts/graphity-ingest.sh')

    def auth_logged_in(self, cli):
        try:
            code = subprocess.run([cli, 'auth', 'status'], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                                  stderr=subprocess.DEVNULL, timeout=20).returncode
        except (OSError, subprocess.SubprocessError):
            return True  # tidak bisa dipastikan: jangan paksa login
        return code == 0

    def offer_auth(self, cli):
        cmd = [cli, 'auth', 'login']
        print(f'tawaran login {cli}: {shlex.join(cmd)}')
        if self.args.yes or not self.installs:
            print('  (dilewati: --yes, --no-install, atau --dry-run)')
            return
        if self.ui.confirm(f'Jalankan `{shlex.join(cmd)}` sekarang (interaktif)?', False):
            subprocess.run(cmd)  # token tidak dibaca atau dicetak oleh skrip ini

    def setup_platform_clis(self):
        for cli, platform, brew_pkg, apt_pkg, url in PLATFORM_CLIS:
            if platform not in self.platforms:
                continue
            installed_now = False
            if not have(cli):
                installed_now = self.offer_install(cli, brew_pkg, apt_pkg, url)
            if have(cli) and (installed_now or not self.auth_logged_in(cli)):
                self.offer_auth(cli)

    def install_tools(self):
        self.setup_openspec()
        self.setup_graphity()
        self.setup_graphify()
        self.setup_platform_clis()

    def summary(self):
        print('\n== Ringkasan ==')
        for title, items in (('Dibuat/diubah', self.report.created), ('Dilewati', self.report.skipped),
                             ('Masih TODO/TBD', self.report.todo)):
            print(f'{title}: ' + ('-' if not items else ''))
            for item in items:
                print('  - ' + item)
        if self.agent_session and self.blocked_status and not self.dry:
            print('Tindakan: kerjakan AGENT_ACTION: blocked-resolver-refine di sesi ini sebelum melapor selesai.')
        print(f'Berikutnya: scripts/lean-doctor.sh {self.root}, lalu scripts/adopt-child-repo.sh <repo> per repo. '
              'Nilai TBD diputuskan pemilik.')
        if self.dry:
            print('(--dry-run: tidak ada yang ditulis atau dipasang)')


def parse_args(argv):
    parser = argparse.ArgumentParser(prog='lean-prepare.sh', description='Siapkan workspace Lean.')
    parser.add_argument('root', nargs='?', help='root workspace (default: git toplevel cwd, atau cwd)')
    parser.add_argument('--dry-run', action='store_true', help='tanpa tulis dan tanpa install')
    parser.add_argument('--yes', action='store_true', help='terima default tanpa bertanya (install tidak dipasang)')
    parser.add_argument('--no-install', action='store_true', help='lewati instalasi paket')
    parser.add_argument('--skills-from', help='folder sumber skill pendukung (default: induk folder skill)')
    parser.add_argument('--no-claude', action='store_true', help='lewati pemasangan harness Claude')
    parser.add_argument('--no-kilo', action='store_true', help='lewati pemasangan harness Kilo')
    parser.add_argument('--graph-tool', choices=GRAPH_TOOLS, default=None,
                        help='alat knowledge graph (default: graphity; keduanya terintegrasi)')
    agent = parser.add_mutually_exclusive_group()
    agent.add_argument('--agent-session', dest='agent_session', action='store_true', default=None,
                       help='paksa mode sesi agen untuk penyempurnaan blocked-resolver')
    agent.add_argument('--no-agent-session', dest='agent_session', action='store_false', default=None,
                       help='paksa mode shell untuk penyempurnaan blocked-resolver')
    return parser.parse_args(argv)


def main(argv):
    skill = Path(argv[0]).resolve()
    args = parse_args(argv[1:])
    # Root: argumen > folder ber-LEAN-PROFILE.md terdekat > root git > cwd. Root tidak harus repo git,
    # dan repo anak tidak harus submodule-nya.
    cwd = Path(os.getcwd()).resolve()
    root = Path(args.root or find_profile_root(cwd) or run(['git', 'rev-parse', '--show-toplevel']) or cwd).resolve()
    if not args.root and not find_profile_root(cwd):
        siblings = [p for p in root.parent.iterdir() if p != root and p.is_dir() and is_git_repo(p)] if root != root.parent else []
        has_children = (root / '.gitmodules').exists() or any(
            p.is_dir() and not p.name.startswith('.') and is_git_repo(p) for p in root.iterdir())
        if is_git_repo(root) and siblings and not has_children:
            # Kemungkinan dijalankan dari dalam repo anak mandiri: root sebenarnya folder induk.
            print(f'Root terdeteksi {root}, tetapi folder induk memuat repo lain ({", ".join(p.name for p in siblings[:5])}).')
            print(f'Bila workspace adalah {root.parent}, jalankan: lean-prepare.sh {root.parent}')
            print('Berhenti tanpa perubahan; sebutkan [root] secara eksplisit.')
            return 2
    if not root.is_dir():
        print(f'Root tidak ditemukan: {root}')
        return 1
    if hasattr(sys.stdout, 'reconfigure'):
        sys.stdout.reconfigure(line_buffering=True, errors='replace')
    backend, forced = pick_backend()
    prep = Prepare(args, skill, root, UI(args.yes, backend))
    flags = [f for f, on in (('dry-run', args.dry_run), ('yes', args.yes), ('no-install', args.no_install)) if on]
    print(f'Root: {root}\nUI: {backend}' + (f'  mode: {",".join(flags)}' if flags else ''))
    src = 'deteksi' if args.agent_session is None else 'flag'
    print(f'Sesi agen: {"ya" if prep.agent_session else "tidak"} ({src})')
    root_url = remote_url(root)
    prep.platforms.add(platform_of(root_url))
    if root_url:
        print(f'Remote root: {root_url}')
    try:
        prep.offer_gum(forced)
        prep.ensure_skill()
        prep.detect_harness()  # harus sebelum AGENTS/CLAUDE agar --no-claude dihormati
        prep.ensure_agents_and_claude()
        prep.update_gitignore()
        prep.build_profile()
        prep.register_graphity()
        prep.generate_blocked_resolver()
        prep.refine_blocked_resolver()
        prep.copy_related_skills()
        prep.install_tools()
        prep.ingest_graphity()
    except OSError as err:
        print(f'Gagal menulis: {err}')
        return 1
    prep.summary()
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
