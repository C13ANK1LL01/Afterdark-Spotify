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
$argsExpected=@('install','--id','Spicetify.Spicetify','--exact','--source','winget','--scope','user')
if(((Get-AfterdarkWingetInstallArguments) -join ' ') -cne ($argsExpected -join ' ')){throw 'WinGet package selection failed'}
$spotifyArgs=Get-AfterdarkWingetInstallArguments 'Spotify.Spotify'
if(($spotifyArgs -join ' ') -cne 'install --id Spotify.Spotify --exact --source winget --scope user'){throw 'Official Spotify package selection failed'}
$rejected=$false
try{[void](Get-AfterdarkWingetInstallArguments 'other.package')}catch{$rejected=$true}
if(-not $rejected){throw 'Unexpected package must be rejected'}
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
    $config=Join-Path $configDir 'config-xpui.ini'
    Set-Content -LiteralPath $config -Value ('current_theme = '+$e.ThemeFolder)
    $receipt=Get-AfterdarkThemeReceiptPath $install
    @{fingerprint=(Get-AfterdarkThemeFingerprint $install $fake)}|ConvertTo-Json -Compress|Set-Content -LiteralPath $receipt
    if(-not (Test-AfterdarkThemeCurrent $install $fake)){throw 'Stable launch should skip theme application'}
    Set-Content -LiteralPath $config -Value 'current_theme = Other'
    if(Test-AfterdarkThemeCurrent $install $fake){throw 'Edition change must reapply'}
    Set-Content -LiteralPath $config -Value ('current_theme = '+$e.ThemeFolder)
    Set-Content -LiteralPath (Join-Path $install 'native-theme-settings.json') -Value '{}'
    if(Test-AfterdarkThemeCurrent $install $fake){throw 'Changed settings must reapply'}
    @{fingerprint=(Get-AfterdarkThemeFingerprint $install $fake)}|ConvertTo-Json -Compress|Set-Content -LiteralPath $receipt
    Add-Content -LiteralPath $fake -Value 'updated'
    if(Test-AfterdarkThemeCurrent $install $fake){throw 'Spotify update should reapply'}
}finally{$env:APPDATA=$oldAppData;Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue}
& {
    $script:mockCalls=@()
    function Find-AfterdarkSpotify { return 'fixture-spotify.exe' }
    function Find-AfterdarkSpicetify { return 'fixture-spicetify.exe' }
    function Invoke-AfterdarkWingetInstall { param($Package) $script:mockCalls+=@($Package);throw 'Unexpected reinstall' }
    if((Install-AfterdarkSpotifyDesktop) -ne 'fixture-spotify.exe'){throw 'Existing Spotify not reused'}
    if((Install-AfterdarkSpicetify) -ne 'fixture-spicetify.exe'){throw 'Existing Spicetify not reused'}
    if($script:mockCalls.Count -ne 0){throw 'Existing dependencies must not be reinstalled'}
}
& {
    $script:mockCalls=@()
    function Get-AppxPackage {return $null}
    $script:mockSpotifyReady=$false
    $script:mockSpicetifyReady=$false
    function Find-AfterdarkSpotify { if($script:mockSpotifyReady){return 'fixture-spotify.exe'};return $null }
    function Find-AfterdarkSpicetify { if($script:mockSpicetifyReady){return 'fixture-spicetify.exe'};return $null }
    function Invoke-AfterdarkWingetInstall {
        param($Package)
        $script:mockCalls+=@($Package)
        if($Package -eq 'Spotify.Spotify'){$script:mockSpotifyReady=$true}
        elseif($Package -eq 'Spicetify.Spicetify'){$script:mockSpicetifyReady=$true}
        return 0
    }
    if((Install-AfterdarkSpotifyDesktop) -ne 'fixture-spotify.exe'){throw 'Missing Spotify installation was not detected'}
    if((Install-AfterdarkSpicetify) -ne 'fixture-spicetify.exe'){throw 'Missing Spicetify installation was not detected'}
    if(($script:mockCalls -join ',') -cne 'Spotify.Spotify,Spicetify.Spicetify'){throw 'Unexpected installation flow'}
    function Get-AppxPackage {return $null}
    $script:mockSpotifyReady=$false
    function Invoke-AfterdarkWingetInstall { param($Package);return 5 }
    $failed=$false
    try{[void](Install-AfterdarkSpotifyDesktop)}catch{$failed=$true}
    if(-not $failed){throw 'Failed official Spotify setup should be reported'}
}
Write-Host 'WinGet vendor package validation, missing dependency installation, existing reuse, failure handling and launch fingerprint fixtures passed.' 
Write-Host 'All native glass modes, wallpaper dimming, migration and relative resource paths validated.'

# Exercise the actual native theme studio with packaged assets without opening Spotify.
& (Join-Path $env:WINDIR 'System32/WindowsPowerShell/v1.0/powershell.exe') -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File (Join-Path $root 'Native-Themes.ps1') -SelfTest
if($LASTEXITCODE -ne 0){throw 'Native theme studio failed to initialize.'}
& (Join-Path $env:WINDIR 'System32/WindowsPowerShell/v1.0/powershell.exe') -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'tests/Test-NativeWallpaper.ps1')
if($LASTEXITCODE -ne 0){throw 'Native 4K wallpaper test failed.'}

