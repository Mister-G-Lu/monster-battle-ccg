@echo off
setlocal
for %%I in ("%~dp0.") do set "PROJECT_DIR=%%~fI"
set "APPDATA=%PROJECT_DIR%\.userdata\roaming"
set "LOCALAPPDATA=%PROJECT_DIR%\.userdata\local"
set "TEMP=%PROJECT_DIR%\.userdata\temp"
set "TMP=%TEMP%"
if not exist "%APPDATA%" mkdir "%APPDATA%"
if not exist "%LOCALAPPDATA%" mkdir "%LOCALAPPDATA%"
if not exist "%TEMP%" mkdir "%TEMP%"
if not exist "%PROJECT_DIR%\tools\_sc_" type nul > "%PROJECT_DIR%\tools\_sc_"
"%PROJECT_DIR%\tools\Godot_v4.7.1-stable_win64_console.exe" --editor --path "%PROJECT_DIR%"
endlocal
