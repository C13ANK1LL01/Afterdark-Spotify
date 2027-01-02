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

$dir=Join-Path $env:TEMP ([guid]::NewGuid().ToString('N'))
try{
    $pins=Join-Path $dir 'pins'
    New-Item -ItemType Directory -Path $pins -Force|Out-Null
    $shell=New-Object -ComObject WScript.Shell
    $native=Join-Path $dir 'Native.lnk'
    $n=$shell.CreateShortcut($native)
    $n.TargetPath="$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
    $n.Arguments='-File "C:\Test\Launch-Native.ps1"'
    $n.Save()
    $old=Join-Path $dir 'Example - Web Player.lnk'
    $pin=Join-Path $pins 'Pinned.lnk'
    $other=Join-Path $pins 'Other.lnk'
    foreach($path in @($old,$pin,$other)){
        $link=$shell.CreateShortcut($path)
        $link.TargetPath='C:\Test\chrome.exe'
        $link.Arguments=Get-AfterdarkChromeArguments -Profile Default -Destination Spotify
        if($path -eq $other){$link.Arguments='--app="https://open.spotify.com/"'}
        $link.Save()
    }
    Convert-AfterdarkWebLinks $native @($dir) $pins 'Example'
    if((Test-Path $old) -or $shell.CreateShortcut($pin).Arguments -ne $n.Arguments -or $shell.CreateShortcut($other).Arguments -ne '--app="https://open.spotify.com/"'){throw 'Shortcut migration failed'}
}finally{Remove-Item -LiteralPath $dir -Recurse -Force}
