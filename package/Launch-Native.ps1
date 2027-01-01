$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'NativeThemeCore.ps1')
try { Open-AfterdarkSpotify } catch {
    Add-Type -AssemblyName System.Windows.Forms
    if ([System.Windows.Forms.MessageBox]::Show('Spotify is not installed or could not be opened. Open the official Spotify download page?', 'Afterdark Spotify', 'YesNo', 'Information') -eq 'Yes') {
        Start-Process 'https://www.spotify.com/download/windows/'
    }
}
