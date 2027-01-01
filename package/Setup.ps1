param([switch]$AutoUpdate)
$ErrorActionPreference='Stop'
try {
    $root=$PSScriptRoot
    . (Join-Path $root 'ChromeProfiles.ps1')
    $chrome=Find-AfterdarkChrome
    if (-not $chrome) { throw 'Google Chrome is required. Install it from google.com/chrome then run the installer again.' }
    if (-not (Test-Path -LiteralPath (Join-Path $root 'extension\manifest.json'))) { throw 'Theme extension missing.' }
    if ($AutoUpdate -and -not (Test-Path -LiteralPath (Join-Path $root 'installed-version.txt'))) { throw 'Run the interactive installer first.' }
    if ($AutoUpdate -and (Get-Process -Name chrome -ErrorAction SilentlyContinue)) { throw 'Chrome is running. Update deferred.' }
    $info=Read-AfterdarkChromeProfiles -UserDataDir (Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data')
    $preferred=Get-AfterdarkSavedProfile -InstallDir $root
    if ($AutoUpdate) {
        $selected=if($preferred -and $info.Profiles.Directory -contains $preferred){$preferred}else{$info.LastUsed}
    } else {
        $selected=Select-AfterdarkChromeProfile -ProfileInfo $info -Preferred $preferred
    }
    if (-not $selected) { throw 'Profile selection cancelled.' }
    Set-AfterdarkChromeProfile -InstallDir $root -Chrome $chrome -Profile $selected
    $version=(Get-Content -LiteralPath (Join-Path $root 'release-version.txt') -Raw).Trim()
    Set-Content -LiteralPath (Join-Path $root 'installed-version.txt') -Value $version -Encoding ASCII
    if (-not $AutoUpdate) {
        foreach($task in @('AfterdarkSpotify-Updater','AfterdarkSpotifyWeb-Updater')) {
            if(Get-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue){try{Disable-ScheduledTask -TaskName $task -ErrorAction Stop|Out-Null}catch{Write-Warning $_}}
        }
        try { & (Join-Path $root 'UpdateTask.ps1') -Mode Enable } catch { Write-Warning "Automatic update task registration failed: $_" }
        # The user's explicit approval in Chrome cannot be automated.
        & (Join-Path $root 'Approve-Themes.ps1')
    }
    exit 0
} catch {
    if(-not $AutoUpdate){Add-Type -AssemblyName System.Windows.Forms;[void][System.Windows.Forms.MessageBox]::Show($_.Exception.Message,'Afterdark setup')}
    Write-Host $_.Exception.Message;exit 1
}
