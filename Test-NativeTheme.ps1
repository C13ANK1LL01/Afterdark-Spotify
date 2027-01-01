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
# Exercise the actual native theme studio with packaged assets without opening Spotify.
& (Join-Path $env:WINDIR 'System32/WindowsPowerShell/v1.0/powershell.exe') -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File (Join-Path $root 'Native-Themes.ps1') -SelfTest
if($LASTEXITCODE -ne 0){throw 'Native theme studio failed to initialize.'}
