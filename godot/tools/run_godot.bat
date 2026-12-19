@echo off
setlocal EnableExtensions
for %%I in ("%~dp0..") do set "PROJECT_DIR=%%~fI"
set "APPDATA=%PROJECT_DIR%\.userdata\roaming"
set "LOCALAPPDATA=%PROJECT_DIR%\.userdata\local"
set "TEMP=%PROJECT_DIR%\.userdata\temp"
set "TMP=%TEMP%"
if not exist "%APPDATA%" mkdir "%APPDATA%"
if not exist "%LOCALAPPDATA%" mkdir "%LOCALAPPDATA%"
if not exist "%TEMP%" mkdir "%TEMP%"
if not exist "%PROJECT_DIR%\tools\_sc_" type nul > "%PROJECT_DIR%\tools\_sc_"
set "GODOT=%GODOT_BIN%"
if not defined GODOT if exist "%PROJECT_DIR%\tools\Godot_v4.7.2-stable_win64_console.exe" set "GODOT=%PROJECT_DIR%\tools\Godot_v4.7.2-stable_win64_console.exe"
if not defined GODOT if exist "%PROJECT_DIR%\tools\Godot_v4.7.1-stable_win64_console.exe" set "GODOT=%PROJECT_DIR%\tools\Godot_v4.7.1-stable_win64_console.exe"
if not defined GODOT if exist "%PROJECT_DIR%\tools\Godot_v4.7.2-stable_win64.exe" set "GODOT=%PROJECT_DIR%\tools\Godot_v4.7.2-stable_win64.exe"
if not defined GODOT if exist "%PROJECT_DIR%\tools\Godot_v4.7.1-stable_win64.exe" set "GODOT=%PROJECT_DIR%\tools\Godot_v4.7.1-stable_win64.exe"
if not defined GODOT set "GODOT=godot"
if /I "%GODOT%"=="godot" (
    where godot >nul 2>nul
    if errorlevel 1 (
        echo Godot 4.7.x not found. Set GODOT_BIN or add godot to PATH.
        exit /b 1
    )
)
"%GODOT%" %*
exit /b %ERRORLEVEL%
