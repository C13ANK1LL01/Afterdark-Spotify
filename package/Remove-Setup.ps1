$ErrorActionPreference='Stop'
try { & (Join-Path $PSScriptRoot 'UpdateTask.ps1') -Mode Remove; exit 0 }
catch { Write-Host $_.Exception.Message; exit 1 }
