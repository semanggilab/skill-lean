# Instalasi skill lean-engineering (Windows PowerShell 5.1+ / pwsh 7, tanpa bash).
# Pakai:
#   irm https://raw.githubusercontent.com/semanggilab/skill-lean/refs/heads/main/install.ps1 | iex
#   & ([scriptblock]::Create((irm https://raw.githubusercontent.com/semanggilab/skill-lean/refs/heads/main/install.ps1))) -Dir <project> -Yes
# Env: SKILL_LEAN_REPO (default semanggilab/skill-lean), SKILL_LEAN_REF (default main),
#      SKILL_LEAN_SOURCE=<dir> memakai dist lokal yang sudah dibangun build-dist.sh (tanpa unduhan).
# Catatan: skrip ini tidak memanggil `exit` (bila dijalankan via iex, exit menutup sesi pengguna);
# kode akhir dicetak pada baris terakhir EXIT=<n>.
param(
  [string]$Dir = (Get-Location).Path,
  [switch]$Yes,
  [switch]$Force,
  [switch]$NoInstall,
  [switch]$NoPrepare,
  [switch]$Claude,
  [switch]$NoClaude,
  [switch]$Kilo,
  [switch]$NoKilo
)

$ErrorActionPreference = 'Stop'
try {
  [Net.ServicePointManager]::SecurityProtocol =
    [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {}

$Repo   = if ($env:SKILL_LEAN_REPO) { $env:SKILL_LEAN_REPO } else { 'semanggilab/skill-lean' }
$Ref    = if ($env:SKILL_LEAN_REF)  { $env:SKILL_LEAN_REF }  else { 'main' }
$Source = $env:SKILL_LEAN_SOURCE

$script:AutoYes = [bool]$Yes

function Say([string]$m) { Write-Host $m }

function AskYes([string]$prompt, [bool]$defYes) {
  if ($Force) { return $true }
  if ($script:AutoYes) { return $defYes }
  if ([Console]::IsInputRedirected) {
    Say '  (TTY tidak tersedia; melanjutkan dengan -Yes otomatis)'
    $script:AutoYes = $true
    return $defYes
  }
  $hint = if ($defYes) { '[Y/n]' } else { '[y/N]' }
  $ans = Read-Host "$prompt $hint"
  if (-not $ans) { return $defYes }
  return ($ans -match '^(y|ya)$')
}

function Test-SameTree([string]$a, [string]$b) {
  $sig = {
    param([string]$root)
    Get-ChildItem -LiteralPath $root -Recurse -File -Force |
      Where-Object { $_.Extension -ne '.pyc' -and $_.FullName -notmatch '\\(dist|__pycache__)\\' } |
      ForEach-Object {
        '{0}={1}' -f $_.FullName.Substring($root.Length + 1).ToLowerInvariant(),
          (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
      } | Sort-Object
  }
  $sa = & $sig $a
  $sb = & $sig $b
  if (-not $sa -and -not $sb) { return $true }
  if (-not $sa -or -not $sb) { return $false }  # Compare-Object menolak $null
  return ($null -eq (Compare-Object -ReferenceObject $sa -DifferenceObject $sb))
}

function Copy-SkillTree([string]$from, [string]$to) {
  New-Item -ItemType Directory -Force -Path $to | Out-Null
  Get-ChildItem -LiteralPath $from -Force |
    Where-Object { $_.Name -notin @('dist', '__pycache__') -and $_.Extension -ne '.pyc' } |
    ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $to $_.Name) -Recurse -Force }
}

function Add-ClaudeLink([string]$name, [string]$target) {
  $dir = Join-Path $target '.claude\skills'
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  $link = Join-Path $dir $name
  if (Test-Path -LiteralPath $link) { Say "  sudah ada: $link"; return }
  $tgt = Join-Path (Join-Path $target '.agents\skills') $name
  try {
    New-Item -ItemType SymbolicLink -Path $link -Value $tgt -ErrorAction Stop | Out-Null
    Say "  tautan simbolik: $link"
  } catch {
    try {
      New-Item -ItemType Junction -Path $link -Value $tgt -ErrorAction Stop | Out-Null
      Say "  junction: $link"
    } catch {
      Copy-Item -Path $tgt -Destination $link -Recurse -Force
      Say "  salinan (tautan gagal): $link"
    }
  }
}

function Main {
  $target = (Resolve-Path -LiteralPath $Dir -ErrorAction Stop).Path
  if (-not (AskYes "Instal skill lean-engineering ke $target?" $true)) {
    Say 'batal'
    return 0
  }

  $srcRoot = $null
  $tmp = $null
  try {
    if ($Source) {
      if (-not (Test-Path -LiteralPath $Source -PathType Container)) {
        Say "error: SKILL_LEAN_SOURCE bukan folder: $Source"
        return 1
      }
      $srcRoot = Join-Path (Resolve-Path -LiteralPath $Source).Path 'skills'
      Say "sumber: $($srcRoot) (lokal)"
    } else {
      $tmp = Join-Path ([IO.Path]::GetTempPath()) ("skill-lean-" + [IO.Path]::GetRandomFileName())
      New-Item -ItemType Directory -Path $tmp | Out-Null
      $url = "https://codeload.github.com/$Repo/zip/$Ref"
      Say "unduh: $url"
      $zip = Join-Path $tmp 'src.zip'
      try {
        Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing -ErrorAction Stop
      } catch {
        Say "error: gagal unduh: $url ($($_.Exception.Message))"
        return 1
      }
      $x = Join-Path $tmp 'x'
      Expand-Archive -Path $zip -DestinationPath $x -Force
      $root = Get-ChildItem -LiteralPath $x -Directory |
        Where-Object { Test-Path (Join-Path $_.FullName 'skills\lean-engineering') } |
        Select-Object -First 1
      if (-not $root) {
        Say 'error: arsip tidak memuat folder skills/'
        return 1
      }
      $srcRoot = Join-Path $root.FullName 'skills'
    }
    if (-not (Test-Path (Join-Path $srcRoot 'lean-engineering'))) {
      Say 'error: skills/lean-engineering tidak ada di sumber'
      return 1
    }

    $skillsDst = Join-Path $target '.agents\skills'
    New-Item -ItemType Directory -Force -Path $skillsDst | Out-Null
    $dstSkill = Join-Path $skillsDst 'lean-engineering'
    $srcSkill = Join-Path $srcRoot 'lean-engineering'
    if (Test-Path -LiteralPath $dstSkill) {
      if (Test-SameTree $srcSkill $dstSkill) {
        Say 'lean-engineering sudah ada (sama); dilewati'
      } elseif (AskYes 'lean-engineering sudah ada dan berbeda. Ganti (salinan lama pindah ke .bak-<waktu>)?' $false) {
        $bak = "$dstSkill.bak-" + (Get-Date -Format 'yyyyMMdd-HHmmss')
        Move-Item -LiteralPath $dstSkill -Destination $bak
        Say "cadangan: $bak"
        Copy-SkillTree $srcSkill $dstSkill
        Say "diganti: $dstSkill"
      } else {
        Say "dipertahankan: $dstSkill (salinan lama)"
      }
    } else {
      Copy-SkillTree $srcSkill $dstSkill
      Say "salin: $dstSkill"
    }

    $defClaude = (Get-Command 'claude' -ErrorAction SilentlyContinue) -or
      (Test-Path (Join-Path $target '.claude'))
    if ($Claude) { $doClaude = $true }
    elseif ($NoClaude) { $doClaude = $false }
    else { $doClaude = AskYes 'Siapkan Claude (tautan .claude\skills)?' [bool]$defClaude }
    if ($doClaude) { Add-ClaudeLink 'lean-engineering' $target }

    $defKilo = (Get-Command 'kilo' -ErrorAction SilentlyContinue) -or
      (Test-Path (Join-Path $target '.kilo'))
    if ($Kilo) { $doKilo = $true }
    elseif ($NoKilo) { $doKilo = $false }
    elseif (-not $NoPrepare) { $doKilo = AskYes 'Siapkan Kilo (aturan .kilo, oleh lean-prepare)?' [bool]$defKilo }
    else { $doKilo = $false }

    $rc = 0
    if ($NoPrepare) {
      Say 'prepare dilewati: -NoPrepare'
    } else {
      $py = $null
      foreach ($c in @('py', 'python')) {
        $cmd = Get-Command $c -ErrorAction SilentlyContinue
        if ($cmd) { $py = $c; break }
      }
      if (-not $py) {
        Say 'python tidak ditemukan; langkah prepare dilewati.'
        Say '  TODO: pasang Python 3.9+ (https://www.python.org/downloads/), lalu jalankan ulang installer.'
        Say '  Skill tetap disalin; LEAN-PROFILE.md belum dibuat.'
      } else {
        $prepArgs = @('-I', (Join-Path $dstSkill 'scripts\lean_prepare.py'), $dstSkill, $target,
          '--skills-from', $srcRoot)
        if ($py -eq 'py') { $prepArgs = @('-3') + $prepArgs }
        if ($Yes -or $Force -or $script:AutoYes) { $prepArgs += '--yes' }
        if ($NoInstall) { $prepArgs += '--no-install' }
        if (-not $doClaude) { $prepArgs += '--no-claude' }
        if (-not $doKilo) { $prepArgs += '--no-kilo' }
        Say "prepare: $py $($prepArgs -join ' ')"
        & $py @prepArgs
        $rc = $LASTEXITCODE
        if ($rc -ne 0) { Say "prepare gagal (kode $rc)" }
      }
    }

    Say ''
    Say 'Ringkasan:'
    Say "  proyek : $target"
    Say "  skill  : .agents\skills\lean-engineering"
    Say "  claude : $(if ($doClaude) { 'ya' } else { 'tidak' })"
    if (-not $NoPrepare) {
      Say "  kilo   : $(if ($doKilo) { 'ya' } else { 'tidak' })"
      Say '  10 skill pendukung + _third-party + blocked-resolver: oleh lean-prepare'
      Say "  prepare: $(if ($rc -eq 0) { 'selesai' } else { "gagal (kode $rc)" })"
    } else {
      Say '  prepare: dilewati'
    }
    if ($NoInstall) { Say '  install alat: dilewati (-NoInstall)' }
    return $rc
  } finally {
    if ($tmp -and (Test-Path -LiteralPath $tmp)) {
      Remove-Item -LiteralPath $tmp -Recurse -Force
    }
  }
}

try {
  $code = Main
} catch {
  Say "error: $($_.Exception.Message)"
  $code = 1
}
Write-Host ''
Write-Host "EXIT=$code"
