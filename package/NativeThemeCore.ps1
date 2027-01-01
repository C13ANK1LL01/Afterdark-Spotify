# Native Spotify launcher and strictly cosmetic Spicetify theme support.
# This module never handles Spotify credentials, audio, DRM, downloads or ads.
function Get-AfterdarkEdition {
    param([string]$InstallDir)
    $edition = (Get-Content -LiteralPath (Join-Path $InstallDir 'edition.txt') -Raw).Trim()
    if ($edition -eq 'Gaming') { return [pscustomobject]@{Name='Afterdark Spotify Gaming Edition';ThemeFolder='Afterdark-Spotify-Gaming-Edition'} }
    if ($edition -eq 'Full') { return [pscustomobject]@{Name='Afterdark Spotify';ThemeFolder='Afterdark-Spotify'} }
    throw 'Invalid Afterdark edition.'
}
function Find-AfterdarkSpotify {
    foreach ($root in @($env:APPDATA,$env:LOCALAPPDATA)) {
        if ($root) {
            $p=Join-Path $root 'Spotify\Spotify.exe'
            if (Test-Path -LiteralPath $p -PathType Leaf) { return $p }
        }
    }
    return $null
}
function Open-AfterdarkSpotify {
    $p=Find-AfterdarkSpotify
    if ($p) { Start-Process -FilePath $p; return }
    # Handles the installed Store client too, without modifying installation paths.
    Start-Process -FilePath 'spotify:' -ErrorAction Stop
}
function Find-AfterdarkSpicetify {
    $cli=Get-Command 'spicetify.exe' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cli) { return $cli.Source }
    foreach ($where in @('spicetify\spicetify.exe','Microsoft\WinGet\Links\spicetify.exe')) {
        if ($env:LOCALAPPDATA) {
            $p=Join-Path $env:LOCALAPPDATA $where
            if (Test-Path -LiteralPath $p -PathType Leaf) { return $p }
        }
    }
    return $null
}
function Test-AfterdarkColor {
    param([string]$Value)
    return ($Value -match '^#[0-9a-fA-F]{6}$')
}
function Get-AfterdarkTextColor {
    param([string]$Color)
    if (-not (Test-AfterdarkColor $Color)) { throw 'Invalid colour.' }
    $v=@(1,3,5 | ForEach-Object {
        $x=[Convert]::ToInt32($Color.Substring($_,2),16)/255.0
        if($x -le 0.04045){$x/12.92}else{[Math]::Pow(($x+0.055)/1.055,2.4)}
    })
    if ((0.2126*$v[0]+0.7152*$v[1]+0.0722*$v[2]) -gt 0.179) { return '#101010' }
    return '#ffffff'
}
function Get-AfterdarkThemeState {
    param([object]$InputState,[object[]]$Catalog)
    $base=@($Catalog | Where-Object { $_.name -eq 'Afterdark Graphite' } | Select-Object -First 1)[0]
    if (-not $base) { $base=$Catalog[0] }
    $ids=@($Catalog.id)
    $theme=$base.id; $icon='221'
    if ($InputState -and $ids -contains [string]$InputState.theme) { $theme=[string]$InputState.theme }
    if ($InputState -and $ids -contains [string]$InputState.icon) { $icon=[string]$InputState.icon }
    $custom=[ordered]@{}
    foreach($key in @('bg','panel','accent','edge')) {
        if ($InputState -and $InputState.custom) {
            if ($InputState.custom -is [System.Collections.IDictionary]) { $v=[string]$InputState.custom[$key] }
            else { $v=[string]$InputState.custom.PSObject.Properties[$key].Value }
            if (Test-AfterdarkColor $v) { $custom[$key]=$v.ToLowerInvariant() }
        }
    }
    $fThemes=@();$fIcons=@()
    if ($InputState -and $InputState.favorites) {
        $fThemes=@($InputState.favorites.theme | Where-Object { $ids -contains [string]$_ } | Select-Object -Unique)
        $fIcons=@($InputState.favorites.icon | Where-Object { $ids -contains [string]$_ } | Select-Object -Unique)
    }
    return [pscustomobject]@{version=1;theme=$theme;icon=$icon;custom=$custom;favorites=[pscustomobject]@{theme=$fThemes;icon=$fIcons}}
}
function Get-AfterdarkNativePalette {
    param([object]$State,[object[]]$Catalog)
    $item=$Catalog | Where-Object { $_.id -ceq $State.theme } | Select-Object -First 1
    if (-not $item) { throw 'Unknown theme.' }
    $colors=[ordered]@{bg=$item.colors[0];panel=$item.colors[1];accent=$item.colors[2];edge=$item.colors[3]}
    foreach($key in @('bg','panel','accent','edge')) {
        if($State.custom -and $State.custom.Contains($key)) { $colors[$key]=$State.custom[$key] }
        if(-not (Test-AfterdarkColor $colors[$key])){throw 'Invalid palette.'}
    }
    return $colors
}
function ConvertTo-AfterdarkColorIni {
    param([System.Collections.IDictionary]$Palette)
    foreach($key in @('bg','panel','accent','edge')){if(-not (Test-AfterdarkColor $Palette[$key])){throw 'Invalid palette.'}}
    $fg=Get-AfterdarkTextColor $Palette.bg
    $sub=if($fg -eq '#ffffff'){'#b9bec9'}else{'#454953'}
    $buttonFg=Get-AfterdarkTextColor $Palette.accent
    $scheme=[ordered]@{
        'main'=$Palette.bg;'sidebar'=$Palette.panel;'player'=$Palette.panel;'card'=$Palette.panel
        'shadow'=$Palette.bg;'selected-row'=$Palette.edge;'text'=$fg;'subtext'=$sub
        'button'=$Palette.accent;'button-active'=$Palette.accent;'button-disabled'=$Palette.edge
        'tab-active'=$Palette.edge;'notification'=$Palette.panel;'notification-error'='#d95363'
        'misc'=$Palette.edge;'highlight'=$Palette.edge;'highlight-elevated'=$Palette.panel
        'main-elevated'=$Palette.panel;'sidebar-text'=(Get-AfterdarkTextColor $Palette.panel)
        'player-text'=(Get-AfterdarkTextColor $Palette.panel);'button-text'=$buttonFg
    }
    $lines=@('[Afterdark]')
    foreach($k in $scheme.Keys){$lines+=("$k = "+$scheme[$k].TrimStart('#'))}
    return ($lines -join [Environment]::NewLine)+[Environment]::NewLine
}
function Get-AfterdarkIconId {
    param([string]$InstallDir,[string]$IconId)
    if (-not $IconId -and (Test-Path -LiteralPath (Join-Path $InstallDir 'shortcut-icon.txt'))) {
        $IconId=(Get-Content -LiteralPath (Join-Path $InstallDir 'shortcut-icon.txt') -Raw).Trim()
    }
    if ($IconId -notmatch '^\d{3}$' -or [int]$IconId -lt 1 -or [int]$IconId -gt 250){$IconId='221'}
    return $IconId
}
function Set-AfterdarkNativeShortcuts {
    param([string]$InstallDir,[string]$IconId)
    $e=Get-AfterdarkEdition $InstallDir
    $IconId=Get-AfterdarkIconId $InstallDir $IconId
    $icon=Join-Path $InstallDir "extension\icons\$IconId.ico"
    if(-not (Test-Path -LiteralPath $icon -PathType Leaf)){throw 'Missing shortcut icon.'}
    $ps=Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $shell=New-Object -ComObject WScript.Shell
    $programs=Join-Path ([Environment]::GetFolderPath('Programs')) 'Afterdark'
    New-Item -ItemType Directory -Path $programs -Force | Out-Null
    $paths=@((Join-Path ([Environment]::GetFolderPath('DesktopDirectory')) ($e.Name+' Native.lnk')),(Join-Path $programs ($e.Name+' Native.lnk')))
    foreach($path in $paths){
        $lnk=$shell.CreateShortcut($path)
        $lnk.TargetPath=$ps
        $lnk.Arguments='-NoLogo -NoProfile -WindowStyle Hidden -STA -ExecutionPolicy Bypass -File "'+(Join-Path $InstallDir 'Launch-Native.ps1')+'"'
        $lnk.WorkingDirectory=$InstallDir;$lnk.IconLocation="$icon,0";$lnk.Description='Open the installed official Spotify client';$lnk.Save()
    }
    $lnk=$shell.CreateShortcut((Join-Path $programs ($e.Name+' - Theme Studio.lnk')))
    $lnk.TargetPath=$ps
    $lnk.Arguments='-NoLogo -NoProfile -WindowStyle Hidden -STA -ExecutionPolicy Bypass -File "'+(Join-Path $InstallDir 'Native-Themes.ps1')+'"'
    $lnk.WorkingDirectory=$InstallDir;$lnk.IconLocation="$icon,0";$lnk.Description='Choose Afterdark native Spotify themes';$lnk.Save()
    Set-Content -LiteralPath (Join-Path $InstallDir 'shortcut-icon.txt') -Value $IconId -Encoding ASCII
}
function Invoke-AfterdarkSpicetify {
    param([string]$Cli,[string[]]$Arguments)
    if (-not $Cli -or -not (Test-Path -LiteralPath $Cli -PathType Leaf)) { throw 'Spicetify CLI is not installed.' }
    # The executable is already installed by the user. No downloads or elevation.
    $previous=$ErrorActionPreference
    try { $ErrorActionPreference='Continue'; $output=@(& $Cli @Arguments 2>&1 | ForEach-Object { [string]$_ }); $exitCode=$LASTEXITCODE } finally { $ErrorActionPreference=$previous }
    if ($exitCode -ne 0) { throw ("Spicetify failed: "+($output -join [Environment]::NewLine)) }
    return ($output -join [Environment]::NewLine)
}
function Set-AfterdarkSpotifyTheme {
    param([string]$InstallDir,[object]$State,[object[]]$Catalog)
    $cli=Find-AfterdarkSpicetify
    if (-not $cli) { throw 'Install Spicetify from its official instructions first, then reopen Theme Studio.' }
    if (-not (Find-AfterdarkSpotify)) { throw 'Native theming needs the compatible Spotify desktop installer from spotify.com, not the Microsoft Store version.' }
    $e=Get-AfterdarkEdition $InstallDir
    $target=Join-Path (Join-Path $env:APPDATA 'spicetify\Themes') $e.ThemeFolder
    $palette=Get-AfterdarkNativePalette $State $Catalog
    New-Item -ItemType Directory -Path $target -Force | Out-Null
    # Only Afterdark's own theme folder and standard colour settings are changed.
    [IO.File]::WriteAllText((Join-Path $target 'color.ini'),(ConvertTo-AfterdarkColorIni $palette),[Text.Encoding]::ASCII)
    Copy-Item -LiteralPath (Join-Path $InstallDir 'native-user.css') -Destination (Join-Path $target 'user.css') -Force
    [void](Invoke-AfterdarkSpicetify $cli @('config','current_theme',$e.ThemeFolder,'color_scheme','Afterdark','inject_css','1','replace_colors','1'))
    # Documented command: backup when needed, apply theme, launch Spotify.
    return (Invoke-AfterdarkSpicetify $cli @('auto'))
}
