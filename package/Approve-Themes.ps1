$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'ChromeProfiles.ps1')
$chrome=Find-AfterdarkChrome
if(-not $chrome){throw 'Install Google Chrome first.'}
$profile=Get-AfterdarkSavedProfile -InstallDir $PSScriptRoot
if(-not $profile){throw 'Choose your Chrome profile first.'}
$ext=Join-Path $PSScriptRoot 'extension'
Add-Type -AssemblyName System.Windows.Forms
try{Set-Clipboard -Value $ext}catch{}
Start-Process -FilePath $chrome -ArgumentList (Get-AfterdarkChromeArguments -Profile $profile -Destination Extensions)
$msg="ONE-TIME THEME APPROVAL`r`n`r`nIn Chrome Extensions, turn on Developer mode, click Load unpacked, and paste this folder (copied to clipboard):`r`n`r`n$ext`r`n`r`nIf already loaded, leave it installed. Close this message when done. Spotify works without the extension, but custom themes need approval."
[void][System.Windows.Forms.MessageBox]::Show($msg,'Afterdark setup – enable themes')
Start-Process -FilePath $chrome -ArgumentList (Get-AfterdarkChromeArguments -Profile $profile -Destination Spotify)
