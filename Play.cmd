@echo off
setlocal
cd /d "%~dp0"
set "engine=%~dp0tmp\godot48\Godot_v4.8-stable_win64.exe"
if not exist "%engine%" (
    where godot.exe >nul 2>nul
    if errorlevel 1 (
        echo Open project.godot with Godot 4.8 or add godot.exe to PATH.
        pause
        exit /b 1
    )
    set "engine=godot.exe"
)
if not exist ".godot\imported" (
    "%engine%" --headless --path . --import
    if errorlevel 1 exit /b 1
)
"%engine%" --path . %*
