$ErrorActionPreference = 'Stop'
if (-not (Get-Command spicetify -ErrorAction SilentlyContinue)) {throw 'Spicetify was not found. See README for manual removal.'}
& spicetify config extensions 'afterdark.js-'
if ($LASTEXITCODE -ne 0) {throw 'Could not disable Afterdark. No files were removed.'}
& spicetify apply
if ($LASTEXITCODE -ne 0) {throw 'Could not apply configuration. Try spicetify backup apply before removal.'}
$ext = Join-Path $env:APPDATA 'spicetify\Extensions\afterdark.js'
if (Test-Path -LiteralPath $ext) {Remove-Item -LiteralPath $ext}
$desktop = [Environment]::GetFolderPath('DesktopDirectory')
$shortcut = Join-Path $desktop 'Afterdark Spotify.lnk'
if (Test-Path -LiteralPath $shortcut) {Remove-Item -LiteralPath $shortcut}
Write-Host 'Afterdark extension removed. Other Spicetify extensions were not intentionally altered. Local icon files and settings remain.'
