param([switch]$AutoUpdate)
$ErrorActionPreference='Stop'
try {
    $root=$PSScriptRoot
    if (-not (Test-Path -LiteralPath (Join-Path $root 'app\AfterdarkSpotifyNative.exe'))) { throw 'Native executable missing.' }
    if ($AutoUpdate) {
        if (-not (Test-Path -LiteralPath (Join-Path $root 'installed-version.txt'))) { throw 'Install v3 manually first.' }
    } else {
        foreach ($task in @('AfterdarkSpotify-Updater','AfterdarkSpotifyWeb-Updater')) {
            if (Get-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue) {
                try { Disable-ScheduledTask -TaskName $task -ErrorAction Stop | Out-Null } catch { Write-Warning "Could not disable older Afterdark task: $_" }
            }
        }
        try { & (Join-Path $root 'UpdateTask.ps1') -Mode Enable } catch { Write-Warning "Automatic updates registration failed: $_" }
    }
    $version=(Get-Content -LiteralPath (Join-Path $root 'release-version.txt') -Raw).Trim()
    Set-Content -LiteralPath (Join-Path $root 'installed-version.txt') -Value $version -Encoding ASCII
    exit 0
} catch { Write-Host $_.Exception.Message -ForegroundColor Red; exit 1 }
