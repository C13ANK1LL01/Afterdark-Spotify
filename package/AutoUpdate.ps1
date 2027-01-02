param([switch]$Interactive)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
. (Join-Path $root 'UpdateCore.ps1')
$config = Get-Content -LiteralPath (Join-Path $root 'update-config.json') -Raw | ConvertFrom-Json
$log = Join-Path $root 'update.log'
$cacheRoot=Join-Path $root 'update-cache'
function Log([string]$Message) {
    $line = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $Message"
    try {
        if ((Test-Path -LiteralPath $log) -and (Get-Item -LiteralPath $log).Length -gt 131072) { Clear-Content -LiteralPath $log }
        Add-Content -LiteralPath $log -Value $line
    } catch {}
    if ($Interactive) { Write-Host $line }
}
function Check-Idle {
    -not (Get-Process -Name @([string]$config.process,'AfterdarkSpotifyNative') -ErrorAction SilentlyContinue)
}
function Remove-OldCachedInstallers([string]$KeepName){
    if(-not (Test-Path -LiteralPath $cacheRoot)){return}
    $pattern='^'+[regex]::Escape([string]$config.repo)+'-[0-9]{1,5}\.[0-9]{1,5}\.[0-9]{1,5}-Setup\.exe$'
    Get-ChildItem -LiteralPath $cacheRoot -File -ErrorAction SilentlyContinue|Where-Object {$_.Name -match $pattern -and $_.Name -cne $KeepName}|ForEach-Object {Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue}
}
$mutex = [System.Threading.Mutex]::new($false, ("Local\" + $config.task + "-Lock"))
$locked = $false
$download = $null
try {
    if(-not $Interactive -and -not (Test-AfterdarkAutomaticUpdatesEnabled $root $config.task)){exit 0}
    try { $locked = $mutex.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $locked = $true }
    if (-not $locked) { Log 'Another update check is running.'; exit 0 }
    $versionFile = Join-Path $root 'installed-version.txt'
    if (-not (Test-Path -LiteralPath $versionFile)) { throw 'Run the standalone installer first to enable automatic updates.' }
    $installed = [version]((Get-Content -LiteralPath $versionFile -Raw).Trim())
    Set-Content -LiteralPath (Join-Path $root 'last-update-check.txt') -Value ([datetime]::UtcNow.ToString('o')) -Encoding ASCII
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $api = "https://api.github.com/repos/C13ANK1LL01/$($config.repo)/releases?per_page=20"
    $releases = Invoke-RestMethod -Uri $api -Headers @{Accept='application/vnd.github+json';'User-Agent'='Afterdark-Updater'} -TimeoutSec 30
    $next = Select-AfterdarkRelease -Releases $releases -Installed $installed -Repo $config.repo
    if (-not $next) { Remove-OldCachedInstallers '';Log "Up to date (v$installed)."; exit 0 }
    $asset = $next.Asset
    $expected = Assert-AfterdarkAsset -Candidate $next -Repo $config.repo
    New-Item -ItemType Directory -Path $cacheRoot -Force | Out-Null
    $exe=Join-Path $cacheRoot $asset.name
    if(-not (Test-AfterdarkCachedInstaller $exe $asset)){
        $download=Join-Path $cacheRoot ('pending-'+[Guid]::NewGuid().ToString('N')+'.partial')
        Log "Downloading v$($next.Version). Playback will not be interrupted."
        Invoke-WebRequest -UseBasicParsing -Uri $expected -OutFile $download -TimeoutSec 120
        Assert-AfterdarkFile -Path $download -Asset $asset
        if(Test-Path -LiteralPath $exe){Remove-Item -LiteralPath $exe -Force}
        Move-Item -LiteralPath $download -Destination $exe -Force
        $download=$null
    }else{Log "Using verified cached v$($next.Version) installer."}
    Remove-OldCachedInstallers $asset.name
    # This guard intentionally preserves the optional unpacked Chrome extension.
    # Never close Chrome or Spotify on behalf of the user.
    if (-not (Check-Idle)) { Log "v$($next.Version) is downloaded and verified. Installation will retry when Chrome/Afterdark is closed."; exit 0 }
    if(-not $Interactive -and -not (Test-AfterdarkAutomaticUpdatesEnabled $root $config.task)){Log 'Automatic updates disabled; verified installer retained.';exit 0}
    Assert-AfterdarkFile -Path $exe -Asset $asset
    Log 'Verified SHA-256. Starting unattended per-user update.'
    $process = Start-Process -FilePath $exe -ArgumentList '/S' -Wait -PassThru
    if ($process.ExitCode -ne 0) { throw "Installer returned $($process.ExitCode). Update will retry." }
    if ([version]((Get-Content -LiteralPath $versionFile -Raw).Trim()) -ne $next.Version) { throw 'Installed version verification failed.' }
    Remove-Item -LiteralPath $exe -Force -ErrorAction SilentlyContinue
    Log "Successfully updated to v$($next.Version). Reopen Afterdark Spotify to load the new theme files."
} catch { Log ("Update failed: " + $_.Exception.Message); exit 1 }
finally {
    if ($download -and (Test-Path -LiteralPath $download)) { Remove-Item -LiteralPath $download -Force -ErrorAction SilentlyContinue }
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
