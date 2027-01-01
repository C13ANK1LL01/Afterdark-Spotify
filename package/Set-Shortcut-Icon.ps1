param([string]$IconId)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'ChromeProfiles.ps1')
$chrome=Find-AfterdarkChrome
$profile=Get-AfterdarkSavedProfile -InstallDir $PSScriptRoot
if (-not $chrome -or -not $profile) { throw 'Run Setup first.' }
$themes=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'icon-index.json') -Raw | ConvertFrom-Json
if (-not $IconId) { $themes | Format-Table id,name,category -AutoSize | Out-Host; $IconId=Read-Host 'Enter icon ID (1-250)' }
if ($IconId -notmatch '^\d{1,3}$' -or [int]$IconId -lt 1 -or [int]$IconId -gt 250) { throw 'Invalid icon ID.' }
Set-AfterdarkChromeProfile -InstallDir $PSScriptRoot -Chrome $chrome -Profile $profile -IconId ('{0:D3}' -f [int]$IconId)
