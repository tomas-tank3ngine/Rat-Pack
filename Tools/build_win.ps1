# Builds the Windows player to Builds/Win64/CheeseMonger.exe (for bot runs and for testers who send logs).
#   .\Tools\build_win.ps1
# Unity must not have the project open: this script stops and says so. It never closes Unity.
# Set $env:UNITY_EXE to use another Unity install.
$root = Split-Path -Parent $PSScriptRoot
$unity = if ($env:UNITY_EXE) { $env:UNITY_EXE } else { "C:\Program Files\Unity\Hub\Editor\6000.4.5f1\Editor\Unity.exe" }
if (-not (Test-Path $unity)) { Write-Error "Unity not found at $unity (set UNITY_EXE)."; exit 1 }

# The editor holds Temp\UnityLockfile open while it has the project.
$lock = Join-Path $root "Temp\UnityLockfile"
if (Test-Path $lock) {
    try { [System.IO.File]::Open($lock, 'Open', 'ReadWrite', 'None').Close() }
    catch { Write-Host "Close the Unity editor first (it has this project open)."; exit 1 }
}

$exe = Join-Path $root "Builds\Win64\CheeseMonger.exe"
$log = Join-Path $env:TEMP "cm_build.log"
Write-Host "Building $exe (log: $log) ..."
$p = Start-Process -FilePath $unity -Wait -PassThru -NoNewWindow -ArgumentList @(
    "-batchmode", "-quit", "-projectPath", "`"$root`"", "-buildWindows64Player", "`"$exe`"", "-logFile", "`"$log`"")
if ($p.ExitCode -ne 0 -or -not (Test-Path $exe)) {
    Write-Host "Build failed (exit $($p.ExitCode)). Errors:"
    Select-String -Path $log -Pattern "error CS|Build Finished, Result: Failure|BuildFailedException" | Select-Object -First 20 | ForEach-Object { $_.Line }
    exit 1
}
Write-Host "Built $exe"
