$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'NativeThemeCore.ps1')
. (Join-Path $PSScriptRoot 'SpotifyReplacement.ps1')
Add-Type -AssemblyName System.Windows.Forms
$edition=Get-AfterdarkEdition $PSScriptRoot
try{
    if(Request-AfterdarkSpotifyReplacement $PSScriptRoot){
        [void][System.Windows.Forms.MessageBox]::Show('The old Spotify installation was replaced. Sign in normally if needed. Afterdark will open and apply your theme.',$edition.Name,'OK','Information')
        & (Join-Path $PSScriptRoot 'Launch-Native.ps1')
    }
}catch{
    [void][System.Windows.Forms.MessageBox]::Show($_.Exception.Message,$edition.Name,'OK','Warning')
}
