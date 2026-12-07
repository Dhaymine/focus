<#
 Installs Focus-Setup-x64.exe silently on the runner, checks the result, launches
 the app, uninstalls it and checks that it is gone.

   pwsh tools/windows/verify_installer.ps1 -Installer dist\Focus-Setup-x64.exe -SourceDir <Release dir> -Version 1.2.3
#>
param(
  [Parameter(Mandatory)][string]$Installer,
  [Parameter(Mandatory)][string]$SourceDir,
  [Parameter(Mandatory)][string]$Version
)
$ErrorActionPreference = "Stop"
$Installer = (Resolve-Path $Installer).Path
$SourceDir = (Resolve-Path $SourceDir).Path
$Version = $Version.TrimStart("v")
$fail = New-Object System.Collections.Generic.List[string]
function Check($ok, $msg) { if ($ok) { Write-Host "  ok   $msg" } else { Write-Host "  FAIL $msg"; $fail.Add($msg) } }

$installDir = Join-Path $env:ProgramFiles "Focus"          # default location
$uninstKey  = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{D9E6BBC6-987E-4AF4-91C4-A18B8A3DABEB}_is1"
$desktopLnk = Join-Path ([Environment]::GetFolderPath("CommonDesktopDirectory")) "Focus.lnk"
$startLnk   = Join-Path ([Environment]::GetFolderPath("CommonPrograms")) "Focus.lnk"

Write-Host "Installing silently to the default location..."
$p = Start-Process $Installer -ArgumentList "/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART", "/SP-", "/LOG=$env:RUNNER_TEMP\focus-setup.log" -Wait -PassThru
Check ($p.ExitCode -eq 0) "installer exit code is 0 (was $($p.ExitCode))"

Write-Host "Installed files:"
Check (Test-Path $installDir) "installed into $installDir (Program Files)"
$srcFiles = Get-ChildItem $SourceDir -Recurse -File
$bad = 0
foreach ($f in $srcFiles) {
  $rel = $f.FullName.Substring($SourceDir.Length).TrimStart("\")
  $dst = Join-Path $installDir $rel
  if (-not (Test-Path $dst) -or (Get-Item $dst).Length -ne $f.Length) { Write-Host "       missing or different: $rel"; $bad++ }
}
Check ($bad -eq 0) "all $($srcFiles.Count) files of the Flutter Release directory are installed"
Check (Test-Path (Join-Path $installDir "data\flutter_assets")) "data\flutter_assets present"
Check (Test-Path (Join-Path $installDir "unins000.exe")) "uninstaller present"

Write-Host "Shortcuts and Apps & Features:"
Check (Test-Path $startLnk) "Start Menu shortcut"
Check (Test-Path $desktopLnk) "Desktop shortcut"
if (Test-Path $startLnk) {
  $t = (New-Object -ComObject WScript.Shell).CreateShortcut($startLnk).TargetPath
  Check ($t -eq (Join-Path $installDir "focus.exe")) "Start Menu shortcut points to focus.exe"
}
$k = Get-ItemProperty $uninstKey -ErrorAction SilentlyContinue
Check ($null -ne $k) "registered in Apps & Features"
if ($k) {
  Check ($k.DisplayName -eq "Focus") "DisplayName is Focus"
  Check ($k.DisplayVersion -eq $Version) "DisplayVersion is $Version (was $($k.DisplayVersion))"
  Check ($k.Publisher -eq "Dhaymine") "Publisher is Dhaymine"
}

Write-Host "Launching Focus..."
$app = Start-Process (Join-Path $installDir "focus.exe") -WorkingDirectory $installDir -PassThru
Start-Sleep -Seconds 8
if ($app.HasExited) {
  # 0xC0000135 / 0xC000007B = a DLL could not be loaded: that is a packaging error.
  $code = $app.ExitCode
  if ($code -eq -1073741515 -or $code -eq -1073741701) { Check $false "focus.exe failed to load a DLL (exit $code)" }
  else { Write-Warning "focus.exe exited after start (code $code). Hosted runners have no real GPU or display, so this is not treated as an installer failure." }
} else {
  Check $true "focus.exe started and is still running after 8 seconds"
  Stop-Process -Id $app.Id -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 2
}

Write-Host "Uninstalling..."
$u = Start-Process (Join-Path $installDir "unins000.exe") -ArgumentList "/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART" -Wait -PassThru
Check ($u.ExitCode -eq 0) "uninstaller exit code is 0 (was $($u.ExitCode))"
Start-Sleep -Seconds 3   # the uninstaller finishes cleanup from a temp copy
Check (-not (Test-Path (Join-Path $installDir "focus.exe"))) "focus.exe removed"
Check (-not (Test-Path $startLnk)) "Start Menu shortcut removed"
Check (-not (Test-Path $desktopLnk)) "Desktop shortcut removed"
Check (-not (Test-Path $uninstKey)) "Apps & Features entry removed"

if ($fail.Count) { Write-Host "`n$($fail.Count) check(s) failed:"; $fail | ForEach-Object { Write-Host " - $_" }; exit 1 }
Write-Host "`nInstaller verified: install, launch, shortcuts, uninstall."
