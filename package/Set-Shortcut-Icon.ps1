param([string]$IconId)
$ErrorActionPreference = 'Stop'
$store = Join-Path $env:LOCALAPPDATA 'AfterdarkSpotify'
$index = Join-Path $store 'icon-index.json'
if (-not (Test-Path -LiteralPath $index)) {throw 'Install Afterdark first.'}
$themes = Get-Content -LiteralPath $index -Raw | ConvertFrom-Json
if (-not $IconId) {
    $themes | Format-Table id,name,category -AutoSize | Out-Host
    $IconId = Read-Host 'Enter icon ID (1-250)'
}
if ($IconId -notmatch '^\d{1,3}$') {throw 'Invalid icon ID.'}
$id = '{0:D3}' -f ([int]$IconId)
if ($themes.id -notcontains $id) {throw 'Icon not found.'}
$icon = Join-Path $store "icons\$id.ico"
if (-not (Test-Path -LiteralPath $icon)) {throw 'Icon file missing.'}
$desktop = [Environment]::GetFolderPath('DesktopDirectory')
$shortcutPath = Join-Path $desktop 'Afterdark Spotify.lnk'
$shell = New-Object -ComObject WScript.Shell
$link = $shell.CreateShortcut($shortcutPath)
$spotify = Join-Path $env:APPDATA 'Spotify\Spotify.exe'
if (Test-Path -LiteralPath $spotify) {$link.TargetPath = $spotify; $link.Arguments = ''}
else {$link.TargetPath = Join-Path $env:WINDIR 'explorer.exe'; $link.Arguments = 'spotify:'}
$link.IconLocation = "$icon,0"
$link.Description = 'Launch your existing Spotify client'
$link.Save()
Write-Host "Created $shortcutPath with icon $id. Windows may cache old taskbar icons; the shortcut is independent of the original Spotify app icon."
