$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'ChromeProfiles.ps1')
$chrome=Find-AfterdarkChrome
if (-not $chrome) { throw 'Chrome is missing.' }
$info=Read-AfterdarkChromeProfiles -UserDataDir (Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data')
$selected=Select-AfterdarkChromeProfile -ProfileInfo $info -Preferred (Get-AfterdarkSavedProfile -InstallDir $PSScriptRoot)
if ($selected) {
    Set-AfterdarkChromeProfile -InstallDir $PSScriptRoot -Chrome $chrome -Profile $selected
    try { Set-Clipboard -Value $PSScriptRoot } catch {}
    Start-Process -FilePath $chrome -ArgumentList (Get-AfterdarkChromeArguments -Profile $selected -Destination Extensions)
    Write-Host "If not already loaded in this profile, Load unpacked: $PSScriptRoot"
}
