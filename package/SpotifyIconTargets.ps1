# Change only current-user links that directly launch Spotify. Preserve all
# shortcut launch arguments, locations, hotkeys and other unrelated links.
function Get-AfterdarkSpotifyShortcutCandidates {
    $shell=New-Object -ComObject WScript.Shell
    $roots=@(
        [Environment]::GetFolderPath('DesktopDirectory'),
        [Environment]::GetFolderPath('Programs'),
        (Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar'),
        (Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch\User Pinned\ImplicitAppShortcuts')
    )
    $expected=@()
    foreach($base in @($env:APPDATA,$env:LOCALAPPDATA)){
        if($base){$expected+=Join-Path $base 'Spotify\Spotify.exe'}
    }
    foreach($linkRoot in $roots | Select-Object -Unique){
        if(!$linkRoot -or !(Test-Path -LiteralPath $linkRoot -PathType Container)){continue}
        # Desktop only contains top-level shortcuts. The Start menu may nest Spotify.
        $recurse=$linkRoot -ine [Environment]::GetFolderPath('DesktopDirectory')
        foreach($file in Get-ChildItem -LiteralPath $linkRoot -Filter '*.lnk' -File -Recurse:$recurse -ErrorAction SilentlyContinue){
            try{
                $lnk=$shell.CreateShortcut($file.FullName)
                $target=[Environment]::ExpandEnvironmentVariables($lnk.TargetPath)
                $isDirect=($expected -icontains $target)
                $isStore=$target -ieq (Join-Path $env:WINDIR 'explorer.exe') -and
                    $lnk.Arguments -match '\A(?:shell:AppsFolder\\)?SpotifyAB\.SpotifyMusic_zpdnekdrzrea0!Spotify\z'
                if(!$isDirect -and !$isStore -and $target){
                    $appsRoot=Join-Path $env:ProgramFiles 'WindowsApps'
                    $isStore=$target -match ('^'+[regex]::Escape($appsRoot)+'\\SpotifyAB\.SpotifyMusic_[^\\]+\\Spotify.exe$')
                }
                if(!$isDirect -and !$isStore -and ('AfterdarkShellIdentity' -as [type]) -and (!$target -or $target -ieq (Join-Path $env:WINDIR 'explorer.exe'))){
                    try{$isStore=[AfterdarkShellIdentity]::ShortcutId($file.FullName) -ieq 'SpotifyAB.SpotifyMusic_zpdnekdrzrea0!Spotify'}catch{}
                }
                if(!$isDirect -and !$isStore){continue}
                [pscustomobject]@{Path=$file.FullName;Target=$lnk.TargetPath;Arguments=$lnk.Arguments;Icon=$lnk.IconLocation}
            }catch{Write-Verbose ('Skipped unreadable shortcut: '+$file.FullName)}
        }
    }
}
function Get-AfterdarkSpotifyIconBackupPath {
    $folder=Join-Path $env:LOCALAPPDATA 'Afterdark\SpotifyIconState'
    New-Item -ItemType Directory -Path $folder -Force | Out-Null
    Join-Path $folder 'original-shortcuts.json'
}
function Read-AfterdarkSpotifyIconBackups([string]$Path) {
    if(Test-Path -LiteralPath $Path -PathType Leaf){
        $raw=Get-Content -LiteralPath $Path -Raw -Encoding UTF8
        if($raw){return @($raw|ConvertFrom-Json)}
    }
}
function Save-AfterdarkSpotifyIconBackups([string]$Path,$Items){
    $temp=$Path+'.tmp'
    ConvertTo-Json -InputObject @($Items) -Depth 5 | Set-Content -LiteralPath $temp -Encoding UTF8
    Move-Item -LiteralPath $temp -Destination $Path -Force
}
function Initialize-AfterdarkShellIdentity([string]$InstallDir){
    $source=Join-Path $InstallDir 'AfterdarkShellIdentity.cs'
    if(!(Test-Path -LiteralPath $source -PathType Leaf)){return $false}
    if(-not ('AfterdarkShellIdentity' -as [type])){Add-Type -Path $source}
    return $true
}
function Set-AfterdarkSpotifyShortcutIcons {
    param([string]$InstallDir,[string]$IconId)
    if($IconId -cnotmatch '\Aico[a-f0-9]{64}\z' -and ($IconId -notmatch '\A[0-9]{3}\z' -or [int]$IconId -notin (1..250))){throw 'Invalid Spotify icon.'}
    $icon=Join-Path $InstallDir "extension\icons\scene-logo-v3\$IconId.ico"
    if($IconId -cmatch '\Aico[a-f0-9]{64}\z'){$icon=Join-Path $InstallDir ('ImportedIcons\'+$IconId+'.ico')}
    if(!(Test-Path -LiteralPath $icon -PathType Leaf)){throw 'Missing Spotify icon file.'}
    $mutex=New-Object System.Threading.Mutex($false,'Local\Afterdark.SpotifyIconState')
    $locked=$false
    try{
        try{$locked=$mutex.WaitOne(5000)}catch [System.Threading.AbandonedMutexException]{$locked=$true}
        if(!$locked){throw 'Another Spotify icon change is in progress.'}
        $shell=New-Object -ComObject WScript.Shell
        $backupPath=Get-AfterdarkSpotifyIconBackupPath
        $backups=@(Read-AfterdarkSpotifyIconBackups $backupPath)
        $hasIdentity=$false
        try{$hasIdentity=Initialize-AfterdarkShellIdentity $InstallDir}catch{Write-Verbose $_}
        $links=@(Get-AfterdarkSpotifyShortcutCandidates)
        # Keep the original Spotify taskbar identity if there is an explicit
        # one, or choose a stable shared identity for Spotify's native group.
        $identity='Afterdark.Spotify.Custom'
        if($hasIdentity){
            foreach($entry in $links | Sort-Object @{Expression={if($_.Path -match 'User Pinned'){0}else{1}}}){
                try{
                    $candidate=[AfterdarkShellIdentity]::ShortcutId($entry.Path)
                    if($candidate -and $candidate.Length -le 128 -and $candidate -notlike 'Afterdark.Spotify.*'){$identity=$candidate;break}
                }catch{Write-Verbose $_}
            }
        }
        $updated=0
        foreach($entry in $links){
            # Record the original values once, before touching the link.
            $prior=@($backups | Where-Object {$_.Path -ieq $entry.Path -and $_.Target -ieq $entry.Target -and $_.Arguments -ceq $entry.Arguments})
            if(!$prior.Count){
                $oldId=$null
                if($hasIdentity){try{$oldId=[AfterdarkShellIdentity]::ShortcutId($entry.Path)}catch{}}
                $backups+= [pscustomobject]@{Path=$entry.Path;Target=$entry.Target;Arguments=$entry.Arguments;Icon=$entry.Icon;AppId=$oldId}
                Save-AfterdarkSpotifyIconBackups $backupPath $backups
            }
            $lnk=$shell.CreateShortcut($entry.Path)
            # Confirm the same shortcut is still present and points to Spotify.
            if($lnk.TargetPath -ine $entry.Target -or $lnk.Arguments -cne $entry.Arguments){continue}
            $lnk.IconLocation="$icon,0";$lnk.Save()
            $check=$shell.CreateShortcut($entry.Path)
            if($check.IconLocation -notmatch ("^"+[regex]::Escape($icon)+",\s*0$")){throw "Windows did not save the Spotify icon: $($entry.Path)"}
            if($check.TargetPath -ine $entry.Target -or $check.Arguments -cne $entry.Arguments){throw "Spotify shortcut launch details changed unexpectedly."}
            if($hasIdentity){try{[AfterdarkShellIdentity]::TagShortcut($entry.Path,$identity)}catch{Write-Verbose $_}}
            Update-AfterdarkShellIcon $entry.Path
            $updated++
        }
        # Match our own launcher pins to the Spotify window's identity. The
        # Theme Studio and other programs retain their own identities.
        if($hasIdentity){
            $e=Get-AfterdarkEdition $InstallDir
            $paths=@((Join-Path ([Environment]::GetFolderPath('Programs')) ('Afterdark\'+$e.Name+' Native.lnk')))
            $desktop=[Environment]::GetFolderPath('DesktopDirectory')
            if($desktop){$paths+=Join-Path $desktop ($e.Name+' Native.lnk')}
            $pinRoot=Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar'
            if(Test-Path -LiteralPath $pinRoot){
                $ps=Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
                $launchArgs='-NoLogo -NoProfile -WindowStyle Hidden -STA -ExecutionPolicy Bypass -File "'+(Join-Path $InstallDir 'Launch-Native.ps1')+'"'
                foreach($pin in Get-ChildItem -LiteralPath $pinRoot -Filter '*.lnk' -File){
                    $lnk=$shell.CreateShortcut($pin.FullName)
                    if($lnk.TargetPath -ieq $ps -and $lnk.Arguments -ieq $launchArgs){$paths+=$pin.FullName}
                }
            }
            foreach($path in $paths){
                if(Test-Path -LiteralPath $path -PathType Leaf){try{[AfterdarkShellIdentity]::TagShortcut($path,$identity);Update-AfterdarkShellIcon $path}catch{Write-Verbose $_}}
            }
        }
        Set-Content -LiteralPath (Join-Path $InstallDir 'spotify-taskbar-id.txt') -Value $identity -Encoding UTF8
        return $updated
    }finally{if($locked){$mutex.ReleaseMutex()};$mutex.Dispose()}
}
function Restore-AfterdarkSpotifyShortcutIcons([string]$InstallDir){
    $mutex=New-Object System.Threading.Mutex($false,'Local\Afterdark.SpotifyIconState')
    $locked=$false
    try{
        try{$locked=$mutex.WaitOne(5000)}catch [System.Threading.AbandonedMutexException]{$locked=$true}
        if(!$locked){throw 'Another Spotify icon change is in progress.'}
        $backupPath=Get-AfterdarkSpotifyIconBackupPath
        $backups=@(Read-AfterdarkSpotifyIconBackups $backupPath)
        $shell=New-Object -ComObject WScript.Shell
        $remaining=@()
        $expectedPrefix=(Join-Path $InstallDir 'extension\icons\scene-logo-v3')+'\'
        $identityPath=Join-Path $InstallDir 'spotify-taskbar-id.txt'
        $chosenId=if(Test-Path -LiteralPath $identityPath){(Get-Content -LiteralPath $identityPath -Raw).Trim()}else{''}
        $hasIdentity=$false
        try{$hasIdentity=Initialize-AfterdarkShellIdentity $InstallDir}catch{}
        $candidates=@(Get-AfterdarkSpotifyShortcutCandidates)
        foreach($entry in $backups){
            $current=@($candidates | Where-Object {$_.Path -ieq $entry.Path -and $_.Target -ieq $entry.Target -and $_.Arguments -ceq $entry.Arguments})
            if(!$current.Count){continue}
            $lnk=$shell.CreateShortcut($entry.Path)
            if(!$lnk.IconLocation.StartsWith(((Join-Path $InstallDir "ImportedIcons")+"\"),[StringComparison]::OrdinalIgnoreCase) -and !$lnk.IconLocation.StartsWith($expectedPrefix,[StringComparison]::OrdinalIgnoreCase)){
                $remaining+=$entry;continue
            }
            $lnk.IconLocation=$entry.Icon;$lnk.Save()
            if($hasIdentity -and $chosenId){
                try{if([AfterdarkShellIdentity]::ShortcutId($entry.Path) -ceq $chosenId){[AfterdarkShellIdentity]::TagShortcut($entry.Path,[string]$entry.AppId)}}catch{Write-Verbose $_}
            }
            Update-AfterdarkShellIcon $entry.Path
        }
        Save-AfterdarkSpotifyIconBackups $backupPath $remaining
    }finally{if($locked){$mutex.ReleaseMutex()};$mutex.Dispose()}
}
