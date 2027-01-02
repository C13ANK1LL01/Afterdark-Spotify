param([string]$InstallDir)
$ErrorActionPreference='Stop'
. (Join-Path $InstallDir 'NativeThemeCore.ps1')
$token=Get-AfterdarkIconBridgeToken $InstallDir
$edition=(Get-Content -LiteralPath (Join-Path $InstallDir 'edition.txt') -Raw).Trim()
$port=if($edition -eq 'Gaming'){47652}else{47651}
$url="http://127.0.0.1:$port"
$headers=@{Origin='https://xpui.app.spotify.com';'X-Afterdark-Token'=$token}
$original=Get-AfterdarkIconId $InstallDir
# Reproduce the reported issue with a normal Spotify desktop shortcut and
# an existing official Spotify taskbar pin; both must change on in-app Apply.
$shell=New-Object -ComObject WScript.Shell
$desktop=[Environment]::GetFolderPath('DesktopDirectory')
New-Item -ItemType Directory -Path $desktop -Force|Out-Null
$pinRoot=Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar'
New-Item -ItemType Directory -Path $pinRoot -Force|Out-Null
$originalSpotifyIcon=(Join-Path $env:WINDIR 'notepad.exe')+',0'
$spotifyTarget=Join-Path $env:APPDATA 'Spotify\Spotify.exe'
$officialTargets=@((Join-Path $desktop 'Spotify Afterdark CI.lnk'),(Join-Path $pinRoot 'Spotify Afterdark CI.lnk'))
$unrelated=Join-Path $desktop 'Unrelated Afterdark CI.lnk'
foreach($path in $officialTargets){
    if(Test-Path -LiteralPath $path){throw 'Spotify test fixture already exists'}
    $link=$shell.CreateShortcut($path);$link.TargetPath=$spotifyTarget;$link.Arguments='--minimized';$link.IconLocation=$originalSpotifyIcon;$link.Save()
}
$other=$shell.CreateShortcut($unrelated);$other.TargetPath=Join-Path $env:WINDIR 'notepad.exe';$other.IconLocation=$originalSpotifyIcon;$other.Save()
$priorOther=$shell.CreateShortcut($unrelated).IconLocation
$p=Start-Process -FilePath (Join-Path $InstallDir 'IconBridge-v2.exe') -ArgumentList '--self-test' -PassThru
try{
    $result=$null
    for($i=0;$i -lt 30;$i++){
        try{$result=Invoke-RestMethod -Uri "$url/status" -Headers $headers -TimeoutSec 2;break}catch{Start-Sleep -Milliseconds 200}
    }
    if(!$result.ok -or $result.id -cne $original){throw 'Local helper failed readiness/selection check'}
    $updateStatus=Invoke-RestMethod -Uri "$url/update/status" -Headers $headers -TimeoutSec 5
    if(!$updateStatus.ok -or $updateStatus.version -ne (Get-Content -LiteralPath (Join-Path $InstallDir 'release-version.txt') -Raw).Trim()){throw 'Update panel status failed'}
    $badMethod=Invoke-WebRequest -Uri "$url/update/status" -Method Post -Headers $headers -SkipHttpErrorCheck -TimeoutSec 5
    if($badMethod.StatusCode -ne 405){throw 'POST to read-only update status path was accepted'}
    $updateStatus2=Invoke-RestMethod -Uri "$url/update/status" -Headers $headers -TimeoutSec 5
    if($updateStatus2.enabled -ne $updateStatus.enabled){throw 'Read-only status changed automatic update policy'}
    $bad=@{Origin='https://xpui.app.spotify.com';'X-Afterdark-Token'=('0'*64)}
    $response=Invoke-WebRequest -Uri "$url/apply/250" -Method Post -Headers $bad -SkipHttpErrorCheck -TimeoutSec 5
    if($response.StatusCode -ne 403){throw 'Helper accepted invalid token'}
    $bad=@{Origin='https://example.com';'X-Afterdark-Token'=$token}
    $response=Invoke-WebRequest -Uri "$url/apply/250" -Method Post -Headers $bad -SkipHttpErrorCheck -TimeoutSec 5
    if($response.StatusCode -ne 403){throw 'Helper accepted an untrusted origin'}
    $response=Invoke-RestMethod -Uri "$url/apply/250" -Method Post -Headers $headers -TimeoutSec 30
    if(!$response.ok -or $response.id -cne '250'){throw 'Icon Apply did not confirm selected icon'}
    $editionInfo=Get-AfterdarkEdition $InstallDir
    $shortcut=Join-Path (Join-Path ([Environment]::GetFolderPath('Programs')) 'Afterdark') ($editionInfo.Name+' Native.lnk')
    $shell=New-Object -ComObject WScript.Shell
    if($shell.CreateShortcut($shortcut).IconLocation -notmatch 'scene-logo-v3[\\/]250\.ico'){throw 'Bridge did not update real Start shortcut'}
    if((Get-AfterdarkIconId $InstallDir) -ne '250'){throw 'Bridge did not persist selection'}
    if($response.spotifyShortcuts -lt 2){throw 'Apply did not report the normal Spotify shortcuts'}
    foreach($path in $officialTargets){
        $actual=$shell.CreateShortcut($path)
        if($actual.IconLocation -notmatch 'scene-logo-v3[\\/]250\.ico'){throw "Normal Spotify icon unchanged: $path"}
        if($actual.TargetPath -ine $spotifyTarget -or $actual.Arguments -cne '--minimized'){throw 'Normal Spotify launch details changed'}
    }
    if($shell.CreateShortcut($unrelated).IconLocation -cne $priorOther){throw 'An unrelated shortcut changed'}
    if(!(Initialize-AfterdarkShellIdentity $InstallDir)){throw 'Windows identity support missing'}
    $identity=(Get-Content -LiteralPath (Join-Path $InstallDir 'spotify-taskbar-id.txt') -Raw).Trim()
    if([AfterdarkShellIdentity]::ShortcutId($officialTargets[1]) -cne $identity){throw 'Spotify taskbar pin identity was not written'}
    Restore-AfterdarkSpotifyShortcutIcons $InstallDir
    foreach($path in $officialTargets){
        if($shell.CreateShortcut($path).IconLocation -ne $originalSpotifyIcon){throw 'Original Spotify icon was not restored'}
    }
    Write-Host 'Authenticated local icon bridge applied and verified Windows shortcut; blocked invalid token and origin.'
    $ps=Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    & $ps -NoProfile -NonInteractive -ExecutionPolicy Bypass -File (Join-Path $InstallDir 'Stop-IconBridge.ps1') -InstallDir $InstallDir
    if($LASTEXITCODE -ne 0 -or !$p.WaitForExit(5000)){throw 'Installer helper-stop script did not close its installed bridge'}
    Write-Host 'Installed helper stopped successfully before replacement.'

}finally{
    if(!$p.HasExited){Stop-Process -Id $p.Id -Force}
    Restore-AfterdarkSpotifyShortcutIcons $InstallDir
    Remove-Item -LiteralPath ($officialTargets+@($unrelated)) -Force -ErrorAction SilentlyContinue
    Set-AfterdarkNativeShortcuts $InstallDir $original
}

