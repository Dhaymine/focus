<#
 Builds Focus-Setup-x64.exe from a Flutter Windows Release directory.

   pwsh tools/windows/build_installer.ps1 -SourceDir <Release dir> -Version 1.2.3 [-OutputDir dist]

 1. checks the Release directory is complete
 2. adds the Visual C++ runtime DLLs next to focus.exe when they are missing
    (a clean Windows 10/11 may not have them; Flutter apps need them)
 3. finds Inno Setup (installs it with Chocolatey when the runner lacks it)
 4. compiles tools/windows/focus.iss
#>
param(
  [Parameter(Mandatory)][string]$SourceDir,
  [Parameter(Mandatory)][string]$Version,
  [string]$OutputDir = "dist"
)
$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$repo = Resolve-Path (Join-Path $here "..\..")

$SourceDir = (Resolve-Path $SourceDir).Path
New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$OutputDir = (Resolve-Path $OutputDir).Path

# ---- 1. completeness check -------------------------------------------------
$required = @("focus.exe", "flutter_windows.dll", "data\icudtl.dat", "data\app.so", "data\flutter_assets")
foreach ($r in $required) {
  if (-not (Test-Path (Join-Path $SourceDir $r))) { throw "Release directory is incomplete, missing: $r" }
}
Write-Host "Release directory OK: $((Get-ChildItem $SourceDir -Recurse -File).Count) files"

# ---- 2. Visual C++ runtime (app-local copy) -----------------------------------
$crt = @("msvcp140.dll", "vcruntime140.dll", "vcruntime140_1.dll")
$missing = $crt | Where-Object { -not (Test-Path (Join-Path $SourceDir $_)) }
if ($missing) {
  $vswhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
  $crtDir = $null
  if (Test-Path $vswhere) {
    $vs = & $vswhere -latest -products * -property installationPath
    if ($vs) {
      $crtDir = Get-ChildItem (Join-Path $vs "VC\Redist\MSVC") -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^\d' } | Sort-Object Name -Descending |
        ForEach-Object { Join-Path $_.FullName "x64\Microsoft.VC143.CRT" } |
        Where-Object { Test-Path $_ } | Select-Object -First 1
    }
  }
  if (-not $crtDir) { $crtDir = Join-Path $env:SystemRoot "System32" }  # last resort: runner's own copy
  foreach ($d in $missing) {
    $src = Join-Path $crtDir $d
    if (Test-Path $src) { Copy-Item $src $SourceDir; Write-Host "Bundled $d from $crtDir" }
    else { Write-Warning "Could not find $d to bundle" }
  }
}

# ---- 3. Inno Setup -------------------------------------------------------------
function Find-Iscc {
  $c = Get-Command ISCC.exe -ErrorAction SilentlyContinue
  if ($c) { return $c.Source }
  foreach ($p in @("${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:ProgramFiles\Inno Setup 6\ISCC.exe")) {
    if (Test-Path $p) { return $p }
  }
  return $null
}
$iscc = Find-Iscc
if (-not $iscc) {
  Write-Host "Installing Inno Setup with Chocolatey..."
  choco install innosetup -y --no-progress
  if ($LASTEXITCODE -ne 0) { throw "Could not install Inno Setup" }
  $iscc = Find-Iscc
}
if (-not $iscc) { throw "ISCC.exe not found" }
Write-Host "Using $iscc"

# ---- 4. compile ----------------------------------------------------------------
$v = $Version.TrimStart("v")
if ($v -match '^(\d+)\.(\d+)\.(\d+)') { } else { throw "Version '$Version' is not like 1.2.3" }
$numeric = "$($Matches[1]).$($Matches[2]).$($Matches[3]).0"
$icon = Join-Path $repo "windows\runner\resources\app_icon.ico"
if (-not (Test-Path $icon)) { throw "Icon not found: $icon (run tools/apply_branding.py first)" }

& $iscc "/DAppVersion=$v" "/DVersionNumeric=$numeric" "/DSourceDir=$SourceDir" "/DIconFile=$icon" "/DOutputDir=$OutputDir" (Join-Path $here "focus.iss")
if ($LASTEXITCODE -ne 0) { throw "Inno Setup compile failed ($LASTEXITCODE)" }

$out = Join-Path $OutputDir "Focus-Setup-x64.exe"
if (-not (Test-Path $out)) { throw "Installer was not produced: $out" }
Write-Host ("Built {0} ({1:N1} MB), version {2}" -f $out, ((Get-Item $out).Length / 1MB), $v)
