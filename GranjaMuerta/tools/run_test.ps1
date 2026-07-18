# Runner del arnes con TIMEOUT DURO (17.3).
# Lanza Godot headless con una variable de entorno de test (GM_*) y NUNCA se queda
# colgado: si el proceso supera -TimeoutSec, lo mata y reporta FALLO con el log.
# Es el backstop externo del watchdog in-engine (que cubre el caso de hilo congelado).
#
# Uso:
#   powershell -File tools/run_test.ps1 -Test GM_SAVETEST -TimeoutSec 120
#   powershell -File tools/run_test.ps1 -Test GM_AUTOTEST -TimeoutSec 1500 -ExtraEnv @{GM_DIFF='1'}
param(
    [Parameter(Mandatory=$true)][string]$Test,
    [int]$TimeoutSec = 600,
    [hashtable]$ExtraEnv = @{},
    [string]$Godot = "C:\Users\pedro\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7-stable_win64.exe",
    [string]$Proj = "C:\Users\pedro\OneDrive\Desktop\anaze\cosas\JUEGO\GranjaMuerta"
)

$ErrorActionPreference = "Stop"
$log = Join-Path $env:TEMP ("gm_test_" + $Test + ".log")
$errlog = "$log.err"
if (Test-Path $log) { Remove-Item $log -Force }
if (Test-Path $errlog) { Remove-Item $errlog -Force }

# Variables de entorno del test (se limpian al salir).
Set-Item "Env:$Test" "1"
foreach ($k in $ExtraEnv.Keys) { Set-Item "Env:$k" $ExtraEnv[$k] }

Write-Host ("===== " + $Test + " (timeout " + $TimeoutSec + "s) =====")
$sw = [Diagnostics.Stopwatch]::StartNew()
$p = Start-Process -FilePath $Godot -ArgumentList @("--headless","--path",$Proj) -PassThru -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError $errlog

$exited = $p.WaitForExit($TimeoutSec * 1000)
$sw.Stop()

# Limpieza de entorno.
Remove-Item "Env:$Test" -ErrorAction SilentlyContinue
foreach ($k in $ExtraEnv.Keys) { Remove-Item "Env:$k" -ErrorAction SilentlyContinue }

if (-not $exited) {
    Write-Host ("!!! " + $Test + " SUPERO EL TIMEOUT (" + $TimeoutSec + "s) - matando proceso " + $p.Id)
    try { $p.Kill($true) } catch { try { Stop-Process -Id $p.Id -Force } catch {} }
    Start-Sleep -Milliseconds 500
    Write-Host "--- ultimas lineas del log ---"
    if (Test-Path $log) { Get-Content $log -Tail 20 }
    Write-Host ($Test + " FALLO (colgado, matado por timeout)")
    exit 2
}

$secs = [math]::Round($sw.Elapsed.TotalSeconds, 1)
Write-Host ("--- log (" + $secs + "s, exit=" + $p.ExitCode + ") ---")
if (Test-Path $log) { Get-Content $log }
if ((Test-Path $errlog) -and (Get-Item $errlog).Length -gt 0) {
    Write-Host "--- stderr ---"
    Get-Content $errlog -Tail 40
}
exit $p.ExitCode
