# Explicit, current-user replacement of Spotify. Never called by silent updates.
function Get-AfterdarkStoreSpotifyPackages {
    if(-not (Get-Command Get-AppxPackage -ErrorAction SilentlyContinue)){
        throw 'Windows Store app detection is unavailable; no Spotify removal attempted.'
    }
    @(Get-AppxPackage -Name 'SpotifyAB.SpotifyMusic' -ErrorAction Stop | Where-Object {
        $_.Name -ceq 'SpotifyAB.SpotifyMusic' -and $_.PackageFamilyName -ceq 'SpotifyAB.SpotifyMusic_zpdnekdrzrea0' -and $_.SignatureKind -eq 'Store'
    })
}
function Get-AfterdarkDesktopArchitecture {
    $arch=if($env:PROCESSOR_ARCHITEW6432){$env:PROCESSOR_ARCHITEW6432}else{$env:PROCESSOR_ARCHITECTURE}
    switch($arch){
        'AMD64' {return 'x64'}
        'ARM64' {return 'arm64'}
        default {throw 'This Windows architecture is not supported by the current Spotify replacement installer.'}
    }
}
function Get-AfterdarkSpotifyUrl {
    param([ValidateSet('x64','arm64')][string]$Architecture)
    if($Architecture -eq 'arm64'){return 'https://download.scdn.co/SpotifyFullSetupARM64.exe'}
    return 'https://download.scdn.co/SpotifyFullSetupX64.exe'
}
function Install-AfterdarkDirectCli {
    $arch=Get-AfterdarkDesktopArchitecture
    $hash=if($arch -eq 'arm64'){'5ebd3dc13a0638fc2a1ddafa84c8d36d224803b0a6bb548e57538803ce93a196'}else{'061fe0fe3a40ec60d75b2236bc410d7129460a8fee41247826609cf9b97c8830'}
    $dir=Join-Path $env:LOCALAPPDATA 'Afterdark\Spicetify'
    $tmp=Join-Path $dir ([guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp -Force | Out-Null
    try{
        $zip=Join-Path $tmp 'cli.zip'
        $ProgressPreference='SilentlyContinue'
        [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -UseBasicParsing -Uri "https://github.com/spicetify/cli/releases/download/v2.47.0/spicetify-2.47.0-windows-$arch.zip" -OutFile $zip -TimeoutSec 180 -ErrorAction Stop
        if((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ine $hash){throw 'Spicetify checksum mismatch.'}
        Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $tmp 'extract')
        $extract=Join-Path $tmp 'extract'
        $target=Join-Path $dir 'spicetify.exe'
        # The official ZIP includes jsHelper runtime scripts required by apply.
        # Copy the complete distribution, not just the executable.
        Copy-Item -Path (Join-Path $extract '*') -Destination $dir -Recurse -Force -ErrorAction Stop
        foreach($required in @('jsHelper\homeConfig.js','jsHelper\expFeatures.js')){
            if(-not (Test-Path -LiteralPath (Join-Path $dir $required) -PathType Leaf)){
                throw "Spicetify package is incomplete: missing $required"
            }
        }
        if(-not (Test-Path -LiteralPath $target -PathType Leaf)){throw 'Spicetify executable missing after extraction.'}
        return $target
    }finally{Remove-Item -LiteralPath $tmp -Force -Recurse -ErrorAction SilentlyContinue}
}
function Assert-AfterdarkSignedSpotifyInstaller {
    param([string]$Path)
    $file=Get-Item -LiteralPath $Path -ErrorAction Stop
    if($file.PSIsContainer -or $file.Extension -ine '.exe' -or $file.Length -lt 1048576 -or $file.Length -gt 1073741824){throw 'Unexpected Spotify installer file.'}
    $signature=Get-AuthenticodeSignature -LiteralPath $Path
    if($signature.Status -ne 'Valid' -or -not $signature.SignerCertificate){throw 'Spotify installer signature is not valid; no installation will be run.'}
    $publisher=$signature.SignerCertificate.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName,$false)
    if($publisher -cne 'Spotify AB'){throw 'Spotify installer publisher could not be verified.'}
}
function Get-AfterdarkStagedSpotifyInstaller {
    param([string]$Directory)
    $file=Join-Path $Directory 'SpotifySetup.exe'
    $ProgressPreference='SilentlyContinue'
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -UseBasicParsing -Uri (Get-AfterdarkSpotifyUrl (Get-AfterdarkDesktopArchitecture)) -OutFile $file -TimeoutSec 600 -ErrorAction Stop
    Assert-AfterdarkSignedSpotifyInstaller $file
    return $file
}
function Test-AfterdarkSpotifyRunning {
    return [bool](Get-Process -Name Spotify -ErrorAction SilentlyContinue)
}
function Remove-AfterdarkDesktopSpotify {
    # Use Windows' registered uninstall mechanism, never recursive file deletion.
    $exe=Find-AfterdarkSpotify
    $reg=Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Spotify' -ErrorAction Stop
    if($reg.UninstallString -notmatch ('^"?'+[regex]::Escape($exe)+'"?\s+/uninstall\s*$')){throw 'Unrecognized Spotify uninstaller. Use Windows Installed apps to remove Spotify.'}
    Assert-AfterdarkSignedSpotifyInstaller $exe
    $p=Start-Process -FilePath $exe -ArgumentList '/uninstall' -Wait -PassThru
    if($p.ExitCode -ne 0 -or (Find-AfterdarkSpotify)){throw 'Spotify uninstall incomplete.'}
}
function Remove-AfterdarkStoreSpotify {
    param([object]$Package)
    if(-not $Package -or $Package.Name -cne 'SpotifyAB.SpotifyMusic' -or $Package.PackageFamilyName -cne 'SpotifyAB.SpotifyMusic_zpdnekdrzrea0' -or $Package.SignatureKind -ne 'Store' -or $Package.NonRemovable){
        throw 'Refusing to remove an unexpected Store package.'
    }
    Remove-AppxPackage -Package $Package.PackageFullName -ErrorAction Stop
    if(@(Get-AfterdarkStoreSpotifyPackages).Count -gt 0){throw 'Spotify Store app removal did not complete.'}
}
function Install-AfterdarkStagedSpotify {
    param([string]$Path)
    Assert-AfterdarkSignedSpotifyInstaller $Path
    # The official full installer flags are documented in the WinGet manifest.
    $p=Start-Process -FilePath $Path -ArgumentList @('/silent','/skip-app-launch') -Wait -PassThru -ErrorAction Stop
    if($p.ExitCode -ne 0 -or -not (Find-AfterdarkSpotify)){throw "Replacement Spotify installation did not complete (exit $($p.ExitCode))."}
}
function Invoke-AfterdarkDirectSpotifyInstall {
    if(Find-AfterdarkSpotify){return}
    if(Test-AfterdarkSpotifyRunning){throw 'Direct setup. Quit Spotify from the system tray and reopen Afterdark to retry.'}
    $dir=Join-Path ([IO.Path]::GetTempPath()) ('AfterdarkRetry-'+[Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $dir -ErrorAction Stop | Out-Null
    $verified=$null
    try{
        $verified=Get-AfterdarkStagedSpotifyInstaller $dir
        if(-not (Find-AfterdarkSpotify)){Install-AfterdarkStagedSpotify $verified}
        $verified=$null
    }catch{
        if($verified){throw ("Direct setup. "+$_.Exception.Message+"`r`nOfficial installer saved for manual retry: "+$verified)}
        throw ("Direct setup. "+$_.Exception.Message+" Try https://www.spotify.com/download/windows/ and reopen Afterdark.")
    }finally{
        if(-not $verified){Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue}
    }
}
function Get-AfterdarkReplacementReceiptPath {
    Join-Path (Join-Path $env:LOCALAPPDATA 'Afterdark') 'spotify-replacement.txt'
}
function Test-AfterdarkReplacementPreviouslyCompleted {
    return [bool]((Find-AfterdarkSpotify) -and (Test-Path -LiteralPath (Get-AfterdarkReplacementReceiptPath) -PathType Leaf))
}
function Save-AfterdarkReplacementReceipt {
    param([string]$InstallDir)
    $receipt=Get-AfterdarkReplacementReceiptPath
    New-Item -ItemType Directory -Path (Split-Path -Parent $receipt) -Force | Out-Null
    # Invalidate only Afterdark's theme application receipts; settings are kept.
    foreach($folder in @('SpotifyNative','SpotifyGamingNative')){
        $old=Join-Path (Join-Path (Join-Path $env:LOCALAPPDATA 'Afterdark') $folder) 'native-theme-applied.json'
        if(Test-Path -LiteralPath $old -PathType Leaf){Remove-Item -LiteralPath $old -Force}
    }
    Set-Content -LiteralPath (Get-AfterdarkProvisionConsentPath $InstallDir) -Value 'yes' -Encoding ASCII
    Set-Content -LiteralPath $receipt -Value 'complete' -Encoding ASCII
}
function Invoke-AfterdarkSpotifyReplacement {
    param([string]$InstallDir)
    # Caller must first receive explicit confirmation from the current user.
    $desktop=Find-AfterdarkSpotify
    $store=@(Get-AfterdarkStoreSpotifyPackages)
    if(-not $desktop -and $store.Count -eq 0){throw 'No existing Spotify installation was found.'}
    if($store.Count -gt 1 -or @($store|Where-Object {$_.NonRemovable}).Count -gt 0){throw 'Unexpected Store package layout. Existing Spotify was kept.'}
    if(Test-AfterdarkSpotifyRunning){throw 'Close Spotify (including its tray icon), then retry. Existing Spotify was kept.'}
    $stage=Join-Path ([IO.Path]::GetTempPath()) ('AfterdarkSpotifyReplacement-'+[Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $stage -ErrorAction Stop | Out-Null
    $installer=$null;$removalStarted=$false;$complete=$false
    try{
        # Verify the replacement and install the theme dependency *before* uninstalling.
        $installer=Get-AfterdarkStagedSpotifyInstaller $stage
        [void](Install-AfterdarkSpicetify)
        if(Test-AfterdarkSpotifyRunning){throw 'Spotify was opened while preparing setup. Close it and retry; nothing was removed.'}
        if($store.Count -gt 0){$removalStarted=$true;Remove-AfterdarkStoreSpotify $store[0]}
        if($desktop){$removalStarted=$true;Remove-AfterdarkDesktopSpotify}
        Install-AfterdarkStagedSpotify $installer
        Save-AfterdarkReplacementReceipt $InstallDir
        $complete=$true
        return $true
    }catch{
        if($removalStarted -and $installer){
            throw ("Replacement did not finish: "+$_.Exception.Message+"`r`nThe verified official installer was kept here for recovery:`r`n"+$installer)
        }
        throw
    }finally{
        # Remove only the private staging directory, never Spotify/user data.
        # Keep the validated installer for recovery if removal was attempted and failed.
        if($complete -or -not $removalStarted){
            Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}
function Request-AfterdarkSpotifyReplacement {
    param([string]$InstallDir,[switch]$Once)
    if($Once -and (Test-AfterdarkReplacementPreviouslyCompleted)){return $false}
    $desktop=Find-AfterdarkSpotify
    $store=@(Get-AfterdarkStoreSpotifyPackages)
    if(-not $desktop -and $store.Count -eq 0){return $false}
    Add-Type -AssemblyName System.Windows.Forms
    $edition=Get-AfterdarkEdition $InstallDir
    $message="Replace your current Spotify installation with a fresh official Spotify.com desktop client for Afterdark?`r`n`r`nThe verified new installer is downloaded first. This removes the old Spotify app for your Windows user. Offline downloads, local settings and sign-in may be lost. Your online account and playlists are not deleted. Both Afterdark editions share one Spotify client.`r`n`r`nChoose Yes to replace it or No to keep it."
    if([System.Windows.Forms.MessageBox]::Show($message,$edition.Name,'YesNo','Warning',[System.Windows.Forms.MessageBoxDefaultButton]::Button2) -ne 'Yes'){return $false}
    if(Test-AfterdarkSpotifyRunning){
        if([System.Windows.Forms.MessageBox]::Show('Close Spotify completely now (including the tray icon), then click OK. Cancel keeps your existing Spotify.',$edition.Name,'OKCancel','Information') -ne 'OK'){return $false}
    }
    return (Invoke-AfterdarkSpotifyReplacement $InstallDir)
}
