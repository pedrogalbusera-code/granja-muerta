# Runner de CAPTURAS de la mini-fase tipografía. Bootea DIRECTO a Main.tscn (como las
# fases previas de captura) con las variables GM_ que arma cada escena, y espera a que
# Godot guarde el PNG y salga solo.
#
# Uso:  tools/capture.ps1 -Shot "C:\...\arena.png" -Env @{GM_WAVECAP='10'; GM_DIFF='3'}
param(
    [Parameter(Mandatory=$true)][string]$Shot,
    [hashtable]$Env = @{},
    [string]$Scene = "",   # vacío = escena principal (House); House navega a Main con GM_SHOT
    [int]$TimeoutSec = 90,
    [string]$Godot = "C:\Users\pedro\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7-stable_win64.exe",
    [string]$Proj = "C:\Users\pedro\OneDrive\Desktop\anaze\cosas\JUEGO\GranjaMuerta"
)
$ErrorActionPreference = "Stop"
Set-Item "Env:GM_SHOT" $Shot
foreach ($k in $Env.Keys) { Set-Item "Env:$k" $Env[$k] }
$log = Join-Path $env:TEMP "gm_capture.log"
Write-Host ("capture -> " + [IO.Path]::GetFileName($Shot) + "  {" + (($Env.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ' ') + "}")
# SIN --headless: los captures leen el viewport RENDERIZADO (frame_post_draw / get_texture).
# En headless no hay render y el await del screenshot se cuelga (timeout). Va en ventana.
$gargs = @("--path",$Proj)
if ($Scene -ne "") { $gargs += $Scene }
$p = Start-Process -FilePath $Godot -ArgumentList $gargs -PassThru -NoNewWindow -RedirectStandardOutput $log -RedirectStandardError "$log.err"
$ok = $p.WaitForExit($TimeoutSec * 1000)
Remove-Item "Env:GM_SHOT" -ErrorAction SilentlyContinue
foreach ($k in $Env.Keys) { Remove-Item "Env:$k" -ErrorAction SilentlyContinue }
if (-not $ok) { try { $p.Kill($true) } catch {}; Write-Host "  TIMEOUT"; exit 2 }
Get-Content $log -ErrorAction SilentlyContinue | Where-Object { $_ -match "SHOT|saved|ERROR" } | Select-Object -First 6
if (Test-Path $Shot) { Write-Host ("  OK " + (Get-Item $Shot).Length + " bytes") } else { Write-Host "  NO SE GENERO EL PNG"; Get-Content "$log.err" -Tail 8 -ErrorAction SilentlyContinue }