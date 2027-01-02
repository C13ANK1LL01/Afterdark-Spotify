param([string]$UpdateUri)
$ErrorActionPreference='Stop'
if($args.Count -ne 0){exit 1}
$root=$PSScriptRoot
. (Join-Path $root 'UpdateCore.ps1')
$edition=(Get-Content -LiteralPath (Join-Path $root 'edition.txt') -Raw).Trim()
if($UpdateUri -and -not (Test-AfterdarkUpdateManagerUri $UpdateUri $edition)){exit 1}
# Opening the dialog from a link does not change settings or download anything.
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
$cfg=Get-Content -LiteralPath (Join-Path $root 'update-config.json') -Raw|ConvertFrom-Json
$form=New-Object System.Windows.Forms.Form
$form.Text='Afterdark - Automatic updates'
$form.StartPosition='CenterScreen';$form.ClientSize=[Drawing.Size]::new(550,345)
$form.FormBorderStyle='FixedDialog';$form.MaximizeBox=$false;$form.MinimizeBox=$false
$heading=New-Object System.Windows.Forms.Label
$heading.Text='Afterdark updates';$heading.Font=[Drawing.Font]::new('Segoe UI',16,[Drawing.FontStyle]::Bold);$heading.SetBounds(22,18,510,36)
$status=New-Object System.Windows.Forms.Label
$status.SetBounds(22,62,510,60);$status.Font=[Drawing.Font]::new('Segoe UI',10)
$info=New-Object System.Windows.Forms.Label
$info.Text='Automatic checks run at Windows sign-in, every four hours, and when you open Afterdark if a check is due. Updates are downloaded and verified first. If Chrome is open, installation waits to protect the optional web extension. Spotify is not closed or restarted.'
$info.SetBounds(22,127,505,92)
$last=New-Object System.Windows.Forms.Label
$last.SetBounds(22,222,505,50)
$toggle=New-Object System.Windows.Forms.Button
$toggle.SetBounds(22,287,208,36)
$check=New-Object System.Windows.Forms.Button
$check.Text='Check for updates now';$check.SetBounds(240,287,185,36)
$close=New-Object System.Windows.Forms.Button
$close.Text='Close';$close.SetBounds(435,287,93,36);$close.DialogResult='Cancel'
function Refresh-UpdateManager{
    $enabled=Test-AfterdarkAutomaticUpdatesEnabled $root $cfg.task
    $task=$null
    try{$task=Get-ScheduledTask -TaskName $cfg.task -ErrorAction SilentlyContinue}catch{}
    $versionFile=Join-Path $root 'installed-version.txt'
    $version=if(Test-Path -LiteralPath $versionFile){(Get-Content -LiteralPath $versionFile -Raw).Trim()}else{'not installed'}
    $state=if($enabled){if($task){'On - scheduled and launch-time checks'}else{'On - launch-time checks (schedule unavailable)'}}else{'Off'}
    $status.Text='Installed version: '+$version+[Environment]::NewLine+'Automatic updates: '+$state
    $toggle.Text=if($enabled){'Disable automatic updates'}else{'Enable automatic updates'}
    $stamp=Join-Path $root 'last-update-check.txt'
    $when=if(Test-Path -LiteralPath $stamp){(Get-Item -LiteralPath $stamp).LastWriteTime.ToString('g')}else{'Not checked yet'}
    $cached=Join-Path $root 'update-cache'
    $pending=if((Test-Path -LiteralPath $cached) -and (Get-ChildItem -LiteralPath $cached -Filter '*-Setup.exe' -File -ErrorAction SilentlyContinue|Select-Object -First 1)){'Downloaded update waiting for a safe installation window.'}else{'No staged installer.'}
    $last.Text='Last check: '+$when+[Environment]::NewLine+$pending
}
$toggle.Add_Click({
    try{
        $mode=if(Test-AfterdarkAutomaticUpdatesEnabled $root $cfg.task){'Disable'}else{'Enable'}
        & (Join-Path $root 'UpdateTask.ps1') -Mode $mode
        Refresh-UpdateManager
        if($mode -eq 'Enable'){Start-AfterdarkLaunchUpdateCheck $root}
    }catch{[void][System.Windows.Forms.MessageBox]::Show($_.Exception.Message,'Afterdark updates','OK','Warning');Refresh-UpdateManager}
})
$check.Add_Click({
    try{
        Start-Process -FilePath (Join-Path $root 'Check-For-Updates.cmd') -WorkingDirectory $root
        Refresh-UpdateManager
    }catch{[void][System.Windows.Forms.MessageBox]::Show($_.Exception.Message,'Afterdark updates','OK','Warning')}
})
$form.Add_Activated({Refresh-UpdateManager})
$form.Controls.AddRange(@($heading,$status,$info,$last,$toggle,$check,$close));$form.CancelButton=$close
try{Refresh-UpdateManager;[void]$form.ShowDialog()}finally{$form.Dispose()}
