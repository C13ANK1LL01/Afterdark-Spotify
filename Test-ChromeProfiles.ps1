$ErrorActionPreference='Stop'
. "$PSScriptRoot/package/ChromeProfiles.ps1"
if(-not (Test-AfterdarkProfileId 'Profile 23')){throw 'Profile validation failed'}
if(Test-AfterdarkProfileId '..\Other'){throw 'Unsafe profile accepted'}
$a=Get-AfterdarkChromeArguments -Profile 'Profile 23' -Destination Spotify
if($a -ne '--profile-directory="Profile 23" --app="https://open.spotify.com/?afterdark4=full"'){throw "Incorrect app launch: $a"}
$b=Get-AfterdarkChromeArguments -Profile 'Default' -Destination Extensions
if($b -ne '--profile-directory="Default" "chrome://extensions"'){throw "Incorrect approval path: $b"}
$tmp=Join-Path $env:TEMP ('AfterdarkProfileTest-'+[Guid]::NewGuid().ToString('N'))
try {
 New-Item -ItemType Directory -Path (Join-Path $tmp 'Profile 23') -Force|Out-Null
 New-Item -ItemType Directory -Path (Join-Path $tmp 'Default') -Force|Out-Null
 '{"profile":{"last_used":"Profile 23","info_cache":{"Default":{"name":"Personal"},"Profile 23":{"name":"Gaming"},"../bad":{"name":"Bad"}}}}'|Set-Content -LiteralPath (Join-Path $tmp 'Local State') -Encoding UTF8
 $r=Read-AfterdarkChromeProfiles -UserDataDir $tmp
 if($r.Profiles.Count -ne 2 -or $r.LastUsed -ne 'Profile 23'){throw 'Profile parsing failed'}
}finally{Remove-Item -LiteralPath $tmp -Recurse -Force}
Write-Host 'Chrome profile validation and arguments passed.'
