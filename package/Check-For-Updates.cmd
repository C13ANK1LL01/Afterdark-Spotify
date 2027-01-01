@echo off
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0AutoUpdate.ps1" -Interactive
pause
