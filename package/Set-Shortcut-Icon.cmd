@echo off
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Set-Shortcut-Icon.ps1"
if errorlevel 1 echo Operation failed. Read the error above.
pause
