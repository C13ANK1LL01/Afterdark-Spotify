param([string]$InstallDir)
$ErrorActionPreference='Stop'
. (Join-Path $InstallDir 'NativeThemeCore.ps1')
$token=Get-AfterdarkIconBridgeToken $InstallDir
$edition=(Get-Content -LiteralPath (Join-Path $InstallDir 'edition.txt') -Raw).Trim()
$port=if($edition -eq 'Gaming'){47642}else{47641}
$url="http://127.0.0.1:$port"
$headers=@{Origin='https://xpui.app.spotify.com';'X-Afterdark-Token'=$token}
$original=Get-AfterdarkIconId $InstallDir
$p=Start-Process -FilePath (Join-Path $InstallDir 'IconBridge-v1.exe') -ArgumentList '--self-test' -PassThru
try{
    $result=$null
    for($i=0;$i -lt 30;$i++){
        try{$result=Invoke-RestMethod -Uri "$url/status" -Headers $headers -TimeoutSec 2;break}catch{Start-Sleep -Milliseconds 200}
    }
    if(!$result.ok -or $result.id -cne $original){throw 'Local helper failed readiness/selection check'}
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
    Write-Host 'Authenticated local icon bridge applied and verified Windows shortcut; blocked invalid token and origin.'
}finally{
    if(!$p.HasExited){Stop-Process -Id $p.Id -Force}
    Set-AfterdarkNativeShortcuts $InstallDir $original
}
