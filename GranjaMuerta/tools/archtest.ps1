# Fase 21.B — test de ARQUETIPOS (build forzada por arma, stats decentes, NO god-mode).
# Corre GM_ARCHTEST=<arma> por cada arquetipo SECUENCIALMENTE (evita corromper el save
# con instancias en paralelo) y reporta hasta que ronda llego cada uno + si murio/gano.
# Uso:  powershell -File tools/archtest.ps1 [-Diff 1]
param(
    [int]$Diff = 1,
    [int]$TimeoutSec = 420,
    [string]$Godot = "C:\Users\pedro\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7-stable_win64.exe",
    [string]$Proj = "C:\Users\pedro\OneDrive\Desktop\anaze\cosas\JUEGO\GranjaMuerta"
)
$ErrorActionPreference = "Stop"

# un arma REPRESENTATIVA por arquetipo (el 5to punto del prompt)
$arms = [ordered]@{
    "single (pistola Policia)" = "pistola_reglamentaria"
    "burst (M4A1)"             = "m4a1"
    "perforante (Barrett)"     = "barrett"
    "cono/escopeta"            = "escopeta_abuelo"
    "arco/area (guadaña)"      = "guadana"
    "estocada (horquilla)"     = "horquilla"
    "orbital (maza)"           = "maza_cadena"
    "explosivo (granada)"      = "granada_f1"
    "aura (bong)"              = "bong"
    "tesla (cañon)"            = "tesla"
    "flame (mechero)"          = "mechero"
}

$results = @()
foreach ($label in $arms.Keys) {
    $wid = $arms[$label]
    $log = Join-Path $env:TEMP ("gm_arch_" + $wid + ".log")
    if (Test-Path $log) { Remove-Item $log -Force }
    $env:GM_ARCHTEST = $wid
    $env:GM_DIFF = "$Diff"
    Write-Host ("== ARQUETIPO " + $label + "  (" + $wid + ", dif " + $Diff + ") ==")
    $p = Start-Process -FilePath $Godot -ArgumentList @("--headless","--path",$Proj) -PassThru -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError "$log.err"
    $ok = $p.WaitForExit($TimeoutSec * 1000)
    if (-not $ok) { try { $p.Kill($true) } catch {} }
    Remove-Item Env:GM_ARCHTEST -ErrorAction SilentlyContinue
    Remove-Item Env:GM_DIFF -ErrorAction SilentlyContinue
    $line = ""
    if (Test-Path $log) { $line = (Select-String -Path $log -Pattern "ARCHTEST\[" | Select-Object -Last 1).Line }
    if (-not $line) { $line = "(sin resultado / timeout)" }
    Write-Host ("   -> " + $line)
    $results += [pscustomobject]@{ arquetipo = $label; arma = $wid; resultado = $line.Trim() }
}
Write-Host "`n================= RESUMEN ARQUETIPOS (dif $Diff) ================="
$results | ForEach-Object { "{0,-26} {1}" -f $_.arquetipo, $_.resultado }
