@echo off
call "%~dp0tools\run_godot.bat" --path "%~dp0."
exit /b %ERRORLEVEL%
