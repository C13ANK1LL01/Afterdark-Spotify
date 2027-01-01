$ErrorActionPreference = 'Stop'
try {
    $edition = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'edition.txt') -Raw).Trim()
    $marker = Join-Path $env:LOCALAPPDATA 'AfterdarkSpotify\edition.txt'
    if ((Test-Path -LiteralPath $marker) -and ((Get-Content -LiteralPath $marker -Raw).Trim() -eq $edition)) {
        Write-Host 'Close Spotify completely before removing Afterdark.'
        if (Get-Process Spotify -ErrorAction SilentlyContinue) {
            Read-Host 'Press Enter once Spotify is closed' | Out-Null
            if (Get-Process Spotify -ErrorAction SilentlyContinue) { throw 'Spotify is still running.' }
        }
        & (Join-Path $PSScriptRoot 'Uninstall.ps1')
        Remove-Item -LiteralPath $marker
    } else {
        Write-Host 'The active Spotify edition does not match this installer. Leaving the active extension untouched.'
    }
    & (Join-Path $PSScriptRoot 'UpdateTask.ps1') -Mode Remove
    exit 0
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    Read-Host 'Press Enter to close' | Out-Null
    exit 1
}
