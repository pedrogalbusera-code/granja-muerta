# Fase 21.B — validacion integral en Godot (SECUENCIAL, para no corromper el save).
# Godot bufferea stdout hasta salir, asi que cada corrida se auto-cierra (VICTORY/DIED
# o watchdog GM_TEST_TIMEOUT que imprime la ronda alcanzada). Resume la ultima linea
# de resultado de cada corrida en un archivo. Uso:  powershell -File tools/balance_validate.ps1
param(
    [string]$Godot = "C:\Users\pedro\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7-stable_win64.exe",
    [string]$Proj = "C:\Users\pedro\OneDrive\Desktop\anaze\cosas\JUEGO\GranjaMuerta"
)
$ErrorActionPreference = "Continue"
$summary = Join-Path $env:TEMP "gm_21b_summary.txt"
"== VALIDACION 21.B == $(Get-Date -Format o)" | Out-File $summary

function Run-GM([string]$name, [hashtable]$envs, [int]$WallSec) {
    $log = Join-Path $env:TEMP ("gm_v_" + $name + ".log")
    if (Test-Path $log) { Remove-Item $log -Force }
    foreach ($k in $envs.Keys) { Set-Item "Env:$k" $envs[$k] }
    Write-Host ("--- corriendo " + $name + " (cap " + $WallSec + "s) ---")
    $p = Start-Process -FilePath $Godot -ArgumentList @("--headless","--path",$Proj) -PassThru -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError "$log.err"
    $ok = $p.WaitForExit($WallSec * 1000)
    if (-not $ok) { try { $p.Kill($true) } catch {}; Start-Sleep -Milliseconds 300 }
    foreach ($k in $envs.Keys) { Remove-Item "Env:$k" -ErrorAction SilentlyContinue }
    $res = ""
    if (Test-Path $log) {
        $m = Select-String -Path $log -Pattern "VICTORY|DIED|TIMEOUT wave=" | Select-Object -Last 1
        if ($m) { $res = $m.Line.Trim() }
    }
    if (-not $res) { if ($ok) { $res = "(termino sin linea de resultado)" } else { $res = "(colgado > $WallSec s, matado)" } }
    ("{0,-28} {1}" -f $name, $res) | Tee-Object -FilePath $summary -Append
}

# 1) Smoke tests rapidos (GM_FAST: waves 1.5s) — integridad/flujo, no balance.
Run-GM "smoke_dif1"  @{ GM_AUTOTEST="1"; GM_DIFF="1"; GM_FAST="1" } 240
Run-GM "smoke_dif3"  @{ GM_AUTOTEST="1"; GM_DIFF="3"; GM_FAST="1" } 240

# 2) Autotest REAL (god-bot) dif 1 (ganable) y dif 3 (poder perderse). Tope de juego
#    900s: si no gana antes, imprime la ronda alcanzada (god-bot no es oraculo de dificultad).
Run-GM "real_dif1"   @{ GM_AUTOTEST="1"; GM_DIFF="1"; GM_TEST_TIMEOUT="1150" } 1250
Run-GM "real_dif3"   @{ GM_AUTOTEST="1"; GM_DIFF="3"; GM_TEST_TIMEOUT="900" } 1000

# 3) ARQUETIPOS (build forzada, stats decentes NO god). Tope de juego 280s (~r9-10):
#    distingue "murio temprano" (arquetipo debil) de "sigue vivo a r9+" (viable).
$arms = [ordered]@{
    "arch_single_pistola" = "pistola_reglamentaria"
    "arch_burst_m4a1"     = "m4a1"
    "arch_perf_barrett"   = "barrett"
    "arch_cono_escopeta"  = "escopeta_abuelo"
    "arch_arco_guadana"   = "guadana"
    "arch_estocada_horq"  = "horquilla"
    "arch_orbital_maza"   = "maza_cadena"
    "arch_explosivo_gran" = "granada_f1"
    "arch_aura_bong"      = "bong"
    "arch_tesla"          = "tesla"
}
foreach ($n in $arms.Keys) {
    Run-GM $n @{ GM_ARCHTEST=$arms[$n]; GM_DIFF="1"; GM_TEST_TIMEOUT="280" } 360
}

Write-Host "`n===== RESUMEN ====="
Get-Content $summary
Write-Host ("`n(resumen en " + $summary + ")")
