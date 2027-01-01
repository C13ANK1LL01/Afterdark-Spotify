$ErrorActionPreference = 'Stop'
function Run-Spice {
    param([string[]]$Arguments)
    & spicetify @Arguments
    if ($LASTEXITCODE -ne 0) { throw "Spicetify failed: $($Arguments -join ' ')" }
}
if (-not (Get-Command spicetify -ErrorAction SilentlyContinue)) {
    throw "Install Spicetify first: winget install Spicetify.Spicetify . Reopen PowerShell, then try again. See README."
}
$extDir = Join-Path $env:APPDATA 'spicetify\Extensions'
$installDir = Join-Path $env:LOCALAPPDATA 'AfterdarkSpotify'
New-Item -ItemType Directory -Force -Path $extDir,$installDir | Out-Null
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'afterdark.js') -Destination (Join-Path $extDir 'afterdark.js') -Force
$iconDir = Join-Path $installDir 'icons'
New-Item -ItemType Directory -Force -Path $iconDir | Out-Null
Copy-Item -Path (Join-Path $PSScriptRoot 'icons\*.ico') -Destination $iconDir -Force
foreach ($name in @('icon-index.json','Set-Shortcut-Icon.ps1')) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination $installDir -Force
}
Run-Spice -Arguments @('config','extensions','afterdark.js')
try { Run-Spice -Arguments @('apply') } catch {
    Write-Host 'First install or new Spotify version: trying documented backup/apply command.'
    Run-Spice -Arguments @('backup','apply')
}
Write-Host 'Afterdark is installed. Restart Spotify and choose Afterdark at the lower-right or Ctrl+Shift+D.'
Write-Host "Icons are stored in $iconDir."
