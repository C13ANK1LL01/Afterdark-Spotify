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
try{
    $catalog=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'icon-index.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    $item=$catalog | Where-Object {$_.id -ceq $id} | Select-Object -First 1
    if(-not $item){throw 'The selected icon is not installed.'}
    $iconFile=Join-Path $PSScriptRoot ('extension\icons\realistic-v1\'+$id+'.ico')
    if(-not (Test-Path -LiteralPath $iconFile -PathType Leaf)){throw 'The selected icon file is missing.'}
    $title='Afterdark Spotify - Change app shortcut icon'
    $message="Use the $($item.name) icon ($id) for your Afterdark desktop and Start menu shortcuts?"+[Environment]::NewLine+[Environment]::NewLine+'The official Spotify executable and running process icon are unchanged.'
    $choice=[System.Windows.Forms.MessageBox]::Show($message,$title,[System.Windows.Forms.MessageBoxButtons]::YesNo,[System.Windows.Forms.MessageBoxIcon]::Question,[System.Windows.Forms.MessageBoxDefaultButton]::Button2)
    if($choice -ne [System.Windows.Forms.DialogResult]::Yes){exit 0}
    Set-AfterdarkNativeShortcuts $PSScriptRoot $id
    [void][System.Windows.Forms.MessageBox]::Show('Afterdark shortcut icon updated. If a pinned shortcut still shows the old icon, unpin it and pin the updated Afterdark shortcut again.',$title,'OK','Information')
    exit 0
}catch{
    [void][System.Windows.Forms.MessageBox]::Show($_.Exception.Message,'Afterdark icon selection','OK','Error')
    exit 1
}

