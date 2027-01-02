param([Parameter(Mandatory=$true)][string]$InstallDir)
$ErrorActionPreference='Stop'
try{
    $session=(Get-Process -Id $PID).SessionId
    $root=[IO.Path]::GetFullPath($InstallDir)
    $allowed=@((Join-Path $root 'IconBridge-v1.exe'),(Join-Path $root 'IconBridge-v2.exe'))
    foreach($process in @(Get-Process -Name 'IconBridge-v1','IconBridge-v2' -ErrorAction SilentlyContinue)){
        try{$path=$process.Path;$id=$process.SessionId}catch{continue}
        if($id -eq $session -and $allowed -icontains $path){
            Stop-Process -InputObject $process -Force -ErrorAction Stop
            if(-not $process.WaitForExit(5000)){throw 'The installed Afterdark icon helper did not close.'}
        }
    }
    exit 0
}catch{Write-Host $_.Exception.Message;exit 1}
