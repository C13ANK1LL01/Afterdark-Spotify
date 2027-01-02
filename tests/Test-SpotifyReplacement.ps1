$ErrorActionPreference='Stop'
. "$PSScriptRoot/../package/NativeThemeCore.ps1"
. "$PSScriptRoot/../package/SpotifyReplacement.ps1"
if(((Get-AfterdarkSpotifyUninstallArguments) -join ' ') -cne 'uninstall --id Spotify.Spotify --exact --source winget --scope user'){throw 'Invalid uninstall package'}
$download=@(Get-AfterdarkSpotifyDownloadArguments 'C:\Temp Folder\Spotify' 'x64')
if(($download -join ' ') -cne 'download --id Spotify.Spotify --exact --source winget --scope user --architecture x64 --download-directory "C:\Temp Folder\Spotify"'){throw 'Invalid download package'}
& {
    $script:ready=$false
    function Find-AfterdarkSpotify {if($script:ready){return 'spotify.exe'}}
    function Test-AfterdarkSpotifyRunning {return $false}
    function Get-AfterdarkStagedSpotifyInstaller {param($Directory);return 'fixture.exe'}
    function Install-AfterdarkStagedSpotify {param($Path);if($Path -ne 'fixture.exe'){throw 'Wrong installer'};$script:ready=$true}
    function Remove-AfterdarkDesktopSpotify {throw 'Uninstall on retry'}
    function Get-AppxPackage {return $null}
    function Invoke-AfterdarkWingetInstall {return -1978335226}
    [void](Install-AfterdarkSpotifyDesktop)
    if(-not $script:ready){throw 'Retry failed'}
}
$blocked=$false
try{Remove-AfterdarkStoreSpotify ([pscustomobject]@{Name='Other.App';PackageFamilyName='other';SignatureKind='Store'})}catch{$blocked=$true}
if(-not $blocked){throw 'Wrong appx package must never be removed'}
& {
    $script:events=@()
    $script:failStage=$false
    $script:running=$false
    $script:failInstall=$false
    $script:stagePath=$null
    function Find-AfterdarkSpotify { 'fixture.exe' }
    function Get-AfterdarkStoreSpotifyPackages { @() }
    function Test-AfterdarkSpotifyRunning { return $script:running }
    function Get-AfterdarkStagedSpotifyInstaller {
        param([string]$Directory)
        $script:stagePath=$Directory
        $script:events+=@('stage')
        if($script:failStage){throw 'Simulated failed download'}
        $f=Join-Path $Directory 'SpotifySetup.exe'
        Set-Content -LiteralPath $f -Value 'fixture, never executable'
        return $f
    }
    function Install-AfterdarkSpicetify { $script:events+=@('theme-dependency');'fixture-cli.exe' }
    function Remove-AfterdarkDesktopSpotify {$script:events+=@('uninstall')}
    function Install-AfterdarkStagedSpotify {
        param($Path)
        if(-not (Test-Path -LiteralPath $Path)){throw 'Missing staged installer'}
        $script:events+=@('install')
        if($script:failInstall){throw 'Simulated install failure'}
    }
    function Save-AfterdarkReplacementReceipt {param($InstallDir);$script:events+=@('receipt')}
    if(-not (Invoke-AfterdarkSpotifyReplacement 'fixture')){throw 'Mock replacement failed'}
    if(($script:events -join ',') -cne 'stage,theme-dependency,uninstall,install,receipt'){throw 'Unsafe replacement ordering'}
    if(Test-Path -LiteralPath $script:stagePath){throw 'Successful replacement should clear stage'}
    $script:events=@();$script:failStage=$true
    $blocked=$false
    try{[void](Invoke-AfterdarkSpotifyReplacement 'fixture')}catch{$blocked=$true}
    if(-not $blocked -or ($script:events -join ',') -cne 'stage' -or (Test-Path -LiteralPath $script:stagePath)){throw 'Failed download must preserve Spotify and remove stage'}
    $script:events=@();$script:failStage=$false;$script:running=$true
    $blocked=$false
    try{[void](Invoke-AfterdarkSpotifyReplacement 'fixture')}catch{$blocked=$true}
    if(-not $blocked -or $script:events.Count -ne 0){throw 'Running Spotify should not be touched'}
    $script:events=@();$script:running=$false;$script:failInstall=$true
    $blocked=$false
    try{[void](Invoke-AfterdarkSpotifyReplacement 'fixture')}catch{$blocked=$true}
    try{
        if(-not $blocked -or ($script:events -join ',') -cne 'stage,theme-dependency,uninstall,install' -or -not (Test-Path -LiteralPath (Join-Path $script:stagePath 'SpotifySetup.exe'))){throw 'Failure after removal must retain recovery installer'}
    }finally{Remove-Item -LiteralPath $script:stagePath -Recurse -Force -ErrorAction SilentlyContinue}
}
& {
    $script:events=@()
    function Find-AfterdarkSpotify { return $null }
    function Get-AfterdarkStoreSpotifyPackages {
        [pscustomobject]@{Name='SpotifyAB.SpotifyMusic';PackageFamilyName='SpotifyAB.SpotifyMusic_zpdnekdrzrea0';SignatureKind='Store';NonRemovable=$false}
    }
    function Test-AfterdarkSpotifyRunning { return $false }
    function Get-AfterdarkStagedSpotifyInstaller {
        param($Directory)
        $script:events+=@('stage')
        $f=Join-Path $Directory 'SpotifySetup.exe'
        Set-Content -LiteralPath $f -Value 'fixture'
        return $f
    }
    function Install-AfterdarkSpicetify { $script:events+=@('spice');return 'fixture-cli.exe' }
    function Remove-AfterdarkDesktopSpotify {throw 'Unexpected desktop uninstall'}
    function Remove-AfterdarkStoreSpotify {param($Package);$script:events+=@('store')}
    function Install-AfterdarkStagedSpotify {param($Path);$script:events+=@('install')}
    function Save-AfterdarkReplacementReceipt {param($InstallDir);$script:events+=@('receipt')}
    if(-not (Invoke-AfterdarkSpotifyReplacement 'fixture')){throw 'Store-only replacement failed'}
    if(($script:events -join ',') -cne 'stage,spice,store,install,receipt'){throw 'Store replacement sequence failed'}
}
Write-Host 'Replacement scope, safe sequence, failure and recovery fixtures passed. No real application was uninstalled.'
