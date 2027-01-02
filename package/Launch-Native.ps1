$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'NativeThemeCore.ps1')
Add-Type -AssemblyName System.Windows.Forms
$edition=Get-AfterdarkEdition $PSScriptRoot
function Show-Notice([string]$message){
    [void][System.Windows.Forms.MessageBox]::Show($message,$edition.Name,'OK','Information')
}
try{
    $spotify=Find-AfterdarkSpotify
    if(-not $spotify){
        # Store Spotify may still open normally; offer the compatible installer.
        if([System.Windows.Forms.MessageBox]::Show('Custom themes need the normal desktop Spotify installer from spotify.com. Open the download page? Choose No to try your existing Spotify.',$edition.Name,'YesNo','Information') -eq 'Yes'){Start-Process 'https://www.spotify.com/download/windows/';return}
        Open-AfterdarkSpotify;return
    }
    $receipt=Get-AfterdarkThemeReceiptPath $PSScriptRoot
    $cli=Find-AfterdarkSpicetify
    if($cli -and (Test-AfterdarkThemeCurrent $PSScriptRoot $spotify)){Open-AfterdarkSpotify;return}
    $saved=Test-Path -LiteralPath $receipt -PathType Leaf
    if(-not $saved -or -not $cli){
        $msg='Enable Afterdark custom themes? This uses the unofficial Spicetify visual customisation tool and may restart Spotify. Both editions share one installed Spotify and one active theme.'
        if(-not $cli){$msg+=' Windows Package Manager will install Spicetify for your user; accept its prompts. No account, audio or subscription settings are changed.'}
        $msg+=' Choose No to open normal Spotify.'
        if([System.Windows.Forms.MessageBox]::Show($msg,$edition.Name,'YesNo','Question') -ne 'Yes'){Open-AfterdarkSpotify;return}
    }elseif(Get-Process -Name Spotify -ErrorAction SilentlyContinue){
        if([System.Windows.Forms.MessageBox]::Show('Reapply your Afterdark theme now? Spotify may restart. Choose No to keep the current playback uninterrupted.',$edition.Name,'YesNo','Question') -ne 'Yes'){Open-AfterdarkSpotify;return}
    }
    if(-not $cli){[void](Install-AfterdarkSpicetify)}
    $catalog=@(Get-Content -LiteralPath (Join-Path $PSScriptRoot 'icon-index.json') -Raw -Encoding UTF8|ConvertFrom-Json)
    $old=$null;$settings=Join-Path $PSScriptRoot 'native-theme-settings.json'
    if(Test-Path -LiteralPath $settings){try{$old=Get-Content -LiteralPath $settings -Raw|ConvertFrom-Json}catch{}}
    $state=Get-AfterdarkThemeState $old $catalog
    if($state.background -eq 'wallpaper' -and -not (Get-AfterdarkWallpaperInfo $PSScriptRoot)){$state.background='gradient'}
    [void](Set-AfterdarkSpotifyTheme $PSScriptRoot $state $catalog)
}catch{
    Show-Notice ("Theme setup did not finish: "+$_.Exception.Message+"

Open Spotify and sign in first, then retry from Theme Studio. Normal Spotify will be opened if possible.")
    try{Open-AfterdarkSpotify}catch{Show-Notice 'Spotify could not be opened. Install the desktop app from spotify.com.'}
}
