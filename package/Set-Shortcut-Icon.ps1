param([string]$IconId)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'NativeThemeCore.ps1')
. (Join-Path $PSScriptRoot 'ChromeProfiles.ps1')
$themes=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'icon-index.json') -Raw | ConvertFrom-Json
if (-not $IconId) { $themes | Format-Table id,name,category -AutoSize | Out-Host; $IconId=Read-Host 'Enter icon ID (1-250)' }
if ($IconId -notmatch '^\d{1,3}$' -or [int]$IconId -lt 1 -or [int]$IconId -gt 250) { throw 'Invalid icon ID.' }
$id=('{0:D3}' -f [int]$IconId)
Set-AfterdarkNativeShortcuts $PSScriptRoot $id
    [void](Set-AfterdarkSpotifyShortcutIcons $PSScriptRoot $id)
$chrome=Find-AfterdarkChrome
$profile=Get-AfterdarkSavedProfile -InstallDir $PSScriptRoot
if($chrome -and $profile){Set-AfterdarkChromeProfile -InstallDir $PSScriptRoot -Chrome $chrome -Profile $profile -IconId $id}
