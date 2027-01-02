$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'NativeThemeCore.ps1')
Add-Type -AssemblyName System.Windows.Forms
$edition=Get-AfterdarkEdition $PSScriptRoot
function Show-Notice([string]$message){
    [void][System.Windows.Forms.MessageBox]::Show($message,$edition.Name,'OK','Information')
}
try{
    try{Start-OldAfterdarkCleanup}catch{Show-Notice ('Older installation cleanup: '+$_.Exception.Message)}
    $deps=Get-AfterdarkDependencyState
    $receipt=Get-AfterdarkThemeReceiptPath $PSScriptRoot
    $consentPath=Get-AfterdarkProvisionConsentPath $PSScriptRoot
    if(-not $deps.Spotify -or -not $deps.Spicetify){
        if(-not (Request-AfterdarkDependencies $PSScriptRoot)){
            if($deps.Spotify){Open-AfterdarkSpotify}else{
                try{Open-AfterdarkSpotify}catch{Show-Notice 'Spotify is not installed. Reopen Afterdark and accept setup whenever you are ready.'}
            }
            return
        }
        $deps=Get-AfterdarkDependencyState
    }
    if(Test-AfterdarkThemeCurrent $PSScriptRoot $deps.Spotify){Open-AfterdarkSpotify;return}
    $saved=Test-Path -LiteralPath $receipt -PathType Leaf
    $consented=Test-Path -LiteralPath $consentPath -PathType Leaf
    if(-not $saved -and -not $consented){
        if(-not (Request-AfterdarkDependencies $PSScriptRoot -AlwaysConfirm)){Open-AfterdarkSpotify;return}
        $consented=$true
    }
    # A fresh Spotify installation must create its local preferences through a
    # normal sign-in first. Check existence only, never read credentials/prefs.
    $prefs=Join-Path $env:APPDATA 'Spotify\prefs'
    if(-not (Test-Path -LiteralPath $prefs -PathType Leaf)){
        Open-AfterdarkSpotify
        Show-Notice 'Spotify is installed. Sign in normally, leave Spotify open for about a minute, then open Afterdark again to finish applying your themes.'
        return
    }
    $catalog=@(Get-Content -LiteralPath (Join-Path $PSScriptRoot 'icon-index.json') -Raw -Encoding UTF8|ConvertFrom-Json)
    $old=$null;$settings=Join-Path $PSScriptRoot 'native-theme-settings.json'
    if(Test-Path -LiteralPath $settings){try{$old=Get-Content -LiteralPath $settings -Raw|ConvertFrom-Json}catch{}}
    $state=Get-AfterdarkThemeState $old $catalog
    if($state.background -eq 'wallpaper' -and -not (Get-AfterdarkWallpaperInfo $PSScriptRoot)){$state.background='gradient'}
    [void](Set-AfterdarkSpotifyTheme $PSScriptRoot $state $catalog)
    Open-AfterdarkSpotify
}catch{
    $problem=$_.Exception.Message
    if($problem -like 'Spicetify *' -and (Find-AfterdarkSpicetify)){
        if([System.Windows.Forms.MessageBox]::Show("$problem`r`n`r`nRestore original Spotify now? This disables all active Spicetify changes but keeps their settings.",$edition.Name,'YesNo','Warning') -ne 'Yes'){return}
        try{
            [void](Invoke-AfterdarkSpicetify (Find-AfterdarkSpicetify) @('restore'))
            foreach($item in @($receipt,$consentPath)){if(Test-Path -LiteralPath $item){Remove-Item -LiteralPath $item -Force}}
        }catch{Show-Notice $_.Exception.Message;return}
    }else{Show-Notice ("Theme setup did not finish: "+$problem)}
    try{Open-AfterdarkSpotify}catch{Show-Notice 'Spotify could not be opened. Reopen Afterdark to retry installation.'}
}
finally {
    # Non-blocking, at most every four hours or when a verified download is
    # ready. The updater is finite and never restarts the Spotify process.
    try{
        . (Join-Path $PSScriptRoot 'UpdateCore.ps1')
        Start-AfterdarkLaunchUpdateCheck $PSScriptRoot
    }catch{Write-Warning ('Optional automatic update check skipped: '+$_.Exception.Message)}
}
