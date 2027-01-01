param([switch]$Interactive)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
. (Join-Path $root "UpdateCore.ps1")
$config = Get-Content -LiteralPath (Join-Path $root 'update-config.json') -Raw | ConvertFrom-Json
$log = Join-Path $root 'update.log'
function Log([string]$Message) {
    $line = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $Message"
    try {
        if ((Test-Path -LiteralPath $log) -and (Get-Item -LiteralPath $log).Length -gt 131072) { Clear-Content -LiteralPath $log }
        Add-Content -LiteralPath $log -Value $line
    } catch {}
    if ($Interactive) { Write-Host $line }
}
function Check-Idle {
    -not (Get-Process -Name $config.process -ErrorAction SilentlyContinue)
}
function Active-Edition {
    if ($config.process -ne 'Spotify') { return $true }
    $marker = Join-Path $env:LOCALAPPDATA 'AfterdarkSpotify\edition.txt'
    return ((Test-Path -LiteralPath $marker) -and ((Get-Content -LiteralPath $marker -Raw).Trim() -eq $config.edition))
}
$mutex = [System.Threading.Mutex]::new($false, ("Local\" + $config.task + "-Lock"))
$locked = $false
$temp = $null
try {
    try { $locked = $mutex.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $locked = $true }
    if (-not $locked) { Log 'Another update check is running.'; exit 0 }
    if (-not (Active-Edition)) { Log 'This edition is inactive; skipping.'; exit 0 }
    $versionFile = Join-Path $root 'installed-version.txt'
    if (-not (Test-Path -LiteralPath $versionFile)) { throw 'Run the standalone installer first to enable automatic updates.' }
    $installed = [version]((Get-Content -LiteralPath $versionFile -Raw).Trim())
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $api = "https://api.github.com/repos/C13ANK1LL01/$($config.repo)/releases?per_page=20"
    $releases = Invoke-RestMethod -Uri $api -Headers @{Accept='application/vnd.github+json';'User-Agent'='Afterdark-Updater'} -TimeoutSec 30
    $next = Select-AfterdarkRelease -Releases $releases -Installed $installed -Repo $config.repo
    if (-not $next) { Log "Up to date (v$installed)."; exit 0 }
    if (-not (Check-Idle)) { Log "v$($next.Version) is available; will retry when $($config.process) is closed."; exit 0 }
    $asset = $next.Asset
    $expected = Assert-AfterdarkAsset -Candidate $next -Repo $config.repo
    $temp = Join-Path ([IO.Path]::GetTempPath()) ('AfterdarkUpdate-' + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $temp | Out-Null
    $exe = Join-Path $temp $asset.name
    Log "Downloading v$($next.Version)."
    Invoke-WebRequest -UseBasicParsing -Uri $expected -OutFile $exe -TimeoutSec 120
    Assert-AfterdarkFile -Path $exe -Asset $asset
    if (-not (Check-Idle) -or -not (Active-Edition)) { Log 'App opened or edition changed while downloading. Update postponed.'; exit 0 }
    Log 'Verified SHA-256. Starting unattended per-user update.'
    $process = Start-Process -FilePath $exe -ArgumentList '/S' -Wait -PassThru
    if ($process.ExitCode -ne 0) { throw "Installer returned $($process.ExitCode). Update will retry." }
    if ([version]((Get-Content -LiteralPath $versionFile -Raw).Trim()) -ne $next.Version) { throw 'Installed version verification failed.' }
    Log "Successfully updated to v$($next.Version)."
} catch { Log ("Update failed: " + $_.Exception.Message); exit 1 }
finally {
    if ($temp -and (Test-Path -LiteralPath $temp)) { Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue }
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
