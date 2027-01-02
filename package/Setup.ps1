param([switch]$AutoUpdate)
$ErrorActionPreference='Stop'
try {
    $root=$PSScriptRoot
    . (Join-Path $root 'NativeThemeCore.ps1')
    . (Join-Path $root 'ChromeProfiles.ps1')
    if (-not (Test-Path -LiteralPath (Join-Path $root 'extension\manifest.json'))) { throw 'Theme catalogue missing.' }
    if ($AutoUpdate -and -not (Test-Path -LiteralPath (Join-Path $root 'installed-version.txt'))) { throw 'Run the interactive installer first.' }
    if ($AutoUpdate -and (Get-Process -Name chrome -ErrorAction SilentlyContinue)) { throw 'Chrome is running. Update deferred.' }
    # Migrate the existing desktop and Start menu shortcuts to the native player.
    # Silent updates never remove or modify Spotify. Manual replacement requires a separate confirmation.
    Set-AfterdarkNativeShortcuts $root
    # Preserve optional web mode and existing profile selection without reading session data.
    try {
    $chrome=Find-AfterdarkChrome
    if($chrome){
        $info=Read-AfterdarkChromeProfiles -UserDataDir (Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data')
        $preferred=Get-AfterdarkSavedProfile -InstallDir $root
        $selected=if($preferred -and $info.Profiles.Directory -contains $preferred){$preferred}else{$info.LastUsed}
        if($selected){Set-AfterdarkChromeProfile -InstallDir $root -Chrome $chrome -Profile $selected}
    }
    } catch { Write-Warning ('Optional web shortcut setup failed: '+$_.Exception.Message) }
    $version=(Get-Content -LiteralPath (Join-Path $root 'release-version.txt') -Raw).Trim()
    Set-Content -LiteralPath (Join-Path $root 'installed-version.txt') -Value $version -Encoding ASCII
    # Keep the existing edition-specific update task. For a manual install, enable it.
    if (-not $AutoUpdate) {
        foreach($task in @('AfterdarkSpotify-Updater','AfterdarkSpotifyWeb-Updater')) {
            if(Get-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue){try{Disable-ScheduledTask -TaskName $task -ErrorAction Stop|Out-Null}catch{Write-Warning $_}}
        }
        # Never undo a user's opt-out on a manual upgrade.
        . (Join-Path $root 'UpdateCore.ps1')
        $updateCfg=Get-Content -LiteralPath (Join-Path $root 'update-config.json') -Raw|ConvertFrom-Json
        if(Test-AfterdarkAutomaticUpdatesEnabled $root $updateCfg.task){
            try { & (Join-Path $root 'UpdateTask.ps1') -Mode Enable } catch { Write-Warning "Automatic update task registration failed; launch-time checks are still available: $_" }
        }else{
            Set-Content -LiteralPath (Join-Path $root 'auto-update-disabled.txt') -Value 'disabled' -Encoding ASCII
        }
    }
    if(-not $AutoUpdate){
        try{
            . (Join-Path $root 'SpotifyReplacement.ps1')
            [void](Request-AfterdarkSpotifyReplacement $root -Once)
            $deps=Get-AfterdarkDependencyState
            if(-not $deps.Spotify -or -not $deps.Spicetify){[void](Request-AfterdarkDependencies $root)}
        }catch{
            Add-Type -AssemblyName System.Windows.Forms
            [void][System.Windows.Forms.MessageBox]::Show(("Afterdark installed successfully, but Spotify setup needs attention: "+$_.Exception.Message+"`r`nUse Replace existing Spotify from the Start menu to retry."),'Afterdark setup','OK','Warning')
        }
    }
    exit 0
} catch {
    if(-not $AutoUpdate){Add-Type -AssemblyName System.Windows.Forms;[void][System.Windows.Forms.MessageBox]::Show($_.Exception.Message,'Afterdark setup')}
    Write-Host $_.Exception.Message;exit 1
}

