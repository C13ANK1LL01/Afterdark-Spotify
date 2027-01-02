function Select-AfterdarkRelease {
    param([object[]]$Releases,[version]$Installed,[string]$Repo)
    $candidates = foreach ($release in $Releases) {
        if ($release.draft -or $release.tag_name -notmatch '^v\d{1,5}\.\d{1,5}\.\d{1,5}$') { continue }
        $ver = [version]($release.tag_name.Substring(1))
        if ($ver -le $Installed) { continue }
        $name = "$Repo-$ver-Setup.exe"
        $asset = @($release.assets | Where-Object { $_.name -ceq $name -and $_.state -eq 'uploaded' }) | Select-Object -First 1
        if ($asset) { [pscustomobject]@{Version=$ver; Release=$release; Asset=$asset} }
    }
    $candidates | Sort-Object Version -Descending | Select-Object -First 1
}
function Assert-AfterdarkAsset {
    param([object]$Candidate,[string]$Repo)
    $asset = $Candidate.Asset
    $expected = "https://github.com/C13ANK1LL01/$Repo/releases/download/v$($Candidate.Version)/$Repo-$($Candidate.Version)-Setup.exe"
    if ($asset.browser_download_url -cne $expected) { throw 'Unexpected release download URL.' }
    if ($asset.digest -notmatch '^sha256:[a-fA-F0-9]{64}$') { throw 'Release asset has no valid SHA-256 digest. Update refused.' }
    if ([long]$asset.size -le 0 -or [long]$asset.size -gt 104857600) { throw 'Unexpected installer size.' }
    return $expected
}
function Assert-AfterdarkFile {
    param([string]$Path,[object]$Asset)
    if ((Get-Item -LiteralPath $Path).Length -ne [long]$Asset.size) { throw 'Installer size mismatch.' }
    $actual = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
    if ($actual -ine $Asset.digest.Substring(7)) { throw 'SHA-256 verification failed; nothing installed.' }
}

# Persistent opt-out and a finite launch-time fallback. A missing scheduled
# task is not an opt-out; a disabled task or marker is.
function Test-AfterdarkAutomaticUpdatesEnabled {
    param([string]$InstallDir,[string]$TaskName)
    if(Test-Path -LiteralPath (Join-Path $InstallDir 'auto-update-disabled.txt')){return $false}
    try{
        $task=Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
        if($task -and [string]$task.State -eq 'Disabled'){return $false}
    }catch{}
    return $true
}
function Test-AfterdarkLaunchUpdateDue {
    param([string]$InstallDir,[datetime]$NowUtc=[datetime]::UtcNow,[bool]$PendingReady=$false)
    if($PendingReady){return $true}
    $stamp=Join-Path $InstallDir 'last-update-check.txt'
    if(-not (Test-Path -LiteralPath $stamp -PathType Leaf)){return $true}
    $last=(Get-Item -LiteralPath $stamp).LastWriteTimeUtc
    return ($last -gt $NowUtc.AddMinutes(5) -or $last -le $NowUtc.AddHours(-4))
}
function Test-AfterdarkCachedInstaller {
    param([string]$Path,[object]$Asset)
    if(-not (Test-Path -LiteralPath $Path -PathType Leaf)){return $false}
    try{Assert-AfterdarkFile -Path $Path -Asset $Asset;return $true}catch{return $false}
}
function Test-AfterdarkUpdateManagerUri {
    param([string]$UpdateUri,[string]$Edition)
    if($UpdateUri.Length -gt 80 -or $Edition -notin @('Full','Gaming')){return $false}
    return ($UpdateUri -imatch ('\Aafterdark-spotify-update://manage/'+[regex]::Escape($Edition)+'/?\z'))
}
function Start-AfterdarkLaunchUpdateCheck {
    param([string]$InstallDir)
    try{
        if(-not (Test-Path -LiteralPath (Join-Path $InstallDir 'installed-version.txt') -PathType Leaf)){return}
        $cfg=Get-Content -LiteralPath (Join-Path $InstallDir 'update-config.json') -Raw|ConvertFrom-Json
        if(-not (Test-AfterdarkAutomaticUpdatesEnabled $InstallDir $cfg.task)){return}
        $cache=Join-Path $InstallDir 'update-cache'
        $pendingReady=(Test-Path -LiteralPath $cache) -and !(Get-Process -Name $cfg.process -ErrorAction SilentlyContinue) -and [bool](Get-ChildItem -LiteralPath $cache -Filter '*-Setup.exe' -File -ErrorAction SilentlyContinue|Select-Object -First 1)
        if(-not (Test-AfterdarkLaunchUpdateDue $InstallDir -PendingReady $pendingReady)){return}
        $ps=Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $script=Join-Path $InstallDir 'AutoUpdate.ps1'
        Start-Process -FilePath $ps -ArgumentList ('-NoLogo -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File "'+$script+'"') -WindowStyle Hidden
    }catch{Write-Warning ('Launch update check skipped: '+$_.Exception.Message)}
}
