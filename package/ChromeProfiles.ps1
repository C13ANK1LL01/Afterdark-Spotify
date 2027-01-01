# Read only the local Chrome profile directory IDs and display names. No account/session files.
function Test-AfterdarkProfileId {
    param([string]$Id)
    return ($Id -cmatch '^(Default|Profile [0-9]{1,8})$')
}
function Find-AfterdarkChrome {
    $roots = @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:LOCALAPPDATA) | Where-Object { $_ }
    $roots | ForEach-Object { Join-Path $_ 'Google\Chrome\Application\chrome.exe' } | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
}
function Read-AfterdarkChromeProfiles {
    param([string]$UserDataDir)
    $state = $null
    $stateFile = Join-Path $UserDataDir 'Local State'
    if (Test-Path -LiteralPath $stateFile) {
        try { $state = Get-Content -LiteralPath $stateFile -Raw -Encoding UTF8 | ConvertFrom-Json } catch {}
    }
    $list = @()
    if ($state -and $state.profile -and $state.profile.info_cache) {
        foreach ($entry in $state.profile.info_cache.PSObject.Properties) {
            $id = [string]$entry.Name
            if (-not (Test-AfterdarkProfileId $id)) { continue }
            if (-not (Test-Path -LiteralPath (Join-Path $UserDataDir $id) -PathType Container)) { continue }
            $label = [string]$entry.Value.name
            if ([string]::IsNullOrWhiteSpace($label)) { $label = $id }
            $label = $label -replace '[\x00-\x1F\x7F]', ' '
            if ($label.Length -gt 100) { $label = $label.Substring(0,100) }
            $list += [pscustomobject]@{ Directory=$id; DisplayName=$label; Label="$label ($id)" }
        }
    }
    if (Test-Path -LiteralPath $UserDataDir -PathType Container) {
        foreach ($dir in Get-ChildItem -LiteralPath $UserDataDir -Directory -ErrorAction SilentlyContinue) {
            if ((Test-AfterdarkProfileId $dir.Name) -and $list.Directory -notcontains $dir.Name) {
                $list += [pscustomobject]@{Directory=$dir.Name;DisplayName=$dir.Name;Label=$dir.Name}
            }
        }
    }
    if ($list.Count -eq 0) { $list = @([pscustomobject]@{Directory='Default';DisplayName='Default (new Chrome profile)';Label='Default (new Chrome profile)'}) }
    $last = if ($state -and $state.profile) { [string]$state.profile.last_used } else { '' }
    if ($list.Directory -notcontains $last) { $last = [string]$list[0].Directory }
    return [pscustomobject]@{Profiles=@($list | Sort-Object @{Expression={if($_.Directory -eq 'Default'){0}else{1}}}, @{Expression='Directory'});LastUsed=$last}
}

function Get-AfterdarkChromeArguments {
    param([string]$Profile,[ValidateSet('Spotify','Extensions')][string]$Destination)
    if (-not (Test-AfterdarkProfileId $Profile)) { throw 'Invalid Chrome profile directory.' }
    $url = if ($Destination -eq 'Spotify') { 'https://open.spotify.com/?afterdark=full' } else { 'chrome://extensions' }
    if ($Destination -eq 'Spotify') { return ('--profile-directory="' + $Profile + '" --app="' + $url + '"') }
    return ('--profile-directory="' + $Profile + '" "' + $url + '"')
}
function Get-AfterdarkSavedProfile {
    param([string]$InstallDir)
    $file = Join-Path $InstallDir 'chrome-profile.json'
    if (Test-Path -LiteralPath $file) { try { $id = (Get-Content -LiteralPath $file -Raw | ConvertFrom-Json).profileDirectory; if (Test-AfterdarkProfileId $id) { return $id } } catch {} }
    return $null
}
function Select-AfterdarkChromeProfile {
    param([object]$ProfileInfo,[string]$Preferred)
    $profiles=@($ProfileInfo.Profiles)
    $index=0
    if (-not $Preferred) { $Preferred=$ProfileInfo.LastUsed }
    for($i=0;$i -lt $profiles.Count;$i++){if($profiles[$i].Directory -eq $Preferred){$index=$i};Write-Host "$($i+1): $($profiles[$i].Label)"}
    $answer=Read-Host "Choose your existing Chrome profile (Enter for $($index+1), C to cancel)"
    if ($answer -eq '') { return [string]$profiles[$index].Directory }
    if ($answer -notmatch '^\d{1,5}$' -or [int]$answer -lt 1 -or [int]$answer -gt $profiles.Count) { return $null }
    return [string]$profiles[([int]$answer)-1].Directory
}
function Set-AfterdarkChromeProfile {
    param([string]$InstallDir,[string]$Chrome,[string]$Profile,[string]$IconId)
    if (-not (Test-AfterdarkProfileId $Profile)) { throw 'Invalid Chrome profile directory.' }
    $shortcutPath=Join-Path ([Environment]::GetFolderPath('DesktopDirectory')) 'Afterdark Spotify Web.lnk'
    $shell=New-Object -ComObject WScript.Shell
    $shortcut=$shell.CreateShortcut($shortcutPath)
    $shortcut.TargetPath=$Chrome
    $shortcut.Arguments=Get-AfterdarkChromeArguments -Profile $Profile -Destination Spotify
    $shortcut.WorkingDirectory=$InstallDir
    if (-not $IconId) { $IconId='221'; if(Test-Path -LiteralPath (Join-Path $InstallDir 'shortcut-icon.txt')){$IconId=(Get-Content -LiteralPath (Join-Path $InstallDir 'shortcut-icon.txt') -Raw).Trim()} }
    if ($IconId -notmatch '^\d{3}$' -or [int]$IconId -lt 1 -or [int]$IconId -gt 250) { $IconId='221' }
    $icon=Join-Path $InstallDir "icons\$IconId.ico"
    $shortcut.IconLocation="$icon,0"
    $shortcut.Description='Open the official Spotify web player with Afterdark'
    $shortcut.Save()
    @{profileDirectory=$Profile} | ConvertTo-Json -Compress | Set-Content -LiteralPath (Join-Path $InstallDir 'chrome-profile.json') -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $InstallDir 'shortcut-icon.txt') -Value $IconId -Encoding ASCII
}
