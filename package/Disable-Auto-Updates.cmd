@echo off
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0UpdateTask.ps1" -Mode Disable
pause
