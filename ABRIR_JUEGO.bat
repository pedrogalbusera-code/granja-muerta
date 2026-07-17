@echo off
REM Doble clic para abrir Granja Muerta en ventana.
set GODOT=C:\Users\pedro\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7-stable_win64.exe
set PROJ=C:\Users\pedro\OneDrive\Desktop\anaze\cosas\JUEGO\GranjaMuerta
start "" "%GODOT%" --path "%PROJ%"
