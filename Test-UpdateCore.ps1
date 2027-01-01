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
