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
    $url = if ($Destination -eq 'Spotify') { 'https://open.spotify.com/?afterdark4=full' } else { 'chrome://extensions' }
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
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    $profiles=@($ProfileInfo.Profiles)
    if (-not $Preferred) { $Preferred=$ProfileInfo.LastUsed }
    $form=New-Object System.Windows.Forms.Form
    $form.Text='Afterdark – Choose Chrome profile';$form.Width=550;$form.Height=225;$form.StartPosition='CenterScreen';$form.FormBorderStyle='FixedDialog';$form.MaximizeBox=$false;$form.MinimizeBox=$false
    $label=New-Object System.Windows.Forms.Label;$label.Text='Select the Chrome profile you already use for Spotify.';$label.SetBounds(18,20,495,35)
    $combo=New-Object System.Windows.Forms.ComboBox;$combo.DropDownStyle='DropDownList';$combo.SetBounds(18,64,495,32)
    $index=0;for($i=0;$i -lt $profiles.Count;$i++){[void]$combo.Items.Add($profiles[$i].Label);if($profiles[$i].Directory -eq $Preferred){$index=$i}};$combo.SelectedIndex=$index
    $ok=New-Object System.Windows.Forms.Button;$ok.Text='Continue';$ok.SetBounds(313,112,100,36);$ok.DialogResult='OK'
    $cancel=New-Object System.Windows.Forms.Button;$cancel.Text='Cancel';$cancel.SetBounds(420,112,90,36);$cancel.DialogResult='Cancel'
    $form.Controls.AddRange(@($label,$combo,$ok,$cancel));$form.AcceptButton=$ok;$form.CancelButton=$cancel
    try{if($form.ShowDialog() -eq 'OK'){return [string]$profiles[$combo.SelectedIndex].Directory};return $null}finally{$form.Dispose()}
}
function Set-AfterdarkChromeProfile {
    param([string]$InstallDir,[string]$Chrome,[string]$Profile,[string]$IconId)
    if (-not (Test-AfterdarkProfileId $Profile)) { throw 'Invalid Chrome profile directory.' }
    @{profileDirectory=$Profile} | ConvertTo-Json -Compress | Set-Content -LiteralPath (Join-Path $InstallDir 'chrome-profile.json') -Encoding UTF8
}


function Convert-AfterdarkWebLinks {
    param([string]$Native,[string[]]$Folders,[string]$Pins,[string]$Name)
    if(!(Test-Path -LiteralPath $Native -PathType Leaf)){throw 'Native launcher missing.'}
    $shell=New-Object -ComObject WScript.Shell
    $launcher=$shell.CreateShortcut($Native)
    if($launcher.Arguments -notlike '*Launch-Native.ps1"'){throw 'Invalid native launcher.'}
    $marker=(Get-AfterdarkChromeArguments -Profile Default -Destination Spotify).Split('=')[-1].Trim('"')
    foreach($folder in @($Folders)+@($Pins)){
        if(!$folder -or !(Test-Path -LiteralPath $folder -PathType Container)){continue}
        foreach($file in Get-ChildItem -LiteralPath $folder -File -Filter '*.lnk' -ErrorAction SilentlyContinue){
            if($file.Attributes -band [IO.FileAttributes]::ReparsePoint){continue}
            try{
                $link=$shell.CreateShortcut($file.FullName)
                if([IO.Path]::GetFileName($link.TargetPath) -ine 'chrome.exe'){continue}
                $pattern='(?:^|\s)--app="?https://open\.spotify\.com/\?afterdark4='+[regex]::Escape($marker)+'"?(?:\s|$)'
                if($link.Arguments -notmatch $pattern){continue}
                if($folder -ine $Pins -and $file.BaseName -in @($Name,($Name+' - Web Player'))){
                    Remove-Item -LiteralPath $file.FullName -ErrorAction Stop
                }else{
                    Copy-Item -LiteralPath $Native -Destination $file.FullName -Force -ErrorAction Stop
                }
                if(Get-Command Update-AfterdarkShellIcon -ErrorAction SilentlyContinue){Update-AfterdarkShellIcon $file.FullName}
            }catch{Write-Warning $_.Exception.Message}
        }
    }
}
