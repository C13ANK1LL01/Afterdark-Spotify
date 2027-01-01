param([switch]$AutoUpdate)
$ErrorActionPreference = 'Stop'
$edition = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'edition.txt') -Raw).Trim()
function Refresh-Path {
    $env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' +
      [Environment]::GetEnvironmentVariable('Path','User') + ';' + $env:Path + ';' +
      (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links')
}
function Install-Prerequisite([string]$Id) {
    if (-not (Get-Command winget.exe -ErrorAction SilentlyContinue)) {
        throw 'Windows Package Manager is missing. Install or update App Installer from the Microsoft Store, then run this setup again.'
    }
    Write-Host "Installing $Id via Windows Package Manager. Review any publisher or terms prompts."
    & winget.exe install --id $Id --exact --source winget
    if ($LASTEXITCODE -ne 0) { throw "Windows Package Manager returned $LASTEXITCODE for $Id. See the output above." }
    Refresh-Path
}
function Ask-Continue([string]$Text) {
    $answer = Read-Host "$Text [Y/N]"
    if ($answer -notmatch '^(y|yes)$') { throw 'Installation cancelled by user.' }
}
function Close-Spotify {
    if (Get-Process -Name Spotify -ErrorAction SilentlyContinue) {
        Get-Process -Name Spotify -ErrorAction SilentlyContinue | Where-Object MainWindowHandle -NE 0 | ForEach-Object { [void]$_.CloseMainWindow() }
        Start-Sleep -Seconds 3
    }
    if (Get-Process -Name Spotify -ErrorAction SilentlyContinue) {
        Write-Host 'Close Spotify completely (including the tray icon if enabled).'
        Read-Host 'Press Enter once Spotify has closed' | Out-Null
        if (Get-Process -Name Spotify -ErrorAction SilentlyContinue) { throw 'Spotify is still running. Close it completely and rerun setup.' }
    }
}
try {
    Write-Host "Afterdark Spotify $edition | setup" -ForegroundColor Cyan
    $shared = Join-Path $env:LOCALAPPDATA 'AfterdarkSpotify'
    $marker = Join-Path $shared 'edition.txt'
    $existing = Join-Path $env:APPDATA 'spicetify\Extensions\afterdark.js'
    $spotify = Join-Path $env:APPDATA 'Spotify\Spotify.exe'
    if ($AutoUpdate) {
        if ((Get-AppxPackage -Name SpotifyAB.SpotifyMusic -ErrorAction Stop) -or -not (Test-Path -LiteralPath $spotify)) { throw 'Standalone Spotify required; run interactive Afterdark setup. No Spotify installation was changed.' }
        if (-not (Test-Path -LiteralPath $marker) -or (Get-Content -LiteralPath $marker -Raw).Trim() -ne $edition) { throw 'This Spotify edition is not active.' }
        if (Get-Process -Name Spotify -ErrorAction SilentlyContinue) { throw 'Spotify is running; update deferred.' }
        if (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'installed-version.txt'))) { throw 'Automatic update requires an existing installation.' }
        Refresh-Path
        if (-not (Get-Command spicetify -ErrorAction SilentlyContinue)) { throw 'Spicetify is unavailable; run interactive setup.' }
        & (Join-Path $PSScriptRoot 'Install.ps1')
        $version = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'release-version.txt') -Raw).Trim()
        Set-Content -LiteralPath (Join-Path $PSScriptRoot 'installed-version.txt') -Value $version -Encoding ASCII
        exit 0
    }
    if (Test-Path -LiteralPath $existing) {
        $old = if (Test-Path -LiteralPath $marker) {(Get-Content -LiteralPath $marker -Raw).Trim()} else {'previous/unknown edition'}
        if ($old -ne $edition) { Ask-Continue "Replace the installed Afterdark Spotify extension ($old) with $edition? Your Spotify account is unchanged." }
    }
    $storeSpotify = @(Get-AppxPackage -Name SpotifyAB.SpotifyMusic -ErrorAction Stop)
    if ($storeSpotify.Count -gt 0) {
        if (-not (Test-Path -LiteralPath $spotify) -and -not (Get-Command winget.exe -ErrorAction SilentlyContinue)) {
            throw 'Windows Package Manager is required to migrate Spotify. Install or update App Installer first. Store Spotify was not removed.'
        }
        Write-Host 'Spotify from the Microsoft Store conflicts with the standalone Spotify installer.' -ForegroundColor Yellow
        Write-Host 'Your Spotify account and cloud playlists remain; local downloads/settings may be removed and you may need to sign in again.'
        Ask-Continue 'Remove Microsoft Store Spotify for this Windows user and use the standalone Spotify client instead?'
        Close-Spotify
        foreach ($package in $storeSpotify) {
            Remove-AppxPackage -Package $package.PackageFullName -ErrorAction Stop
        }
        if (Get-AppxPackage -Name SpotifyAB.SpotifyMusic -ErrorAction Stop) {
            throw 'Store Spotify is still installed. Remove it in Settings > Apps > Installed apps, then run setup again.'
        }
    }
    $freshSpotify = -not (Test-Path -LiteralPath $spotify)
    if ($freshSpotify) {
        try { Install-Prerequisite 'Spotify.Spotify' } catch {
            throw "Spotify installation failed: $_. Download the standalone client from https://www.spotify.com/download/windows/ or restore the Store app from Microsoft Store, then retry setup."
        }
        if (-not (Test-Path -LiteralPath $spotify)) { throw 'Standalone Spotify was not found in the usual per-user folder after installation. Install it from spotify.com/download/windows and retry.' }
    }
    $prefs = Join-Path $env:APPDATA 'Spotify\prefs'
    if ($freshSpotify -or -not (Test-Path -LiteralPath $prefs)) {
        Start-Process -FilePath $spotify
        Write-Host 'Spotify must be initialized once. Sign in directly in Spotify and leave it open for at least one minute.'
        Read-Host 'Press Enter here once signed in and initialization is complete' | Out-Null
        if (-not (Test-Path -LiteralPath $prefs)) { throw 'Spotify preferences have not been created. Finish signing in and rerun setup.' }
    }
    Refresh-Path
    if (-not (Get-Command spicetify -ErrorAction SilentlyContinue)) {
        Install-Prerequisite 'Spicetify.Spicetify'
        if (-not (Get-Command spicetify -ErrorAction SilentlyContinue)) { throw 'Spicetify is installed but not on PATH yet. Reopen setup after signing out/in to Windows.' }
    }
    Close-Spotify
    & (Join-Path $PSScriptRoot 'Install.ps1')
    New-Item -ItemType Directory -Force -Path $shared | Out-Null
    Set-Content -LiteralPath $marker -Value $edition -Encoding ASCII
    try { & (Join-Path $PSScriptRoot 'Set-Shortcut-Icon.ps1') -IconId 221 } catch { Write-Warning "Shortcut could not be created: $_" }

    $version = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'release-version.txt') -Raw).Trim()
    Set-Content -LiteralPath (Join-Path $PSScriptRoot 'installed-version.txt') -Value $version -Encoding ASCII
    if (-not $AutoUpdate) {
        try { & (Join-Path $PSScriptRoot 'UpdateTask.ps1') -Mode Enable } catch { Write-Warning "Automatic updates could not be scheduled: $_. Use Enable-Auto-Updates.cmd to retry." }
    }
    Start-Process -FilePath $spotify
    Write-Host 'Setup completed. Open the Afterdark studio in Spotify with Ctrl+Shift+D.' -ForegroundColor Green
    Start-Sleep -Seconds 2
    exit 0
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    if (-not $AutoUpdate) { Read-Host 'Press Enter to close setup' | Out-Null }
    exit 1
}
