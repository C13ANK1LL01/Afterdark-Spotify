param([string]$IconUri)
$ErrorActionPreference='Stop'
# No arbitrary command execution or file paths from links. The protocol can
# be called by any program; an explicit Windows confirmation is mandatory.
if($args.Count -ne 0){exit 1}
. (Join-Path $PSScriptRoot 'NativeThemeCore.ps1')
$edition=(Get-Content -LiteralPath (Join-Path $PSScriptRoot 'edition.txt') -Raw).Trim()
$id=Get-AfterdarkIconLinkSelection $IconUri $edition
if(-not $id){exit 1}
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
# Spotify may remain in front when Windows starts the hidden protocol handler.
# Own all dialogs with a topmost, invisible, non-taskbar WinForms window.
$owner=New-Object System.Windows.Forms.Form
$owner.ShowInTaskbar=$false
$owner.TopMost=$true
$owner.Opacity=0
$owner.StartPosition='CenterScreen'
$owner.Size=[System.Drawing.Size]::new(1,1)
try{
    $owner.Show()
    $owner.Activate()
    $catalog=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'icon-index.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    $item=$catalog | Where-Object {$_.id -ceq $id} | Select-Object -First 1
    if(-not $item){throw 'The selected icon is not installed.'}
    $iconFile=Join-Path $PSScriptRoot ('extension\icons\scene-logo-v3\'+$id+'.ico')
    if(-not (Test-Path -LiteralPath $iconFile -PathType Leaf)){throw 'The selected icon file is missing.'}
    $title='Afterdark Spotify - Change app shortcut icon'
    $message="Use the $($item.name) icon ($id) for your Afterdark desktop and Start menu shortcuts, including any matching pinned Afterdark shortcuts?"+[Environment]::NewLine+[Environment]::NewLine+'The official Spotify executable and running process icon are unchanged.'
    $choice=[System.Windows.Forms.MessageBox]::Show($owner,$message,$title,[System.Windows.Forms.MessageBoxButtons]::YesNo,[System.Windows.Forms.MessageBoxIcon]::Question,[System.Windows.Forms.MessageBoxDefaultButton]::Button2)
    if($choice -ne [System.Windows.Forms.DialogResult]::Yes){exit 0}
    Set-AfterdarkNativeShortcuts $PSScriptRoot $id
    [void](Set-AfterdarkSpotifyShortcutIcons $PSScriptRoot $id)
    [void][System.Windows.Forms.MessageBox]::Show($owner,'Afterdark shortcut icon updated. If Windows still shows a cached icon, unpin and pin the updated Afterdark shortcut again. The running Spotify process icon is not changed.',$title,'OK','Information')
    exit 0
}catch{
    [void][System.Windows.Forms.MessageBox]::Show($owner,$_.Exception.Message,'Afterdark icon selection','OK','Error')
    exit 1
}
finally{$owner.Dispose()}
