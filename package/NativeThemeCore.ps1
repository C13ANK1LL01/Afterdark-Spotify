. (Join-Path $PSScriptRoot "SpotifyReplacement.ps1")
. (Join-Path $PSScriptRoot 'SpotifyIconTargets.ps1')
# Native Spotify launcher and strictly cosmetic Spicetify theme support.
# This module never handles Spotify credentials, audio, DRM, downloads or ads.
function Get-AfterdarkEdition {
    param([string]$InstallDir)
    $edition = (Get-Content -LiteralPath (Join-Path $InstallDir 'edition.txt') -Raw).Trim()
    if ($edition -eq 'Gaming') { return [pscustomobject]@{Name='Afterdark Spotify Gaming Edition';ThemeFolder='Afterdark-Spotify-Gaming-Edition'} }
    if ($edition -eq 'Full') { return [pscustomobject]@{Name='Afterdark Spotify';ThemeFolder='Afterdark-Spotify'} }
    throw 'Invalid Afterdark edition.'
}
function Get-AfterdarkIconBridgeToken {
    param([string]$InstallDir)
    $file=Join-Path $InstallDir 'icon-bridge-token.txt'
    if(Test-Path -LiteralPath $file -PathType Leaf){
        $existing=(Get-Content -LiteralPath $file -Raw).Trim()
        if($existing -cmatch '^[a-f0-9]{64}$'){return $existing}
    }
    $bytes=New-Object byte[] 32
    $rng=[Security.Cryptography.RandomNumberGenerator]::Create()
    try{$rng.GetBytes($bytes)}finally{$rng.Dispose()}
    $token=[BitConverter]::ToString($bytes).Replace('-','').ToLowerInvariant()
    Set-Content -LiteralPath $file -Value $token -Encoding ASCII
    return $token
}
function Start-AfterdarkIconBridge {
    param([string]$InstallDir)
    if(Test-Path -LiteralPath (Join-Path $InstallDir 'IconBridge-v2.exe') -PathType Leaf){
        $legacy=Join-Path $InstallDir 'IconBridge-v1.exe'
        Get-Process -Name 'IconBridge-v1' -ErrorAction SilentlyContinue | ForEach-Object {
            try{if($_.Path -ieq $legacy){Stop-Process -Id $_.Id -ErrorAction Stop}}catch{}
        }
        [void](Get-AfterdarkIconBridgeToken $InstallDir)
        Set-Content -LiteralPath (Join-Path (Split-Path -Parent $InstallDir) 'active-icon-edition.txt') -Value (Get-Content -LiteralPath (Join-Path $InstallDir 'edition.txt') -Raw).Trim() -Encoding ASCII
        Start-Process -FilePath (Join-Path $InstallDir 'IconBridge-v2.exe') -WindowStyle Hidden
    }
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
    try{Start-AfterdarkIconBridge $PSScriptRoot}catch{Write-Verbose $_}
    $p=Find-AfterdarkSpotify
    if ($p) { Start-Process -FilePath $p; return }
    # Handles the installed Store client too, without modifying installation paths.
    Start-Process -FilePath 'spotify:' -ErrorAction Stop
}
function Find-AfterdarkSpicetify {
    $localCli=Join-Path $env:LOCALAPPDATA 'Afterdark\Spicetify\spicetify.exe'
    if(Test-Path -LiteralPath $localCli -PathType Leaf){return $localCli}
    # WinGet portable links work immediately even before the Explorer PATH refreshes.
    if($env:LOCALAPPDATA){
        $link=Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links\spicetify.exe'
        if(Test-Path -LiteralPath $link -PathType Leaf){return $link}
        $packages=Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Packages'
        if(Test-Path -LiteralPath $packages -PathType Container){
            foreach($dir in Get-ChildItem -LiteralPath $packages -Directory -Filter 'Spicetify.Spicetify_Microsoft.Winget.Source_*' -ErrorAction SilentlyContinue){
                $candidate=Join-Path $dir.FullName 'spicetify.exe'
                if(Test-Path -LiteralPath $candidate -PathType Leaf){return $candidate}
            }
        }
    }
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
function Install-AfterdarkSpotifyDesktop {
    # Never reinstall or upgrade an existing website-installed client.
    $existing=Find-AfterdarkSpotify
    if($existing){return $existing}
    if(Get-Command Get-AppxPackage -ErrorAction SilentlyContinue){
        $store=Get-AppxPackage -Name SpotifyAB.SpotifyMusic -ErrorAction SilentlyContinue | Where-Object {$_.PackageFamilyName -eq 'SpotifyAB.SpotifyMusic_zpdnekdrzrea0'}
        if($store){throw 'Microsoft Store Spotify detected. Quit Spotify and use Start > Afterdark > Replace existing Spotify to switch versions. This requires confirmation.'}
    }
    Invoke-AfterdarkDirectSpotifyInstall
    $spotify=Find-AfterdarkSpotify
    if(-not $spotify){throw 'Spotify installation incomplete.'}
    return $spotify
}
function Test-AfterdarkSpicetifyRuntime {
    param([string]$Cli)
    if(-not $Cli -or -not (Test-Path -LiteralPath $Cli -PathType Leaf)){return $false}
    $helper=Join-Path (Split-Path -Parent $Cli) 'jsHelper'
    foreach($required in @('homeConfig.js','expFeatures.js')){
        if(-not (Test-Path -LiteralPath (Join-Path $helper $required) -PathType Leaf)){return $false}
    }
    return $true
}
function Install-AfterdarkSpicetify {
    $existing=Find-AfterdarkSpicetify
    if($existing -and (Test-AfterdarkSpicetifyRuntime $existing)){return $existing}
    # An executable without its bundled jsHelper files is a broken install.
    $installed=Install-AfterdarkDirectCli
    if(-not (Test-AfterdarkSpicetifyRuntime $installed)){throw 'Spicetify installation is incomplete: required jsHelper files are missing.'}
    return $installed
}
function Get-AfterdarkDependencyState {
    $cli=Find-AfterdarkSpicetify
    if(-not (Test-AfterdarkSpicetifyRuntime $cli)){$cli=$null}
    return [pscustomobject]@{Spotify=(Find-AfterdarkSpotify);Spicetify=$cli}
}
function Get-AfterdarkProvisionConsentPath {
    param([string]$InstallDir)
    return (Join-Path $InstallDir 'native-setup-consent.txt')
}
function Request-AfterdarkDependencies {
    param([string]$InstallDir,[switch]$AlwaysConfirm)
    Add-Type -AssemblyName System.Windows.Forms
    $e=Get-AfterdarkEdition $InstallDir
    $deps=Get-AfterdarkDependencyState
    if($deps.Spotify -and $deps.Spicetify -and -not $AlwaysConfirm){return $true}
    $message='Enable Afterdark native themes using the official desktop Spotify client and the optional Spicetify visual customisation tool?'
    if(-not $deps.Spotify){$message+="`r`n- Install the official Spotify website client directly from Spotify. Existing Microsoft Store apps will not be removed."}
    if(-not $deps.Spicetify){$message+="`r`n- Install Spicetify from its GitHub release."}
    $message+="`r`n`r`nDownloads are verified before installation. Spotify may restart when the theme is applied. Both Afterdark editions share one Spotify installation. No music, credentials or subscription settings are changed. Continue?"
    if([System.Windows.Forms.MessageBox]::Show($message,$e.Name,'YesNo','Question') -ne 'Yes'){return $false}
    [void](Install-AfterdarkSpotifyDesktop)
    [void](Install-AfterdarkSpicetify)
    Set-Content -LiteralPath (Get-AfterdarkProvisionConsentPath $InstallDir) -Value 'yes' -Encoding ASCII
    return $true
}
function Get-AfterdarkThemeReceiptPath {
    param([string]$InstallDir)
    Join-Path $InstallDir 'native-theme-applied.json'
}
function Get-AfterdarkThemeFingerprint {
    param([string]$InstallDir,[string]$SpotifyExe)
    # Only local application file metadata. Do not access music or account data.
    $exe=Get-Item -LiteralPath $SpotifyExe -ErrorAction Stop
    $version=(Get-Content -LiteralPath (Join-Path $InstallDir 'release-version.txt') -Raw).Trim()
    $settings=Join-Path $InstallDir 'native-theme-settings.json'
    $settingsHash=if(Test-Path -LiteralPath $settings -PathType Leaf){(Get-FileHash -LiteralPath $settings -Algorithm SHA256).Hash}else{'default'}
    $wall=Get-AfterdarkWallpaperFile $InstallDir
    $wallId=if(Test-Path -LiteralPath $wall -PathType Leaf){$f=Get-Item -LiteralPath $wall;"$($f.Length)|$($f.LastWriteTimeUtc.Ticks)"}else{'none'}
    return "$version|$($exe.Length)|$($exe.LastWriteTimeUtc.Ticks)|$settingsHash|$wallId"
}
# Minimal visual-only profile confirmed on Spotify 1.3.14.3042 / Spicetify 2.47.0.
# The theme picker does not use Spicetify APIs or the optional helper features.
function Get-AfterdarkCompatibilityFlags {
    return [ordered]@{
        expose_apis='0';disable_sentry='0';disable_ui_logging='0';remove_rtl_rule='0'
        sidebar_config='0';home_config='0';experimental_features='0'
        inject_css='1';inject_theme_js='1';replace_colors='0'
    }
}
function Get-AfterdarkThemeConfigArgs {
    param([string]$ThemeFolder,[bool]$Wallpaper)
    $argsList=@('config','current_theme',$ThemeFolder,'color_scheme','Afterdark')
    $flags=Get-AfterdarkCompatibilityFlags
    foreach($key in $flags.Keys){$argsList+=@([string]$key,[string]$flags[$key])}
    $argsList+=@('overwrite_assets',$(if($Wallpaper){'1'}else{'0'}))
    return $argsList
}
function Test-AfterdarkCompatibilityConfig {
    param([string]$ConfigFile)
    if(-not (Test-Path -LiteralPath $ConfigFile -PathType Leaf)){return $false}
    $flags=Get-AfterdarkCompatibilityFlags
    foreach($key in $flags.Keys){
        $pattern='^\s*'+[regex]::Escape($key)+'\s*=\s*'+[regex]::Escape($flags[$key])+'\s*(?:[;#].*)?$'
        if(-not (Select-String -LiteralPath $ConfigFile -Pattern $pattern -Quiet)){return $false}
    }
    return $true
}
function Test-AfterdarkExternalAddons {
    param([string]$ConfigFile)
    return [bool](Select-String -LiteralPath $ConfigFile -Pattern '^\s*(extensions|custom_apps)\s*=\s*[^\s;#]' -Quiet -ErrorAction SilentlyContinue)
}
function Test-AfterdarkThemeCurrent {
    param([string]$InstallDir,[string]$SpotifyExe)
    try{
        $receipt=Get-Content -LiteralPath (Get-AfterdarkThemeReceiptPath $InstallDir) -Raw | ConvertFrom-Json
        if($receipt.fingerprint -cne (Get-AfterdarkThemeFingerprint $InstallDir $SpotifyExe)){return $false}
        $edition=Get-AfterdarkEdition $InstallDir
        $config=Join-Path $env:APPDATA 'spicetify\config-xpui.ini'
        if(-not (Test-AfterdarkCompatibilityConfig $config)){return $false}
        if(Test-AfterdarkExternalAddons $config){return $false}
        $current=Select-String -LiteralPath $config -Pattern '^\s*current_theme\s*=\s*(.*?)\s*$' | Select-Object -First 1
        if(-not $current -or $current.Matches[0].Groups[1].Value -cne $edition.ThemeFolder){return $false}
        $themeCss=Join-Path (Join-Path $env:APPDATA ('spicetify\Themes\'+$edition.ThemeFolder)) 'user.css'
        $themeJs=Join-Path (Split-Path -Parent $themeCss) 'theme.js'
        if(!(Test-Path -LiteralPath $themeJs -PathType Leaf)){return $false}
        $installedVersion=(Get-Content -LiteralPath (Join-Path $InstallDir 'release-version.txt') -Raw).Trim()
        if(!(Select-String -LiteralPath $themeJs -Pattern ([regex]::Escape('"'+$installedVersion+'"')) -Quiet)){return $false}
        return (Test-Path -LiteralPath $themeCss -PathType Leaf)
    }catch{return $false}
}
function Save-AfterdarkThemeReceipt {
    param([string]$InstallDir)
    $spotify=Find-AfterdarkSpotify
    if(-not $spotify){throw 'Compatible Spotify installation not found.'}
    @{fingerprint=(Get-AfterdarkThemeFingerprint $InstallDir $spotify)} | ConvertTo-Json -Compress | Set-Content -LiteralPath (Get-AfterdarkThemeReceiptPath $InstallDir) -Encoding ASCII
    $consent=Get-AfterdarkProvisionConsentPath $InstallDir
    if(Test-Path -LiteralPath $consent){Remove-Item -LiteralPath $consent -Force}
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
    $glass='gaming-hub';$background='gradient';$dim=40
    if($InputState){
        if(@('clear','gaming-hub','frosted','solid') -contains [string]$InputState.glassMode){$glass=[string]$InputState.glassMode}
        if(@('gradient','wallpaper') -contains [string]$InputState.background){$background=[string]$InputState.background}
        $parsed=0
        if([int]::TryParse([string]$InputState.wallpaperDim,[ref]$parsed)){$dim=[Math]::Min(80,[Math]::Max(0,$parsed))}
    }
    $performance=$true
    if($InputState -and $InputState.performanceMode -is [bool]){$performance=$InputState.performanceMode}
    return [pscustomobject]@{version=3;performanceMode=$performance;theme=$theme;icon=$icon;custom=$custom;favorites=[pscustomobject]@{theme=$fThemes;icon=$fIcons};glassMode=$glass;background=$background;wallpaperDim=$dim}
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
    if($IconId -cmatch '\Aico[a-f0-9]{64}\z' -and (Test-Path -LiteralPath (Join-Path $InstallDir ('ImportedIcons\'+$IconId+'.ico')) -PathType Leaf)){return $IconId}
    if ($IconId -notmatch '^\d{3}$' -or [int]$IconId -lt 1 -or [int]$IconId -gt 250){$IconId='221'}
    return $IconId
}
# URI input is untrusted. Only a literal installed edition and a numeric
# catalogue ID are accepted; no path, command, percent encoding or query.
function Get-AfterdarkIconLinkSelection {
    param([string]$IconUri,[string]$Edition)
    if($IconUri.Length -gt 80){return $null}
    $m=[regex]::Match($IconUri,'\Aafterdark-spotify-icon://select/(Full|Gaming)/([0-9]{3})/?\z',[Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if(-not $m.Success -or $m.Groups[1].Value -ine $Edition){return $null}
    $id=$m.Groups[2].Value
    if([int]$id -lt 1 -or [int]$id -gt 250){return $null}
    return $id
}
function Update-AfterdarkShellIcon {
    param([string]$Path)
    # Notify Explorer of the changed owned .lnk. No icon cache deletion, no
    # Explorer restart, and no modification to the Spotify executable.
    try{
        if(-not ('Afterdark.ShellNotify' -as [type])){
            Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
namespace Afterdark { public static class ShellNotify {
    [DllImport("shell32.dll", CharSet=CharSet.Unicode)]
    public static extern void SHChangeNotify(uint eventId,uint flags,string path,IntPtr unused);
}}
"@
        }
        [Afterdark.ShellNotify]::SHChangeNotify(0x2000,0x2005,$Path,[IntPtr]::Zero)
    }catch{Write-Verbose ('Explorer icon refresh could not be sent: '+$_.Exception.Message)}
}
function Set-AfterdarkNativeShortcuts {
    param([string]$InstallDir,[string]$IconId)
    $e=Get-AfterdarkEdition $InstallDir
    $IconId=Get-AfterdarkIconId $InstallDir $IconId
    $icon=Join-Path $InstallDir "extension\icons\scene-logo-v3\$IconId.ico"
    if($IconId -cmatch '\Aico[a-f0-9]{64}\z'){$icon=Join-Path $InstallDir ('ImportedIcons\'+$IconId+'.ico')}
    if(-not (Test-Path -LiteralPath $icon -PathType Leaf)){throw 'Missing shortcut icon.'}
    $ps=Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $launchArgs='-NoLogo -NoProfile -WindowStyle Hidden -STA -ExecutionPolicy Bypass -File "'+(Join-Path $InstallDir 'Launch-Native.ps1')+'"'
    $studioArgs='-NoLogo -NoProfile -WindowStyle Hidden -STA -ExecutionPolicy Bypass -File "'+(Join-Path $InstallDir 'Native-Themes.ps1')+'"'
    $shell=New-Object -ComObject WScript.Shell
    $programs=Join-Path ([Environment]::GetFolderPath('Programs')) 'Afterdark'
    New-Item -ItemType Directory -Path $programs -Force | Out-Null
    $desktop=[Environment]::GetFolderPath('DesktopDirectory')
    $paths=@((Join-Path $programs ($e.Name+' Native.lnk')))
    if($desktop -and (Test-Path -LiteralPath $desktop -PathType Container)){$paths+=Join-Path $desktop ($e.Name+' Native.lnk')}
    foreach($path in $paths){
        $lnk=$shell.CreateShortcut($path)
        $lnk.TargetPath=$ps;$lnk.Arguments=$launchArgs
        $lnk.WorkingDirectory=$InstallDir;$lnk.IconLocation="$icon,0";$lnk.Description='Open the installed official Spotify client';$lnk.Save()
        if($shell.CreateShortcut($path).IconLocation -notmatch ("^"+[regex]::Escape($icon)+",\s*0$")){throw "Windows did not save the shortcut icon: $path"}
        Update-AfterdarkShellIcon $path
    }
    $studioPaths=@((Join-Path $programs ($e.Name+' - Theme Studio.lnk')))
    if($desktop -and (Test-Path -LiteralPath $desktop -PathType Container)){$studioPaths+=Join-Path $desktop ($e.Name+' - Theme Studio.lnk')}
    foreach($studioPath in $studioPaths){
        $lnk=$shell.CreateShortcut($studioPath)
        $lnk.TargetPath=$ps;$lnk.Arguments=$studioArgs
        $lnk.WorkingDirectory=$InstallDir;$lnk.IconLocation="$icon,0";$lnk.Description='Choose Afterdark native Spotify themes';$lnk.Save()
        Update-AfterdarkShellIcon $studioPath
    }
    # Only update existing pinned shortcuts that exactly target this edition's
    # generated launch or studio command. Never touch unrelated pinned links.
    $pinned=Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar'
    if(Test-Path -LiteralPath $pinned -PathType Container){
        foreach($entry in Get-ChildItem -LiteralPath $pinned -Filter '*.lnk' -File -ErrorAction SilentlyContinue){
            try{
                $lnk=$shell.CreateShortcut($entry.FullName)
                if($lnk.TargetPath -ieq $ps -and ($lnk.Arguments -ieq $launchArgs -or $lnk.Arguments -ieq $studioArgs)){
                    $lnk.IconLocation="$icon,0";$lnk.Save()
                    Update-AfterdarkShellIcon $entry.FullName
                }
            }catch{Write-Verbose ('Could not update a matching pinned shortcut: '+$_.Exception.Message)}
        }
    }
    Set-Content -LiteralPath (Join-Path $InstallDir 'shortcut-icon.txt') -Value $IconId -Encoding ASCII
}
function Get-AfterdarkCliSummary([string]$LogText){
    $lines=@($LogText -split '[\r\n]+' | ForEach-Object {$_.Trim()} | Where-Object {$_ -and $_ -notmatch '^(Patching files\s+\d+|System.Management.Automation.RemoteException|.*\d+%.*\d+s$)'})
    $issues=@($lines | Where-Object {$_ -match '^(error|fatal|panic)\b|access is denied|cannot find|permission denied|being used by another process'})
    if($issues.Count){$lines=$issues}
    $summary=($lines | Select-Object -Last 3) -join "`r`n"
    if($summary.Length -gt 420){$summary=$summary.Substring($summary.Length-420)}
    return $summary
}
function Invoke-AfterdarkThemeApply([string]$Cli){
    try{return (Invoke-AfterdarkSpicetify $Cli @('auto'))}
    catch{
        if(-not $_.Exception.Data['BackupReady']){throw}
        Start-Sleep -Milliseconds 800
        return (Invoke-AfterdarkSpicetify $Cli @('apply'))
    }
}
function Invoke-AfterdarkSpotifyRepair([string]$Cli){
    # Run each documented Spicetify command separately; arguments are not a command chain.
    [void](Invoke-AfterdarkSpicetify $Cli @('restore'))
    [void](Invoke-AfterdarkSpicetify $Cli @('backup'))
    return (Invoke-AfterdarkSpicetify $Cli @('apply'))
}
function Close-AfterdarkSpotifyForTheme {
    $running=@(Get-Process -Name Spotify -ErrorAction SilentlyContinue)
    if($running.Count -eq 0){return $true}
    $choice=[System.Windows.Forms.MessageBox]::Show('Spotify must close briefly so Afterdark can safely update its theme files. Your playback will stop. Continue?','Afterdark Spotify','YesNo','Question')
    if($choice -ne 'Yes'){return $false}
    foreach($process in $running){try{if($process.MainWindowHandle -ne 0){[void]$process.CloseMainWindow()}}catch{}}
    $deadline=(Get-Date).AddSeconds(12)
    do{
        Start-Sleep -Milliseconds 300
        $running=@(Get-Process -Name Spotify -ErrorAction SilentlyContinue)
    }while($running.Count -gt 0 -and (Get-Date) -lt $deadline)
    if($running.Count -gt 0){
        foreach($process in $running){try{Stop-Process -Id $process.Id -Force -ErrorAction Stop}catch{}}
        Start-Sleep -Milliseconds 500
    }
    if(Get-Process -Name Spotify -ErrorAction SilentlyContinue){throw 'Spotify is still running. Close it manually, then retry the theme update.'}
    return $true
}
function Invoke-AfterdarkSpicetify {
    param([string]$Cli,[string[]]$Arguments)
    if (-not $Cli -or -not (Test-Path -LiteralPath $Cli -PathType Leaf)) { throw 'Spicetify CLI is not installed.' }
    # Capture native stdout/stderr directly. PowerShell's native pipeline corrupts
    # Spicetify's carriage-return progress updates on some Windows builds.
    $start=New-Object System.Diagnostics.ProcessStartInfo
    $start.FileName=$Cli
    $start.Arguments=($Arguments -join ' ')
    $start.UseShellExecute=$false
    $start.CreateNoWindow=$true
    $start.RedirectStandardOutput=$true
    $start.RedirectStandardError=$true
    try{$start.StandardOutputEncoding=[Text.Encoding]::UTF8;$start.StandardErrorEncoding=[Text.Encoding]::UTF8}catch{}
    $process=New-Object System.Diagnostics.Process
    $process.StartInfo=$start
    try{
        if(-not $process.Start()){throw 'Could not start Spicetify.'}
        $stdout=$process.StandardOutput.ReadToEndAsync()
        $stderr=$process.StandardError.ReadToEndAsync()
        $process.WaitForExit()
        $exitCode=$process.ExitCode
        $plain=($stdout.Result+[Environment]::NewLine+$stderr.Result) -replace ([string][char]27+'\[[0-9;]*[A-Za-z]'),''
        $plain=$plain -replace '\r\n?',[Environment]::NewLine
    }finally{$process.Dispose()}
    if ($exitCode -ne 0 -or $plain -match '(?im)^\s*(error|fatal|panic)\b') {
        $detail=Get-AfterdarkCliSummary $plain
        $stage=$Arguments | Select-Object -First 1
        $failure=[Exception]::new("Spicetify $stage (exit $exitCode)." + [Environment]::NewLine + $detail)
        $failure.Data['BackupReady']=($plain -match 'success\s+Extracted backup' -and $plain -match 'Patching files\s+(\d+)/\1\b|success\s+Preprocessed|success\s+Finished preprocessing')
        throw $failure
    }
    return $plain
}
function Set-AfterdarkSpotifyTheme {
    param([string]$InstallDir,[object]$State,[object[]]$Catalog)
    $cli=Find-AfterdarkSpicetify
    if (-not $cli) { throw 'Install Spicetify from its official instructions first, then reopen Theme Studio.' }
    if (-not (Find-AfterdarkSpotify)) { throw 'Native theming needs the compatible Spotify desktop installer from spotify.com, not the Microsoft Store version.' }
    if(-not (Close-AfterdarkSpotifyForTheme)){throw 'Theme application cancelled; Spotify was left running.'}
    # Generate the configuration on first run before setting any keys.
    $configFile=Join-Path $env:APPDATA 'spicetify\config-xpui.ini'
    if(-not (Test-Path -LiteralPath $configFile)){[void](Invoke-AfterdarkSpicetify $cli @())}
    # Do not silently disable third-party add-ons to apply the compatibility profile.
    if(Test-AfterdarkExternalAddons $configFile){throw 'Afterdark compatibility mode needs other Spicetify extensions and custom apps disabled. Your add-ons have not been changed. Disable them in Spicetify first, then retry.'}
    $compatibleBefore=Test-AfterdarkCompatibilityConfig $configFile
    $e=Get-AfterdarkEdition $InstallDir
    $target=Join-Path (Join-Path $env:APPDATA 'spicetify\Themes') $e.ThemeFolder
    $palette=Get-AfterdarkNativePalette $State $Catalog
    New-Item -ItemType Directory -Path $target -Force | Out-Null
    # Only Afterdark's own theme folder and standard colour settings are changed.
    [IO.File]::WriteAllText((Join-Path $target 'color.ini'),(ConvertTo-AfterdarkColorIni $palette),[Text.Encoding]::ASCII)
    $template=Get-Content -LiteralPath (Join-Path $InstallDir 'native-user.css') -Raw -Encoding UTF8
    $assetName=Get-AfterdarkWallpaperAssetName $e.ThemeFolder
    $assetRoot=Join-Path $target 'assets\afterdark-wallpapers'
    $asset=Join-Path $assetRoot $assetName
    $configArgs=Get-AfterdarkThemeConfigArgs $e.ThemeFolder ($State.background -eq 'wallpaper')
    if($State.background -eq 'wallpaper'){
        if(-not (Get-AfterdarkWallpaperInfo $InstallDir)){throw 'Choose a valid custom wallpaper first.'}
        New-Item -ItemType Directory -Path $assetRoot -Force | Out-Null
        Copy-Item -LiteralPath (Get-AfterdarkWallpaperFile $InstallDir) -Destination $asset -Force
        # Spicetify puts the unique local resource inside xpui; no stock asset is replaced.
        # The compatibility profile explicitly enables asset copying only for wallpaper.
    }elseif(Test-Path -LiteralPath $asset){Remove-Item -LiteralPath $asset -Force}
    $rendered=ConvertTo-AfterdarkGlassCss $palette $State $template $e.ThemeFolder
    [IO.File]::WriteAllText((Join-Path $target 'user.css'),$rendered,[Text.Encoding]::ASCII)
    $picker=Get-Content -LiteralPath (Join-Path $InstallDir 'native-picker.js') -Raw -Encoding UTF8
    $settingsFile=Join-Path $InstallDir 'native-theme-settings.json'
    $revision=if(Test-Path -LiteralPath $settingsFile){(Get-Item -LiteralPath $settingsFile).LastWriteTimeUtc.Ticks.ToString()}else{'default'}
    [IO.File]::WriteAllText((Join-Path $target 'theme.js'),$picker.Replace('__AD_REVISION__',$revision).Replace('__AD_ICON_ID__',(Get-AfterdarkIconId $InstallDir)).Replace('__AD_BRIDGE_TOKEN__',(Get-AfterdarkIconBridgeToken $InstallDir)),[Text.UTF8Encoding]::new($false))
    $backup=Join-Path $env:APPDATA 'spicetify\Backup\xpui.spa'
    $marker=Join-Path $InstallDir 'repair-565-visual-only.done'
    # A one-time rebuild discards old preprocessed files that may have caused
    # the blank window. Rebuild again if the compatibility settings drift.
    $repair=(Test-Path -LiteralPath $backup) -and (!(Test-Path -LiteralPath $marker) -or !$compatibleBefore)
    [void](Invoke-AfterdarkSpicetify $cli $configArgs)
    # Documented command: backup when needed, apply theme, launch Spotify.
    if($repair){
        $result=Invoke-AfterdarkSpotifyRepair $cli
    }else{
        $result=Invoke-AfterdarkThemeApply $cli
    }
    if(-not (Test-AfterdarkCompatibilityConfig $configFile)){throw 'Spicetify did not retain the required compatibility settings.'}
    Set-Content -LiteralPath $marker -Value 'done' -Encoding ASCII
    Save-AfterdarkThemeReceipt $InstallDir
    try{Start-AfterdarkIconBridge $InstallDir}catch{Write-Verbose $_}
    return $result
}

# A wallpaper is copied and normalised locally. Never embed the original file path
# or fetch/upload wallpaper images. Only a unique, Afterdark-owned relative resource
# path is used in the generated native stylesheet.
function Get-AfterdarkWallpaperFile {
    param([string]$InstallDir)
    return (Join-Path $InstallDir 'native-wallpaper.jpg')
}
function Get-AfterdarkWallpaperInfo {
    param([string]$InstallDir)
    $file=Get-AfterdarkWallpaperFile $InstallDir
    if(-not (Test-Path -LiteralPath $file -PathType Leaf)){return $null}
    Add-Type -AssemblyName System.Drawing
    $img=$null
    try {
        $img=[System.Drawing.Image]::FromFile($file)
        if($img.Width -lt 1 -or $img.Height -lt 1 -or $img.Width -gt 3840 -or $img.Height -gt 2160){return $null}
        return [pscustomobject]@{Width=$img.Width;Height=$img.Height;Length=(Get-Item -LiteralPath $file).Length}
    }catch{return $null}finally{if($img){$img.Dispose()}}
}
function Import-AfterdarkWallpaper {
    param([string]$Source,[string]$InstallDir)
    Add-Type -AssemblyName System.Drawing
    $file=Get-Item -LiteralPath $Source -ErrorAction Stop
    if($file.PSIsContainer -or $file.Length -lt 16 -or $file.Length -gt 33554432){throw 'Choose a JPG or PNG wallpaper up to 32 MiB.'}
    $img=$null;$bitmap=$null;$g=$null;$encoderParams=$null;$encoderParam=$null
    $tmp=Join-Path $InstallDir ('native-wallpaper-'+[Guid]::NewGuid().ToString('N')+'.tmp')
    $dest=Get-AfterdarkWallpaperFile $InstallDir
    $backup=$null
    try {
        $img=[System.Drawing.Image]::FromFile($file.FullName)
        $fmt=$img.RawFormat.Guid
        if($fmt -ne [System.Drawing.Imaging.ImageFormat]::Jpeg.Guid -and $fmt -ne [System.Drawing.Imaging.ImageFormat]::Png.Guid){throw 'Only JPG and PNG wallpaper images are supported.'}
        if($img.Width -lt 1 -or $img.Height -lt 1 -or $img.Width -gt 8192 -or $img.Height -gt 8192 -or ([long]$img.Width*[long]$img.Height) -gt 33554432){throw 'Choose an image no larger than 8192 pixels per side and 32 megapixels.'}
        # Honour common EXIF orientation without carrying EXIF/private metadata forward.
        if($img.PropertyIdList -contains 274){
            $item=$img.GetPropertyItem(274)
            if($item.Value.Length -ge 2){
                $orientation=[BitConverter]::ToUInt16($item.Value,0)
                $rotate=switch($orientation){2{'RotateNoneFlipX'}3{'Rotate180FlipNone'}4{'Rotate180FlipX'}5{'Rotate90FlipX'}6{'Rotate90FlipNone'}7{'Rotate270FlipX'}8{'Rotate270FlipNone'}default{'RotateNoneFlipNone'}}
                $img.RotateFlip([System.Drawing.RotateFlipType]$rotate)
            }
        }
        $scale=[Math]::Min(1.0,[Math]::Min(3840.0/$img.Width,2160.0/$img.Height))
        $w=[Math]::Max(1,[int][Math]::Round($img.Width*$scale))
        $h=[Math]::Max(1,[int][Math]::Round($img.Height*$scale))
        $bitmap=[System.Drawing.Bitmap]::new($w,$h,[System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
        $g=[System.Drawing.Graphics]::FromImage($bitmap)
        $g.Clear([System.Drawing.Color]::FromArgb(15,18,23))
        $g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $g.DrawImage($img,0,0,$w,$h)
        $g.Dispose();$g=$null
        $img.Dispose();$img=$null
        $codec=[System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders()|Where-Object{$_.MimeType -eq 'image/jpeg'}|Select-Object -First 1
        if(-not $codec){throw 'JPEG encoder unavailable.'}
        $encoderParams=[System.Drawing.Imaging.EncoderParameters]::new(1)
        $encoderParam=[System.Drawing.Imaging.EncoderParameter]::new([System.Drawing.Imaging.Encoder]::Quality,[long]95)
        $encoderParams.Param[0]=$encoderParam
        $bitmap.Save($tmp,$codec,$encoderParams)
        if(Test-Path -LiteralPath $dest){
            $backup=Join-Path $InstallDir ('native-wallpaper-'+[Guid]::NewGuid().ToString('N')+'.bak')
            [IO.File]::Replace($tmp,$dest,$backup)
        }else{[IO.File]::Move($tmp,$dest)}
        return [pscustomobject]@{Width=$w;Height=$h;Length=(Get-Item -LiteralPath $dest).Length}
    }finally{
        if($g){$g.Dispose()};if($img){$img.Dispose()};if($bitmap){$bitmap.Dispose()}
        if($encoderParams){$encoderParams.Dispose()}elseif($encoderParam){$encoderParam.Dispose()}
        if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue}
        if($backup -and (Test-Path -LiteralPath $backup)){Remove-Item -LiteralPath $backup -Force -ErrorAction SilentlyContinue}
    }
}
function Get-AfterdarkGlassValues {
    param([string]$Mode)
    switch($Mode){
        'clear' { $a=0.12 }
        'frosted' { $a=0.58 }
        'solid' { $a=0.94 }
        default { $a=0.32 }
    }
    $blur=if($Mode -eq 'frosted'){'blur(8px)'}else{'none'}
    return [pscustomobject]@{
        Surface=$a;Side=[Math]::Min(0.98,$a+0.09);Card=[Math]::Min(0.98,$a+0.12)
        Hover=[Math]::Min(0.98,$a+0.24);Chrome=[Math]::Min(0.98,[Math]::Max(0.70,$a+0.32))
        Blur=$blur
    }
}
function ConvertTo-AfterdarkRgba {
    param([string]$Hex,[double]$Alpha)
    if(-not (Test-AfterdarkColor $Hex)){throw 'Invalid glass colour.'}
    $r=[Convert]::ToInt32($Hex.Substring(1,2),16)
    $g=[Convert]::ToInt32($Hex.Substring(3,2),16)
    $b=[Convert]::ToInt32($Hex.Substring(5,2),16)
    $a=[Math]::Min(1.0,[Math]::Max(0.0,$Alpha)).ToString('0.00',[Globalization.CultureInfo]::InvariantCulture)
    return ('rgba({0},{1},{2},{3})' -f $r,$g,$b,$a)
}
function Get-AfterdarkWallpaperAssetName {
    param([string]$EditionName)
    if($EditionName -eq 'Afterdark-Spotify') { return 'full.jpg' }
    if($EditionName -eq 'Afterdark-Spotify-Gaming-Edition') { return 'gaming.jpg' }
    throw 'Invalid wallpaper edition.'
}
function ConvertTo-AfterdarkGlassCss {
    param([System.Collections.IDictionary]$Palette,[object]$State,[string]$Template,[string]$EditionName)
    foreach($key in @('bg','panel','accent','edge')){if(-not (Test-AfterdarkColor $Palette[$key])){throw 'Invalid palette.'}}
    $glass=Get-AfterdarkGlassValues $State.glassMode
    $richBlur=$glass.Blur
    if($State.performanceMode -ne $false){$glass.Blur='none'}
    $transition=if($State.performanceMode -ne $false){'none'}else{'background-color 150ms ease'}
    $dim=[Math]::Min(80,[Math]::Max(0,[int]$State.wallpaperDim))/100.0
    if($State.background -eq 'wallpaper'){
        $name=Get-AfterdarkWallpaperAssetName $EditionName
        $shade='#080a0e'
        if((Get-AfterdarkTextColor $Palette.bg) -eq '#101010'){$shade='#f7f8fa';$dim=[Math]::Max($dim,0.55)}
        $tint=ConvertTo-AfterdarkRgba $shade $dim
        $back='linear-gradient('+ $tint +','+ $tint +'),url("./afterdark-wallpapers/'+$name+'")'
    }else{
        $edge=ConvertTo-AfterdarkRgba $Palette.edge 0.88
        $accentShade=ConvertTo-AfterdarkRgba $Palette.accent 0.23
        $back='radial-gradient(ellipse at 83% 8%,'+$edge+' 0%,transparent 56%),radial-gradient(ellipse at 5% 100%,'+$accentShade+' 0%,transparent 49%),linear-gradient(145deg,'+$Palette.bg+','+$Palette.panel+' 58%,'+$Palette.bg+')'
    }
    $cssVars=@(
        ':root {'
        ('  --ad-backdrop: '+$back+';')
        ('  --ad-base: '+$Palette.bg+';')
        ('  --ad-panel: '+$Palette.panel+';')
        ('  --ad-accent: '+$Palette.accent+';')
        ('  --ad-edge: '+$Palette.edge+';')
        ('  --ad-text: '+(Get-AfterdarkTextColor $Palette.bg)+';')
        ('  --ad-panel-text: '+(Get-AfterdarkTextColor $Palette.panel)+';')
        ('  --ad-accent-ink: '+(Get-AfterdarkTextColor $Palette.accent)+';')
        ('  --ad-background-mode: '+$State.background+';')
        ('  --ad-performance-default: '+$(if($State.performanceMode -ne $false){'1'}else{'0'})+';')
        ('  --ad-alpha-main: '+$glass.Surface.ToString('0.00',[Globalization.CultureInfo]::InvariantCulture)+';')
        ('  --ad-alpha-side: '+$glass.Side.ToString('0.00',[Globalization.CultureInfo]::InvariantCulture)+';')
        ('  --ad-alpha-card: '+$glass.Card.ToString('0.00',[Globalization.CultureInfo]::InvariantCulture)+';')
        ('  --ad-alpha-hover: '+$glass.Hover.ToString('0.00',[Globalization.CultureInfo]::InvariantCulture)+';')
        ('  --ad-alpha-chrome: '+$glass.Chrome.ToString('0.00',[Globalization.CultureInfo]::InvariantCulture)+';')
        ('  --ad-rich-blur: '+$richBlur+';')
        '  --ad-rich-transition: background-color 150ms ease;'
        ('  --ad-glass-main: '+(ConvertTo-AfterdarkRgba $Palette.bg $glass.Surface)+';')
        ('  --ad-glass-side: '+(ConvertTo-AfterdarkRgba $Palette.panel $glass.Side)+';')
        ('  --ad-glass-card: '+(ConvertTo-AfterdarkRgba $Palette.panel $glass.Card)+';')
        ('  --ad-glass-hover: '+(ConvertTo-AfterdarkRgba $Palette.edge $glass.Hover)+';')
        ('  --ad-glass-chrome: '+(ConvertTo-AfterdarkRgba $Palette.panel $glass.Chrome)+';')
        ('  --ad-glass-blur: '+$glass.Blur+';')
        ('  --ad-card-transition: '+$transition+';')
        '}'
    ) -join [Environment]::NewLine
    if(-not $Template.Contains('/*__AFTERDARK_GLASS_VARS__*/')){throw 'Glass CSS template is missing its variables marker.'}
    return $Template.Replace('/*__AFTERDARK_GLASS_VARS__*/',$cssVars)
}



function Test-OldAfterdarkEntry($Entry,[string]$Name,[string]$Folder,[int]$Major){
    return ($null -ne $Entry -and $Entry.DisplayName -eq $Name -and
        $Entry.InstallLocation -eq $Folder -and $Entry.DisplayVersion -match ('^'+$Major+'\.\d+\.\d+$') -and
        $Entry.UninstallString -eq ('"'+(Join-Path $Folder 'Uninstall-Afterdark.exe')+'"'))
}
function Start-OldAfterdarkCleanup {
    $parent=Join-Path $env:LOCALAPPDATA 'Afterdark'
    $pending=@()
    foreach($suffix in @('','Gaming')){
        $name='Afterdark Spotify'
        if($suffix){$name+=' Gaming Edition'}
        foreach($major in 1,2){
            $leaf='Spotify'+$suffix
            $key='Afterdark'+$leaf
            $title=$name
            if($major -eq 2){$leaf+='Web';$key=$leaf;$title+=' Web'}
            $path=Join-Path $parent $leaf
            $reg='HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\'+$key
            $entry=Get-ItemProperty -LiteralPath $reg -ErrorAction SilentlyContinue
            if(!(Test-OldAfterdarkEntry $entry $title $path $major)){continue}
            $exe=Join-Path $path 'Uninstall-Afterdark.exe'
            $valid=$true
            foreach($part in @($parent,$path,$exe,(Join-Path $path 'Remove-Setup.ps1'))){
                $item=Get-Item -LiteralPath $part -ErrorAction SilentlyContinue
                if(!$item -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){$valid=$false;break}
            }
            if($valid){$pending+=[pscustomobject]@{Title=$title;Exe=$exe;Reg=$reg;Major=$major}}
        }
    }
    if(!$pending.Count){return}
    $skip=Join-Path $parent 'legacy-cleanup-declined.txt'
    $list=($pending.Title -join [Environment]::NewLine)
    if((Test-Path -LiteralPath $skip) -and ((Get-Content -LiteralPath $skip -Raw).Trim() -eq $list)){return}
    $message="Remove these older Afterdark installations?"+[Environment]::NewLine+$list+[Environment]::NewLine+"Desktop Spotify and both current editions stay installed. Quit Spotify first. The original uninstallers may restart Spotify."
    if($pending.Major -contains 2){$message+=" Remove only the old Afterdark Spotify Web extension in chrome://extensions first. Answer Y in the Web uninstaller when done."}
    $choice=[System.Windows.Forms.MessageBox]::Show($message+" Choose No to skip permanently or Cancel to ask next launch.",'Afterdark cleanup','YesNoCancel','Question','Button3')
    if($choice -eq 'No'){Set-Content -LiteralPath $skip -Value $list;return}
    if($choice -ne 'Yes'){return}
    foreach($old in $pending){
        $proc=Start-Process -FilePath $old.Exe -WorkingDirectory (Split-Path -Parent $old.Exe) -WindowStyle Normal -PassThru -Wait
        if($proc.ExitCode -ne 0 -or (Test-Path -LiteralPath $old.Reg)){
            [void][System.Windows.Forms.MessageBox]::Show("Removal not confirmed for "+$old.Title+". Check Windows Installed apps before retrying.",'Afterdark cleanup')
            break
        }
    }
}
