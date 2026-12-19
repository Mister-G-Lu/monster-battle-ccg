@echo off
call "%~dp0tools\run_godot.bat" --editor --path "%~dp0."
exit /b %ERRORLEVEL%
