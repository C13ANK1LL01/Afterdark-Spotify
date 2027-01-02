$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'package/UpdateCore.ps1')
$repo='Afterdark-Spotify'
function Release([string]$v,[bool]$draft=$false) {
    [pscustomobject]@{tag_name="v$v";draft=$draft;prerelease=$true;assets=@([pscustomobject]@{name="$repo-$v-Setup.exe";state='uploaded';browser_download_url="https://github.com/C13ANK1LL01/$repo/releases/download/v$v/$repo-$v-Setup.exe";size=4;digest='sha256:'+('0'*64)})}
}
$releases=@((Release '1.0.9'),(Release '1.0.10'),(Release '1.0.99' $true),(Release '1.0.1'))
$selected=Select-AfterdarkRelease -Releases $releases -Installed ([version]'1.0.2') -Repo $repo
if ($selected.Version -ne [version]'1.0.10') {throw 'Semantic version selection failed'}
if (Select-AfterdarkRelease -Releases $releases -Installed ([version]'1.0.10') -Repo $repo) {throw 'Older or draft release selected'}
if ((Assert-AfterdarkAsset -Candidate $selected -Repo $repo) -notmatch '^https://github.com/') {throw 'Valid asset rejected'}
$selected.Asset.browser_download_url='https://example.invalid/setup.exe'
$rejected=$false;try {Assert-AfterdarkAsset -Candidate $selected -Repo $repo | Out-Null}catch{$rejected=$true}
if(-not $rejected){throw 'Unsafe URL accepted'}
$selected.Asset.browser_download_url="https://github.com/C13ANK1LL01/$repo/releases/download/v1.0.10/$repo-1.0.10-Setup.exe"
$selected.Asset.digest=''
$rejected=$false;try {Assert-AfterdarkAsset -Candidate $selected -Repo $repo | Out-Null}catch{$rejected=$true}
if(-not $rejected){throw 'Missing hash accepted'}
$temp=[IO.Path]::GetTempFileName()
try{
    [IO.File]::WriteAllBytes($temp,[byte[]](1,2,3,4))
    $selected.Asset.digest='sha256:'+(Get-FileHash -LiteralPath $temp -Algorithm SHA256).Hash
    Assert-AfterdarkFile -Path $temp -Asset $selected.Asset
    [IO.File]::WriteAllBytes($temp,[byte[]](4,3,2,1))
    $rejected=$false;try {Assert-AfterdarkFile -Path $temp -Asset $selected.Asset}catch{$rejected=$true}
    if(-not $rejected){throw 'Modified file accepted'}
}finally{Remove-Item -LiteralPath $temp -Force}
Write-Host 'Updater tests passed: semantic version, prerelease, draft, downgrade, exact URL, missing digest, verified bytes, modified bytes.'

& {
    $testRoot=Join-Path ([IO.Path]::GetTempPath()) ('AfterdarkUpdateSettings-'+[Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $testRoot -Force|Out-Null
    $script:mockTaskState='Ready'
    function Get-ScheduledTask {
        [CmdletBinding()]param([string]$TaskName)
        if($script:mockTaskState){return [pscustomobject]@{State=$script:mockTaskState}}
    }
    try{
        if(-not (Test-AfterdarkAutomaticUpdatesEnabled $testRoot 'fixture')){throw 'Default automatic updates should be on'}
        $script:mockTaskState='Disabled'
        if(Test-AfterdarkAutomaticUpdatesEnabled $testRoot 'fixture'){throw 'Legacy disabled scheduled task ignored'}
        $script:mockTaskState=''
        if(-not (Test-AfterdarkAutomaticUpdatesEnabled $testRoot 'fixture')){throw 'Launch fallback must work without task'}
        Set-Content -LiteralPath (Join-Path $testRoot 'auto-update-disabled.txt') -Value disabled
        if(Test-AfterdarkAutomaticUpdatesEnabled $testRoot 'fixture'){throw 'Persistent opt-out ignored'}
        Remove-Item -LiteralPath (Join-Path $testRoot 'auto-update-disabled.txt')
        $now=[datetime]::UtcNow
        if(-not (Test-AfterdarkLaunchUpdateDue $testRoot $now)){throw 'Initial launch check skipped'}
        $stamp=Join-Path $testRoot 'last-update-check.txt'
        Set-Content -LiteralPath $stamp -Value check
        [IO.File]::SetLastWriteTimeUtc($stamp,$now.AddHours(-1))
        if(Test-AfterdarkLaunchUpdateDue $testRoot $now){throw 'Launch check must be throttled'}
        if(-not (Test-AfterdarkLaunchUpdateDue $testRoot $now -PendingReady $true)){throw 'Ready staged installer must retry on launch'}
        [IO.File]::SetLastWriteTimeUtc($stamp,$now.AddHours(-5))
        if(-not (Test-AfterdarkLaunchUpdateDue $testRoot $now)){throw 'Due update check skipped'}
        $cache=Join-Path $testRoot 'fixture.exe'
        [IO.File]::WriteAllBytes($cache,[byte[]](1,2,3,4))
        $asset=[pscustomobject]@{size=4;digest='sha256:'+(Get-FileHash -LiteralPath $cache -Algorithm SHA256).Hash}
        if(-not (Test-AfterdarkCachedInstaller $cache $asset)){throw 'Verified cache rejected'}
        [IO.File]::WriteAllBytes($cache,[byte[]](4,3,2,1))
        if(Test-AfterdarkCachedInstaller $cache $asset){throw 'Corrupted cache reused'}
        if(Test-AfterdarkCachedInstaller (Join-Path $testRoot 'missing.exe') $asset){throw 'Missing installer accepted'}
        if(-not (Test-AfterdarkUpdateManagerUri 'afterdark-spotify-update://manage/Full' 'Full')){throw 'Valid update panel link rejected'}
        foreach($bad in @('afterdark-spotify-update://manage/Gaming','afterdark-spotify-update://install/Full','afterdark-spotify-update://manage/Full?command=anything','afterdark-spotify-update://manage/Full/../Gaming','https://manage/Full')){
            if(Test-AfterdarkUpdateManagerUri $bad 'Full'){throw 'Untrusted update panel link accepted'}
        }
    }finally{Remove-Item -LiteralPath $testRoot -Recurse -Force -ErrorAction SilentlyContinue}
}
Write-Host 'Automatic update opt-out, four-hour launch throttle, staged installer recheck and restricted update settings URI passed.'
