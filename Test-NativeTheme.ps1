$ErrorActionPreference='Stop'
. "$PSScriptRoot/package/NativeThemeCore.ps1"
$root=Join-Path $PSScriptRoot 'dist/desktop-package'
$catalog=@(Get-Content -LiteralPath (Join-Path $root 'icon-index.json') -Raw | ConvertFrom-Json)
if($catalog.Count -ne 250){throw 'Missing catalog'}
$state=Get-AfterdarkThemeState ([pscustomobject]@{theme='004';icon='005';custom=[pscustomobject]@{accent='#FF0044';bg='url(bad)'};favorites=[pscustomobject]@{theme=@('004','004','bad')}}) $catalog
if($state.theme -ne '004' -or $state.icon -ne '005' -or $state.custom.accent -ne '#ff0044' -or $state.custom.Contains('bg') -or $state.favorites.theme.Count -ne 1){throw 'Settings validation failed'}
$p=Get-AfterdarkNativePalette $state $catalog
$ini=ConvertTo-AfterdarkColorIni $p
if($ini -notmatch '\[Afterdark\]' -or $ini -notmatch 'button = ff0044'){throw 'Colour scheme conversion failed'}
foreach($t in $catalog){
    $state=Get-AfterdarkThemeState ([pscustomobject]@{theme=$t.id;icon=$t.id}) $catalog
    $p=Get-AfterdarkNativePalette $state $catalog
    $ini=ConvertTo-AfterdarkColorIni $p
    if($ini -notmatch 'main = [a-f0-9]{6}' -or $ini -notmatch 'text = [a-f0-9]{6}'){throw "Invalid palette $($t.id)"}
}
if((Get-AfterdarkTextColor '#ffffff') -ne '#101010' -or (Get-AfterdarkTextColor '#000000') -ne '#ffffff'){throw 'Contrast failed'}
$e=Get-AfterdarkEdition $root
if($e.ThemeFolder -notin @('Afterdark-Spotify','Afterdark-Spotify-Gaming-Edition')){throw 'Invalid edition'}
$launch=Get-Content -LiteralPath (Join-Path $root 'Launch-Native.ps1') -Raw
if($launch -notmatch 'Open-AfterdarkSpotify'){throw 'Native launcher missing'}
$css=Get-Content -LiteralPath (Join-Path $root 'native-user.css') -Raw
if($css -match 'url\(|@import|display\s*:\s*none|visibility\s*:\s*hidden'){throw 'Unsafe CSS'}
Write-Host 'Native palette validation, 250 themes, original-theme fallback and edition isolation passed.'

# Validate migration, safe JSON values and generated native styles.
$old=Get-AfterdarkThemeState ([pscustomobject]@{theme='004';icon='005';custom=[pscustomobject]@{accent='#ff0044'}}) $catalog
if($old.theme -ne '004' -or $old.glassMode -ne 'gaming-hub' -or $old.background -ne 'gradient' -or $old.wallpaperDim -ne 40){throw 'Migration of native theme settings failed'}
$invalid=Get-AfterdarkThemeState ([pscustomobject]@{glassMode='url(evil)';background='file://private';wallpaperDim=999}) $catalog
if($invalid.glassMode -ne 'gaming-hub' -or $invalid.background -ne 'gradient' -or $invalid.wallpaperDim -ne 80){throw 'Glass setting validation failed'}
$template=Get-Content -LiteralPath (Join-Path $root 'native-user.css') -Raw
$fixture=Join-Path $PSScriptRoot 'dist/native-css-fixture'
New-Item -ItemType Directory -Path $fixture -Force | Out-Null
$p=Get-AfterdarkNativePalette $old $catalog
foreach($mode in @('clear','gaming-hub','frosted','solid')){
    $old.glassMode=$mode;$old.background='gradient';$old.performanceMode=$false
    $rendered=ConvertTo-AfterdarkGlassCss $p $old $template $e.ThemeFolder
    $a=Get-AfterdarkGlassValues $mode
    $value=$a.Surface.ToString('0.00',[Globalization.CultureInfo]::InvariantCulture)
    if(-not ($rendered -match ('--ad-glass-main: rgba\(\d+,\d+,\d+,'+[regex]::Escape($value)+'\)'))){throw "Invalid opacity for $mode"}
    if($rendered -match 'https?://|file:|url\('){throw 'Gradient must be fully local'}
    [IO.File]::WriteAllText((Join-Path $fixture ($mode+'.css')),$rendered,[Text.Encoding]::ASCII)
}
$old.glassMode='frosted';$old.performanceMode=$true
$fast=ConvertTo-AfterdarkGlassCss $p $old $template $e.ThemeFolder
if($fast -notmatch '--ad-glass-blur: none;' -or $fast -notmatch '--ad-card-transition: none;'){throw 'Performance mode failed'}
[IO.File]::WriteAllText((Join-Path $fixture 'performance.css'),$fast,[Text.Encoding]::ASCII)
$old.background='wallpaper';$old.glassMode='gaming-hub'
$rendered=ConvertTo-AfterdarkGlassCss $p $old $template $e.ThemeFolder
$name=Get-AfterdarkWallpaperAssetName $e.ThemeFolder
if(-not $rendered.Contains(('url("./afterdark-wallpapers/'+$name+'")')) -or $rendered -match 'https?://|file:|[A-Za-z]:\\'){throw 'Wallpaper resource path is not safely relative'}
[IO.File]::WriteAllText((Join-Path $fixture 'wallpaper.css'),$rendered,[Text.Encoding]::ASCII)
if(-not (Get-AfterdarkThemeState $null $catalog).performanceMode){throw 'Performance mode must default on'}
$tmp=Join-Path ([IO.Path]::GetTempPath()) ('AfterdarkReceipt-'+[Guid]::NewGuid().ToString('N'))
$oldAppData=$env:APPDATA
try{
    $env:APPDATA=Join-Path $tmp 'appdata'
    $configDir=Join-Path $env:APPDATA 'spicetify'
    $themeDir=Join-Path (Join-Path $configDir 'Themes') $e.ThemeFolder
    $install=Join-Path $tmp 'install'
    $null=New-Item -ItemType Directory -Path $themeDir,$install -Force
    Copy-Item (Join-Path $root 'edition.txt') $install
    Copy-Item (Join-Path $root 'release-version.txt') $install
    $fake=Join-Path $tmp 'Spotify.exe'
    Set-Content -LiteralPath $fake -Value 'fake application fixture'
    Set-Content -LiteralPath (Join-Path $themeDir 'user.css') -Value 'test'
    Set-Content -LiteralPath (Join-Path $themeDir 'theme.js') -Value ('"'+(Get-Content -LiteralPath (Join-Path $install 'release-version.txt') -Raw).Trim()+'"')
    $config=Join-Path $configDir 'config-xpui.ini'
    $configLines=@('current_theme = '+$e.ThemeFolder)
    $safeFlags=Get-AfterdarkCompatibilityFlags
    foreach($key in $safeFlags.Keys){$configLines+=("$key = "+$safeFlags[$key])}
    Set-Content -LiteralPath $config -Value $configLines
    $receipt=Get-AfterdarkThemeReceiptPath $install
    @{fingerprint=(Get-AfterdarkThemeFingerprint $install $fake)}|ConvertTo-Json -Compress|Set-Content -LiteralPath $receipt
    if(-not (Test-AfterdarkThemeCurrent $install $fake)){throw 'Stable launch should skip theme application'}
    Set-Content -LiteralPath $config -Value (@('current_theme = Other')+@($configLines | Select-Object -Skip 1))
    if(Test-AfterdarkThemeCurrent $install $fake){throw 'Edition change must reapply'}
    Set-Content -LiteralPath $config -Value $configLines
    Set-Content -LiteralPath $config -Value ($configLines -replace '^replace_colors = 0$','replace_colors = 1')
    if(Test-AfterdarkThemeCurrent $install $fake){throw 'Unsafe colour replacement must trigger recovery'}
    Set-Content -LiteralPath $config -Value $configLines
    Add-Content -LiteralPath $config -Value 'extensions = other.js'
    if(Test-AfterdarkThemeCurrent $install $fake){throw 'External add-on configuration must not be treated as compatible'}
    Set-Content -LiteralPath $config -Value $configLines
    Set-Content -LiteralPath (Join-Path $install 'native-theme-settings.json') -Value '{}'
    if(Test-AfterdarkThemeCurrent $install $fake){throw 'Changed settings must reapply'}
    @{fingerprint=(Get-AfterdarkThemeFingerprint $install $fake)}|ConvertTo-Json -Compress|Set-Content -LiteralPath $receipt
    Add-Content -LiteralPath $fake -Value 'updated'
    if(Test-AfterdarkThemeCurrent $install $fake){throw 'Spotify update should reapply'}
}finally{$env:APPDATA=$oldAppData;Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue}
& {
    $script:mockCalls=@()
    $script:fixtureRoot=Join-Path ([IO.Path]::GetTempPath()) ('AfterdarkExistingCli-'+[Guid]::NewGuid().ToString('N'))
    $script:fixtureCli=Join-Path $script:fixtureRoot 'spicetify.exe'
    New-Item -ItemType Directory -Path (Join-Path $script:fixtureRoot 'jsHelper') -Force | Out-Null
    Set-Content -LiteralPath $script:fixtureCli -Value 'fixture'
    Set-Content -LiteralPath (Join-Path $script:fixtureRoot 'jsHelper/homeConfig.js') -Value 'fixture'
    Set-Content -LiteralPath (Join-Path $script:fixtureRoot 'jsHelper/expFeatures.js') -Value 'fixture'
    function Find-AfterdarkSpotify { return 'fixture-spotify.exe' }
    function Find-AfterdarkSpicetify { return $script:fixtureCli }
    function Invoke-AfterdarkWingetInstall { param($Package) $script:mockCalls+=@($Package);throw 'Unexpected reinstall' }
    if((Install-AfterdarkSpotifyDesktop) -ne 'fixture-spotify.exe'){throw 'Existing Spotify not reused'}
    if((Install-AfterdarkSpicetify) -ne $script:fixtureCli){throw 'Existing Spicetify not reused'}
    if($script:mockCalls.Count -ne 0){throw 'Existing dependencies must not be reinstalled'}
    Remove-Item -LiteralPath $script:fixtureRoot -Recurse -Force
}
& {
    $script:mockCalls=@()
    $script:mockCliRoot=Join-Path ([IO.Path]::GetTempPath()) ('AfterdarkNewCli-'+[Guid]::NewGuid().ToString('N'))
    $script:mockCli=Join-Path $script:mockCliRoot 'spicetify.exe'
    function Get-AppxPackage {return $null}
    $script:mockSpotifyReady=$false
    $script:mockSpicetifyReady=$false
    function Find-AfterdarkSpotify { if($script:mockSpotifyReady){return 'fixture-spotify.exe'};return $null }
    function Find-AfterdarkSpicetify { if($script:mockSpicetifyReady){return $script:mockCli};return $null }
    function Invoke-AfterdarkDirectSpotifyInstall {$script:mockCalls+='Spotify.Spotify';$script:mockSpotifyReady=$true}
    function Install-AfterdarkDirectCli {
        $script:mockCalls+='Spicetify.Spicetify'
        New-Item -ItemType Directory -Path (Join-Path $script:mockCliRoot 'jsHelper') -Force | Out-Null
        Set-Content -LiteralPath $script:mockCli -Value 'fixture'
        Set-Content -LiteralPath (Join-Path $script:mockCliRoot 'jsHelper/homeConfig.js') -Value 'fixture'
        Set-Content -LiteralPath (Join-Path $script:mockCliRoot 'jsHelper/expFeatures.js') -Value 'fixture'
        return $script:mockCli
    }
    if((Install-AfterdarkSpotifyDesktop) -ne 'fixture-spotify.exe'){throw 'Missing Spotify installation was not detected'}
    if((Install-AfterdarkSpicetify) -ne $script:mockCli){throw 'Missing Spicetify installation was not detected'}
    if(($script:mockCalls -join ',') -cne 'Spotify.Spotify,Spicetify.Spicetify'){throw 'Unexpected installation flow'}
    function Get-AppxPackage {return $null}
    $script:mockSpotifyReady=$false
    function Invoke-AfterdarkDirectSpotifyInstall {throw 'Failed'}
    $failed=$false
    try{[void](Install-AfterdarkSpotifyDesktop)}catch{$failed=$true}
    if(-not $failed){throw 'Failed official Spotify setup should be reported'}
    Remove-Item -LiteralPath $script:mockCliRoot -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Host 'Direct install, missing dependency installation, existing reuse, failure handling and launch fingerprint fixtures passed.' 
Write-Host 'All native glass modes, wallpaper dimming, migration and relative resource paths validated.'

# Exercise the actual native theme studio with packaged assets without opening Spotify.
& (Join-Path $env:WINDIR 'System32/WindowsPowerShell/v1.0/powershell.exe') -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File (Join-Path $root 'Native-Themes.ps1') -SelfTest
if($LASTEXITCODE -ne 0){throw 'Native theme studio failed to initialize.'}
& (Join-Path $env:WINDIR 'System32/WindowsPowerShell/v1.0/powershell.exe') -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'tests/Test-NativeWallpaper.ps1')
if($LASTEXITCODE -ne 0){throw 'Native 4K wallpaper test failed.'}


$trace="System.Management.Automation.RemoteException`r`n"+("Patching files 1/306 0% 0s`r"*306)+"error Access is denied"
if((Get-AfterdarkCliSummary $trace) -ne 'error Access is denied'){throw 'CLI progress obscures the error'}
& {
    function Invoke-AfterdarkSpicetify($Cli,$Arguments){
        if($Arguments[0] -eq 'auto'){
            $failure=[Exception]::new('test failure')
            $failure.Data['BackupReady']=($Cli -eq 'ready')
            throw $failure
        }
        if($Arguments[0] -ne 'apply'){throw 'Unexpected retry'}
        return 'recovered'
    }
    if((Invoke-AfterdarkThemeApply 'ready') -ne 'recovered'){throw 'Retry failed'}
    $blocked=$false
    try{Invoke-AfterdarkThemeApply 'incomplete'}catch{$blocked=$true}
    if(-not $blocked){throw 'Retried incomplete backup'}
}

& {
    $script:repairCalls=@()
    function Invoke-AfterdarkSpicetify($Cli,$Arguments){
        $script:repairCalls+=($Arguments -join ' ')
        return 'ok'
    }
    [void](Invoke-AfterdarkSpotifyRepair 'fixture-cli')
    if(($script:repairCalls -join '|') -cne 'restore|backup|apply'){
        throw ('Recovery must run restore, backup and apply separately: '+($script:repairCalls -join '|'))
    }
}
Write-Host 'Blank-window recovery command sequence passed.'

& {
    $cmd=Join-Path $env:WINDIR 'System32/cmd.exe'
    $captured=Invoke-AfterdarkSpicetify $cmd @('/c','echo','Afterdark CLI capture passed')
    if($captured -notmatch 'Afterdark CLI capture passed'){throw 'Native CLI stdout capture failed'}
    $failed=$false
    try{[void](Invoke-AfterdarkSpicetify $cmd @('/c','exit','7'))}catch{$failed=$_.Exception.Message -match 'exit 7'}
    if(-not $failed){throw 'Native CLI exit code was not preserved'}
    if(-not (Close-AfterdarkSpotifyForTheme)){throw 'No-running-Spotify shutdown should be a no-op'}
}
Write-Host 'Native process capture, exit-code reporting and idle shutdown passed.'

& {
    $runtimeRoot=Join-Path ([IO.Path]::GetTempPath()) ('AfterdarkSpicetifyRuntime-'+[Guid]::NewGuid().ToString('N'))
    $script:runtimeCli=Join-Path $runtimeRoot 'spicetify.exe'
    New-Item -ItemType Directory -Path $runtimeRoot -Force | Out-Null
    Set-Content -LiteralPath $script:runtimeCli -Value 'fixture'
    if(Test-AfterdarkSpicetifyRuntime $script:runtimeCli){throw 'Executable without jsHelper files must be rejected'}
    function Find-AfterdarkSpicetify {return $script:runtimeCli}
    function Install-AfterdarkDirectCli {
        $helper=Join-Path $runtimeRoot 'jsHelper'
        New-Item -ItemType Directory -Path $helper -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $helper 'homeConfig.js') -Value 'fixture'
        Set-Content -LiteralPath (Join-Path $helper 'expFeatures.js') -Value 'fixture'
        return $script:runtimeCli
    }
    if((Install-AfterdarkSpicetify) -ne $script:runtimeCli){throw 'Incomplete CLI repair returned wrong executable'}
    if(-not (Test-AfterdarkSpicetifyRuntime $script:runtimeCli)){throw 'Complete jsHelper runtime was not detected'}
    Remove-Item -LiteralPath $runtimeRoot -Recurse -Force
}
Write-Host 'Spicetify jsHelper completeness detection and repair passed.'

# Lock the visual-only arguments to the configuration verified in live Spotify.
foreach($wallpaper in @($false,$true)){
    $argsList=@(Get-AfterdarkThemeConfigArgs $e.ThemeFolder $wallpaper)
    $expected=[ordered]@{current_theme=$e.ThemeFolder;color_scheme='Afterdark';expose_apis='0';disable_sentry='0';disable_ui_logging='0';remove_rtl_rule='0';sidebar_config='0';home_config='0';experimental_features='0';inject_css='1';inject_theme_js='1';replace_colors='0';overwrite_assets=$(if($wallpaper){'1'}else{'0'})}
    if($argsList[0] -cne 'config' -or $argsList.Count -ne (1+2*$expected.Count)){throw 'Unexpected visual-only profile'}
    for($i=1;$i -lt $argsList.Count;$i+=2){
        if(-not $expected.Contains($argsList[$i]) -or $argsList[$i+1] -cne $expected[$argsList[$i]]){throw ('Unsafe compatibility option: '+$argsList[$i])}
        $expected.Remove($argsList[$i])
    }
    if($expected.Count -ne 0){throw 'Incomplete compatibility settings'}
}
Write-Host 'Visual-only compatibility configuration and drift detection passed.'

# Icon protocol accepts only exact, in-range catalogue IDs for this edition.
foreach($edition in @('Full','Gaming')){
    foreach($icon in $catalog){
        $uri='afterdark-spotify-icon://select/'+$edition+'/'+$icon.id
        if((Get-AfterdarkIconLinkSelection $uri $edition) -cne $icon.id){throw 'Valid icon URI rejected'}
    }
}
foreach($bad in @('','afterdark-spotify-icon://select/Full/000','afterdark-spotify-icon://select/Full/251','afterdark-spotify-icon://select/Full/1','afterdark-spotify-icon://select/Gaming/001','afterdark-spotify-icon://select/Full/001?run=anything','afterdark-spotify-icon://select/Full/001#foo','afterdark-spotify-icon://select/Full/%30%30%31','afterdark-spotify-icon://select/Full/../001','afterdark-spotify-icon://select/Full/001" -File other.ps1','https://select/Full/001','afterdark-spotify-icon://other/Full/001')){
    if(Get-AfterdarkIconLinkSelection $bad 'Full'){throw 'Unexpected icon URI accepted'}
}
Write-Host 'All 250 icon IDs in both editions and malicious/out-of-range URI rejection passed.'

$legacyFolder=Join-Path $env:LOCALAPPDATA 'Afterdark\SpotifyWeb'
$sample=[pscustomobject]@{DisplayName='Afterdark Spotify Web';DisplayVersion='2.0.0';InstallLocation=$legacyFolder;UninstallString=('"'+(Join-Path $legacyFolder 'Uninstall-Afterdark.exe')+'"')}
if(!(Test-OldAfterdarkEntry $sample 'Afterdark Spotify Web' $legacyFolder 2)){throw 'Old web edition missed'}
$sample.DisplayVersion='5.7.6'
if(Test-OldAfterdarkEntry $sample 'Afterdark Spotify Web' $legacyFolder 2){throw 'Current release matched'}
$sample.DisplayVersion='2.0.0'
$sample.UninstallString='Spotify.exe'
if(Test-OldAfterdarkEntry $sample 'Afterdark Spotify Web' $legacyFolder 2){throw 'Unrelated installer matched'}
