# Runs autoplay bots on the Windows build, headless and in parallel, then prints the report.
#   .\Tools\run_bots.ps1                                  # perfect, good, average, sloppy; 3 runs each
#   .\Tools\run_bots.ps1 -Profiles average -Count 5       # five average bots (different random seeds)
#   .\Tools\run_bots.ps1 -Speed 20 -Games 2 -Minutes 30
# Build first: .\Tools\build_win.ps1. Logs: %USERPROFILE%\AppData\LocalLow\Rat Pack\CheeseMonger\playtests\
param(
    [string[]]$Profiles = @("perfect", "good", "average", "sloppy"),
    [int]$Count = 3,
    [float]$Speed = 10,
    [int]$Games = 1,
    [float]$Minutes = 30
)

$root = Split-Path -Parent $PSScriptRoot
$exe = Join-Path $root "Builds\Win64\CheeseMonger.exe"
if (-not (Test-Path $exe)) { Write-Error "No build at $exe. Run .\Tools\build_win.ps1 first."; exit 1 }

# PowerShell passes "-Profiles a,b" as one array, but "a,b" from another shell as one string.
$Profiles = $Profiles | ForEach-Object { $_ -split "," } | Where-Object { $_ }

$procs = @()
$n = 0
foreach ($p in $Profiles) {
    for ($i = 0; $i -lt $Count; $i++) {
        $n++
        $seed = Get-Random -Maximum 1000000
        $log = Join-Path $env:TEMP "cm_bot_$n.log"
        $procs += Start-Process -FilePath $exe -PassThru -WindowStyle Hidden -ArgumentList @(
            "-batchmode", "-nographics", "-autoplay", $p, "-autoplay-speed", $Speed, "-autoplay-seed", $seed,
            "-autoplay-games", $Games, "-autoplay-minutes", $Minutes, "-logFile", "`"$log`"")
        Write-Host "Started bot $n ($p, seed $seed)"
    }
}
Write-Host "Waiting for $n bot(s)..."
$procs | Wait-Process
python (Join-Path $PSScriptRoot "bot_report.py") --last ($n * $Games)
