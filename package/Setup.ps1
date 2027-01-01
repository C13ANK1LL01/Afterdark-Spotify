param([switch]$AutoUpdate)
$ErrorActionPreference='Stop'
try {
    $path=$PSScriptRoot
    . (Join-Path $path 'ChromeProfiles.ps1')
    $chrome=Find-AfterdarkChrome
    if (-not (Test-Path -LiteralPath (Join-Path $path 'manifest.json'))) { throw 'Extension manifest is missing.' }
    if ($AutoUpdate) {
        if (-not (Test-Path -LiteralPath (Join-Path $path 'installed-version.txt'))) { throw 'Run interactive Web setup first.' }
        if (Get-Process -Name chrome -ErrorAction SilentlyContinue) { throw 'Chrome is running; update deferred.' }
        $version=(Get-Content -LiteralPath (Join-Path $path 'release-version.txt') -Raw).Trim()
        Set-Content -LiteralPath (Join-Path $path 'installed-version.txt') -Value $version -Encoding ASCII
        exit 0
    }
    if (-not $chrome) {
        if (-not (Get-Command winget.exe -ErrorAction SilentlyContinue)) { throw 'Install Google Chrome from google.com/chrome and retry.' }
        & winget.exe install --id Google.Chrome --exact --source winget
        if ($LASTEXITCODE -ne 0) { throw 'Google Chrome installation did not complete.' }
        $chrome=Find-AfterdarkChrome
        if (-not $chrome) { throw 'Chrome was not found.' }
    }
    $info=Read-AfterdarkChromeProfiles -UserDataDir (Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data')
    $selected=Select-AfterdarkChromeProfile -ProfileInfo $info -Preferred (Get-AfterdarkSavedProfile -InstallDir $path)
    if (-not $selected) { throw 'Profile selection cancelled.' }
    Set-AfterdarkChromeProfile -InstallDir $path -Chrome $chrome -Profile $selected
    try { Set-Clipboard -Value $path } catch {}
    Start-Process -FilePath $chrome -ArgumentList (Get-AfterdarkChromeArguments -Profile $selected -Destination Extensions)
    Write-Host 'One-time Chrome approval: enable Developer mode, choose Load unpacked, and select this folder:'
    Write-Host $path -ForegroundColor Cyan
    Write-Host 'Pin the extension if desired. When installed, use the new Web desktop shortcut. If login has expired, sign in normally.'
    $answer=Read-Host 'Is the extension loaded in your chosen Chrome profile? [Y/N]'
    if ($answer -notmatch '^(y|yes)$') { throw 'Finish Chrome approval and rerun setup. Normal Spotify is unchanged.' }
    # Disable only the prior Afterdark native updater for this edition, never modify the Spotify client.
    $legacy=Get-ScheduledTask -TaskName 'AfterdarkSpotify-Updater' -ErrorAction SilentlyContinue
    if ($legacy) { try { Disable-ScheduledTask -TaskName 'AfterdarkSpotify-Updater' -ErrorAction Stop | Out-Null } catch { Write-Warning "Could not disable the old Afterdark task: $_" } }
    $version=(Get-Content -LiteralPath (Join-Path $path 'release-version.txt') -Raw).Trim()
    Set-Content -LiteralPath (Join-Path $path 'installed-version.txt') -Value $version -Encoding ASCII
    try { & (Join-Path $path 'UpdateTask.ps1') -Mode Enable } catch { Write-Warning "Auto-update registration failed: $_" }
    Start-Process -FilePath $chrome -ArgumentList (Get-AfterdarkChromeArguments -Profile $selected -Destination Spotify)
    exit 0
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    if (-not $AutoUpdate) { Read-Host 'Press Enter to close setup' | Out-Null }
    exit 1
}
