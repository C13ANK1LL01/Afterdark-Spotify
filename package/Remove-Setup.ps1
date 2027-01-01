$ErrorActionPreference='Stop'
Write-Host 'Remove this Afterdark Web extension from chrome://extensions in each profile before continuing.'
$answer=Read-Host 'Have you removed the extension? [Y/N]'
if ($answer -notmatch '^(y|yes)$') { exit 1 }
try {
    & (Join-Path $PSScriptRoot 'UpdateTask.ps1') -Mode Remove
    $shortcut=Join-Path ([Environment]::GetFolderPath('DesktopDirectory')) 'Afterdark Spotify Web.lnk'
    if (Test-Path -LiteralPath $shortcut) { Remove-Item -LiteralPath $shortcut }
    exit 0
} catch { Write-Host $_.Exception.Message -ForegroundColor Red; exit 1 }
